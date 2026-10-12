import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:universal_html/html.dart' as html;

/// Browser-safe metadata fallback resolver for uploaded video URLs.
/// Reads video duration via the HTML Video element's loadedmetadata event without
/// downloading the entire video file into memory (using preload='metadata' / HTTP 206 range requests).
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
  /// Respects timeouts and falls back cleanly if CORS or range requests are restricted.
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
        ..preload = 'metadata'
        ..crossOrigin = 'anonymous'
        ..src = cleanUrl;

      final completer = Completer<double?>();
      StreamSubscription? subMeta;
      StreamSubscription? subErr;
      Timer? timer;

      void cleanup() {
        timer?.cancel();
        subMeta?.cancel();
        subErr?.cancel();
        try {
          video?.removeAttribute('src');
          video?.load();
        } catch (_) {}
        _pendingUrls.remove(cleanUrl);
      }

      subMeta = video.onLoadedMetadata.listen((_) {
        try {
          final dur = video?.duration.toDouble();
          if (dur != null && !dur.isNaN && !dur.isInfinite && dur > 0) {
            _durationCache[cleanUrl] = dur;
            if (!completer.isCompleted) completer.complete(dur);
          } else {
            if (!completer.isCompleted) completer.complete(null);
          }
        } catch (_) {
          if (!completer.isCompleted) completer.complete(null);
        } finally {
          cleanup();
        }
      });

      subErr = video.onError.listen((_) {
        if (!completer.isCompleted) completer.complete(null);
        cleanup();
      });

      // 4-second timeout to avoid lingering requests if server blocks range requests or CORS
      timer = Timer(const Duration(seconds: 4), () {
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
