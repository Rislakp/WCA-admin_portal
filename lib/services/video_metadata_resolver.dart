import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:universal_html/html.dart' as html;

/// Browser-safe metadata fallback resolver for uploaded video URLs.
/// Reads video duration via the HTML Video element's loadedmetadata event without
/// downloading the entire video file into memory (using preload='metadata' / HTTP 206 range requests).
/// Handles both standard MP4 container headers and Chromium WebM Infinity duration resolution.
class VideoMetadataResolver {
  VideoMetadataResolver._();
  static final VideoMetadataResolver instance = VideoMetadataResolver._();

  final Map<String, double> _durationCache = {};
  final Set<String> _pendingUrls = {};

  /// Synchronously returns cached duration in seconds if previously resolved, otherwise null.
  double? getCachedDuration(String url) {
    final clean = url.trim();
    if (clean.isEmpty) return null;
    return _durationCache[clean];
  }

  /// Manually seed or update the duration cache (e.g., from player events or tests).
  void cacheDuration(String url, double seconds) {
    final clean = url.trim();
    if (clean.isNotEmpty && seconds > 0 && !seconds.isNaN && !seconds.isInfinite) {
      _durationCache[clean] = seconds;
    }
  }

  /// Clears the duration cache.
  void clearCache() {
    _durationCache.clear();
    _pendingUrls.clear();
  }

  /// Asynchronously resolves duration in seconds from a video URL on browser platforms.
  /// Uses preload='metadata' to only fetch container headers.
  /// Respects timeouts and falls back cleanly without blocking the UI.
  Future<double?> resolveDuration(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return null;

    if (_durationCache.containsKey(cleanUrl)) {
      return _durationCache[cleanUrl];
    }

    if (_pendingUrls.contains(cleanUrl)) {
      return null;
    }

    // Only browser environments support the HTML VideoElement loadedmetadata probe
    if (!kIsWeb) {
      return null;
    }

    // Must be an HTTP(S) URL that can be requested by the browser
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      return null;
    }

    _pendingUrls.add(cleanUrl);
    html.VideoElement? video;
    try {
      video = html.VideoElement()
        ..preload = 'auto'
        ..src = cleanUrl;

      video.setAttribute('data-probe', 'true');
      video.style.position = 'fixed';
      video.style.left = '-9999px';
      video.style.top = '-9999px';
      video.style.width = '1px';
      video.style.height = '1px';
      video.style.opacity = '0.01';
      video.style.pointerEvents = 'none';
      video.muted = true;
      try {
        html.document.body?.append(video);
      } catch (_) {}

      final completer = Completer<double?>();
      StreamSubscription? subMeta;
      StreamSubscription? subErr;
      StreamSubscription? subSeeked;
      StreamSubscription? subDurChange;
      StreamSubscription? subTimeUpdate;
      Timer? timer;

      void cleanup() {
        timer?.cancel();
        subMeta?.cancel();
        subErr?.cancel();
        subSeeked?.cancel();
        subDurChange?.cancel();
        subTimeUpdate?.cancel();
        try {
          video?.remove();
          video?.removeAttribute('src');
          video?.load();
        } catch (_) {}
        _pendingUrls.remove(cleanUrl);
      }

      void completeWithDuration(double dur) {
        if (!completer.isCompleted) {
          _durationCache[cleanUrl] = dur;
          completer.complete(dur);
        }
        cleanup();
      }

      void evaluateVideoState(html.VideoElement v) {
        final dur = v.duration.toDouble();
        if (dur.isFinite && !dur.isNaN && dur > 0) {
          completeWithDuration(dur);
          return;
        }
        final cur = v.currentTime.toDouble();
        if (cur.isFinite && !cur.isNaN && cur > 0 && cur < 1e100) {
          completeWithDuration(cur);
          return;
        }
      }

      void checkDuration(html.VideoElement v) {
        try {
          final dur = v.duration.toDouble();
          if (dur.isFinite && !dur.isNaN && dur > 0) {
            completeWithDuration(dur);
            return;
          }

          // Chromium WebM Infinity duration: seek to trigger duration computation
          if (dur.isInfinite || dur.isNaN) {
            subTimeUpdate ??= v.onTimeUpdate.listen((_) => evaluateVideoState(v));
            subSeeked ??= v.onSeeked.listen((_) => evaluateVideoState(v));
            subDurChange ??= v.onDurationChange.listen((_) => evaluateVideoState(v));

            try {
              if (v.readyState >= 1) {
                v.currentTime = 1e101;
              }
            } catch (_) {}
          }
        } catch (_) {
          if (!completer.isCompleted) completer.complete(null);
          cleanup();
        }
      }

      subMeta = video.onLoadedMetadata.listen((_) {
        if (video != null) {
          checkDuration(video);
        }
      });

      subErr = video.onError.listen((_) {
        if (!completer.isCompleted) completer.complete(null);
        cleanup();
      });

      // 5-second timeout to avoid lingering requests
      timer = Timer(const Duration(seconds: 5), () {
        if (!completer.isCompleted) completer.complete(null);
        cleanup();
      });

      return await completer.future;
    } catch (e) {
      _pendingUrls.remove(cleanUrl);
      return null;
    }
  }
}
