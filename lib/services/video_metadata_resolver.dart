import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:universal_html/html.dart' as html;

/// Browser-safe metadata fallback resolver for uploaded video URLs.
/// Reads video duration via HTTP Range requests (parsing EBML Cluster timecodes)
/// and falls back to HTML Video element metadata probes.
/// Handles standard MP4 container headers and Chromium WebM Infinity duration resolution.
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

  /// Parses exact WebM duration from byte chunks (Segment Info duration or Cluster timecodes).
  /// Returns duration in seconds if found, otherwise null.
  static double? parseWebmDurationFromBytes(List<int> bytes) {
    double maxTimecodeSec = 0.0;
    final len = bytes.length;

    // 1. Scan for Segment Info Duration element: [0x44, 0x89]
    for (int i = 0; i < len - 6; i++) {
      if (bytes[i] == 0x44 && bytes[i + 1] == 0x89) {
        final floatLen = bytes[i + 2] & 0x7F;
        final ptr = i + 3;
        if (floatLen == 4 && ptr + 4 <= len) {
          final bdata = ByteData.sublistView(Uint8List.fromList(bytes.sublist(ptr, ptr + 4)));
          final val = bdata.getFloat32(0, Endian.big);
          if (val.isFinite && !val.isNaN && val > maxTimecodeSec) {
            maxTimecodeSec = val / 1000.0;
          }
        } else if (floatLen == 8 && ptr + 8 <= len) {
          final bdata = ByteData.sublistView(Uint8List.fromList(bytes.sublist(ptr, ptr + 8)));
          final val = bdata.getFloat64(0, Endian.big);
          if (val.isFinite && !val.isNaN && val > maxTimecodeSec) {
            maxTimecodeSec = val / 1000.0;
          }
        }
      }
    }

    if (maxTimecodeSec > 0) return maxTimecodeSec;

    // 2. Scan for Matroska / WebM Cluster IDs: [0x1F, 0x43, 0xB6, 0x75]
    for (int i = 0; i < len - 8; i++) {
      if (bytes[i] == 0x1F &&
          bytes[i + 1] == 0x43 &&
          bytes[i + 2] == 0xB6 &&
          bytes[i + 3] == 0x75) {
        int ptr = i + 4;
        if (ptr >= len) continue;
        // Skip Cluster length VINT
        final vintByte = bytes[ptr];
        int vintLen = 1;
        int mask = 0x80;
        while (mask > 0 && (vintByte & mask) == 0) {
          vintLen++;
          mask >>= 1;
        }
        ptr += vintLen;

        // Inside Cluster, look for Timecode element 0xE7
        final scanLimit = (ptr + 64).clamp(0, len - 3);
        while (ptr < scanLimit) {
          if (bytes[ptr] == 0xE7) {
            ptr++;
            if (ptr >= len) break;
            final tcLenByte = bytes[ptr];
            int tcLen = 0;
            if ((tcLenByte & 0x80) != 0) {
              tcLen = tcLenByte & 0x7F;
              ptr++;
            } else if ((tcLenByte & 0x40) != 0) {
              tcLen = ((tcLenByte & 0x3F) << 8) | bytes[ptr + 1];
              ptr += 2;
            }
            if (tcLen > 0 && tcLen <= 8 && ptr + tcLen <= len) {
              int tcVal = 0;
              for (int k = 0; k < tcLen; k++) {
                tcVal = (tcVal << 8) | bytes[ptr + k];
              }
              final sec = tcVal / 1000.0;
              if (sec > maxTimecodeSec) {
                maxTimecodeSec = sec;
              }
            }
            break;
          }
          ptr++;
        }
      }
    }

    return maxTimecodeSec > 0 ? maxTimecodeSec : null;
  }

  /// Asynchronously resolves duration in seconds from a video URL.
  /// First attempts fast HTTP Range queries to read container headers/tail clusters;
  /// falls back to offscreen browser VideoElement metadata probing.
  Future<double?> resolveDuration(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return null;

    if (_durationCache.containsKey(cleanUrl)) {
      return _durationCache[cleanUrl];
    }

    if (_pendingUrls.contains(cleanUrl)) {
      return null;
    }

    // Must be an HTTP(S) URL
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      return null;
    }

    _pendingUrls.add(cleanUrl);

    // Step 1: Fast HTTP Range request to read header + tail cluster
    try {
      final headResp = await http.get(
        Uri.parse(cleanUrl),
        headers: {'Range': 'bytes=0-4096'},
      ).timeout(const Duration(seconds: 4));

      if (headResp.statusCode == 200 || headResp.statusCode == 206) {
        final headerDur = parseWebmDurationFromBytes(headResp.bodyBytes);
        if (headerDur != null && headerDur > 0) {
          _durationCache[cleanUrl] = headerDur;
          _pendingUrls.remove(cleanUrl);
          return headerDur;
        }

        final cr = headResp.headers['content-range'] ?? '';
        final slashIdx = cr.lastIndexOf('/');
        if (slashIdx != -1) {
          final totalBytes = int.tryParse(cr.substring(slashIdx + 1).trim());
          if (totalBytes != null && totalBytes > 4096) {
            final tailStart = math.max(0, totalBytes - 65536);
            final tailResp = await http.get(
              Uri.parse(cleanUrl),
              headers: {'Range': 'bytes=$tailStart-${totalBytes - 1}'},
            ).timeout(const Duration(seconds: 4));

            if (tailResp.statusCode == 200 || tailResp.statusCode == 206) {
              final tailDur = parseWebmDurationFromBytes(tailResp.bodyBytes);
              if (tailDur != null && tailDur > 0) {
                _durationCache[cleanUrl] = tailDur;
                _pendingUrls.remove(cleanUrl);
                return tailDur;
              }
            }
          }
        }
      }
    } catch (_) {}

    // Step 2: Fall back to HTML VideoElement probe on browser platforms
    if (!kIsWeb) {
      _pendingUrls.remove(cleanUrl);
      return null;
    }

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

      timer = Timer(const Duration(seconds: 6), () {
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
