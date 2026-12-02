import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class DecodedDataImage {
  final Uint8List bytes;
  final String mimeType;
  final String extension;

  const DecodedDataImage({
    required this.bytes,
    required this.mimeType,
    required this.extension,
  });
}

/// Safely decodes a `data:image/...;base64,...` URI into raw bytes and file extension.
/// Returns `null` when [url] is not a valid base64 image data URI or fails decoding.
DecodedDataImage? decodeDataImageUri(String? url) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (!trimmed.toLowerCase().startsWith('data:image/')) return null;

  final commaIdx = trimmed.indexOf(',');
  if (commaIdx <= 0 || commaIdx >= trimmed.length - 1) return null;

  final header = trimmed.substring(5, commaIdx).toLowerCase();
  if (!header.contains(';base64')) return null;

  final mimeType = header.split(';').first.trim();
  final subtype = mimeType.contains('/') ? mimeType.split('/').last : 'png';
  final ext = switch (subtype) {
    'jpeg' || 'jpg' => 'jpg',
    'webp' => 'webp',
    'gif' => 'gif',
    'png' => 'png',
    _ => 'png',
  };

  final payload = trimmed.substring(commaIdx + 1).replaceAll(RegExp(r'\s+'), '');
  if (payload.isEmpty) return null;

  try {
    final decoded = base64Decode(payload);
    if (decoded.isEmpty) return null;
    return DecodedDataImage(bytes: decoded, mimeType: mimeType, extension: ext);
  } catch (_) {
    return null;
  }
}

bool isHostedHttpUrl(String? url) {
  if (url == null) return false;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return false;
  final lower = trimmed.toLowerCase();
  if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
    return false;
  }
  final parsed = Uri.tryParse(trimmed);
  return parsed != null && parsed.host.trim().isNotEmpty;
}

bool isValidHostedMediaUrl(String? url) {
  if (url == null) return false;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return false;
  if (isHostedHttpUrl(trimmed)) return true;
  if (trimmed.startsWith('/uploads/') && !trimmed.contains('..')) {
    return true;
  }
  return false;
}

final RegExp _embeddedBase64DataUriRe = RegExp(
  r'data:(?:image|audio|video|application)\/[a-z0-9.+-]+(?:;[a-z0-9=._-]+)*;base64,',
  caseSensitive: false,
);

bool isForbiddenInlineMediaString(String? value) {
  if (value == null) return false;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return false;
  final lower = trimmed.toLowerCase();
  if (lower.startsWith('data:') ||
      lower.startsWith('javascript:') ||
      lower.startsWith('vbscript:') ||
      lower.startsWith('file:') ||
      lower.startsWith('blob:')) {
    return true;
  }
  return _embeddedBase64DataUriRe.hasMatch(trimmed);
}

String? findForbiddenInlineMediaInValue(dynamic value, String fieldLabel) {
  if (value is String) {
    if (isForbiddenInlineMediaString(value)) {
      return '$fieldLabel contains forbidden inline/local media URI';
    }
    return null;
  }
  if (value is List) {
    for (var i = 0; i < value.length; i++) {
      final err = findForbiddenInlineMediaInValue(
        value[i],
        '$fieldLabel[$i]',
      );
      if (err != null) return err;
    }
    return null;
  }
  if (value is Map) {
    for (final entry in value.entries) {
      final keyStr = entry.key.toString();
      if (keyStr == '_bytes') continue;
      final err = findForbiddenInlineMediaInValue(
        entry.value,
        '$fieldLabel.$keyStr',
      );
      if (err != null) return err;
    }
  }
  return null;
}

String? validateDraftMediaSource({
  String? url,
  Uint8List? bytes,
  String? path,
  required String fieldLabel,
}) {
  if (bytes != null && bytes.isNotEmpty) return null;
  if (!kIsWeb && path != null && path.trim().isNotEmpty) return null;

  final trimmed = url?.trim() ?? '';
  if (trimmed.isEmpty) return null;

  if (RegExp(r'[\r\n\t\0]').hasMatch(trimmed)) {
    return '$fieldLabel contains invalid control characters';
  }
  final lower = trimmed.toLowerCase();
  if (lower.startsWith('data:')) {
    return decodeDataImageUri(trimmed) == null
        ? '$fieldLabel has invalid or corrupted base64 image data'
        : null;
  }
  if (lower.startsWith('javascript:') ||
      lower.startsWith('vbscript:') ||
      lower.startsWith('file:') ||
      lower.startsWith('blob:')) {
    return '$fieldLabel has unsupported media URI scheme';
  }
  if (isValidHostedMediaUrl(trimmed)) return null;

  return '$fieldLabel must be a hosted HTTP(S) image URL or uploadable image';
}

Uint8List? extractMediaBytes(dynamic entry) {
  if (entry is Map && entry['_bytes'] is Uint8List) {
    final bytes = entry['_bytes'] as Uint8List;
    return bytes.isNotEmpty ? bytes : null;
  }
  return null;
}

String? extractMediaLocalPath(dynamic entry) {
  if (entry is Map) {
    final p = entry['_localPath']?.toString().trim();
    return (p != null && p.isNotEmpty) ? p : null;
  }
  return null;
}

String? extractMediaFileName(dynamic entry) {
  if (entry is Map) {
    final n = entry['_fileName']?.toString().trim();
    return (n != null && n.isNotEmpty) ? n : null;
  }
  return null;
}

String? extractMediaUrl(dynamic entry) {
  if (entry == null) return null;
  if (entry is String) {
    final s = entry.trim();
    return s.isNotEmpty ? s : null;
  }
  if (entry is Map) {
    final raw = entry['url'] ?? entry['imageUrl'] ?? entry['image_url'] ?? entry['src'];
    final s = raw?.toString().trim();
    return (s != null && s.isNotEmpty) ? s : null;
  }
  return null;
}

String extractMediaCaption(dynamic entry) {
  if (entry is Map) {
    return (entry['caption'] ?? entry['imageCaption'] ?? '').toString().trim();
  }
  return '';
}

bool mediaEntryHasSource(dynamic entry) {
  return extractMediaBytes(entry) != null ||
      extractMediaUrl(entry) != null ||
      (!kIsWeb && extractMediaLocalPath(entry) != null);
}

Map<String, dynamic>? normalizeOptionImagesMap(
  dynamic raw, {
  bool stripTransient = false,
}) {
  if (raw == null || raw is! Map) return null;
  final out = <String, dynamic>{};
  for (final key in ['A', 'B', 'C', 'D']) {
    final entry = raw[key] ?? raw[key.toLowerCase()];
    if (entry == null) continue;
    final url = extractMediaUrl(entry);
    final caption = extractMediaCaption(entry);
    final bytes = stripTransient ? null : extractMediaBytes(entry);
    final localPath = stripTransient ? null : extractMediaLocalPath(entry);
    final fileName = stripTransient ? null : extractMediaFileName(entry);

    final hasSource =
        (url != null && url.isNotEmpty) ||
        (bytes != null && bytes.isNotEmpty) ||
        (!kIsWeb && localPath != null && localPath.isNotEmpty);
    if (!hasSource) continue;

    out[key] = <String, dynamic>{
      'url': ?url,
      'caption': caption,
      '_bytes': ?bytes,
      '_localPath': ?localPath,
      '_fileName': ?fileName,
    };
  }
  return out.isEmpty ? null : out;
}

List<Map<String, dynamic>> normalizeAttachmentsList(
  dynamic raw, {
  bool stripTransient = false,
}) {
  if (raw is! List) return const [];
  final out = <Map<String, dynamic>>[];
  for (final entry in raw) {
    if (entry == null) continue;
    final url = extractMediaUrl(entry);
    final caption = extractMediaCaption(entry);
    final bytes = stripTransient ? null : extractMediaBytes(entry);
    final localPath = stripTransient ? null : extractMediaLocalPath(entry);
    final fileName = stripTransient ? null : extractMediaFileName(entry);

    final hasSource =
        (url != null && url.isNotEmpty) ||
        (bytes != null && bytes.isNotEmpty) ||
        (!kIsWeb && localPath != null && localPath.isNotEmpty);
    if (!hasSource) continue;

    out.add(<String, dynamic>{
      'url': ?url,
      'caption': caption,
      '_bytes': ?bytes,
      '_localPath': ?localPath,
      '_fileName': ?fileName,
    });
  }
  return out;
}

/// Renders question/option images from in-memory bytes, `data:image/...;base64,...` URIs,
/// HTTP/HTTPS URLs, or local file paths (non-Web) with explicit error feedback.
class StructuredQuestionImage extends StatelessWidget {
  final Uint8List? bytes;
  final String? url;
  final String? path;
  final double? height;
  final double width;
  final BoxFit fit;

  const StructuredQuestionImage({
    super.key,
    this.bytes,
    this.url,
    this.path,
    this.height,
    this.width = double.infinity,
    this.fit = BoxFit.contain,
  });

  Widget _errorBox(BuildContext context, String message) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: height != null ? height!.clamp(72.0, 140.0) : 96,
      width: width,
      padding: const EdgeInsets.all(12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (bytes != null && bytes!.isNotEmpty) {
      return Image.memory(
        bytes!,
        height: height,
        width: width,
        fit: fit,
        errorBuilder: (ctx, _, _) =>
            _errorBox(ctx, 'Unable to display question image bytes.'),
      );
    }

    final trimmedUrl = url?.trim() ?? '';
    if (trimmedUrl.isNotEmpty) {
      if (trimmedUrl.toLowerCase().startsWith('data:')) {
        final decoded = decodeDataImageUri(trimmedUrl);
        if (decoded == null) {
          return _errorBox(
            context,
            'Invalid or corrupted base64 image data URI.',
          );
        }
        return Image.memory(
          decoded.bytes,
          height: height,
          width: width,
          fit: fit,
          errorBuilder: (ctx, _, _) =>
              _errorBox(ctx, 'Unable to decode base64 question image.'),
        );
      }

      if (isHostedHttpUrl(trimmedUrl)) {
        return Image.network(
          trimmedUrl,
          height: height,
          width: width,
          fit: fit,
          loadingBuilder: (ctx, child, progress) {
            if (progress == null) return child;
            return SizedBox(
              height: height ?? 140,
              width: width,
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          },
          errorBuilder: (ctx, _, _) =>
              _errorBox(ctx, 'Unable to load image from server.'),
        );
      }

      if (!kIsWeb && File(trimmedUrl).existsSync()) {
        return Image.file(
          File(trimmedUrl),
          height: height,
          width: width,
          fit: fit,
          errorBuilder: (ctx, _, _) =>
              _errorBox(ctx, 'Unable to read local image file.'),
        );
      }

      return _errorBox(context, 'Unsupported or unreachable image URL.');
    }

    final trimmedPath = path?.trim() ?? '';
    if (!kIsWeb && trimmedPath.isNotEmpty) {
      return Image.file(
        File(trimmedPath),
        height: height,
        width: width,
        fit: fit,
        errorBuilder: (ctx, _, _) =>
            _errorBox(ctx, 'Unable to load selected local image.'),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Normalizes any supported `tableData` representation (Map/Object or List/Array)
/// into column headers and string rows for safe rendering.
class NormalizedTableView {
  final List<String> headers;
  final List<List<String>> rows;

  const NormalizedTableView({required this.headers, required this.rows});

  static NormalizedTableView? fromRaw(dynamic raw) {
    if (raw == null) return null;

    if (raw is Map) {
      final rawHeaders = raw['headers'] ?? raw['columns'];
      final rawRows = raw['rows'] ?? raw['data'];
      final headers = rawHeaders is List
          ? rawHeaders
              .map((h) => h?.toString().trim() ?? '')
              .where((s) => s.isNotEmpty)
              .toList()
          : <String>[];

      if (rawRows is List && rawRows.isNotEmpty) {
        final rows = <List<String>>[];
        for (final r in rawRows) {
          if (r is Map &&
              (r.containsKey('left') || r.containsKey('right'))) {
            final lLabel = r['label']?.toString().trim() ?? '';
            final left = r['left']?.toString().trim() ?? '';
            final rLabel = r['rightLabel']?.toString().trim() ?? '';
            final right = r['right']?.toString().trim() ?? '';
            final col1 = lLabel.isNotEmpty ? '$lLabel. $left' : left;
            final col2 = rLabel.isNotEmpty ? '$rLabel. $right' : right;
            rows.add([col1.trim(), col2.trim()]);
          } else if (r is List) {
            rows.add(r.map((c) => c?.toString().trim() ?? '').toList());
          } else if (r is Map) {
            if (headers.isNotEmpty) {
              rows.add(
                headers.map((h) => r[h]?.toString().trim() ?? '').toList(),
              );
            } else {
              rows.add(r.values.map((c) => c?.toString().trim() ?? '').toList());
            }
          } else if (r != null) {
            rows.add([r.toString().trim()]);
          }
        }
        if (rows.isEmpty) return null;
        final colCount = rows.fold<int>(
          headers.length,
          (maxC, r) => r.length > maxC ? r.length : maxC,
        );
        final finalHeaders = headers.length == colCount
            ? headers
            : (colCount == 2 && headers.isEmpty
                  ? ['List I', 'List II']
                  : List.generate(colCount, (i) => i < headers.length ? headers[i] : 'Col ${i + 1}'));
        final paddedRows = rows
            .map(
              (r) => List.generate(
                finalHeaders.length,
                (i) => i < r.length ? r[i] : '',
              ),
            )
            .toList();
        return NormalizedTableView(headers: finalHeaders, rows: paddedRows);
      }

      // Generic Map key -> value table
      final entries = raw.entries
          .where((e) => e.key.toString() != 'headers' && e.key.toString() != 'rows')
          .toList();
      if (entries.isNotEmpty) {
        return NormalizedTableView(
          headers: headers.length == 2 ? headers : const ['Key', 'Value'],
          rows: entries
              .map((e) => [e.key.toString(), e.value?.toString() ?? ''])
              .toList(),
        );
      }
      return null;
    }

    if (raw is List && raw.isNotEmpty) {
      if (raw.every((e) => e is Map)) {
        final keys = <String>[];
        for (final item in raw) {
          for (final k in (item as Map).keys) {
            final ks = k.toString();
            if (!keys.contains(ks)) keys.add(ks);
          }
        }
        if (keys.isEmpty) return null;
        final rows = raw
            .map(
              (item) => keys
                  .map((k) => (item as Map)[k]?.toString().trim() ?? '')
                  .toList(),
            )
            .toList();
        return NormalizedTableView(headers: keys, rows: rows);
      }

      if (raw.any((e) => e is List)) {
        final rawRows = raw
            .map(
              (e) => e is List
                  ? e.map((c) => c?.toString().trim() ?? '').toList()
                  : [e?.toString().trim() ?? ''],
            )
            .toList();
        final colCount = rawRows.fold<int>(
          0,
          (maxC, r) => r.length > maxC ? r.length : maxC,
        );
        if (colCount == 0) return null;
        final headers = List.generate(colCount, (i) => 'Col ${i + 1}');
        final padded = rawRows
            .map(
              (r) => List.generate(colCount, (i) => i < r.length ? r[i] : ''),
            )
            .toList();
        return NormalizedTableView(headers: headers, rows: padded);
      }

      return NormalizedTableView(
        headers: const ['Item'],
        rows: raw.map((e) => [e?.toString().trim() ?? '']).toList(),
      );
    }

    return null;
  }
}

/// Renders structured `tableData` cleanly for both Map and List representations.
class StructuredTablePreview extends StatelessWidget {
  final dynamic tableData;
  final Color accentColor;
  final Color borderColor;

  const StructuredTablePreview({
    super.key,
    required this.tableData,
    this.accentColor = const Color(0xFF5F0515),
    this.borderColor = const Color(0xFFE5E7EB),
  });

  @override
  Widget build(BuildContext context) {
    final normalized = NormalizedTableView.fromRaw(tableData);
    if (normalized == null || normalized.rows.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F242D) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowHeight: 36,
            dataRowMinHeight: 34,
            dataRowMaxHeight: 68,
            columnSpacing: 20,
            headingRowColor: WidgetStatePropertyAll(
              accentColor.withValues(alpha: isDark ? 0.25 : 0.08),
            ),
            columns: normalized.headers
                .map(
                  (h) => DataColumn(
                    label: Text(
                      h,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : accentColor,
                      ),
                    ),
                  ),
                )
                .toList(),
            rows: normalized.rows
                .map(
                  (row) => DataRow(
                    cells: row
                        .map(
                          (cell) => DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Text(
                                cell.isNotEmpty ? cell : '—',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: cell.isEmpty
                                      ? const Color(0xFF94A3B8)
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}

/// Shared structured MCQ content renderer used by both the Grand Mock preview screen
/// and the saved Test History detail dialog.
class StructuredQuestionContent extends StatelessWidget {
  final String questionType;
  final Map<String, dynamic>? questionData;
  final String? passage;
  final dynamic tableData;
  final Map<String, dynamic>? optionImages;
  final Color accentColor;
  final Color borderColor;

  const StructuredQuestionContent({
    super.key,
    required this.questionType,
    this.questionData,
    this.passage,
    this.tableData,
    this.optionImages,
    this.accentColor = const Color(0xFF5F0515),
    this.borderColor = const Color(0xFFE5E7EB),
  });

  Widget _callout(BuildContext context, String heading, String body) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F242D) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFFFCA5A5) : accentColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  String _formatPatientMeta(dynamic patientMeta) {
    if (patientMeta == null) return '';
    if (patientMeta is String) return patientMeta.trim();
    if (patientMeta is Map) {
      return patientMeta.entries
          .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
          .map((e) => '${e.key}: ${e.value}')
          .join(' | ');
    }
    return patientMeta.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final data = questionData ?? const <String, dynamic>{};
    final items = <Widget>[];

    final trimmedPassage = passage?.trim();
    final caseDesc = data['caseDescription']?.toString().trim();
    if (questionType == 'clinical_case') {
      final displayCase = (caseDesc != null && caseDesc.isNotEmpty)
          ? caseDesc
          : (trimmedPassage ?? '');
      if (displayCase.isNotEmpty) {
        items.add(_callout(context, 'Clinical Case / Passage', displayCase));
      }
      final metaStr = _formatPatientMeta(data['patientMeta']);
      if (metaStr.isNotEmpty) {
        items.add(_callout(context, 'Patient Info', metaStr));
      }
    } else if (trimmedPassage != null && trimmedPassage.isNotEmpty) {
      items.add(_callout(context, 'Passage', trimmedPassage));
    }

    if (questionType == 'two_statement') {
      final s1 = data['statement1']?.toString().trim() ?? '';
      final s2 = data['statement2']?.toString().trim() ?? '';
      if (s1.isNotEmpty) {
        items.add(
          _callout(
            context,
            data['statement1Label']?.toString().trim().isNotEmpty == true
                ? data['statement1Label'].toString().trim()
                : 'Statement I',
            s1,
          ),
        );
      }
      if (s2.isNotEmpty) {
        items.add(
          _callout(
            context,
            data['statement2Label']?.toString().trim().isNotEmpty == true
                ? data['statement2Label'].toString().trim()
                : 'Statement II',
            s2,
          ),
        );
      }
    } else if (questionType == 'assertion_reason') {
      final a = data['assertion']?.toString().trim() ?? '';
      final r = data['reason']?.toString().trim() ?? '';
      if (a.isNotEmpty) {
        items.add(
          _callout(
            context,
            data['assertionLabel']?.toString().trim().isNotEmpty == true
                ? data['assertionLabel'].toString().trim()
                : 'Assertion (A)',
            a,
          ),
        );
      }
      if (r.isNotEmpty) {
        items.add(
          _callout(
            context,
            data['reasonLabel']?.toString().trim().isNotEmpty == true
                ? data['reasonLabel'].toString().trim()
                : 'Reason (R)',
            r,
          ),
        );
      }
    } else if (questionType == 'multiple_statement' ||
        questionType == 'statement_assumption' ||
        questionType == 'statement_conclusion' ||
        questionType == 'statement_argument') {
      final mainStmt = data['mainStatement']?.toString().trim() ?? '';
      if (mainStmt.isNotEmpty) {
        items.add(_callout(context, 'Main Statement', mainStmt));
      }
      final dynamic rawList = data['statements'] ?? data['subStatements'];
      if (rawList is List && rawList.isNotEmpty) {
        final formatted = rawList
            .map((e) {
              if (e is Map) {
                final lbl = e['label']?.toString().trim() ?? '';
                final txt = e['text']?.toString().trim() ?? '';
                return lbl.isNotEmpty ? '$lbl. $txt' : txt;
              }
              return e.toString().trim();
            })
            .where((s) => s.isNotEmpty)
            .join('\n');
        if (formatted.isNotEmpty) {
          final heading = switch (questionType) {
            'statement_assumption' => 'Assumptions',
            'statement_conclusion' => 'Conclusions',
            'statement_argument' => 'Arguments',
            _ => 'Statements',
          };
          items.add(_callout(context, heading, formatted));
        }
      }
    }

    if (tableData != null) {
      final normalized = NormalizedTableView.fromRaw(tableData);
      if (normalized != null && normalized.rows.isNotEmpty) {
        items.add(
          StructuredTablePreview(
            tableData: tableData,
            accentColor: accentColor,
            borderColor: borderColor,
          ),
        );
      }
    }

    final rawAttachments = data['attachments'];
    if (rawAttachments is List && rawAttachments.isNotEmpty) {
      for (final att in rawAttachments) {
        final attBytes = extractMediaBytes(att);
        final attUrl = extractMediaUrl(att);
        final attPath = extractMediaLocalPath(att);
        final attCaption = extractMediaCaption(att);
        if ((attBytes != null && attBytes.isNotEmpty) ||
            (attUrl != null && attUrl.trim().isNotEmpty) ||
            (!kIsWeb && attPath != null && attPath.isNotEmpty)) {
          items.add(
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: StructuredQuestionImage(
                      bytes: attBytes,
                      url: attUrl,
                      path: attPath,
                      height: 150,
                      fit: BoxFit.contain,
                    ),
                  ),
                  if (attCaption.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        attCaption,
                        style: const TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }
      }
    }

    if (optionImages != null && optionImages!.isNotEmpty) {
      final optImgWidgets = <Widget>[];
      for (final key in ['A', 'B', 'C', 'D']) {
        final entry = optionImages![key] ?? optionImages![key.toLowerCase()];
        if (entry == null) continue;
        final imgBytes = extractMediaBytes(entry);
        final imgUrl = extractMediaUrl(entry);
        final imgPath = extractMediaLocalPath(entry);
        final imgCaption = extractMediaCaption(entry);
        if ((imgBytes != null && imgBytes.isNotEmpty) ||
            (imgUrl != null && imgUrl.trim().isNotEmpty) ||
            (!kIsWeb && imgPath != null && imgPath.isNotEmpty)) {
          optImgWidgets.add(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Option $key Image',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: StructuredQuestionImage(
                    bytes: imgBytes,
                    url: imgUrl,
                    path: imgPath,
                    width: 150,
                    height: 100,
                    fit: BoxFit.contain,
                  ),
                ),
                if (imgCaption.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: SizedBox(
                      width: 150,
                      child: Text(
                        imgCaption,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
      }
      if (optImgWidgets.isNotEmpty) {
        items.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 12, runSpacing: 8, children: optImgWidgets),
          ),
        );
      }
    }

    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      ),
    );
  }
}
