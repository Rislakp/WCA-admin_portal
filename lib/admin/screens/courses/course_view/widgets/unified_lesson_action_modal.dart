import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/admin/screens/courses/course_view/add_lessons/add_lesson_dialog.dart';
import 'package:homeopathy/admin/screens/courses/widgets/pdf_preview_screen.dart';
import 'package:homeopathy/admin/screens/courses/widgets/word_preview_screen.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/course_api_service.dart';

Future<({String url, String fileName})> _resolveLessonFile(
  Map<dynamic, dynamic> reference,
  String? courseId,
) => DocumentViewerUtils.resolveStoredDocument(
  reference: reference,
  signS3Key: (key) => CourseApiService().getS3MediaAccessUrl(
    key,
    courseId: courseId,
  ),
);

/// Unified action modal manager and widget builder for lesson rows.
/// Handles View (item-by-item detailed metadata modal), Edit (pre-filled form modal with Update button),
/// and Delete (confirmation dialog) in a clean, modular structure.
class UnifiedLessonActionModal {
  /// Opens a dedicated View Details Screen/Modal displaying item-by-item:
  /// - Module Title
  /// - Lesson Title
  /// - Videos list (with view/play options)
  /// - PDFs / Attachments list (view/download options for each item)
  static void showViewModal({
    required BuildContext context,
    required String title,
    required String type,
    required String duration,
    required String status,
    required bool isLocked,
    String? moduleTitle,
    String? description,
    String? meetingUrl,
    List<Map<String, dynamic>>? videos,
    List<Map<String, dynamic>>? pdfs,
    List<Map<String, dynamic>>? assignments,
    String? courseId,
    VoidCallback? onEditPressed,
    VoidCallback? onDeletePressed,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final secColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final cleanMeetingUrl = (meetingUrl ?? '').trim();
    final hasMeeting = cleanMeetingUrl.isNotEmpty;
    final videoList = (videos ?? [])
        .where((v) => DocumentViewerUtils.hasValidResourceContent(v, meetingUrl: cleanMeetingUrl))
        .toList();
    final pdfList = (pdfs ?? [])
        .where((p) => DocumentViewerUtils.hasValidResourceContent(p, meetingUrl: cleanMeetingUrl))
        .toList();
    final assignmentList = (assignments ?? [])
        .where((a) => DocumentViewerUtils.hasValidResourceContent(a, meetingUrl: cleanMeetingUrl))
        .toList();

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 580,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.menu_book_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            "Lesson Item Details",
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: secColor,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(
                    height: 1,
                    color: isDark
                        ? const Color(0xFF334155)
                        : const Color(0xFFE2E8F0),
                  ),
                  const SizedBox(height: 14),

                  // Scrollable Body Content
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Module Title Banner
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.primary.withValues(
                                  alpha: 0.15,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.folder_special_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    moduleTitle ??
                                        "Module 1 — Introduction to Homeopathy",
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // 2. Lesson Title
                          Text(
                            title,
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w800,
                              color: textColor,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Metadata Badges Row
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  type,
                                  style: GoogleFonts.inter(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: status.toLowerCase() == 'published'
                                      ? Colors.green.withValues(alpha: 0.1)
                                      : Colors.orange.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  status,
                                  style: GoogleFonts.inter(
                                    color: status.toLowerCase() == 'published'
                                        ? Colors.green
                                        : Colors.orange,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isLocked
                                        ? Icons.lock_rounded
                                        : Icons.lock_open_rounded,
                                    size: 14,
                                    color: isLocked
                                        ? Colors.orange
                                        : Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isLocked ? "Locked" : "Unlocked",
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: isLocked
                                          ? Colors.orange
                                          : secColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (description != null &&
                              description.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              description,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: secColor,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),

                          // Live Class Meeting Link Banner
                          if (meetingUrl != null && meetingUrl.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.purple.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.purple.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.sensors_rounded,
                                    color: Colors.purple,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "Live Class Stream / Meeting Link",
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.purple.shade800,
                                          ),
                                        ),
                                        Text(
                                          meetingUrl,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            color: Colors.purple.shade900,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      DocumentViewerUtils.launchDocumentUrl(
                                        context,
                                        meetingUrl,
                                        title: "Live Class Stream",
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 14,
                                    ),
                                    label: const Text("Open Link"),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.purple,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // 3. Videos List Section (Item by Item)
                          if (videoList.isNotEmpty) ...[
                            Row(
                              children: [
                                const Icon(
                                  Icons.play_circle_fill_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "Videos List (${videoList.length})",
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Column(
                              children: videoList.map((video) {
                                final vModel = VideoPartModel.fromJson(video);
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0F172A)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.play_circle_fill_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              vModel.title,
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              vModel.displaySubtitle,
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: secColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          final rawVideoUrl =
                                              video['url'] ??
                                              video['secure_url'] ??
                                              video['secureUrl'] ??
                                              video['videoUrl'] ??
                                              video['fileUrl'] ??
                                              video['path'] ??
                                              video['mediaUrlOrPath'] ??
                                              '';
                                          final s3Key =
                                              (video['s3Key'] ?? video['key'])
                                                  ?.toString();
                                          final fullVideoUrl =
                                              rawVideoUrl
                                                  .toString()
                                                  .trim()
                                                  .isEmpty
                                              ? (s3Key ?? '')
                                              : rawVideoUrl.toString();
                                          if (fullVideoUrl.isNotEmpty) {
                                            VideoPlayerModal.show(
                                              context,
                                              videoUrl: fullVideoUrl,
                                              s3Key: s3Key,
                                              courseId: courseId,
                                              title: video['title'] ?? title,
                                              initialDurationSeconds:
                                                  MediaDurationFormatter.parseDuration(
                                                video['durationInSeconds'] ??
                                                    video['duration'] ??
                                                    video['durationSeconds'] ??
                                                    video['durationOrPages'],
                                              )?.inSeconds,
                                            );
                                          } else {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  "No video URL available to stream '${video['title'] ?? title}'",
                                                  style: GoogleFonts.inter(),
                                                ),
                                                backgroundColor:
                                                    Colors.redAccent,
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 16,
                                        ),
                                        label: Text(
                                          "Play",
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                            color: AppColors.primary,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // 4. PDFs & Attachments List Section
                          if (pdfList.isNotEmpty) ...[
                            Row(
                              children: [
                                const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  size: 16,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "PDFs & Notes (${pdfList.length})",
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Column(
                              children: pdfList.map((pdf) {
                                final pdfTitle =
                                    (pdf['title'] ?? 'Document Notes.pdf')
                                        .toString();
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0F172A)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.picture_as_pdf_rounded,
                                          size: 18,
                                          color: Colors.redAccent,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              pdfTitle,
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              "${pdf['size'] ?? '1.8 MB'} • PDF Document",
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: secColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 18,
                                          color: Colors.blue,
                                        ),
                                        tooltip: "View PDF",
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () async {
                                          final tab = WebTabHandler.create();
                                          try {
                                            final file = await _resolveLessonFile(pdf, courseId);
                                            if (!context.mounted) {
                                              tab.close();
                                              return;
                                            }
                                            final mime = (pdf['mimetype'] ?? pdf['mimeType'] ?? '').toString();
                                            final isWord = DocumentViewerUtils.isWordDocument(file.fileName, mimeType: mime) ||
                                                DocumentViewerUtils.isWordDocument(file.url, mimeType: mime);
                                            final pdfKey = (pdf['s3Key'] ?? pdf['key'])?.toString();
                                            if (isWord) {
                                              final isLegacy = DocumentViewerUtils.isLegacyDoc(file.fileName, mimeType: mime) ||
                                                  DocumentViewerUtils.isLegacyDoc(file.url, mimeType: mime);
                                              WordPreviewDialog.show(
                                                context,
                                                url: file.url,
                                                title: pdfTitle,
                                                fileName: file.fileName,
                                                mimeType: mime,
                                                downloadUrl: getDownloadUrl(file.url),
                                                isLegacyDoc: isLegacy,
                                                s3Key: pdfKey,
                                                courseId: courseId,
                                                refreshUrl: pdfKey != null && pdfKey.isNotEmpty
                                                    ? () => CourseApiService().getS3MediaAccessUrl(pdfKey, courseId: courseId)
                                                    : null,
                                                tabHandler: tab,
                                              );
                                              return;
                                            }
                                            DocumentPreviewDialog.show(
                                              context,
                                              url: file.url,
                                              title: pdfTitle,
                                              mimeType: mime,
                                              resourceType: (pdf['resource_type'] ?? pdf['resourceType'] ?? 'raw').toString(),
                                              publicId: (pdf['public_id'] ?? pdf['publicId'] ?? '').toString(),
                                              downloadUrl: getDownloadUrl(file.url),
                                              s3Key: pdfKey,
                                              courseId: courseId,
                                              tabHandler: tab,
                                            );
                                          } catch (error) {
                                            tab.close();
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Unable to preview this file: $error')),
                                            );
                                          }
                                        },
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.download_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        tooltip: "Download PDF",
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () async {
                                          try {
                                            final file = await _resolveLessonFile(pdf, courseId);
                                            if (!context.mounted) return;
                                            DocumentViewerUtils.downloadFile(
                                              context,
                                              getDownloadUrl(file.url),
                                              fileName: file.fileName,
                                              title: pdfTitle,
                                            );
                                          } catch (error) {
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Unable to download this file: $error')),
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // 5. Assignment Worksheets List Section
                          if (assignmentList.isNotEmpty) ...[
                            Row(
                              children: [
                                const Icon(
                                  Icons.assignment_turned_in_rounded,
                                  size: 16,
                                  color: Colors.orangeAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "Assignments & Tasks (${assignmentList.length})",
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Column(
                              children: assignmentList.map((assign) {
                                final rawFileName = (assign['fileName'] ??
                                        assign['originalFileName'] ??
                                        assign['name'] ??
                                        assign['title'] ??
                                        '')
                                    .toString()
                                    .trim();
                                final assignTitle = (assign['title'] ??
                                        (rawFileName.isNotEmpty
                                            ? rawFileName
                                            : 'Worksheet'))
                                    .toString();
                                final assignMimeType = (assign['mimetype'] ??
                                        assign['mimeType'] ??
                                        assign['mime_type'] ??
                                        '')
                                    .toString();
                                final isDocx = DocumentViewerUtils.isDocx(
                                  rawFileName.isNotEmpty
                                      ? rawFileName
                                      : assignTitle,
                                  mimeType: assignMimeType,
                                );
                                final isLegacyDoc = !isDocx &&
                                    DocumentViewerUtils.isLegacyDoc(
                                      rawFileName.isNotEmpty
                                          ? rawFileName
                                          : assignTitle,
                                      mimeType: assignMimeType,
                                    );
                                final isWordAssignment = isDocx || isLegacyDoc;
                                final isPdfAssignment = !isWordAssignment &&
                                    DocumentViewerUtils.isPdf(
                                      rawFileName.isNotEmpty
                                          ? rawFileName
                                          : assignTitle,
                                      mimeType: assignMimeType,
                                    );
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0F172A)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.orange.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.assignment_rounded,
                                          size: 18,
                                          color: Colors.orangeAccent,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              assignTitle,
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              "${assign['size'] ?? '2.0 MB'} • Assignment Document",
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: secColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 18,
                                          color: Colors.blue,
                                        ),
                                        tooltip: "View Worksheet",
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () async {
                                          final tab = WebTabHandler.create();
                                          try {
                                            final file = await _resolveLessonFile(assign, courseId);
                                            if (!context.mounted) {
                                              tab.close();
                                              return;
                                            }

                                            final resolvedWord = isWordAssignment ||
                                                DocumentViewerUtils.isWordDocument(file.fileName, mimeType: assignMimeType) ||
                                                DocumentViewerUtils.isWordDocument(file.url, mimeType: assignMimeType);

                                            if (resolvedWord) {
                                              final isLegacy = isLegacyDoc ||
                                                  DocumentViewerUtils.isLegacyDoc(file.fileName, mimeType: assignMimeType) ||
                                                  DocumentViewerUtils.isLegacyDoc(file.url, mimeType: assignMimeType);

                                              final s3Key = (assign['s3Key'] ?? assign['key'])?.toString();
                                              WordPreviewDialog.show(
                                                context,
                                                url: file.url,
                                                title: assignTitle,
                                                fileName: file.fileName.isNotEmpty ? file.fileName : rawFileName,
                                                mimeType: assignMimeType,
                                                downloadUrl: getDownloadUrl(file.url),
                                                isLegacyDoc: isLegacy,
                                                s3Key: s3Key,
                                                courseId: courseId,
                                                refreshUrl: s3Key != null && s3Key.isNotEmpty
                                                    ? () => CourseApiService().getS3MediaAccessUrl(
                                                          s3Key,
                                                          courseId: courseId,
                                                        )
                                                    : null,
                                                tabHandler: tab,
                                              );
                                              return;
                                            }

                                            final resolvedPdf = isPdfAssignment ||
                                                DocumentViewerUtils.isPdf(file.fileName, mimeType: assignMimeType, url: file.url);

                                            if (resolvedPdf) {
                                              final s3Key = (assign['s3Key'] ?? assign['key'])?.toString();
                                              DocumentPreviewDialog.show(
                                                context,
                                                url: file.url,
                                                title: assignTitle,
                                                mimeType: assignMimeType,
                                                resourceType: (assign['resource_type'] ?? assign['resourceType'] ?? 'raw').toString(),
                                                publicId: (assign['public_id'] ?? assign['publicId'] ?? '').toString(),
                                                downloadUrl: getDownloadUrl(file.url),
                                                s3Key: s3Key,
                                                courseId: courseId,
                                                tabHandler: tab,
                                              );
                                            } else {
                                              DocumentViewerUtils.launchDocumentUrl(
                                                context,
                                                file.url,
                                                title: assignTitle,
                                                tabHandler: tab,
                                              );
                                            }
                                          } catch (error) {
                                            tab.close();
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Unable to preview this file: $error')),
                                            );
                                          }
                                        },
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.download_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        tooltip: "Download Worksheet",
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () async {
                                          try {
                                            final file = await _resolveLessonFile(assign, courseId);
                                            if (!context.mounted) return;
                                            DocumentViewerUtils.downloadFile(
                                              context,
                                              getDownloadUrl(file.url),
                                              fileName: file.fileName,
                                              title: assignTitle,
                                            );
                                          } catch (error) {
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Unable to download this file: $error')),
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          if (!hasMeeting &&
                              videoList.isEmpty &&
                              pdfList.isEmpty &&
                              assignmentList.isEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF334155)
                                      : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.folder_open_rounded,
                                    size: 18,
                                    color: secColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      "No content or resources added to this lesson yet.",
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        color: secColor,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),
                  // Action Footer
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF334155)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Text(
                          "Close",
                          style: GoogleFonts.inter(color: secColor),
                        ),
                      ),
                      if (onDeletePressed != null) ...[
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            onDeletePressed();
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: Colors.redAccent,
                          ),
                          label: Text(
                            "Delete",
                            style: GoogleFonts.inter(color: Colors.redAccent),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.redAccent),
                          ),
                        ),
                      ],
                      if (onEditPressed != null) ...[
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            onEditPressed();
                          },
                          icon: const Icon(Icons.edit_rounded, size: 16),
                          label: Text(
                            "Edit Lesson",
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Opens a Pre-filled Edit Form Modal with Update button.
  static Future<bool?> showEditModal({
    required BuildContext context,
    String? courseId,
    String? courseTitle,
    String? moduleId,
    String? lessonId,
    required String currentTitle,
    required String currentType,
    required String currentStatus,
    String? durationOrPages,
    String? mediaUrl,
    String? moduleTitle,
    String? meetingUrl,
    String? description,
    List<LessonAttachmentItem>? initialAttachments,
    dynamic lesson,
    Function(String updatedTitle, String updatedType, String updatedStatus)?
    onSave,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AddLessonDialog(
        isEdit: true,
        courseId: courseId,
        courseTitle: courseTitle,
        initialModuleId: moduleId,
        initialLessonId: lessonId,
        initialModuleTitle: moduleTitle ?? "Module Content",
        initialLessonTitle: currentTitle,
        initialCategory: currentType,
        initialStatus: currentStatus,
        initialDurationOrPages: durationOrPages,
        initialMediaUrl: mediaUrl,
        initialMeetingUrl: meetingUrl,
        initialAttachments: initialAttachments,
        lesson:
            lesson ??
            ((description?.isNotEmpty == true || meetingUrl?.isNotEmpty == true)
                ? {
                    'description': description ?? '',
                    'meetingUrl': meetingUrl ?? '',
                  }
                : null),
        onUpdate: (data) {
          onSave?.call(
            data['title']?.toString() ?? currentTitle,
            data['category']?.toString() ?? currentType,
            currentStatus,
          );
        },
      ),
    );
  }

  /// Opens a Delete Confirmation Dialog before removing a lesson.
  static void showDeleteConfirmation({
    required BuildContext context,
    required String title,
    required VoidCallback onConfirmDelete,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final secColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.redAccent,
                size: 24,
              ),
              const SizedBox(width: 10),
              Text(
                "Delete Lesson",
                style: GoogleFonts.inter(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          content: Text(
            "Are you sure you want to delete this lesson?",
            style: GoogleFonts.inter(color: secColor, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text("Cancel", style: GoogleFonts.inter(color: secColor)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                onConfirmDelete();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              child: Text(
                "Delete",
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Builds aligned Action Buttons row (Lock/Unlock, View, Edit, Delete) for any lesson row widget.
  static Widget buildActionButtons({
    required BuildContext context,
    required bool isLocked,
    required VoidCallback onToggleLock,
    required VoidCallback onView,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onToggleLock,
          icon: Icon(
            isLocked ? Icons.lock : Icons.lock_open,
            color: isLocked ? Colors.orange : Colors.grey,
          ),
          iconSize: 18,
          tooltip: isLocked ? "Unlock Lesson" : "Lock Lesson",
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: const EdgeInsets.all(6),
        ),
        IconButton(
          onPressed: onView,
          icon: const Icon(Icons.visibility_outlined, color: Colors.blue),
          iconSize: 18,
          tooltip: "View Lesson Details",
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: const EdgeInsets.all(6),
        ),
        IconButton(
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, color: Colors.green),
          iconSize: 18,
          tooltip: "Edit Lesson Details",
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: const EdgeInsets.all(6),
        ),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(
            Icons.delete_outline_rounded,
            color: Colors.redAccent,
          ),
          iconSize: 18,
          tooltip: "Delete Lesson",
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: const EdgeInsets.all(6),
        ),
      ],
    );
  }
}
