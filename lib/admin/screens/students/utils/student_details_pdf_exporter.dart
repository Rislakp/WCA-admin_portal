import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:universal_html/html.dart' as html;
import '../model/student_model.dart';
import 'student_pdf_saver_stub.dart'
    if (dart.library.io) 'student_pdf_saver_io.dart' as io_saver;

/// Computed exam metrics matching [ViewStudentScoresDialog] display rules.
class ComputedStudentExamMetrics {
  final int finalScoreInt;
  final int totalNegativeMarks;
  final double adjustedPercentage;

  const ComputedStudentExamMetrics({
    required this.finalScoreInt,
    required this.totalNegativeMarks,
    required this.adjustedPercentage,
  });

  factory ComputedStudentExamMetrics.fromExam(ExamScore exam) {
    const int negativePenaltyPerWrongAnswer = 1;
    final int marksPerQuestion = (exam.totalCorrect > 0)
        ? (exam.score / exam.totalCorrect).round().clamp(1, 10)
        : 1;
    final int earnedMarks = exam.totalCorrect * marksPerQuestion;
    final int totalNegativeMarks =
        exam.totalWrong * negativePenaltyPerWrongAnswer;
    int finalScoreInt = earnedMarks - totalNegativeMarks;
    if (finalScoreInt < 0) finalScoreInt = 0;
    final double adjustedPct = exam.totalMarks > 0
        ? ((finalScoreInt / exam.totalMarks) * 100).clamp(0.0, 100.0)
        : 0.0;
    return ComputedStudentExamMetrics(
      finalScoreInt: finalScoreInt,
      totalNegativeMarks: totalNegativeMarks,
      adjustedPercentage: adjustedPct,
    );
  }
}

/// Single attempt inside a grouped exam card/section.
class ExamAttemptEntry {
  final ExamScore exam;
  final int attemptNumber;
  final bool isLatest;

  const ExamAttemptEntry({
    required this.exam,
    required this.attemptNumber,
    required this.isLatest,
  });
}

/// Groups multiple reattempts of the same exam into one chronological block
/// matching the Attempt History modal (`Attempt 1`, `Attempt 2`, ..., `Latest`).
class ExamAttemptGroup {
  final String key;
  final String title;
  final List<ExamAttemptEntry> attempts;

  const ExamAttemptGroup({
    required this.key,
    required this.title,
    required this.attempts,
  });

  ExamAttemptEntry get latestAttempt => attempts.last;
  int get totalAttempts => attempts.length;
}

/// Generates and exports a clean, multi-page A4 PDF containing the student's
/// displayed profile details, summary stats, and grouped exam scores purely on the frontend.
class StudentDetailsPdfExporter {
  StudentDetailsPdfExporter._();

  /// Groups raw student exam attempts by exam (`examId` or normalized `title`),
  /// orders attempts chronologically (`Attempt 1`, `Attempt 2`, ...), and
  /// marks the newest attempt in each group as `isLatest`.
  static List<ExamAttemptGroup> groupExamAttempts(List<ExamScore> exams) {
    if (exams.isEmpty) return const [];

    final indexedBuckets = <String, List<({int origIndex, ExamScore exam})>>{};
    final groupTitles = <String, String>{};
    final firstSeenOrder = <String, int>{};

    for (var i = 0; i < exams.length; i++) {
      final exam = exams[i];
      final cleanId = exam.examId.trim().toLowerCase();
      final cleanTitle = exam.title.trim().toLowerCase();
      final key = cleanId.isNotEmpty ? 'id:$cleanId' : 'title:$cleanTitle';

      indexedBuckets
          .putIfAbsent(key, () => [])
          .add((origIndex: i, exam: exam));
      if (!groupTitles.containsKey(key) && exam.title.trim().isNotEmpty) {
        groupTitles[key] = exam.title.trim();
      }
      firstSeenOrder.putIfAbsent(key, () => i);
    }

    final groups = <({int order, DateTime? latestAt, ExamAttemptGroup group})>[];

    indexedBuckets.forEach((key, rawList) {
      final sorted = List<({int origIndex, ExamScore exam})>.from(rawList)
        ..sort((a, b) {
          final attA = a.exam.attemptNumber;
          final attB = b.exam.attemptNumber;
          if (attA != null && attA > 0 && attB != null && attB > 0) {
            if (attA != attB) return attA.compareTo(attB);
          }

          final tsA = a.exam.submittedAt;
          final tsB = b.exam.submittedAt;
          if (tsA != null && tsB != null) {
            final cmp = tsA.compareTo(tsB);
            if (cmp != 0) return cmp;
          } else if (tsA != null) {
            return -1;
          } else if (tsB != null) {
            return 1;
          }

          // Backend returns createdAt: -1 (newest first), so higher origIndex is older.
          return b.origIndex.compareTo(a.origIndex);
        });

      final entries = <ExamAttemptEntry>[];
      for (var i = 0; i < sorted.length; i++) {
        final item = sorted[i].exam;
        final resolvedAttemptNum =
            (item.attemptNumber != null && item.attemptNumber! > 0)
            ? item.attemptNumber!
            : (i + 1);
        entries.add(
          ExamAttemptEntry(
            exam: item,
            attemptNumber: resolvedAttemptNum,
            isLatest: i == sorted.length - 1,
          ),
        );
      }

      groups.add((
        order: firstSeenOrder[key] ?? 0,
        latestAt: entries.last.exam.submittedAt,
        group: ExamAttemptGroup(
          key: key,
          title: groupTitles[key] ?? 'Exam',
          attempts: entries,
        ),
      ));
    });

    groups.sort((a, b) {
      final tsA = a.latestAt;
      final tsB = b.latestAt;
      if (tsA != null && tsB != null) {
        final cmp = tsB.compareTo(tsA);
        if (cmp != 0) return cmp;
      }
      return a.order.compareTo(b.order);
    });

    return groups.map((g) => g.group).toList();
  }

  static const String watermarkAssetPath = 'assets/images/WCA_LOGO.jpg';

  @visibleForTesting
  static Future<void> Function(Uint8List bytes, String fileName)?
      testDownloadHook;

  @visibleForTesting
  static Future<Uint8List?> Function()? testLogoLoader;

  static Uint8List? _cachedLogoBytes;

  @visibleForTesting
  static void resetLogoCache() {
    _cachedLogoBytes = null;
  }

  static Future<Uint8List?> _loadWatermarkLogoBytes() async {
    final customLoader = testLogoLoader;
    if (customLoader != null) {
      try {
        final loaded = await customLoader();
        if (loaded != null && loaded.isNotEmpty) {
          return loaded;
        }
        return null;
      } catch (_) {
        return null;
      }
    }

    if (_cachedLogoBytes != null) {
      return _cachedLogoBytes;
    }

    try {
      final data = await rootBundle.load(watermarkAssetPath);
      if (data.lengthInBytes > 0) {
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        _cachedLogoBytes = bytes;
        return bytes;
      }
    } catch (_) {
      // Asset bytes may be unavailable in stripped unit-test environments; fall back safely.
    }
    return null;
  }

  static String buildFileName(StudentModel student, {DateTime? now}) {
    final safeName = student.name
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final baseName = safeName.isEmpty ? 'Student' : safeName;
    final istNow = (now ?? DateTime.now()).toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final stamp = DateFormat('yyyyMMdd_HHmm').format(istNow);
    return '${baseName}_Details_$stamp.pdf';
  }

  /// Triggers a frontend PDF download (Web) or local file save (Desktop/Mobile)
  /// without touching any backend endpoints.
  static Future<String> exportStudentDetailsPdf({
    required StudentModel student,
    required String courseNames,
    DateTime? generatedAt,
  }) async {
    final logoBytes = await _loadWatermarkLogoBytes();
    final bytes = buildPdfBytes(
      student: student,
      courseNames: courseNames,
      generatedAt: generatedAt,
      watermarkImageBytes: logoBytes,
    );
    final fileName = buildFileName(student, now: generatedAt);

    final hook = testDownloadHook;
    if (hook != null) {
      await hook(bytes, fileName);
      return 'Exported $fileName';
    }

    if (kIsWeb) {
      final blob = html.Blob([bytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      try {
        html.AnchorElement(href: url)
          ..setAttribute('download', fileName)
          ..click();
      } finally {
        html.Url.revokeObjectUrl(url);
      }
      return 'Downloaded $fileName';
    }

    final savedPath = await io_saver.savePdfToDevice(bytes, fileName);
    return 'Saved PDF to $savedPath';
  }

  /// Builds valid PDF 1.4 binary bytes using standard Type1 Helvetica fonts.
  ///
  /// When [watermarkImageBytes] contains valid JPEG bytes, embeds the logo once
  /// as a `/DCTDecode` XObject and draws it faintly behind all page content.
  /// Falls back safely to a faint text watermark when image bytes are absent.
  static Uint8List buildPdfBytes({
    required StudentModel student,
    required String courseNames,
    DateTime? generatedAt,
    Uint8List? watermarkImageBytes,
  }) {
    final istNow = (generatedAt ?? DateTime.now()).toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final generatedLabel =
        '${DateFormat('dd MMM yyyy, hh:mm a').format(istNow)} IST';

    final exams = student.attendedExams;
    final totalExams =
        exams.isNotEmpty ? exams.length : student.stats.totalExamsAttended;
    final passedCount = exams.isNotEmpty
        ? exams.where((e) => e.status.toLowerCase() == 'passed').length
        : student.stats.passedExams;
    final avgPercentage = exams.isNotEmpty
        ? (exams.map((e) => e.percentage).reduce((a, b) => a + b) / totalExams)
        : student.stats.averageScore;

    final pages = <_PdfPageCanvas>[];
    _PdfPageCanvas page = _PdfPageCanvas();
    pages.add(page);

    const double pageLeft = 40;
    const double pageRight = 555;
    const double contentWidth = pageRight - pageLeft;
    const double bottomMargin = 56;
    double y = 790;

    void ensureSpace(double neededHeight) {
      if (y - neededHeight < bottomMargin) {
        page = _PdfPageCanvas();
        pages.add(page);
        y = 790;
      }
    }

    // Header Banner
    page.fillRect(
      pageLeft,
      y - 54,
      contentWidth,
      54,
      r: 0.545,
      g: 0.082,
      b: 0.220,
    );
    page.drawText(
      'WHITE COAT ACADEMY - STUDENT DETAILS & EXAM REPORT',
      x: pageLeft + 14,
      y: y - 22,
      fontSize: 12,
      bold: true,
      r: 1,
      g: 1,
      b: 1,
    );
    page.drawText(
      'Generated: $generatedLabel',
      x: pageLeft + 14,
      y: y - 40,
      fontSize: 9,
      r: 0.95,
      g: 0.92,
      b: 0.93,
    );
    y -= 72;

    // Student Profile Section
    page.drawText(
      'Student Profile',
      x: pageLeft,
      y: y,
      fontSize: 13,
      bold: true,
      r: 0.067,
      g: 0.094,
      b: 0.153,
    );
    y -= 16;

    final profileRows = <(String, String)>[
      ('Name', student.name.trim().isEmpty ? '-' : student.name.trim()),
      ('Email', student.email.trim().isEmpty ? '-' : student.email.trim()),
      ('Phone', student.phone.trim().isEmpty ? '-' : student.phone.trim()),
      if (student.college.trim().isNotEmpty)
        ('College', student.college.trim()),
      if (student.qualification != null &&
          student.qualification!.trim().isNotEmpty)
        ('Qualification', student.qualification!.trim()),
      (
        'Enrolled Courses',
        courseNames.trim().isEmpty ? '-' : courseNames.trim(),
      ),
      (
        'Subscription',
        student.subscription.trim().isEmpty ? '-' : student.subscription.trim(),
      ),
      ('Status', student.status.trim().isEmpty ? '-' : student.status.trim()),
    ];

    final wrappedProfileLines = <List<String>>[];
    double profileBoxHeight = 16;
    for (final row in profileRows) {
      final wrapped = _wrapText(row.$2, maxChars: 66);
      wrappedProfileLines.add(wrapped);
      profileBoxHeight += (wrapped.length * 14) + 4;
    }

    ensureSpace(profileBoxHeight + 12);
    page.fillAndStrokeRect(
      pageLeft,
      y - profileBoxHeight,
      contentWidth,
      profileBoxHeight,
      fillR: 0.976,
      fillG: 0.980,
      fillB: 0.984,
      strokeR: 0.898,
      strokeG: 0.906,
      strokeB: 0.922,
    );

    double py = y - 16;
    for (var i = 0; i < profileRows.length; i++) {
      final label = profileRows[i].$1;
      final valueLines = wrappedProfileLines[i];
      page.drawText(
        '$label:',
        x: pageLeft + 12,
        y: py,
        fontSize: 10,
        bold: true,
        r: 0.294,
        g: 0.333,
        b: 0.388,
      );
      for (final line in valueLines) {
        page.drawText(
          line,
          x: pageLeft + 124,
          y: py,
          fontSize: 10,
          r: 0.067,
          g: 0.094,
          b: 0.153,
        );
        py -= 14;
      }
      py -= 4;
    }
    y -= profileBoxHeight + 18;

    // Performance Summary Section
    if (exams.isNotEmpty || totalExams > 0) {
      ensureSpace(64);
      page.drawText(
        'Performance Summary',
        x: pageLeft,
        y: y,
        fontSize: 13,
        bold: true,
        r: 0.067,
        g: 0.094,
        b: 0.153,
      );
      y -= 14;

      const double summaryH = 44;
      page.fillAndStrokeRect(
        pageLeft,
        y - summaryH,
        contentWidth,
        summaryH,
        fillR: 0.976,
        fillG: 0.980,
        fillB: 0.984,
        strokeR: 0.898,
        strokeG: 0.906,
        strokeB: 0.922,
      );

      final stats = <(String, String)>[
        ('Total Exams', '$totalExams'),
        ('Passed', '$passedCount'),
        ('Avg Score', '${avgPercentage.toStringAsFixed(0)}%'),
      ];
      final colW = contentWidth / 3;
      for (var i = 0; i < stats.length; i++) {
        final cx = pageLeft + (colW * i) + 16;
        page.drawText(
          stats[i].$2,
          x: cx,
          y: y - 18,
          fontSize: 13,
          bold: true,
          r: 0.545,
          g: 0.082,
          b: 0.220,
        );
        page.drawText(
          stats[i].$1,
          x: cx,
          y: y - 34,
          fontSize: 9,
          r: 0.420,
          g: 0.447,
          b: 0.502,
        );
      }
      y -= summaryH + 20;
    }

    final examGroups = groupExamAttempts(exams);

    // Exam Scores Section
    ensureSpace(40);
    page.drawText(
      examGroups.isEmpty
          ? 'Exam Scores (0)'
          : 'Exam Scores (${examGroups.length} ${examGroups.length == 1 ? 'Exam' : 'Exams'}, ${exams.length} ${exams.length == 1 ? 'Attempt' : 'Attempts'})',
      x: pageLeft,
      y: y,
      fontSize: 13,
      bold: true,
      r: 0.067,
      g: 0.094,
      b: 0.153,
    );
    y -= 16;

    if (examGroups.isEmpty) {
      ensureSpace(44);
      page.fillAndStrokeRect(
        pageLeft,
        y - 40,
        contentWidth,
        40,
        fillR: 0.976,
        fillG: 0.980,
        fillB: 0.984,
        strokeR: 0.898,
        strokeG: 0.906,
        strokeB: 0.922,
      );
      page.drawText(
        'No exams attended yet. This student has not submitted any exam or test attempts.',
        x: pageLeft + 12,
        y: y - 24,
        fontSize: 10,
        r: 0.420,
        g: 0.447,
        b: 0.502,
      );
      y -= 52;
    } else {
      for (var groupIdx = 0; groupIdx < examGroups.length; groupIdx++) {
        final group = examGroups[groupIdx];
        final totalAttempts = group.attempts.length;
        final titleLines = _wrapText(
          '${groupIdx + 1}. ${group.title}',
          maxChars: 58,
        );
        final double headerH = 12 + (titleLines.length * 14);

        // Keep exam group header together with at least its first attempt card.
        ensureSpace(headerH + 74);

        page.fillAndStrokeRect(
          pageLeft,
          y - headerH,
          contentWidth,
          headerH,
          fillR: 0.957,
          fillG: 0.961,
          fillB: 0.976,
          strokeR: 0.855,
          strokeG: 0.875,
          strokeB: 0.910,
        );

        double hy = y - 16;
        for (final tLine in titleLines) {
          page.drawText(
            tLine,
            x: pageLeft + 12,
            y: hy,
            fontSize: 10.5,
            bold: true,
            r: 0.067,
            g: 0.094,
            b: 0.153,
          );
          hy -= 14;
        }
        page.drawText(
          totalAttempts == 1 ? '1 Attempt' : '$totalAttempts Attempts',
          x: pageRight - 88,
          y: y - 16,
          fontSize: 9.5,
          bold: true,
          r: 0.545,
          g: 0.082,
          b: 0.220,
        );

        y -= headerH + 6;

        for (final entry in group.attempts) {
          final exam = entry.exam;
          final metrics = ComputedStudentExamMetrics.fromExam(exam);
          final totalMarksText = exam.totalMarks % 1 == 0
              ? '${exam.totalMarks.toInt()}'
              : '${exam.totalMarks}';
          final dateStr = exam.submittedAt != null
              ? DateFormat(
                  'MMM dd, yyyy  hh:mm a',
                ).format(exam.submittedAt!.toLocal())
              : null;
          final breakdownParts = <String>[
            if (exam.totalAttempted > 0) 'Attempted: ${exam.totalAttempted}',
            if (exam.totalCorrect > 0) 'Correct: ${exam.totalCorrect}',
            if (exam.totalWrong > 0) 'Wrong: ${exam.totalWrong}',
            if (metrics.totalNegativeMarks > 0)
              'Penalty: -${metrics.totalNegativeMarks}',
          ];

          final double cardH =
              18 +
              14 +
              (dateStr != null ? 14 : 0) +
              16 +
              (breakdownParts.isNotEmpty ? 14 : 0) +
              6;

          ensureSpace(cardH + 8);
          final isHighlightedLatest = entry.isLatest && totalAttempts > 1;
          page.fillAndStrokeRect(
            pageLeft + 8,
            y - cardH,
            contentWidth - 8,
            cardH,
            fillR: 1,
            fillG: 1,
            fillB: 1,
            strokeR: isHighlightedLatest ? 0.545 : 0.898,
            strokeG: isHighlightedLatest ? 0.082 : 0.906,
            strokeB: isHighlightedLatest ? 0.220 : 0.922,
          );

          double ey = y - 15;
          final attemptTitle =
              'Attempt ${entry.attemptNumber}${isHighlightedLatest ? ' (Latest)' : ''}';
          page.drawText(
            attemptTitle,
            x: pageLeft + 18,
            y: ey,
            fontSize: 10,
            bold: true,
            r: isHighlightedLatest ? 0.545 : 0.122,
            g: isHighlightedLatest ? 0.082 : 0.161,
            b: isHighlightedLatest ? 0.220 : 0.216,
          );

          final isPassed = exam.status.toLowerCase() == 'passed';
          page.drawText(
            'Status: ${exam.status}',
            x: pageRight - 115,
            y: ey,
            fontSize: 9.5,
            bold: true,
            r: isPassed ? 0.063 : 0.937,
            g: isPassed ? 0.725 : 0.267,
            b: isPassed ? 0.506 : 0.267,
          );
          ey -= 14;

          if (dateStr != null) {
            page.drawText(
              'Submitted: $dateStr',
              x: pageLeft + 18,
              y: ey,
              fontSize: 9,
              r: 0.420,
              g: 0.447,
              b: 0.502,
            );
            ey -= 14;
          }

          page.drawText(
            'Score: ${metrics.finalScoreInt} / $totalMarksText   (${metrics.adjustedPercentage.toStringAsFixed(1)}%)',
            x: pageLeft + 18,
            y: ey,
            fontSize: 10,
            bold: true,
            r: 0.122,
            g: 0.161,
            b: 0.216,
          );
          ey -= 14;

          if (breakdownParts.isNotEmpty) {
            page.drawText(
              breakdownParts.join('   |   '),
              x: pageLeft + 18,
              y: ey,
              fontSize: 9,
              r: 0.294,
              g: 0.333,
              b: 0.388,
            );
          }

          y -= cardH + 6;
        }

        y -= 8;
      }
    }

    // Add page footers to every page
    for (var i = 0; i < pages.length; i++) {
      pages[i].drawText(
        'Page ${i + 1} of ${pages.length}',
        x: pageRight - 70,
        y: 26,
        fontSize: 8.5,
        r: 0.420,
        g: 0.447,
        b: 0.502,
      );
    }

    return _compilePdf(pages, watermarkImageBytes: watermarkImageBytes);
  }

  static List<String> _wrapText(String text, {required int maxChars}) {
    final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return ['-'];
    if (cleaned.length <= maxChars) return [cleaned];

    final words = cleaned.split(' ');
    final lines = <String>[];
    var current = StringBuffer();

    for (final word in words) {
      if (word.length > maxChars) {
        if (current.isNotEmpty) {
          lines.add(current.toString());
          current = StringBuffer();
        }
        var offset = 0;
        while (offset < word.length) {
          final end = (offset + maxChars < word.length)
              ? offset + maxChars
              : word.length;
          lines.add(word.substring(offset, end));
          offset = end;
        }
        continue;
      }

      final candidateLength =
          current.isEmpty ? word.length : current.length + 1 + word.length;
      if (candidateLength <= maxChars) {
        if (current.isNotEmpty) current.write(' ');
        current.write(word);
      } else {
        lines.add(current.toString());
        current = StringBuffer(word);
      }
    }
    if (current.isNotEmpty) {
      lines.add(current.toString());
    }
    return lines.isEmpty ? ['-'] : lines;
  }

  static Uint8List _compilePdf(
    List<_PdfPageCanvas> pages, {
    Uint8List? watermarkImageBytes,
  }) {
    final objects = <int, List<int>>{};
    final pageIds = <int>[];

    // 1: Catalog, 2: Pages, 3: Helvetica, 4: Helvetica-Bold,
    // 5: ExtGState (/GS1 watermark), 6: ExtGState (/GS2 translucent card fill),
    // 7: ExtGState (/GS0 opaque reset)
    objects[3] = latin1.encode(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    objects[4] = latin1.encode(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );
    objects[5] = latin1.encode(
      '<< /Type /ExtGState /ca 0.18 /CA 0.18 >>',
    );
    objects[6] = latin1.encode(
      '<< /Type /ExtGState /ca 0.72 /CA 1.00 >>',
    );
    objects[7] = latin1.encode(
      '<< /Type /ExtGState /ca 1.00 /CA 1.00 >>',
    );

    var nextObjId = 8;
    int? watermarkImageObjId;
    final jpegInfo = watermarkImageBytes != null
        ? _parseJpegInfo(watermarkImageBytes)
        : null;
    if (jpegInfo != null && watermarkImageBytes != null) {
      watermarkImageObjId = nextObjId++;
      final imgHeader = latin1.encode(
        '<< /Type /XObject /Subtype /Image '
        '/Width ${jpegInfo.width} /Height ${jpegInfo.height} '
        '/ColorSpace ${jpegInfo.colorSpace} '
        '/BitsPerComponent ${jpegInfo.bitsPerComponent} '
        '/Filter /DCTDecode /Length ${watermarkImageBytes.length} >>\nstream\n',
      );
      final imgFooter = latin1.encode('\nendstream');
      objects[watermarkImageObjId] = <int>[
        ...imgHeader,
        ...watermarkImageBytes,
        ...imgFooter,
      ];
    }

    final watermarkCommand = _buildWatermarkCommand(jpegInfo);
    final xObjectResource = watermarkImageObjId != null
        ? ' /XObject << /Im1 $watermarkImageObjId 0 R >>'
        : '';

    for (final page in pages) {
      final contentId = nextObjId++;
      final pageId = nextObjId++;
      pageIds.add(pageId);

      // Watermark command is emitted strictly first in each page's stream so
      // it always renders behind all banners, cards, tables, and text.
      final streamBytes = latin1.encode('$watermarkCommand\n${page.buffer}');
      final contentHeader = latin1.encode(
        '<< /Length ${streamBytes.length} >>\nstream\n',
      );
      final contentFooter = latin1.encode('\nendstream');
      objects[contentId] = <int>[
        ...contentHeader,
        ...streamBytes,
        ...contentFooter,
      ];
      objects[pageId] = latin1.encode(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> '
        '/ExtGState << /GS0 7 0 R /GS1 5 0 R /GS2 6 0 R >>$xObjectResource >> '
        '/Contents $contentId 0 R >>',
      );
    }

    final kidsRef = pageIds.map((id) => '$id 0 R').join(' ');
    objects[1] = latin1.encode('<< /Type /Catalog /Pages 2 0 R >>');
    objects[2] = latin1.encode(
      '<< /Type /Pages /Kids [$kidsRef] /Count ${pageIds.length} >>',
    );

    final out = BytesBuilder();
    out.add(latin1.encode('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n'));

    final totalObjs = nextObjId - 1;
    final offsets = List<int>.filled(totalObjs + 1, 0);
    for (var id = 1; id <= totalObjs; id++) {
      offsets[id] = out.length;
      out.add(latin1.encode('$id 0 obj\n'));
      out.add(objects[id]!);
      out.add(latin1.encode('\nendobj\n'));
    }

    final xrefOffset = out.length;
    out.add(latin1.encode('xref\n0 ${totalObjs + 1}\n'));
    out.add(latin1.encode('0000000000 65535 f \n'));
    for (var id = 1; id <= totalObjs; id++) {
      final padded = offsets[id].toString().padLeft(10, '0');
      out.add(latin1.encode('$padded 00000 n \n'));
    }
    out.add(
      latin1.encode(
        'trailer\n<< /Size ${totalObjs + 1} /Root 1 0 R >>\n'
        'startxref\n$xrefOffset\n%%EOF\n',
      ),
    );
    return out.toBytes();
  }

  static String _buildWatermarkCommand(_JpegInfo? jpegInfo) {
    if (jpegInfo != null) {
      const double maxBox = 515.0;
      final double scaleX = maxBox / jpegInfo.width;
      final double scaleY = maxBox / jpegInfo.height;
      final double scale = scaleX < scaleY ? scaleX : scaleY;
      final double drawW = jpegInfo.width * scale;
      final double drawH = jpegInfo.height * scale;
      final double drawX = (595.0 - drawW) / 2.0;
      final double drawY = (842.0 - drawH) / 2.0;
      return 'q /GS1 gs '
          '${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} '
          '${drawX.toStringAsFixed(2)} ${drawY.toStringAsFixed(2)} cm /Im1 Do Q';
    }

    // Safe non-intrusive fallback watermark when logo bytes are unavailable.
    return 'q /GS1 gs BT /F2 34.0 Tf 0.545 0.082 0.220 rg '
        '0.866 0.500 -0.500 0.866 146.00 333.00 Tm '
        '(WHITE COAT ACADEMY) Tj ET Q';
  }

  static _JpegInfo? _parseJpegInfo(Uint8List bytes) {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return null;
    }

    var i = 2;
    while (i < bytes.length) {
      if (bytes[i] != 0xFF) {
        i++;
        continue;
      }
      while (i < bytes.length && bytes[i] == 0xFF) {
        i++;
      }
      if (i >= bytes.length) break;

      final marker = bytes[i++];
      if (marker == 0x00 ||
          marker == 0x01 ||
          marker == 0xD8 ||
          (marker >= 0xD0 && marker <= 0xD7)) {
        continue;
      }
      if (marker == 0xD9 || marker == 0xDA) {
        break;
      }

      if (i + 1 >= bytes.length) break;
      final segLen = (bytes[i] << 8) | bytes[i + 1];
      if (segLen < 2 || i + segLen > bytes.length) break;

      if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
        if (segLen < 8) return null;
        final bits = bytes[i + 2];
        final height = (bytes[i + 3] << 8) | bytes[i + 4];
        final width = (bytes[i + 5] << 8) | bytes[i + 6];
        final components = bytes[i + 7];
        final colorSpace = switch (components) {
          1 => '/DeviceGray',
          3 => '/DeviceRGB',
          4 => '/DeviceCMYK',
          _ => null,
        };
        if (width <= 0 || height <= 0 || bits != 8 || colorSpace == null) {
          return null;
        }
        return _JpegInfo(
          width: width,
          height: height,
          bitsPerComponent: bits,
          colorSpace: colorSpace,
        );
      }

      i += segLen;
    }

    return null;
  }
}

class _JpegInfo {
  final int width;
  final int height;
  final int bitsPerComponent;
  final String colorSpace;

  const _JpegInfo({
    required this.width,
    required this.height,
    required this.bitsPerComponent,
    required this.colorSpace,
  });
}

class _PdfPageCanvas {
  final StringBuffer buffer = StringBuffer();

  void fillRect(
    double x,
    double y,
    double w,
    double h, {
    required double r,
    required double g,
    required double b,
  }) {
    buffer.writeln(
      'q ${r.toStringAsFixed(3)} ${g.toStringAsFixed(3)} ${b.toStringAsFixed(3)} rg '
      '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re f Q',
    );
  }

  void fillAndStrokeRect(
    double x,
    double y,
    double w,
    double h, {
    required double fillR,
    required double fillG,
    required double fillB,
    required double strokeR,
    required double strokeG,
    required double strokeB,
  }) {
    buffer.writeln(
      'q /GS2 gs 0.75 w '
      '${fillR.toStringAsFixed(3)} ${fillG.toStringAsFixed(3)} ${fillB.toStringAsFixed(3)} rg '
      '${strokeR.toStringAsFixed(3)} ${strokeG.toStringAsFixed(3)} ${strokeB.toStringAsFixed(3)} RG '
      '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re B Q',
    );
  }

  void drawText(
    String text, {
    required double x,
    required double y,
    required double fontSize,
    bool bold = false,
    double r = 0,
    double g = 0,
    double b = 0,
  }) {
    final fontRef = bold ? '/F2' : '/F1';
    final safe = _escapePdfText(text);
    buffer.writeln(
      'BT $fontRef ${fontSize.toStringAsFixed(1)} Tf '
      '${r.toStringAsFixed(3)} ${g.toStringAsFixed(3)} ${b.toStringAsFixed(3)} rg '
      '1 0 0 1 ${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Tm '
      '($safe) Tj ET',
    );
  }

  static String _escapePdfText(String raw) {
    final sb = StringBuffer();
    for (final rune in raw.runes) {
      if (rune == 0x5C) {
        sb.write(r'\\');
      } else if (rune == 0x28) {
        sb.write(r'\(');
      } else if (rune == 0x29) {
        sb.write(r'\)');
      } else if (rune == 0x2022) {
        // Bullet -> ASCII middot/hyphen-safe separator
        sb.write('-');
      } else if (rune == 0x2014 || rune == 0x2013) {
        // Em/en dash -> ASCII dash
        sb.write('-');
      } else if (rune == 0x2018 || rune == 0x2019) {
        sb.write("'");
      } else if (rune == 0x201C || rune == 0x201D) {
        sb.write('"');
      } else if (rune >= 0x20 && rune <= 0xFF) {
        sb.writeCharCode(rune);
      } else {
        sb.write(' ');
      }
    }
    return sb.toString();
  }
}
