import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:universal_html/html.dart' as html;

/// Callback signatures for WebMediaEventTracker
typedef OnDurationDiscovered = void Function(Duration duration);
typedef OnPositionUpdate = void Function(Duration position);
typedef OnSeekStateChanged = void Function(bool isSeeking);
typedef OnMediaError = void Function(String errorMessage);
typedef OnCanPlay = void Function();
typedef OnBufferingChanged = void Function(bool isBuffering);
typedef OnEnded = void Function();

/// Connects directly to the underlying browser HTML5 VideoElement for
/// reliable metadata discovery, seeking ranges, and media lifecycle events.
class WebMediaEventTracker {
  final String videoUrl;
  final OnDurationDiscovered? onDurationDiscovered;
  final OnPositionUpdate? onPositionUpdate;
  final OnSeekStateChanged? onSeekStateChanged;
  final OnCanPlay? onCanPlay;
  final OnMediaError? onMediaError;
  final OnBufferingChanged? onBufferingChanged;
  final OnEnded? onEnded;

  html.VideoElement? _attachedElement;
  final List<StreamSubscription> _subscriptions = [];
  Timer? _searchTimer;
  bool _isDisposed = false;
  Duration? _knownDuration;

  WebMediaEventTracker({
    required this.videoUrl,
    this.onDurationDiscovered,
    this.onPositionUpdate,
    this.onSeekStateChanged,
    this.onCanPlay,
    this.onMediaError,
    this.onBufferingChanged,
    this.onEnded,
  });

  /// Starts listening to DOM video element events on Flutter Web.
  void initialize() {
    if (!kIsWeb) return;
    _findAndAttachVideoElement();
  }

  void _findAndAttachVideoElement() {
    if (_isDisposed) return;

    // Search for existing video element matching our URL or active video elements
    final video = _locateMatchingVideo();
    if (video != null) {
      _attach(video);
      return;
    }

    // If video element is not yet attached to DOM by video_player_web, retry briefly
    int attempts = 0;
    _searchTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (_isDisposed) {
        timer.cancel();
        return;
      }
      attempts++;
      final found = _locateMatchingVideo();
      if (found != null) {
        timer.cancel();
        _attach(found);
      } else if (attempts > 20) {
        // Stop polling after ~4 seconds
        timer.cancel();
      }
    });
  }

  html.VideoElement? _locateMatchingVideo() {
    try {
      final videos = html.document.querySelectorAll('video');
      for (final el in videos) {
        if (el is html.VideoElement) {
          final src = el.src.trim();
          final currentSrc = el.currentSrc.trim();
          if (src.contains(videoUrl) ||
              currentSrc.contains(videoUrl) ||
              videoUrl.contains(src) && src.isNotEmpty) {
            return el;
          }
        }
      }
      // If only one video element exists in the DOM, bind to it
      if (videos.length == 1 && videos.first is html.VideoElement) {
        return videos.first as html.VideoElement;
      }
      // If modal or dialog is open, the topmost video element is videos.last
      if (videos.isNotEmpty && videos.last is html.VideoElement) {
        return videos.last as html.VideoElement;
      }
    } catch (e) {
      debugPrint('[WebMediaEventTracker] Error locating video element: $e');
    }
    return null;
  }

  void _attach(html.VideoElement video) {
    if (_isDisposed || _attachedElement != null) return;
    _attachedElement = video;

    // 1. loadedmetadata
    _subscriptions.add(
      video.onLoadedMetadata.listen((_) {
        _handleMetadataLoaded(video);
      }),
    );

    // 2. durationchange
    _subscriptions.add(
      video.onDurationChange.listen((_) {
        _handleDurationChanged(video);
      }),
    );

    // 3. timeupdate
    _subscriptions.add(
      video.onTimeUpdate.listen((_) {
        if (_isDisposed) return;
        final curSec = video.currentTime;
        if (curSec.isFinite && !curSec.isNaN && curSec >= 0) {
          final pos = Duration(milliseconds: (curSec * 1000).round());
          onPositionUpdate?.call(pos);
        }
      }),
    );

    // 4. canplay
    _subscriptions.add(
      video.onCanPlay.listen((_) {
        if (_isDisposed) return;
        onCanPlay?.call();
      }),
    );

    // 5. seeking
    _subscriptions.add(
      video.onSeeking.listen((_) {
        if (_isDisposed) return;
        onSeekStateChanged?.call(true);
      }),
    );

    // 6. seeked
    _subscriptions.add(
      video.onSeeked.listen((_) {
        if (_isDisposed) return;
        onSeekStateChanged?.call(false);
      }),
    );

    // 7. error
    _subscriptions.add(
      video.onError.listen((_) {
        if (_isDisposed) return;
        final err = video.error;
        final msg = err != null
            ? 'Media error code ${err.code}: ${err.message ?? "Playback failed"}'
            : 'Unknown media playback error';
        onMediaError?.call(msg);
      }),
    );

    // 8. waiting (buffering started)
    _subscriptions.add(
      video.on['waiting'].listen((_) {
        if (_isDisposed) return;
        onBufferingChanged?.call(true);
      }),
    );

    // 9. playing (buffering ended, playback resumed)
    _subscriptions.add(
      video.onPlaying.listen((_) {
        if (_isDisposed) return;
        onBufferingChanged?.call(false);
      }),
    );

    // 10. ended (playback reached end of media)
    _subscriptions.add(
      video.onEnded.listen((_) {
        if (_isDisposed) return;
        onEnded?.call();
      }),
    );

    // Initial inspection if metadata already ready
    if (video.readyState >= 1) {
      _handleMetadataLoaded(video);
    }
  }

  void _handleMetadataLoaded(html.VideoElement video) {
    if (_isDisposed) return;
    final durSec = video.duration;

    if (durSec.isFinite && !durSec.isNaN && durSec > 0) {
      final d = Duration(milliseconds: (durSec * 1000).round());
      _knownDuration = d;
      onDurationDiscovered?.call(d);
      return;
    }

    // Inspect seekable ranges
    if (_checkSeekableRange(video)) return;

    // Chromium MediaRecorder WebM bug: duration is Infinity
    if (durSec.isInfinite) {
      _resolveWebmInfinityDuration(video);
    }
  }

  void _handleDurationChanged(html.VideoElement video) {
    if (_isDisposed) return;
    final durSec = video.duration;
    if (durSec.isFinite && !durSec.isNaN && durSec > 0) {
      final d = Duration(milliseconds: (durSec * 1000).round());
      if (_knownDuration != d) {
        _knownDuration = d;
        onDurationDiscovered?.call(d);
      }
    } else {
      _checkSeekableRange(video);
    }
  }

  bool _checkSeekableRange(html.VideoElement video) {
    try {
      final dynamic seekable = video.seekable;
      if (seekable != null && seekable.length > 0) {
        final endSec = seekable.end(seekable.length - 1);
        if (endSec.isFinite && !endSec.isNaN && endSec > 0) {
          final d = Duration(milliseconds: (endSec * 1000).round());
          _knownDuration = d;
          onDurationDiscovered?.call(d);
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  /// Fix for WebM recordings generated via MediaRecorder where duration reports as Infinity.
  void _resolveWebmInfinityDuration(html.VideoElement video) {
    try {
      final initialCurrentTime = video.currentTime;
      // Seek to a very large (but realistic) timestamp to trigger duration calculation.
      // 1e6 seconds (~277 hours) is sufficient for browsers to compute the real length
      // without causing overflow or ignored assignments that happen with 1e101.
      video.currentTime = 1e6;
      StreamSubscription? tempSub;
      tempSub = video.onTimeUpdate.listen((_) {
        tempSub?.cancel();
        if (_isDisposed) return;
        final realDur = video.duration;
        video.currentTime = initialCurrentTime;
        if (realDur.isFinite && !realDur.isNaN && realDur > 0) {
          final d = Duration(milliseconds: (realDur * 1000).round());
          _knownDuration = d;
          onDurationDiscovered?.call(d);
        }
      });
    } catch (_) {}
  }

  /// Returns seekable range in milliseconds [startMs, endMs], or null if unavailable.
  List<double>? getSeekableRangeMs() {
    if (_attachedElement == null) return null;
    try {
      final dynamic seekable = _attachedElement!.seekable;
      if (seekable != null && seekable.length > 0) {
        final start = seekable.start(0) * 1000.0;
        final end = seekable.end(seekable.length - 1) * 1000.0;
        if (start.isFinite && end.isFinite && end > start) {
          return [start, end];
        }
      }
    } catch (_) {}
    return null;
  }

  /// Seeks the HTML video element to [targetMs] clamped within seekable range.
  bool seekToMilliseconds(double targetMs) {
    if (_attachedElement == null) return false;
    try {
      double clamped = targetMs;
      final range = getSeekableRangeMs();
      if (range != null) {
        clamped = clamped.clamp(range[0], range[1]);
      }
      _attachedElement!.currentTime = clamped / 1000.0;
      return true;
    } catch (e) {
      debugPrint('[WebMediaEventTracker] seekToMilliseconds error: $e');
      return false;
    }
  }

  void dispose() {
    _isDisposed = true;
    _searchTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _attachedElement = null;
  }
}
