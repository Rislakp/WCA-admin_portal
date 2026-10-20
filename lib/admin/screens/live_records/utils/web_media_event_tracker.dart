import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:universal_html/html.dart' as html;
import 'package:homeopathy/services/video_metadata_resolver.dart';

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
/// Pierces Shadow DOM (CanvasKit / Flutter Web platform views) and resolves
/// Chromium WebM Infinity duration bugs.
class WebMediaEventTracker {
  final String videoUrl;
  final int? playerId;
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
  Timer? _pollTimer;
  bool _isDisposed = false;
  Duration? _knownDuration;
  bool _isResolvingInfinity = false;

  WebMediaEventTracker({
    required this.videoUrl,
    this.playerId,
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
    final cachedSec = VideoMetadataResolver.instance.getCachedDuration(videoUrl);
    if (cachedSec != null && cachedSec > 0) {
      final d = Duration(milliseconds: (cachedSec * 1000).round());
      _knownDuration = d;
      onDurationDiscovered?.call(d);
    }
    _findAndAttachVideoElement();
  }

  void _findAndAttachVideoElement() {
    if (_isDisposed) return;

    // Search for existing video element matching our URL, playerId, or active video elements
    final video = _locateMatchingVideo();
    if (video != null) {
      _attach(video);
      return;
    }

    // If video element is not yet attached to DOM by video_player_web, retry periodically
    int attempts = 0;
    _searchTimer?.cancel();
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
      } else if (attempts > 50) {
        // Keep searching for ~10 seconds to allow async platform view insertion
        timer.cancel();
      }
    });
  }

  /// Traverses both light DOM and all open Shadow DOM roots (e.g. `<flutter-view>`)
  /// to collect all HTMLVideoElements on the web page.
  List<html.VideoElement> _collectAllVideoElements() {
    final List<html.VideoElement> result = [];
    final Set<dynamic> visited = {};

    void traverse(dynamic node) {
      if (node == null || visited.contains(node)) return;
      visited.add(node);

      if (node is html.VideoElement) {
        result.add(node);
      }

      // Check shadow root if present (used by Flutter Web / CanvasKit)
      try {
        if (node is html.Element && node.shadowRoot != null) {
          traverse(node.shadowRoot);
        }
      } catch (_) {}

      // Traverse child nodes
      try {
        if (node is html.Node) {
          final children = node.childNodes;
          for (int i = 0; i < children.length; i++) {
            traverse(children[i]);
          }
        }
      } catch (_) {}
    }

    try {
      if (html.document.documentElement != null) {
        traverse(html.document.documentElement);
      } else if (html.document.body != null) {
        traverse(html.document.body);
      }
    } catch (_) {}

    try {
      final elements = html.document.getElementsByTagName('video');
      for (int i = 0; i < elements.length; i++) {
        final el = elements[i];
        if (el is html.VideoElement && !result.contains(el)) {
          result.add(el);
        }
      }
    } catch (_) {}

    return result;
  }

  bool _matchesUrl(String src, String target) {
    if (src.isEmpty || target.isEmpty) return false;
    final cleanSrc = src.trim();
    final cleanTarget = target.trim();
    if (cleanSrc == cleanTarget) return true;

    final srcPath = cleanSrc.split('?').first;
    final targetPath = cleanTarget.split('?').first;
    if (srcPath.isNotEmpty && targetPath.isNotEmpty) {
      if (srcPath.endsWith(targetPath) || targetPath.endsWith(srcPath)) return true;
      final srcFile = srcPath.split('/').last;
      final targetFile = targetPath.split('/').last;
      if (srcFile.isNotEmpty && srcFile == targetFile) return true;
    }
    return cleanSrc.contains(cleanTarget) || cleanTarget.contains(cleanSrc);
  }

  html.VideoElement? _locateMatchingVideo() {
    try {
      final videos = _collectAllVideoElements();
      if (videos.isEmpty) return null;

      // 1. If playerId is known, match by videoElement-$playerId
      if (playerId != null) {
        final expectedId = 'videoElement-$playerId';
        for (final el in videos) {
          if (el.id == expectedId || el.id.contains('-$playerId')) {
            return el;
          }
        }
      }

      // 2. Match by videoUrl
      for (final el in videos) {
        final src = el.src.trim();
        final currentSrc = el.currentSrc.trim();
        if (_matchesUrl(src, videoUrl) || _matchesUrl(currentSrc, videoUrl)) {
          return el;
        }
      }

      // 3. If single video on page, return it
      if (videos.length == 1) {
        return videos.first;
      }

      // 4. Return the latest mounted video (modal dialogs mount last)
      return videos.last;
    } catch (e) {
      debugPrint('[WebMediaEventTracker] Error locating video element: $e');
      return null;
    }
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
        _emitPosition(video);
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
        _handleDurationChanged(video);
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

    // Fallback periodic poll: ensures position & duration update continuously
    // even if browser event stream is delayed or video_player controller hangs
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      if (_isDisposed || _attachedElement == null) {
        timer.cancel();
        return;
      }
      _emitPosition(_attachedElement!);
      _checkAndUpdateDuration(_attachedElement!);
    });

    // Initial inspection if metadata already ready
    if (video.readyState >= 1) {
      _handleMetadataLoaded(video);
    }
  }

  void _emitPosition(html.VideoElement video) {
    final curSec = video.currentTime;
    if (curSec.isFinite && !curSec.isNaN && curSec >= 0) {
      final pos = Duration(milliseconds: (curSec * 1000).round());
      onPositionUpdate?.call(pos);
    }
  }

  void _checkAndUpdateDuration(html.VideoElement video) {
    final durSec = video.duration;
    if (durSec.isFinite && !durSec.isNaN && durSec > 0) {
      final d = Duration(milliseconds: (durSec * 1000).round());
      if (_knownDuration != d) {
        _knownDuration = d;
        onDurationDiscovered?.call(d);
      }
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

    // Chromium MediaRecorder WebM bug: duration is Infinity
    if (durSec.isInfinite || durSec.isNaN) {
      _probeWebmDurationSeparately();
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
    }
  }

  /// Resolves WebM duration using an isolated background probe element so that
  /// setting currentTime to 1e101 does NOT interrupt or cause buffering on the active video.
  void _probeWebmDurationSeparately() {
    if (_isResolvingInfinity || _knownDuration != null) return;
    _isResolvingInfinity = true;

    try {
      final probe = html.VideoElement()
        ..preload = 'metadata'
        ..src = videoUrl;

      probe.style.display = 'none';
      probe.style.position = 'fixed';
      probe.style.width = '0px';
      probe.style.height = '0px';
      probe.muted = true;
      try {
        html.document.body?.append(probe);
      } catch (_) {}

      StreamSubscription? subMeta;
      StreamSubscription? subCanPlay;
      StreamSubscription? subLoadedData;
      StreamSubscription? subTime;
      StreamSubscription? subSeeked;
      StreamSubscription? subDur;
      Timer? probeTimer;

      void cleanupProbe() {
        probeTimer?.cancel();
        subMeta?.cancel();
        subCanPlay?.cancel();
        subLoadedData?.cancel();
        subTime?.cancel();
        subSeeked?.cancel();
        subDur?.cancel();
        _isResolvingInfinity = false;
        try {
          probe.remove();
          probe.removeAttribute('src');
          probe.load();
        } catch (_) {}
      }

      void onFound(double seconds) {
        if (seconds.isFinite && !seconds.isNaN && seconds > 0) {
          final d = Duration(milliseconds: (seconds * 1000).round());
          cleanupProbe();
          if (_knownDuration != d) {
            _knownDuration = d;
            onDurationDiscovered?.call(d);
            VideoMetadataResolver.instance.cacheDuration(videoUrl, seconds);
          }
        }
      }

      void evaluateProbeState() {
        final dur = probe.duration.toDouble();
        if (dur.isFinite && !dur.isNaN && dur > 0) {
          onFound(dur);
          return;
        }
        try {
          final dynamic seekable = probe.seekable;
          if (seekable != null && seekable.length > 0) {
            final end = seekable.end(seekable.length - 1).toDouble();
            if (end.isFinite && !end.isNaN && end > 0) {
              onFound(end);
              return;
            }
          }
        } catch (_) {}
        final cur = probe.currentTime.toDouble();
        if (cur.isFinite && !cur.isNaN && cur > 0 && cur < 1e100) {
          onFound(cur);
          return;
        }
      }

      void checkProbe() {
        evaluateProbeState();
        final d = probe.duration.toDouble();
        if (d.isInfinite || d.isNaN) {
          subTime ??= probe.onTimeUpdate.listen((_) => evaluateProbeState());
          subSeeked ??= probe.onSeeked.listen((_) => evaluateProbeState());
          subDur ??= probe.onDurationChange.listen((_) => evaluateProbeState());
          try {
            if (probe.readyState >= 1) {
              probe.currentTime = 1e101;
            }
          } catch (_) {}
        }
      }

      subMeta = probe.onLoadedMetadata.listen((_) => checkProbe());
      subCanPlay = probe.onCanPlay.listen((_) => checkProbe());
      subLoadedData = probe.on['loadeddata'].listen((_) => checkProbe());

      if (probe.readyState >= 1) {
        checkProbe();
      }

      probeTimer = Timer(const Duration(seconds: 10), () {
        cleanupProbe();
      });
    } catch (_) {
      _isResolvingInfinity = false;
    }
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

  /// Seeks the HTML video element to [targetMs].
  bool seekToMilliseconds(double targetMs) {
    if (_attachedElement == null) {
      final found = _locateMatchingVideo();
      if (found != null) {
        _attach(found);
      } else {
        return false;
      }
    }
    try {
      double clamped = targetMs;
      if (_knownDuration != null) {
        clamped = clamped.clamp(0.0, _knownDuration!.inMilliseconds.toDouble());
      } else if (clamped < 0.0) {
        clamped = 0.0;
      }
      _attachedElement!.currentTime = clamped / 1000.0;
      return true;
    } catch (e) {
      debugPrint('[WebMediaEventTracker] seekToMilliseconds error: $e');
      return false;
    }
  }

  /// Direct HTML5 play control
  void play() {
    try {
      _attachedElement?.play();
    } catch (_) {}
  }

  /// Direct HTML5 pause control
  void pause() {
    try {
      _attachedElement?.pause();
    } catch (_) {}
  }

  void dispose() {
    _isDisposed = true;
    _searchTimer?.cancel();
    _pollTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _attachedElement = null;
  }
}
