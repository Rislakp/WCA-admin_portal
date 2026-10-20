import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';

/// Reusable download button for video attachments adhering to the application theme.
class VideoAttachmentDownloadButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  final double iconSize;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const VideoAttachmentDownloadButton({
    super.key,
    required this.onPressed,
    this.label = 'Download',
    this.iconSize = 15,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final actionColor = isDark ? theme.colorScheme.primary : AppColors.primary;
    final disabledColor = isDark
        ? const Color(0xFF64748B)
        : AppColors.textMuted.withValues(alpha: 0.5);

    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(
        Icons.download_rounded,
        size: iconSize,
        color: onPressed != null ? actionColor : disabledColor,
      ),
      label: Text(
        label,
        style: TextStyle(
          color: onPressed != null ? actionColor : disabledColor,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      style: TextButton.styleFrom(
        foregroundColor: actionColor,
        disabledForegroundColor: disabledColor,
        overlayColor: actionColor.withValues(alpha: 0.08),
        padding: padding,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}

/// Reusable play button for video attachments.
class VideoAttachmentPlayButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  final double iconSize;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const VideoAttachmentPlayButton({
    super.key,
    required this.onPressed,
    this.label = 'Play',
    this.iconSize = 16,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final actionColor = isDark ? theme.colorScheme.primary : AppColors.primary;
    final disabledColor = isDark
        ? const Color(0xFF64748B)
        : AppColors.textMuted.withValues(alpha: 0.5);

    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(
        Icons.play_arrow_rounded,
        size: iconSize,
        color: onPressed != null ? actionColor : disabledColor,
      ),
      label: Text(
        label,
        style: TextStyle(
          color: onPressed != null ? actionColor : disabledColor,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      style: TextButton.styleFrom(
        foregroundColor: actionColor,
        disabledForegroundColor: disabledColor,
        overlayColor: actionColor.withValues(alpha: 0.08),
        padding: padding,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}

/// Reusable widget for a Recorded Video Part item in Course Lessons.
class RecordedVideoPartItem extends StatelessWidget {
  final Map<String, dynamic> videoPart;
  final String courseId;
  final String fallbackMediaUrl;
  final VoidCallback? onPlay;
  final VoidCallback? onDownload;

  const RecordedVideoPartItem({
    super.key,
    required this.videoPart,
    required this.courseId,
    this.fallbackMediaUrl = '',
    this.onPlay,
    this.onDownload,
  });

  void _defaultPlay(
    BuildContext context,
    String titleStr,
    String urlStr,
  ) {
    final s3Key = (videoPart['s3Key'] ?? videoPart['key'])?.toString();
    final rawTarget = urlStr.isNotEmpty
        ? urlStr
        : ((s3Key != null && s3Key.isNotEmpty) ? s3Key : fallbackMediaUrl);

    if (rawTarget.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video file path is empty or not available'),
        ),
      );
      return;
    }

    final rawDur = videoPart['durationInSeconds'] ??
        videoPart['duration'] ??
        videoPart['durationSeconds'] ??
        videoPart['durationOrPages'];
    final initialDur =
        MediaDurationFormatter.parseDuration(rawDur)?.inSeconds;

    VideoPlayerModal.show(
      context,
      videoUrl: rawTarget,
      s3Key: s3Key,
      courseId: courseId,
      title: titleStr,
      initialDurationSeconds: initialDur,
    );
  }

  Future<void> _defaultDownload(
    BuildContext context,
    String titleStr,
    String urlStr,
  ) async {
    final explicitKey = (videoPart['s3Key'] ?? videoPart['key'])?.toString();
    final s3Key = (explicitKey != null && explicitKey.trim().isNotEmpty)
        ? explicitKey.trim()
        : DocumentViewerUtils.extractS3VideoKey(urlStr);

    String downloadUrl = urlStr;
    if (s3Key != null && s3Key.isNotEmpty) {
      try {
        downloadUrl = await CourseApiService().getS3MediaAccessUrl(
          s3Key,
          courseId: courseId,
        );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to authorize download: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }
    }

    if (downloadUrl.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No download URL available'),
          ),
        );
      }
      return;
    }

    final fileName = titleStr.endsWith('.mp4') ? titleStr : '$titleStr.mp4';
    if (context.mounted) {
      await DocumentViewerUtils.downloadFile(
        context,
        downloadUrl,
        fileName: fileName,
        title: titleStr,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final actionColor = isDark ? theme.colorScheme.primary : AppColors.primary;

    final videoModel = VideoPartModel.fromJson(videoPart);
    final titleStr = videoModel.title;
    final subStr = videoModel.displaySubtitle;
    final urlStr = videoModel.url;

    final playButton = VideoAttachmentPlayButton(
      onPressed: onPlay ?? () => _defaultPlay(context, titleStr, urlStr),
    );

    final downloadButton = VideoAttachmentDownloadButton(
      onPressed:
          onDownload ?? () => _defaultDownload(context, titleStr, urlStr),
    );

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222A) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF282E39) : const Color(0xFFE2E8F0),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 450;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.play_circle_fill_rounded,
                    size: 18,
                    color: actionColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleStr,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: isDark
                                ? const Color(0xFFF8FAFC)
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (subStr.isNotEmpty)
                          Text(
                            subStr,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!isNarrow) ...[
                    playButton,
                    const SizedBox(width: 4),
                    downloadButton,
                  ],
                ],
              ),
              if (isNarrow) ...[
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    playButton,
                    const SizedBox(width: 4),
                    downloadButton,
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
