import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_html/html.dart' as html;
import 'package:video_player/video_player.dart';

import '../admin/screens/live_records/utils/web_media_event_tracker.dart';
import '../services/course_api_service.dart';
import '../services/video_metadata_resolver.dart';
import 'document_viewer_utils.dart';
import 'media_duration_formatter.dart';

class VideoPlayerModal extends StatefulWidget {
  final String videoUrl;
  final String? s3Key;
  final String? courseId;
  final String title;
  final int? initialDurationSeconds;

  const VideoPlayerModal({
    super.key,
    required this.videoUrl,
    this.s3Key,
    this.courseId,
    required this.title,
    this.initialDurationSeconds,
  });

  static Future<void> show(
    BuildContext context, {
    required String videoUrl,
    String? s3Key,
    String? courseId,
    required String title,
    int? initialDurationSeconds,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => VideoPlayerModal(
        videoUrl: videoUrl,
        s3Key: s3Key,
        courseId: courseId,
        title: title,
        initialDurationSeconds: initialDurationSeconds,
      ),
    );
  }

  @override
  State<VideoPlayerModal> createState() => _VideoPlayerModalState();
}

class _VideoPlayerModalState extends State<VideoPlayerModal> {
  VideoPlayerController? _controller;
  WebMediaEventTracker? _webTracker;
  Timer? _initTimeoutTimer;
  Timer? _seekSafetyTimer;

  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';

  /// The resolved URL used for playback and the modal's external actions.
  String _resolvedUrl = '';

  // Playback state
  Duration? _duration;
  Duration _position = Duration.zero;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isSeeking = false;
  double _volume = 1.0;
  double _playbackSpeed = 1.0;

  // Drag-to-seek state
  bool _isDragging = false;
  double _dragPositionMs = 0.0;
  bool _wasPlayingBeforeDrag = false;

  bool get _isWebm {
    final url = widget.videoUrl.toLowerCase();
    final s3 = _s3KeyForPlayback()?.toLowerCase() ?? '';
    final res = _resolvedUrl.toLowerCase();
    return url.contains('.webm') || s3.contains('.webm') || res.contains('.webm');
  }

  bool get _isWebmOrUnsetDuration {
    if (_isWebm) return true;
    if (_controller != null && !MediaDurationFormatter.isValidDuration(_controller!.value.duration)) {
      final url = widget.videoUrl.toLowerCase();
      final s3 = _s3KeyForPlayback()?.toLowerCase() ?? '';
      final res = _resolvedUrl.toLowerCase();
      final isExplicitMp4 = url.contains('.mp4') || s3.contains('.mp4') || res.contains('.mp4');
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
      final cachedSec =
          VideoMetadataResolver.instance.getCachedDuration(widget.videoUrl);
      if (cachedSec != null && cachedSec > 0) {
        _duration = Duration(milliseconds: (cachedSec * 1000).round());
      }
    }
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

      // Check cached duration if available
      final cachedSec =
          VideoMetadataResolver.instance.getCachedDuration(_resolvedUrl) ??
              VideoMetadataResolver.instance.getCachedDuration(widget.videoUrl);
      if (cachedSec != null && cachedSec > 0 && !MediaDurationFormatter.isValidDuration(_duration)) {
        _duration = Duration(milliseconds: (cachedSec * 1000).round());
      } else if (!MediaDurationFormatter.isValidDuration(_duration)) {
        // Proactively probe metadata in background without blocking player initialization
        VideoMetadataResolver.instance.resolveDuration(_resolvedUrl).then((sec) {
          if (mounted && sec != null && sec > 0 && !MediaDurationFormatter.isValidDuration(_duration)) {
            setState(() {
              _duration = Duration(milliseconds: (sec * 1000).round());
            });
          }
        });
      }

      // Start safety timeout to prevent infinite loading spinner (allows slow S3 container metadata buffering)
      _initTimeoutTimer?.cancel();
      _initTimeoutTimer = Timer(const Duration(seconds: 45), () {
        if (mounted && !_isInitialized && !_hasError) {
          setState(() {
            _hasError = true;
            _errorMessage =
                'Video loading timed out. The server may be slow or the format may not be supported.';
          });
        }
      });

      final uri = Uri.parse(_resolvedUrl);
      _controller = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: const {
          // Helps avoid CORS pre-flight issues on web.
          'Accept': 'video/mp4,video/webm,video/*,*/*',
        },
      );
      _controller!.addListener(_handleControllerListener);

      // Initialize WebMediaEventTracker immediately with resolved URL and playerId to capture browser HTML5 media events
      _webTracker = WebMediaEventTracker(
        videoUrl: _resolvedUrl,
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
              _resolvedUrl,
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
              }
            });
          }
        },
        onCanPlay: () {
          if (!mounted) return;
          _initTimeoutTimer?.cancel();
          setState(() {
            _isInitialized = true;
            _isBuffering = false;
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
        onBufferingChanged: (buffering) {
          if (!mounted) return;
          setState(() {
            _isBuffering = buffering;
          });
        },
        onEnded: () {
          if (!mounted) return;
          // Ensure the controller-level isAtEnd calculation is consistent
          // when the browser fires 'ended' before the controller listener updates.
          setState(() {
            _isPlaying = false;
            if (MediaDurationFormatter.isValidDuration(_duration)) {
              _position = _duration!;
            }
          });
        },
      )..initialize();

      // Trigger rebuild so VideoPlayer is mounted in widget tree immediately,
      // ensuring HtmlElementView attaches the HTML5 VideoElement into the active browser DOM.
      if (mounted) setState(() {});

      await _controller!.initialize();

      if (mounted) {
        _initTimeoutTimer?.cancel();
        final ctrlDur = _controller!.value.duration;
        setState(() {
          _isInitialized = true;
          _isPlaying = true;
          _volume = _controller!.value.volume;
          _playbackSpeed = _controller!.value.playbackSpeed;
          if (MediaDurationFormatter.isValidDuration(ctrlDur)) {
            _duration = ctrlDur;
            _webTracker?.setKnownDuration(ctrlDur);
            VideoMetadataResolver.instance.cacheDuration(
              _resolvedUrl,
              ctrlDur.inMilliseconds / 1000.0,
            );
          }
        });
        if (!_isWebmOrUnsetDuration) {
          _controller!.play();
        }
        _webTracker?.play();
      }
    } catch (e) {
      debugPrint('VideoPlayerModal init error: $e');
      _initTimeoutTimer?.cancel();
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
    final vol = value.volume;
    final spd = value.playbackSpeed;

    bool needsUpdate = false;

    // For WebM or unset duration, play state is driven by browser events via onPlayStateChanged
    // to avoid controller reset conflicts.
    if (!_isWebmOrUnsetDuration) {
      if (isPlaying != _isPlaying) {
        _isPlaying = isPlaying;
        needsUpdate = true;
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

    if (vol != _volume) {
      _volume = vol;
      needsUpdate = true;
    }

    if (spd != _playbackSpeed) {
      _playbackSpeed = spd;
      needsUpdate = true;
    }

    // Only update position if user is not currently dragging the seekbar or actively seeking
    if (!_isDragging && !_isSeeking && pos.inMilliseconds >= 0 && pos != _position) {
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
        _resolvedUrl,
        dur.inMilliseconds / 1000.0,
      );
      needsUpdate = true;
    }

    if (needsUpdate) {
      setState(() {});
    }
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) return;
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
      // If at or near end of video, restart from beginning then play
      final isAtEnd = _duration != null &&
          _position >= _duration! - const Duration(milliseconds: 300);
      if (isAtEnd) {
        _handleSeek(0.0).then((_) {
          if (mounted) {
            _webTracker?.play();
            if (!_isWebmOrUnsetDuration && _controller != null) {
              _controller!.play();
            }
            setState(() => _isPlaying = true);
          }
        });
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
      // Only seek controller if controller has positive reported duration and not WebM
      if (!_isWebmOrUnsetDuration && MediaDurationFormatter.isValidDuration(_controller!.value.duration)) {
        await _controller!.seekTo(targetDuration);
      }
    } catch (e) {
      debugPrint('[VideoPlayerModal] seek error: $e');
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

  Future<String?> _resolveTargetUrl({bool forceFresh = false}) async {
    final s3Key = _s3KeyForPlayback();
    if (s3Key != null && s3Key.isNotEmpty) {
      if (forceFresh || _resolvedUrl.isEmpty) {
        try {
          final fresh = await CourseApiService().getS3MediaAccessUrl(
            s3Key,
            courseId: widget.courseId,
          );
          if (fresh.isNotEmpty) {
            _resolvedUrl = fresh;
            return fresh;
          }
        } catch (e) {
          debugPrint('[VideoPlayerModal] Could not resolve fresh S3 URL for action: $e');
          if (!forceFresh && _resolvedUrl.isNotEmpty) return _resolvedUrl;
          return null;
        }
      }
      return _resolvedUrl;
    }
    if (_resolvedUrl.isNotEmpty) return _resolvedUrl;
    final raw = widget.videoUrl.trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return normalizeAndResolveUrl(raw);
    }
    return null;
  }

  Future<void> _openInBrowser() async {
    final targetUrl = await _resolveTargetUrl(forceFresh: true);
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
      } catch (_) {
        try {
          final anchor = html.AnchorElement(href: targetUrl)
            ..target = '_blank'
            ..rel = 'noopener noreferrer';
          html.document.body?.children.add(anchor);
          anchor.click();
          anchor.remove();
          return;
        } catch (_) {}
      }
    }
    final uri = Uri.tryParse(targetUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _downloadVideo() async {
    final targetUrl = await _resolveTargetUrl(forceFresh: true);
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

  @override
  void dispose() {
    _disposeCurrentPlayback();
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
                  const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.blueAccent,
                    size: 22,
                  ),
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
                    icon: const Icon(
                      Icons.open_in_new_rounded,
                      color: Colors.white54,
                      size: 20,
                    ),
                    onPressed: _openInBrowser,
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white70,
                    ),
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
    if (_controller != null) return _buildPlayer();
    return _buildLoadingState();
  }

  Widget _buildLoadingState() {
    return Container(
      color: Colors.black.withValues(alpha: 0.75),
      alignment: Alignment.center,
      child: Column(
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
      ),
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
            child: const Icon(
              Icons.videocam_off_rounded,
              color: Colors.redAccent,
              size: 44,
            ),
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
            style: GoogleFonts.inter(
              color: const Color(0xFF94A3B8),
              fontSize: 12,
            ),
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
                    borderRadius: BorderRadius.circular(10),
                  ),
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
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  _disposeCurrentPlayback();
                  setState(() {
                    _hasError = false;
                    _errorMessage = '';
                    _isInitialized = false;
                    _isDragging = false;
                    _position = Duration.zero;
                    _duration = null;
                  });
                  _initPlayer();
                },
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 16,
                  color: Colors.white38,
                ),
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
    final isAtEnd = MediaDurationFormatter.isValidDuration(_duration) &&
        _duration != null &&
        _position >= _duration! - const Duration(milliseconds: 300);

    final double aspectRatio = controller.value.isInitialized && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;

    return Column(
      children: [
        // Video Viewport
        Expanded(
          child: Container(
            color: Colors.black,
            child: Center(
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _isInitialized ? _togglePlayPause : null,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      VideoPlayer(controller),
                      if (!_isInitialized)
                        _buildLoadingState(),
                      // Big Center Play / Replay button when paused
                      if (_isInitialized && !_isPlaying && !_isSeeking)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isAtEnd
                                ? Icons.replay_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 44,
                          ),
                        ),
                      // Seeking / Buffering Spinner
                      if (_isInitialized && (_isSeeking || _isBuffering))
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          child: const SizedBox(
                            width: 36,
                            height: 36,
                            child: CircularProgressIndicator(
                              color: Colors.blueAccent,
                              strokeWidth: 3,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Dedicated Bottom Controls Bar
        if (_isInitialized) _buildControls(controller),
      ],
    );
  }

  Widget _buildControls(VideoPlayerController controller) {
    final hasValidDur = MediaDurationFormatter.isValidDuration(_duration);
    final seekableRange = _webTracker?.getSeekableRangeMs();
    final bool hasSeekableRange =
        seekableRange != null && seekableRange.length >= 2 && seekableRange[1] > 0;
    final bool canSeek = hasValidDur || hasSeekableRange;

    // Use reported duration or seekable range as max bound
    double maxDurMs;
    if (hasValidDur) {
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

    final displayPos = _isDragging
        ? Duration(milliseconds: _dragPositionMs.round())
        : _position;

    final timestampText = MediaDurationFormatter.formatTimestampPair(
      position: displayPos,
      duration: _duration,
    );

    // Calculate secondary (buffered) progress if available
    double? secondaryProgressMs;
    if (hasValidDur && controller.value.buffered.isNotEmpty) {
      try {
        final lastBuffered = controller.value.buffered.last.end;
        secondaryProgressMs =
            lastBuffered.inMilliseconds.toDouble().clamp(0.0, safeMax);
      } catch (_) {}
    }

    final isAtEnd = hasValidDur &&
        _duration != null &&
        _position >= _duration! - const Duration(milliseconds: 300);

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        border: Border(
          top: BorderSide(color: Color(0xFF1E293B), width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Working Interactive Progress / Seek Bar
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              trackShape: const RectangularSliderTrackShape(),
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 6,
                elevation: 3,
                pressedElevation: 6,
              ),
              overlayShape: const RoundSliderOverlayShape(
                overlayRadius: 14,
              ),
              activeTrackColor: Colors.blueAccent,
              inactiveTrackColor: Colors.white24,
              secondaryActiveTrackColor: Colors.white38,
              thumbColor: Colors.blueAccent,
              overlayColor: Colors.blueAccent.withValues(alpha: 0.2),
              disabledActiveTrackColor: Colors.white24,
              disabledInactiveTrackColor: Colors.white12,
              disabledThumbColor: Colors.white24,
            ),
            child: Slider(
              value: currentSliderVal,
              max: safeMax,
              secondaryTrackValue: secondaryProgressMs,
              onChanged: canSeek ? _onSeekChanged : null,
              onChangeStart: canSeek ? _onSeekStart : null,
              onChangeEnd: canSeek ? _onSeekEnd : null,
            ),
          ),

          // 2. Control Buttons & Status Row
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
                constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
              ),

              // Play / Pause / Replay Button
              IconButton(
                icon: Icon(
                  isAtEnd
                      ? Icons.replay_rounded
                      : (_isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                  color: Colors.white,
                  size: 24,
                ),
                tooltip: isAtEnd
                    ? 'Replay'
                    : (_isPlaying ? 'Pause' : 'Play'),
                onPressed: _togglePlayPause,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),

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
                constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
              ),
              const SizedBox(width: 8),

              // Elapsed Time and Total Video Duration: e.g. "00:06 / 12:45"
              Text(
                timestampText,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),

              if (_isSeeking) ...[
                const SizedBox(width: 10),
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.blueAccent,
                  ),
                ),
              ],

              const Spacer(),

              // Playback Speed Selector (0.5x - 2.0x)
              PopupMenuButton<double>(
                initialValue: _playbackSpeed,
                tooltip: 'Playback speed',
                onSelected: (speed) {
                  controller.setPlaybackSpeed(speed);
                  setState(() => _playbackSpeed = speed);
                },
                itemBuilder: (context) {
                  return [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
                    final label =
                        '${speed == speed.toInt() ? speed.toInt() : speed}x';
                    return PopupMenuItem<double>(
                      value: speed,
                      child: Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: speed == _playbackSpeed
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: speed == _playbackSpeed
                              ? Colors.blueAccent
                              : null,
                        ),
                      ),
                    );
                  }).toList();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_playbackSpeed == _playbackSpeed.toInt() ? _playbackSpeed.toInt() : _playbackSpeed}x',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.arrow_drop_down,
                        color: Colors.white70,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Volume Mute / Unmute
              IconButton(
                tooltip: _volume > 0 ? 'Mute' : 'Unmute',
                icon: Icon(
                  _volume > 0
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  color: Colors.white70,
                  size: 20,
                ),
                onPressed: () {
                  final nextVol = _volume > 0 ? 0.0 : 1.0;
                  controller.setVolume(nextVol);
                  setState(() => _volume = nextVol);
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              const SizedBox(width: 4),

              // Open in Browser
              IconButton(
                tooltip: 'Open in browser',
                icon: const Icon(
                  Icons.open_in_new_rounded,
                  color: Colors.white54,
                  size: 18,
                ),
                onPressed: _openInBrowser,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Helpers -------------------------------------------------------------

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
