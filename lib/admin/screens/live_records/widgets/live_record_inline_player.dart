import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';
import '../utils/web_media_event_tracker.dart';

class LiveRecordInlinePlayer extends StatefulWidget {
  final String videoUrl;
  final String? s3Key;
  final String title;
  final String? fileSizeText;
  final String? durationText;
  final int? initialDurationSeconds;

  const LiveRecordInlinePlayer({
    super.key,
    required this.videoUrl,
    this.s3Key,
    required this.title,
    this.fileSizeText,
    this.durationText,
    this.initialDurationSeconds,
  });

  @override
  State<LiveRecordInlinePlayer> createState() => _LiveRecordInlinePlayerState();
}

class _LiveRecordInlinePlayerState extends State<LiveRecordInlinePlayer> {
  VideoPlayerController? _controller;
  WebMediaEventTracker? _webTracker;

  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isSeeking = false;

  // Duration & Position state
  Duration? _duration;
  Duration _position = Duration.zero;

  // Drag-to-seek state
  bool _isDragging = false;
  double _dragPositionMs = 0.0;

  @override
  void initState() {
    super.initState();
    if (widget.initialDurationSeconds != null &&
        widget.initialDurationSeconds! > 0) {
      _duration = Duration(seconds: widget.initialDurationSeconds!);
    }
    _initController();
  }

  @override
  void didUpdateWidget(covariant LiveRecordInlinePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl ||
        oldWidget.s3Key != widget.s3Key) {
      _disposeCurrentPlayback();
      _isInitialized = false;
      _hasError = false;
      _errorMessage = '';
      _isDragging = false;
      _position = Duration.zero;
      if (widget.initialDurationSeconds != null &&
          widget.initialDurationSeconds! > 0) {
        _duration = Duration(seconds: widget.initialDurationSeconds!);
      } else {
        _duration = null;
      }
      _initController();
    }
  }

  void _disposeCurrentPlayback() {
    _webTracker?.dispose();
    _webTracker = null;
    _controller?.dispose();
    _controller = null;
  }

  String? _s3KeyForPlayback() {
    final explicitKey = widget.s3Key?.trim() ?? '';
    if (explicitKey.isNotEmpty) {
      return DocumentViewerUtils.extractS3VideoKey(explicitKey);
    }
    return DocumentViewerUtils.extractS3VideoKey(widget.videoUrl);
  }

  Future<void> _initController() async {
    String resolved = '';
    try {
      final s3Key = _s3KeyForPlayback();
      if (s3Key != null && s3Key.isNotEmpty) {
        resolved = await CourseApiService().getS3MediaAccessUrl(s3Key);
      } else {
        resolved = DocumentViewerUtils.resolveUrl(widget.videoUrl);
      }
    } catch (e) {
      debugPrint('[LiveRecordInlinePlayer] Error resolving video URL: $e');
    }

    if (resolved.isEmpty) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = 'Video URL could not be resolved.';
        });
      }
      return;
    }

    try {
      final uri = Uri.parse(resolved);

      // Initialize WebMediaEventTracker to capture browser HTML5 media events
      _webTracker = WebMediaEventTracker(
        videoUrl: resolved,
        onDurationDiscovered: (discovered) {
          if (!mounted) return;
          if (MediaDurationFormatter.isValidDuration(discovered)) {
            setState(() {
              _duration = discovered;
            });
          }
        },
        onPositionUpdate: (pos) {
          if (!mounted || _isDragging) return;
          setState(() {
            _position = pos;
          });
        },
        onSeekStateChanged: (seeking) {
          if (!mounted) return;
          setState(() {
            _isSeeking = seeking;
          });
        },
        onCanPlay: () {
          if (!mounted) return;
          setState(() {
            _isInitialized = true;
          });
        },
        onMediaError: (err) {
          if (!mounted) return;
          setState(() {
            _hasError = true;
            _errorMessage = err;
          });
        },
      )..initialize();

      _controller = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: const {'Accept': 'video/mp4,video/webm,video/*,*/*'},
      );
      await _controller!.initialize();

      _controller!.addListener(_handleControllerListener);

      if (mounted) {
        final ctrlDur = _controller!.value.duration;
        setState(() {
          _isInitialized = true;
          if (MediaDurationFormatter.isValidDuration(ctrlDur)) {
            _duration = ctrlDur;
          }
        });
      }
    } catch (e) {
      debugPrint('[LiveRecordInlinePlayer] Init error: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _handleControllerListener() {
    if (!mounted || _controller == null) return;
    final value = _controller!.value;

    if (value.hasError) {
      setState(() {
        _hasError = true;
        _errorMessage = value.errorDescription ?? 'Playback error';
      });
      return;
    }

    final isPlaying = value.isPlaying;
    final pos = value.position;
    final dur = value.duration;

    bool needsUpdate = false;

    if (isPlaying != _isPlaying) {
      _isPlaying = isPlaying;
      needsUpdate = true;
    }

    // Only update position if user is not currently dragging the seekbar
    if (!_isDragging && pos != _position && pos.inMilliseconds >= 0) {
      _position = pos;
      needsUpdate = true;
    }

    // Update duration if finite and valid
    if (MediaDurationFormatter.isValidDuration(dur) && dur != _duration) {
      _duration = dur;
      needsUpdate = true;
    }

    if (needsUpdate) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _disposeCurrentPlayback();
    super.dispose();
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) return;
    if (_controller!.value.isPlaying) {
      _controller!.pause();
    } else {
      _controller!.play();
    }
  }

  void _toggleMute() {
    if (_controller == null || !_isInitialized) return;
    final nextMute = !_isMuted;
    _controller!.setVolume(nextMute ? 0.0 : 1.0);
    setState(() => _isMuted = nextMute);
  }

  Future<void> _handleSeek(double targetMs) async {
    if (_controller == null ||
        !MediaDurationFormatter.isValidDuration(_duration)) {
      setState(() => _isDragging = false);
      return;
    }

    final maxDurMs = _duration!.inMilliseconds.toDouble();
    double clampedMs = targetMs.clamp(0.0, maxDurMs);

    // If web tracker has seekable range, clamp within it
    final range = _webTracker?.getSeekableRangeMs();
    if (range != null) {
      clampedMs = clampedMs.clamp(range[0], range[1]);
    }

    final targetDuration = Duration(milliseconds: clampedMs.round());

    setState(() {
      _position = targetDuration;
      _isDragging = false;
      _isSeeking = true;
    });

    try {
      await _controller!.seekTo(targetDuration);
      _webTracker?.seekToMilliseconds(clampedMs);
    } catch (e) {
      debugPrint('[LiveRecordInlinePlayer] seek error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSeeking = false);
      }
    }
  }

  String _resolvedBadgeDuration() {
    if (widget.durationText != null &&
        widget.durationText!.isNotEmpty &&
        widget.durationText != 'N/A' &&
        widget.durationText != '0') {
      return widget.durationText!;
    }
    if (MediaDurationFormatter.isValidDuration(_duration)) {
      return MediaDurationFormatter.formatDuration(_duration);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_hasError) {
      return Container(
        height: 180,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.videocam_off_rounded,
              color: Colors.redAccent,
              size: 36,
            ),
            const SizedBox(height: 8),
            Text(
              'Recorded Video Ready (Preview Unavailable)',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _errorMessage.isNotEmpty ? _errorMessage : widget.videoUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () {
                VideoPlayerModal.show(
                  context,
                  videoUrl: widget.videoUrl,
                  s3Key: widget.s3Key ?? _s3KeyForPlayback(),
                  title: widget.title,
                );
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open Player Modal'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!_isInitialized) {
      return Container(
        height: 180,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Loading recorded video...',
                style: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }

    final hasValidDuration =
        MediaDurationFormatter.isValidDuration(_duration);
    final maxDurMs =
        hasValidDuration ? _duration!.inMilliseconds.toDouble() : 1.0;
    final currentPosMs = _isDragging
        ? _dragPositionMs.clamp(0.0, maxDurMs)
        : _position.inMilliseconds.toDouble().clamp(0.0, maxDurMs);

    final displayPosition = _isDragging
        ? Duration(milliseconds: _dragPositionMs.round())
        : _position;
    final timestampText = MediaDurationFormatter.formatTimestampPair(
      position: displayPosition,
      duration: _duration,
    );

    final badgeDuration = _resolvedBadgeDuration();

    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Video Display Area
          AspectRatio(
            aspectRatio: _controller!.value.aspectRatio > 0
                ? _controller!.value.aspectRatio
                : 16 / 9,
            child: Stack(
              alignment: Alignment.center,
              children: [
                VideoPlayer(_controller!),

                // Click overlay to toggle play/pause
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _togglePlayPause,
                    child: AnimatedOpacity(
                      opacity: _isPlaying ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        color: Colors.black38,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 36,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Top Badge: Recorded Session Tag
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Recorded Video',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        if (widget.fileSizeText != null &&
                            widget.fileSizeText!.isNotEmpty &&
                            widget.fileSizeText != '0' &&
                            widget.fileSizeText != '0 MB') ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.sd_storage_outlined,
                                  size: 10,
                                  color: Color(0xFF38BDF8),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  widget.fileSizeText!,
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF38BDF8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (badgeDuration.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.timer_outlined,
                                  size: 10,
                                  color: Colors.white70,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  badgeDuration,
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white70,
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

                // Top Right: Fullscreen Launch Button
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    icon: const Icon(
                      Icons.fullscreen_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                    tooltip: 'Full Screen Player',
                    onPressed: () {
                      _controller?.pause();
                      VideoPlayerModal.show(
                        context,
                        videoUrl: widget.videoUrl,
                        s3Key: widget.s3Key ?? _s3KeyForPlayback(),
                        title: widget.title,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Bottom Controls Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: const Color(0xFF0F172A),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Slider Seek Bar
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 12,
                    ),
                    activeTrackColor: AppColors.primary,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: AppColors.primary,
                    disabledActiveTrackColor: Colors.white24,
                    disabledInactiveTrackColor: Colors.white12,
                    disabledThumbColor: Colors.white24,
                  ),
                  child: Slider(
                    value: currentPosMs,
                    max: maxDurMs,
                    // Disable seeking if duration is unknown or zero
                    onChanged: hasValidDuration
                        ? (val) {
                            setState(() {
                              _dragPositionMs = val;
                            });
                          }
                        : null,
                    onChangeStart: hasValidDuration
                        ? (val) {
                            setState(() {
                              _isDragging = true;
                              _dragPositionMs = val;
                            });
                          }
                        : null,
                    onChangeEnd: hasValidDuration
                        ? (val) {
                            _handleSeek(val);
                          }
                        : null,
                  ),
                ),

                // Control Buttons Row
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                      onPressed: _togglePlayPause,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 12),

                    // Timestamp: mm:ss / mm:ss or mm:ss / --:--
                    Text(
                      timestampText,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),

                    if (_isSeeking) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                    ],

                    const Spacer(),

                    // Mute / Unmute
                    IconButton(
                      icon: Icon(
                        _isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: _toggleMute,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
