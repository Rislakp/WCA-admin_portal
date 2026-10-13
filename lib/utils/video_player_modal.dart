import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_html/html.dart' as html;
import 'package:video_player/video_player.dart';

import '../services/course_api_service.dart';
import 'document_viewer_utils.dart';
import 'media_duration_formatter.dart';

class VideoPlayerModal extends StatefulWidget {
  final String videoUrl;
  final String? s3Key;
  final String? courseId;
  final String title;

  const VideoPlayerModal({
    super.key,
    required this.videoUrl,
    this.s3Key,
    this.courseId,
    required this.title,
  });

  static Future<void> show(
    BuildContext context, {
    required String videoUrl,
    String? s3Key,
    String? courseId,
    required String title,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => VideoPlayerModal(
        videoUrl: videoUrl,
        s3Key: s3Key,
        courseId: courseId,
        title: title,
      ),
    );
  }

  @override
  State<VideoPlayerModal> createState() => _VideoPlayerModalState();
}

class _VideoPlayerModalState extends State<VideoPlayerModal> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';

  /// The resolved URL used for playback and the modal's external actions.
  String _resolvedUrl = '';

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      final s3Key = _s3KeyForPlayback();
      if (s3Key != null) {
        _resolvedUrl = await CourseApiService().getS3MediaAccessUrl(
          s3Key,
          courseId: widget.courseId,
        );
      } else {
        final file = await DocumentViewerUtils.resolveStoredDocument(
          reference: {'url': widget.videoUrl},
          signS3Key: (key) => CourseApiService().getS3MediaAccessUrl(
            key,
            courseId: widget.courseId,
          ),
        );
        _resolvedUrl = file.url;
      }
      if (_resolvedUrl.isEmpty) throw Exception('No video URL is available.');

      final uri = Uri.parse(_resolvedUrl);
      _controller = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: const {
          // Helps avoid CORS pre-flight issues on web.
          'Accept': 'video/mp4,video/*,*/*',
        },
      );
      await _controller!.initialize();
      if (mounted) {
        setState(() => _isInitialized = true);
        _controller!.play();
      }
    } catch (e) {
      debugPrint('VideoPlayerModal init error: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage =
              _s3KeyForPlayback() != null
              ? 'Could not get secure access to this S3 video. $e'
              : e.toString();
        });
      }
    }
  }

  String? _s3KeyForPlayback() {
    final explicitKey = widget.s3Key?.trim() ?? '';
    if (explicitKey.isNotEmpty) {
      return DocumentViewerUtils.extractS3VideoKey(explicitKey) ?? explicitKey;
    }
    return DocumentViewerUtils.extractS3VideoKey(widget.videoUrl);
  }

  // --- External open / download -------------------------------------------

  Future<String?> _resolveTargetUrl() async {
    if (_resolvedUrl.isNotEmpty) return _resolvedUrl;
    final s3Key = _s3KeyForPlayback();
    if (s3Key != null && s3Key.isNotEmpty) {
      try {
        _resolvedUrl = await CourseApiService().getS3MediaAccessUrl(
          s3Key,
          courseId: widget.courseId,
        );
        return _resolvedUrl;
      } catch (e) {
        debugPrint('[VideoPlayerModal] Could not resolve S3 URL for action: $e');
        return null;
      }
    }
    final raw = widget.videoUrl.trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return normalizeAndResolveUrl(raw);
    }
    return null;
  }

  Future<void> _openInBrowser() async {
    final targetUrl = await _resolveTargetUrl();
    if (targetUrl == null || targetUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot open video without a valid authorized URL.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }
    if (kIsWeb) {
      try {
        html.window.open(targetUrl, '_blank');
        return;
      } catch (_) {}
    }
    final uri = Uri.tryParse(targetUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _downloadVideo() async {
    final targetUrl = await _resolveTargetUrl();
    if (targetUrl == null || targetUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot download video without a valid authorized URL.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }
    final fileName = targetUrl.split('/').last.split('?').first;
    final resolvedFileName =
        fileName.isNotEmpty ? fileName : '${widget.title}.mp4';
    if (!mounted) return;
    await DocumentViewerUtils.downloadFile(
      context,
      targetUrl,
      fileName: resolvedFileName,
      title: widget.title,
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF1E293B),
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.play_circle_fill_rounded,
                      color: Colors.blueAccent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Always-visible open-in-browser escape hatch
                  IconButton(
                    tooltip: 'Open in browser',
                    icon: const Icon(Icons.open_in_new_rounded,
                        color: Colors.white54, size: 20),
                    onPressed: _openInBrowser,
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Video Player Body
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_hasError) return _buildErrorState();
    if (_isInitialized && _controller != null) return _buildPlayer();
    return _buildLoadingState();
  }

  Widget _buildLoadingState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const CircularProgressIndicator(color: Colors.blueAccent),
        const SizedBox(height: 14),
        Text(
          'Loading video stream...',
          style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            _resolvedUrl,
            style: GoogleFonts.inter(color: Colors.white30, fontSize: 10),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.videocam_off_rounded,
                color: Colors.redAccent, size: 44),
          ),
          const SizedBox(height: 16),
          Text(
            'Unable to stream video',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _friendlyError(_errorMessage),
            style:
                GoogleFonts.inter(color: const Color(0xFF94A3B8), fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          if (_resolvedUrl.isNotEmpty)
            Text(
              _resolvedUrl,
              style: GoogleFonts.inter(color: Colors.white24, fontSize: 10),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 24),
          const Divider(color: Color(0xFF334155)),
          const SizedBox(height: 16),
          Text(
            'Open the video using an external player:',
            style: GoogleFonts.inter(
              color: const Color(0xFF64748B),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _openInBrowser,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(
                  'Open in Browser',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _downloadVideo,
                icon: const Icon(Icons.download_rounded, size: 16),
                label: Text(
                  'Download Video',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Color(0xFF475569)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  _controller?.dispose();
                  _controller = null;
                  setState(() {
                    _hasError = false;
                    _errorMessage = '';
                    _isInitialized = false;
                  });
                  _initPlayer();
                },
                icon: const Icon(Icons.refresh_rounded,
                    size: 16, color: Colors.white38),
                label: Text(
                  'Retry',
                  style: GoogleFonts.inter(color: Colors.white38),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlayer() {
    final controller = _controller!;
    return Column(
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio > 0
                  ? controller.value.aspectRatio
                  : 16 / 9,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  VideoPlayer(controller),
                  _buildControls(controller),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControls(VideoPlayerController controller) {
    return Container(
      color: Colors.black54,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          // Play / Pause
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, VideoPlayerValue value, child) => IconButton(
              icon: Icon(
                value.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  value.isPlaying ? controller.pause() : controller.play();
                });
              },
            ),
          ),
          // Current Position
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, VideoPlayerValue value, child) => Text(
              MediaDurationFormatter.formatPosition(
                value.position,
                totalDuration: value.duration,
              ),
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          // Scrub bar (Slider)
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, VideoPlayerValue value, child) {
                final hasValidDur =
                    MediaDurationFormatter.isValidDuration(value.duration);
                final double maxDur = hasValidDur
                    ? value.duration.inMilliseconds.toDouble()
                    : 1.0;
                final double currentVal =
                    value.position.inMilliseconds.toDouble().clamp(0.0, maxDur);
                return SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape:
                        const RoundSliderOverlayShape(overlayRadius: 12),
                    activeTrackColor: Colors.blueAccent,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.blueAccent,
                    disabledActiveTrackColor: Colors.white24,
                    disabledInactiveTrackColor: Colors.white12,
                    disabledThumbColor: Colors.white24,
                  ),
                  child: Slider(
                    value: currentVal,
                    max: maxDur,
                    onChanged: hasValidDur
                        ? (val) {
                            controller.seekTo(Duration(milliseconds: val.toInt()));
                          }
                        : null,
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          // Total Duration
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, VideoPlayerValue value, child) => Text(
              _fmt(value.duration),
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          // Speed Control
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, VideoPlayerValue value, child) {
              return PopupMenuButton<double>(
                initialValue: value.playbackSpeed,
                tooltip: 'Playback speed',
                onSelected: (speed) {
                  controller.setPlaybackSpeed(speed);
                },
                itemBuilder: (context) {
                  return [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                    return PopupMenuItem<double>(
                      value: speed,
                      child: Text(
                        '${speed == speed.toInt() ? speed.toInt() : speed}x',
                        style: GoogleFonts.inter(fontSize: 14),
                      ),
                    );
                  }).toList();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${value.playbackSpeed == value.playbackSpeed.toInt() ? value.playbackSpeed.toInt() : value.playbackSpeed}x',
                        style: GoogleFonts.inter(
                            color: Colors.white, fontSize: 12),
                      ),
                      const Icon(Icons.arrow_drop_down,
                          color: Colors.white, size: 16),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
          // Volume mute / unmute
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, VideoPlayerValue value, child) => IconButton(
              icon: Icon(
                value.volume > 0
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                color: Colors.white70,
                size: 20,
              ),
              onPressed: () {
                setState(() {
                  controller.setVolume(value.volume > 0 ? 0 : 1.0);
                });
              },
            ),
          ),
          // External open shortcut in controls bar
          IconButton(
            tooltip: 'Open in browser',
            icon: const Icon(Icons.open_in_new_rounded,
                color: Colors.white54, size: 18),
            onPressed: _openInBrowser,
          ),
        ],
      ),
    );
  }

  // --- Helpers -------------------------------------------------------------

  String _fmt(Duration d) {
    return MediaDurationFormatter.formatDuration(d);
  }

  /// Maps raw exception strings to short, human-readable messages.
  String _friendlyError(String raw) {
    if (raw.isEmpty) {
      return 'The video format may not be supported by this browser.';
    }
    if (raw.contains('S3 media was not found in this course')) {
      final cid = widget.courseId ?? 'unspecified';
      return 'S3 media was not found associated with this course ($cid).\n'
          'The media exists in S3 storage but is not registered to this lesson in the course database.';
    }
    if (raw.contains('TokenExpired') ||
        raw.contains('Request has expired') ||
        raw.contains('expired')) {
      return 'The temporary video playback link has expired.\n'
          'Click "Retry" below to generate a fresh authorized access link.';
    }
    if (raw.contains('MEDIA_ERR_SRC_NOT_SUPPORTED') ||
        raw.contains('src_not_supported')) {
      return 'This video format is not supported for in-browser streaming.\n'
          'Use "Open in Browser" to play it in an external player.';
    }
    if (raw.contains('404') || raw.contains('Not Found')) {
      return 'Video file not found on the server (404). '
          'The file may have been moved or deleted.';
    }
    if (raw.contains('403') ||
        raw.contains('Forbidden') ||
        raw.contains('unauthorized')) {
      return 'Access denied (403). '
          'You may not have permission to view this video.';
    }
    if (raw.contains('NetworkException') ||
        raw.contains('SocketException') ||
        raw.contains('connection')) {
      return 'Network error — check your internet connection and try again.';
    }
    return raw.split('\n').first.trim();
  }
}
