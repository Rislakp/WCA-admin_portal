import 'package:flutter/material.dart';
import 'package:homeopathy/models/demo_video_model.dart';
import 'package:homeopathy/widgets/add_demo_video_dialog.dart';
import 'package:homeopathy/widgets/edit_demo_video_dialog.dart';
import 'package:homeopathy/services/course_api_service.dart';

class DemoVideoCard extends StatefulWidget {
  final DemoVideo? demo;
  final String? demoVideoId;
  final String? courseId;
  final String? title;
  final String? duration;
  final String? thumbnailUrl;
  final String? videoUrl;
  final VoidCallback? onPreviewPressed;
  final VoidCallback? onAddPressed;
  final VoidCallback? onEditPressed;
  final VoidCallback? onDeletePressed;

  const DemoVideoCard({
    super.key,
    this.demo,
    this.demoVideoId,
    this.courseId,
    this.title,
    this.duration,
    this.thumbnailUrl,
    this.videoUrl,
    this.onPreviewPressed,
    this.onAddPressed,
    this.onEditPressed,
    this.onDeletePressed,
  });

  @override
  State<DemoVideoCard> createState() => _DemoVideoCardState();
}

class _DemoVideoCardState extends State<DemoVideoCard> {
  bool _isPlaying = false;

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFF0F172A),
      child: const Center(
        child: Icon(
          Icons.play_circle_outline_rounded,
          size: 48,
          color: Colors.white24,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTitle = widget.title ?? widget.demo?.title ?? 'Demo Video Preview';
    final effectiveDuration = widget.duration ?? widget.demo?.duration;
    final effectiveThumb = widget.demo?.effectiveThumbnailUrl ??
        (widget.thumbnailUrl != null && widget.thumbnailUrl!.trim().isNotEmpty
            ? widget.thumbnailUrl!.trim()
            : null) ??
        (widget.videoUrl != null && widget.videoUrl!.trim().isNotEmpty
            ? generateCloudinaryThumbnail(widget.videoUrl!)
            : null);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            effectiveTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 180,
              width: double.infinity,
              color: const Color(0xFF0F172A),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (effectiveThumb != null && effectiveThumb.isNotEmpty) ...[
                    Positioned.fill(
                      child: Image.network(
                        effectiveThumb,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: const Color(0xFF0F172A),
                            child: Center(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  value: loadingProgress.expectedTotalBytes != null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null,
                                  color: Colors.teal,
                                ),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          debugPrint('[DemoThumbnail] URL: $effectiveThumb');
                          debugPrint('[DemoThumbnail] ERROR: $error');
                          debugPrint('[DemoThumbnail] Title: $effectiveTitle');
                          return _buildPlaceholder();
                        },
                      ),
                    ),
                  ] else ...[
                    _buildPlaceholder(),
                  ],
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                    ),
                  ),
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _isPlaying = !_isPlaying;
                        });
                        widget.onPreviewPressed?.call();
                      },
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.teal.withValues(alpha: 0.9),
                        child: Icon(
                          _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 8,
                  left: 12,
                  right: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
                          activeTrackColor: Colors.teal,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.teal,
                        ),
                        child: Slider(
                          value: _isPlaying ? 0.35 : 0.0,
                          onChanged: (v) {},
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isPlaying
                                ? '04:12 / ${effectiveDuration ?? "12:00"}'
                                : '00:00 / ${effectiveDuration ?? "12:00"}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 1. Preview Demo Video Button
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _isPlaying = !_isPlaying;
              });
              widget.onPreviewPressed?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_isPlaying ? 'Playing video preview...' : 'Paused video preview.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
            label: Text(_isPlaying ? 'Pause Demo' : 'Preview Demo Video'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.teal),
              foregroundColor: Colors.teal,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),

          // 2. Add Demo Video Button
          ElevatedButton.icon(
            onPressed: widget.onAddPressed ??
                () {
                  AddDemoVideoDialog.show(context, courseId: widget.courseId);
                },
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text('Add Demo Video'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
          const SizedBox(height: 10),

          // 3. Horizontal Action Row: Edit & Delete Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onEditPressed ??
                      () async {
                        final vidId = widget.demoVideoId ?? 'demo-video-101';
                        await EditDemoVideoDialog.show(
                          context,
                          demoVideoId: vidId,
                          courseId: widget.courseId,
                          initialTitle: widget.title ?? 'Introduction to Materia Medica',
                          initialDuration: widget.duration ?? '15:00',
                        );
                      },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1E293B),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onDeletePressed ??
                      () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              title: const Text(
                                'Delete Demo Video',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                              content: const Text('Are you sure you want to delete this demo video?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext, false),
                                  child: const Text('Cancel'),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFEF4444),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () => Navigator.pop(dialogContext, true),
                                  child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            );
                          },
                        );

                        if (confirmed != true) return;

                        try {
                          final vidId = widget.demoVideoId ?? 'demo-video-101';
                          final success = await CourseApiService().deleteDemoVideo(demoVideoId: vidId);
                          if (success && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Demo video deleted successfully!'),
                                backgroundColor: Colors.redAccent,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Failed to delete demo video: ${e.toString().replaceAll('Exception: ', '')}'),
                                backgroundColor: Colors.redAccent,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      },
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Delete'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

