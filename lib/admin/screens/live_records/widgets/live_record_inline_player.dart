import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';
import 'package:homeopathy/services/video_metadata_resolver.dart';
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
  Timer? _initTimeoutTimer;
  Timer? _seekSafetyTimer;

  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isSeeking = false;
  bool _isBuffering = false;
  bool _isCompleted = false;

  // Duration & Position state
  Duration? _duration;
  Duration _position = Duration.zero;

  // Drag-to-seek state
  bool _isDragging = false;
  double _dragPositionMs = 0.0;
  bool _wasPlayingBeforeDrag = false;

  bool get _isWebm {
    final url = widget.videoUrl.toLowerCase();
    final s3 = widget.s3Key?.toLowerCase() ?? '';
    final playbackS3 = _s3KeyForPlayback()?.toLowerCase() ?? '';
    return url.contains('.webm') || s3.contains('.webm') || playbackS3.contains('.webm');
  }

  bool get _isWebmOrUnsetDuration {
    if (_isWebm) return true;
    if (_controller != null && !MediaDurationFormatter.isValidDuration(_controller!.value.duration)) {
      final url = widget.videoUrl.toLowerCase();
      final s3 = widget.s3Key?.toLowerCase() ?? '';
      final playbackS3 = _s3KeyForPlayback()?.toLowerCase() ?? '';
      final isExplicitMp4 = url.contains('.mp4') || s3.contains('.mp4') || playbackS3.contains('.mp4');
      if (isExplicitMp4) return false;
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialDurationSeconds != null &&
        widget.initialDurationSeconds! > 0) {
      _duration = Duration(seconds: widget.initialDurationSeconds!);
    } else {
      final parsed = MediaDurationFormatter.parseDuration(widget.durationText);
      if (parsed != null) {
        _duration = parsed;
      } else {
        final cachedSec =
            VideoMetadataResolver.instance.getCachedDuration(widget.videoUrl);
        if (cachedSec != null && cachedSec > 0) {
          _duration = Duration(milliseconds: (cachedSec * 1000).round());
        }
      }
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
      _isCompleted = false;
      _isBuffering = false;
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
    _initTimeoutTimer?.cancel();
    _initTimeoutTimer = null;
    _seekSafetyTimer?.cancel();
    _seekSafetyTimer = null;
    _webTracker?.dispose();
    _webTracker = null;
    if (_controller != null) {
      _controller!.removeListener(_handleControllerListener);
      _controller!.dispose();
      _controller = null;
    }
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

    // Check cached duration if available
    final cachedSec =
        VideoMetadataResolver.instance.getCachedDuration(resolved) ??
            VideoMetadataResolver.instance.getCachedDuration(widget.videoUrl);
    if (cachedSec != null && cachedSec > 0 && !MediaDurationFormatter.isValidDuration(_duration)) {
      _duration = Duration(milliseconds: (cachedSec * 1000).round());
    } else if (!MediaDurationFormatter.isValidDuration(_duration)) {
      // Proactively probe metadata in background without blocking player initialization
      VideoMetadataResolver.instance.resolveDuration(resolved).then((sec) {
        if (mounted && sec != null && sec > 0 && !MediaDurationFormatter.isValidDuration(_duration)) {
          setState(() {
            _duration = Duration(milliseconds: (sec * 1000).round());
          });
        }
      });
    }

    // Start a timeout to prevent the loading indicator from being stuck forever.
    // If initialization doesn't complete within 15 seconds, show an error with Retry.
    _initTimeoutTimer?.cancel();
    _initTimeoutTimer = Timer(const Duration(seconds: 15), () {
      if (mounted && !_isInitialized && !_hasError) {
        setState(() {
          _hasError = true;
          _errorMessage =
              'Video loading timed out. The server may be slow or the format may not be supported.';
        });
      }
    });

    try {
      final uri = Uri.parse(resolved);

      _controller = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: const {'Accept': 'video/mp4,video/webm,video/*,*/*'},
      );
      await _controller!.initialize();

      _controller!.addListener(_handleControllerListener);

      // Initialize WebMediaEventTracker to capture browser HTML5 media events
      _webTracker = WebMediaEventTracker(
        videoUrl: resolved,
        // ignore: invalid_use_of_visible_for_testing_member
        playerId: _controller?.playerId,
        onDurationDiscovered: (discovered) {
          if (!mounted) return;
          if (MediaDurationFormatter.isValidDuration(discovered)) {
            setState(() {
              _duration = discovered;
            });
            _webTracker?.setKnownDuration(discovered);
            VideoMetadataResolver.instance.cacheDuration(
              resolved,
              discovered.inMilliseconds / 1000.0,
            );
          }
        },
        onPositionUpdate: (pos) {
          if (!mounted || _isDragging || _isSeeking) return;
          if (pos.inMilliseconds >= 0 && pos != _position) {
            setState(() {
              _position = pos;
              _isBuffering = false;
            });
          }
        },
        onSeekStateChanged: (seeking) {
          if (!mounted) return;
          if (!seeking) {
            _seekSafetyTimer?.cancel();
          }
          setState(() {
            _isSeeking = seeking;
          });
        },
        onPlayStateChanged: (playing) {
          if (!mounted) return;
          if (_isPlaying != playing) {
            setState(() {
              _isPlaying = playing;
              if (playing) {
                _isBuffering = false;
                _isCompleted = false;
              }
            });
          }
        },
        onBufferingChanged: (buffering) {
          if (!mounted) return;
          setState(() {
            _isBuffering = buffering;
          });
        },
        onCanPlay: () {
          if (!mounted) return;
          _initTimeoutTimer?.cancel();
          setState(() {
            _isInitialized = true;
            _isBuffering = false;
          });
        },
        onEnded: () {
          if (!mounted) return;
          setState(() {
            _isCompleted = true;
            _isPlaying = false;
          });
        },
        onMediaError: (err) {
          if (!mounted) return;
          _initTimeoutTimer?.cancel();
          setState(() {
            _hasError = true;
            _errorMessage = err;
          });
        },
      )..initialize();

      if (mounted) {
        _initTimeoutTimer?.cancel();
        final ctrlDur = _controller!.value.duration;
        setState(() {
          _isInitialized = true;
          if (MediaDurationFormatter.isValidDuration(ctrlDur)) {
            _duration = ctrlDur;
            _webTracker?.setKnownDuration(ctrlDur);
          }
        });
      }
    } catch (e) {
      debugPrint('[LiveRecordInlinePlayer] Init error: $e');
      _initTimeoutTimer?.cancel();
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
    final isBuffering = value.isBuffering;
    final pos = value.position;
    final dur = value.duration;

    bool needsUpdate = false;

    // For WebM or unset duration, play state is driven by browser events via onPlayStateChanged
    // to avoid controller reset conflicts.
    if (!_isWebmOrUnsetDuration) {
      if (isPlaying != _isPlaying) {
        _isPlaying = isPlaying;
        needsUpdate = true;
        // Clear completion state when playback resumes
        if (isPlaying && _isCompleted) {
          _isCompleted = false;
        }
      }
    }

    // Only show buffering spinner if video is NOT actively playing
    if (isBuffering && isPlaying) {
      if (_isBuffering) {
        _isBuffering = false;
        needsUpdate = true;
      }
    } else if (isBuffering != _isBuffering) {
      _isBuffering = isBuffering;
      needsUpdate = true;
    }

    // Only update position if user is not currently dragging the seekbar or actively seeking
    if (!_isDragging && !_isSeeking && pos != _position && pos.inMilliseconds >= 0) {
      _position = pos;
      if (_isBuffering) {
        _isBuffering = false;
      }
      needsUpdate = true;
    } else if (!_isDragging && !_isSeeking && isPlaying && pos.inMilliseconds < 0) {
      // For WebM with Infinity duration, value.position is clamped to jsCompatibleTimeUnset (-9007199254740990).
      // Query the platform interface position directly without controller clamping.
      _controller?.position.then((actualPos) {
        if (mounted && actualPos != null && actualPos.inMilliseconds >= 0 && !_isDragging && !_isSeeking) {
          if (actualPos != _position) {
            setState(() {
              _position = actualPos;
              _isBuffering = false;
            });
          }
        }
      });
    }

    // Update duration if finite and valid
    if (MediaDurationFormatter.isValidDuration(dur) && dur != _duration) {
      _duration = dur;
      _webTracker?.setKnownDuration(dur);
      VideoMetadataResolver.instance.cacheDuration(
        widget.videoUrl,
        dur.inMilliseconds / 1000.0,
      );
      needsUpdate = true;
    }

    // Detect natural playback completion
    if (!isPlaying &&
        !_isCompleted &&
        MediaDurationFormatter.isValidDuration(_duration) &&
        pos >= _duration! - const Duration(milliseconds: 300)) {
      _isCompleted = true;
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

    if (_isCompleted) {
      // Replay: seek to beginning and play
      _isCompleted = false;
      _handleSeek(0.0).then((_) {
        if (mounted) {
          _webTracker?.play();
          if (!_isWebmOrUnsetDuration && _controller != null) {
            _controller!.play();
          }
          setState(() => _isPlaying = true);
        }
      });
      return;
    }

    final currentlyPlaying = _isPlaying || (_controller != null && _controller!.value.isPlaying);

    if (currentlyPlaying) {
      final curSec = _webTracker?.getCurrentTimeSec();
      if (curSec != null && curSec > 0 && curSec.isFinite) {
        _position = Duration(milliseconds: (curSec * 1000).round());
      }
      _webTracker?.pause();
      if (!_isWebmOrUnsetDuration) {
        _controller!.pause();
      }
      setState(() => _isPlaying = false);
    } else {
      if (_isWebmOrUnsetDuration) {
        _webTracker?.seekToMilliseconds(_position.inMilliseconds.toDouble());
      }
      _webTracker?.play();
      if (!_isWebmOrUnsetDuration) {
        _controller!.play();
      }
      setState(() => _isPlaying = true);
    }
  }

  void _toggleMute() {
    if (_controller == null || !_isInitialized) return;
    final nextMute = !_isMuted;
    _controller!.setVolume(nextMute ? 0.0 : 1.0);
    setState(() => _isMuted = nextMute);
  }

  void _onSeekStart(double val) {
    if (_controller == null) return;
    _wasPlayingBeforeDrag = _isPlaying || (_controller != null && _controller!.value.isPlaying);
    if (_wasPlayingBeforeDrag) {
      _webTracker?.pause();
      if (!_isWebmOrUnsetDuration) {
        _controller!.pause();
      }
      setState(() => _isPlaying = false);
    }
    setState(() {
      _isDragging = true;
      _dragPositionMs = val;
    });
  }

  void _onSeekChanged(double val) {
    setState(() {
      _dragPositionMs = val;
    });
  }

  void _onSeekEnd(double val) async {
    await _handleSeek(val);
    if (_wasPlayingBeforeDrag && mounted) {
      _webTracker?.play();
      if (!_isWebmOrUnsetDuration && _controller != null) {
        _controller!.play();
      }
      setState(() => _isPlaying = true);
    }
  }

  Future<void> _handleSeek(double targetMs) async {
    if (_controller == null) {
      setState(() => _isDragging = false);
      return;
    }

    final maxDurMs = MediaDurationFormatter.isValidDuration(_duration)
        ? _duration!.inMilliseconds.toDouble()
        : (_controller!.value.duration.inMilliseconds > 0
            ? _controller!.value.duration.inMilliseconds.toDouble()
            : 0.0);

    final effectiveMax = maxDurMs > 0 ? maxDurMs : double.infinity;

    double clampedMs = targetMs.clamp(0.0, effectiveMax);
    final targetDuration = Duration(milliseconds: clampedMs.round());

    setState(() {
      _position = targetDuration;
      _isDragging = false;
      _isSeeking = true;
      // Clear completed state if seeking away from end
      if (_isCompleted && clampedMs < effectiveMax - 300) {
        _isCompleted = false;
      }
    });

    _seekSafetyTimer?.cancel();
    _seekSafetyTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted && _isSeeking) {
        setState(() => _isSeeking = false);
      }
    });

    try {
      // Seek the HTML video element directly (always works on browser)
      _webTracker?.seekToMilliseconds(clampedMs);
      if (!_isWebmOrUnsetDuration && MediaDurationFormatter.isValidDuration(_controller!.value.duration)) {
        await _controller!.seekTo(targetDuration);
      }
    } catch (e) {
      debugPrint('[LiveRecordInlinePlayer] seek error: $e');
    }
  }

  void _retryInit() {
    _disposeCurrentPlayback();
    setState(() {
      _hasError = false;
      _errorMessage = '';
      _isInitialized = false;
      _isCompleted = false;
      _isBuffering = false;
      _isDragging = false;
      _position = Duration.zero;
      if (widget.initialDurationSeconds != null &&
          widget.initialDurationSeconds! > 0) {
        _duration = Duration(seconds: widget.initialDurationSeconds!);
      } else {
        _duration = null;
      }
    });
    _initController();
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
      return _buildErrorState(isDark);
    }

    if (!_isInitialized) {
      return _buildLoadingState(isDark);
    }

    return _buildPlayer(isDark);
  }

  Widget _buildErrorState(bool isDark) {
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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 11, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _retryInit,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () {
                  VideoPlayerModal.show(
                    context,
                    videoUrl: widget.videoUrl,
                    s3Key: widget.s3Key ?? _s3KeyForPlayback(),
                    title: widget.title,
                    initialDurationSeconds: _duration?.inSeconds ??
                        widget.initialDurationSeconds ??
                        MediaDurationFormatter.parseDuration(widget.durationText)
                            ?.inSeconds,
                  );
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Open Player'),
                style: OutlinedButton.styleFrom(
                  foregroundColor:
                      isDark ? Colors.white70 : AppColors.primary,
                  side: BorderSide(
                    color: isDark
                        ? Colors.white24
                        : AppColors.primary.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(bool isDark) {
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

  Widget _buildPlayer(bool isDark) {
    final hasValidDuration =
        MediaDurationFormatter.isValidDuration(_duration);
    final seekableRange = _webTracker?.getSeekableRangeMs();
    final bool hasSeekableRange =
        seekableRange != null && seekableRange.length >= 2 && seekableRange[1] > 0;
    final bool canSeek = hasValidDuration || hasSeekableRange;

    double maxDurMs;
    if (hasValidDuration) {
      maxDurMs = _duration!.inMilliseconds.toDouble();
    } else if (hasSeekableRange) {
      maxDurMs = seekableRange[1];
    } else {
      final ctrlDurMs = _controller?.value.duration.inMilliseconds.toDouble() ?? 0.0;
      maxDurMs = ctrlDurMs > 0 ? ctrlDurMs : 1.0;
    }
    final double safeMax = maxDurMs > 0 ? maxDurMs : 1.0;

    final displayPosMs = _isDragging
        ? _dragPositionMs
        : _position.inMilliseconds.toDouble();
    final double currentSliderVal =
        canSeek ? displayPosMs.clamp(0.0, safeMax) : 0.0;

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
                      opacity: (_isPlaying && !_isCompleted) ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      child: Container(
                        color: Colors.black38,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.primary.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _isCompleted
                                  ? Icons.replay_rounded
                                  : Icons.play_arrow_rounded,
                              size: 36,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Buffering / Seeking Spinner overlay
                if ((_isBuffering || _isSeeking) && !_isCompleted)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                        strokeWidth: 3,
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
                        initialDurationSeconds: _duration?.inSeconds ??
                            widget.initialDurationSeconds ??
                            MediaDurationFormatter.parseDuration(
                              widget.durationText,
                            )?.inSeconds,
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
                    value: currentSliderVal,
                    max: safeMax,
                    // Allow seeking if duration or seekable range is available
                    onChanged: canSeek ? _onSeekChanged : null,
                    onChangeStart: canSeek ? _onSeekStart : null,
                    onChangeEnd: canSeek ? _onSeekEnd : null,
                  ),
                ),

                // Control Buttons Row
                Row(
                  children: [
                    // Rewind 10s
                    IconButton(
                      icon: const Icon(
                        Icons.replay_10_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      tooltip: 'Rewind 10s',
                      onPressed: () {
                        final curMs = _position.inMilliseconds.toDouble();
                        _handleSeek((curMs - 10000.0).clamp(0.0, safeMax));
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                    const SizedBox(width: 4),

                    // Play / Pause / Replay Button
                    IconButton(
                      icon: Icon(
                        _isCompleted
                            ? Icons.replay_rounded
                            : (_isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded),
                        color: Colors.white,
                        size: 22,
                      ),
                      tooltip: _isCompleted
                          ? 'Replay'
                          : (_isPlaying ? 'Pause' : 'Play'),
                      onPressed: _togglePlayPause,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                    const SizedBox(width: 4),

                    // Forward 10s
                    IconButton(
                      icon: const Icon(
                        Icons.forward_10_rounded,
                        color: Colors.white70,
                        size: 20,
                      ),
                      tooltip: 'Forward 10s',
                      onPressed: () {
                        final curMs = _position.inMilliseconds.toDouble();
                        _handleSeek((curMs + 10000.0).clamp(0.0, safeMax));
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                    const SizedBox(width: 8),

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
