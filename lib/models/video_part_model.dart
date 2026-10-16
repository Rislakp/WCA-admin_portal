import '../utils/document_viewer_utils.dart';

/// Model representing a recorded video part or video resource in a course lesson.
/// Handles parsing of diverse backend representations, byte-to-human-readable conversion,
/// duration formatting (mm:ss or hh:mm:ss), and safe fallbacks for missing/zero metadata.
class VideoPartModel {
  final String id;
  final String title;
  final String url;
  final String? s3Key;
  final String? storageProvider;
  final int? size; // in bytes
  final double? durationInSeconds;
  final String? durationText;
  final String? subtitle;
  final String? category;
  final String? contentType;
  final String? resourceType;
  final String? publicId;
  final String? fileName;
  final String? originalFileName;
  final String? uploadStatus;

  const VideoPartModel({
    this.id = '',
    required this.title,
    required this.url,
    this.s3Key,
    this.storageProvider,
    this.size,
    this.durationInSeconds,
    this.durationText,
    this.subtitle,
    this.category,
    this.contentType,
    this.resourceType = 'video',
    this.publicId,
    this.fileName,
    this.originalFileName,
    this.uploadStatus,
  });

  /// Human-readable file size (KB, MB, GB).
  /// If size is missing, zero, or invalid, returns 'Size unavailable' (never '0 MB' or '0').
  String get formattedSize {
    if (size == null || size! <= 0) {
      return 'Size unavailable';
    }
    return formatResourceSize(size, fallback: 'Size unavailable');
  }

  /// Formatted duration string ('mm:ss' or 'hh:mm:ss').
  /// Returns null if duration is missing, zero, or invalid.
  String? get formattedDuration {
    if (durationInSeconds != null && durationInSeconds! > 0) {
      return formatSeconds(durationInSeconds!);
    }
    if (durationText != null && durationText!.trim().isNotEmpty) {
      final t = durationText!.trim();
      if (t != '0' && t != '0.0' && t != '00:00' && t != '0:00') {
        return t;
      }
    }
    return null;
  }

  /// Composite display subtitle combining formatted duration and file size.
  /// Never displays '0', '0 MB', or unformatted byte strings.
  String get displaySubtitle {
    final dur = formattedDuration;
    final hasValidSize = size != null && size! > 0;
    final sz = hasValidSize ? formattedSize : null;

    if (dur != null && sz != null) {
      return '$dur • $sz';
    } else if (dur != null) {
      return '$dur • Video Content';
    } else if (sz != null) {
      final lowerName = fileName?.toLowerCase() ?? originalFileName?.toLowerCase() ?? '';
      final cleanUrl = url.toLowerCase().split('?').first;
      final ct = contentType?.toLowerCase() ?? '';
      if (lowerName.endsWith('.webm') || cleanUrl.endsWith('.webm') || ct.contains('webm')) {
        return '$sz • WebM Video';
      }
      return '$sz • MP4 Video';
    }

    if (category != null && category!.trim().isNotEmpty && category!.trim() != '0') {
      return category!.trim();
    }
    return 'HD Video Content';
  }

  bool get hasValidMetadata => (size != null && size! > 0) || (durationInSeconds != null && durationInSeconds! > 0);

  /// Helper to format raw seconds into mm:ss or hh:mm:ss.
  static String formatSeconds(double totalSec) {
    if (totalSec <= 0 || totalSec.isNaN || totalSec.isInfinite) {
      return '';
    }
    final int sec = totalSec.round();
    final int hours = sec ~/ 3600;
    final int mins = (sec % 3600) ~/ 60;
    final int remainingSec = sec % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${remainingSec.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${remainingSec.toString().padLeft(2, '0')}';
  }

  /// Helper to parse duration from arbitrary input (number, numeric string, or 'mm:ss'/'hh:mm:ss').
  static double? parseDuration(dynamic raw) {
    if (raw == null) return null;

    if (raw is num) {
      final d = raw.toDouble();
      return (d > 0 && !d.isNaN && !d.isInfinite) ? d : null;
    }

    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty || s == '0' || s == '0.0' || s == '0:00' || s == '00:00') {
        return null;
      }

      // Check if formatted like hh:mm:ss or mm:ss
      if (s.contains(':')) {
        final parts = s.split(':').map((p) => double.tryParse(p.trim())).toList();
        if (parts.every((p) => p != null)) {
          if (parts.length == 3) {
            final secs = parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
            return secs > 0 ? secs : null;
          } else if (parts.length == 2) {
            final secs = parts[0]! * 60 + parts[1]!;
            return secs > 0 ? secs : null;
          }
        }
      }

      // Check if numeric string
      final parsed = double.tryParse(s);
      if (parsed != null && parsed > 0 && !parsed.isNaN && !parsed.isInfinite) {
        return parsed;
      }
    }

    return null;
  }

  /// Helper to parse file size in bytes from arbitrary input (number, string, or MB property).
  static int? parseBytes(dynamic rawSize, {dynamic rawSizeMb}) {
    // 1. Try explicit MB fields first if bytes is missing
    if (rawSize == null && rawSizeMb != null) {
      final mbNum = num.tryParse(rawSizeMb.toString());
      if (mbNum != null && mbNum > 0) {
        return (mbNum * 1024 * 1024).round();
      }
    }

    if (rawSize == null) return null;

    if (rawSize is num) {
      final intVal = rawSize.toInt();
      return intVal > 0 ? intVal : null;
    }

    if (rawSize is String) {
      final s = rawSize.trim();
      if (s.isEmpty || s == '0' || s == '0.0' || s == '0 B' || s == '0 MB' || s == '0.00 MB') {
        return null;
      }

      // Check if rawSize has unit e.g. "15 MB", "500 KB", "1.5 GB"
      final lower = s.toLowerCase();
      if (lower.endsWith('gb')) {
        final val = double.tryParse(lower.replaceAll('gb', '').trim());
        if (val != null && val > 0) return (val * 1024 * 1024 * 1024).round();
      } else if (lower.endsWith('mb')) {
        final val = double.tryParse(lower.replaceAll('mb', '').trim());
        if (val != null && val > 0) return (val * 1024 * 1024).round();
      } else if (lower.endsWith('kb')) {
        final val = double.tryParse(lower.replaceAll('kb', '').trim());
        if (val != null && val > 0) return (val * 1024).round();
      } else if (lower.endsWith('b')) {
        final val = int.tryParse(lower.replaceAll('b', '').trim());
        if (val != null && val > 0) return val;
      }

      // Plain numeric string
      final parsed = num.tryParse(s);
      if (parsed != null && parsed > 0) {
        return parsed.toInt();
      }
    }

    return null;
  }

  factory VideoPartModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> effectiveJson = (json['_doc'] is Map)
        ? (Map<String, dynamic>.from(json['_doc'] as Map)..addAll(json))
        : json;

    // 1. S3 Key & Storage Provider
    final s3Key = (effectiveJson['s3Key'] ??
            effectiveJson['key'] ??
            effectiveJson['objectKey'] ??
            (effectiveJson['s3Metadata'] is Map ? (effectiveJson['s3Metadata'] as Map)['s3Key'] : null))
        ?.toString()
        .trim();
    final storageProvider = (effectiveJson['storageProvider'] ??
            effectiveJson['storage_provider'] ??
            (s3Key != null && s3Key.isNotEmpty ? 's3' : null))
        ?.toString()
        .trim();

    // 2. Playback / Storage URL
    final rawUrl = (effectiveJson['url'] ??
            effectiveJson['secure_url'] ??
            effectiveJson['secureUrl'] ??
            effectiveJson['fileUrl'] ??
            effectiveJson['videoUrl'] ??
            effectiveJson['documentUrl'] ??
            effectiveJson['document_url'] ??
            effectiveJson['path'] ??
            effectiveJson['mediaUrlOrPath'] ??
            '')
        .toString()
        .trim();

    final resolvedUrl = DocumentViewerUtils.resolveUrl(rawUrl);

    // 3. Title / Original Filename
    String rawTitle = (effectiveJson['title'] ??
            effectiveJson['name'] ??
            effectiveJson['fileName'] ??
            effectiveJson['filename'] ??
            effectiveJson['originalName'] ??
            effectiveJson['originalname'] ??
            effectiveJson['videoName'] ??
            '')
        .toString()
        .trim();

    if (rawTitle.isEmpty) {
      if (s3Key != null && s3Key.isNotEmpty && s3Key.contains('/')) {
        final segment = s3Key.split('/').last.trim();
        if (segment.isNotEmpty) rawTitle = segment;
      } else if (resolvedUrl.isNotEmpty && resolvedUrl.contains('/')) {
        final segment = resolvedUrl.split('?').first.split('/').last.trim();
        if (segment.isNotEmpty) rawTitle = segment;
      }
      if (rawTitle.isEmpty) rawTitle = 'Video Part';
    }

    // 4. File Size (bytes)
    final rawSize = effectiveJson['size'] ??
        effectiveJson['fileSize'] ??
        effectiveJson['file_size'] ??
        effectiveJson['bytes'] ??
        effectiveJson['videoBytes'] ??
        effectiveJson['sizeInBytes'];
    final rawSizeMb = effectiveJson['fileSizeMb'] ?? effectiveJson['sizeInMb'];
    final parsedBytes = parseBytes(rawSize, rawSizeMb: rawSizeMb);

    // 5. Duration (seconds)
    final rawDuration = effectiveJson['duration'] ??
        effectiveJson['videoDuration'] ??
        effectiveJson['durationInSeconds'] ??
        effectiveJson['duration_in_seconds'] ??
        effectiveJson['durationSeconds'] ??
        effectiveJson['lengthInSeconds'];
    final parsedDurationSec = parseDuration(rawDuration);

    // 6. Subtitle cleanup (discard '0', '0.0', '0 MB')
    String? rawSubtitle = effectiveJson['subtitle']?.toString().trim();
    if (rawSubtitle == '0' || rawSubtitle == '0.0' || rawSubtitle == '0 MB' || rawSubtitle == '0.00 MB' || rawSubtitle?.isEmpty == true) {
      rawSubtitle = null;
    }

    // 7. Duration Text preservation
    String? durText = effectiveJson['durationText']?.toString().trim();
    if (durText == null || durText.isEmpty || durText == '0') {
      if (rawDuration is String && (rawDuration.contains(':') || rawDuration.contains('min'))) {
        durText = rawDuration.trim();
      }
    }

    return VideoPartModel(
      id: (effectiveJson['id'] ?? effectiveJson['_id'] ?? '').toString(),
      title: rawTitle,
      url: resolvedUrl.isNotEmpty ? resolvedUrl : (s3Key ?? ''),
      s3Key: (s3Key != null && s3Key.isNotEmpty) ? s3Key : null,
      storageProvider: (storageProvider != null && storageProvider.isNotEmpty) ? storageProvider : null,
      size: parsedBytes,
      durationInSeconds: parsedDurationSec,
      durationText: durText,
      subtitle: rawSubtitle,
      category: effectiveJson['category']?.toString().trim(),
      contentType: (effectiveJson['contentType'] ?? effectiveJson['mimetype'] ?? effectiveJson['mimeType'])?.toString().trim(),
      resourceType: (effectiveJson['resource_type'] ?? effectiveJson['resourceType'] ?? 'video').toString(),
      publicId: (effectiveJson['public_id'] ?? effectiveJson['publicId'] ?? '').toString(),
      fileName: (effectiveJson['fileName'] ?? effectiveJson['filename'] ?? rawTitle).toString().trim(),
      originalFileName: (effectiveJson['originalFileName'] ?? effectiveJson['originalname'] ?? effectiveJson['fileName'] ?? rawTitle).toString().trim(),
      uploadStatus: (effectiveJson['uploadStatus'] ?? effectiveJson['upload_status'])?.toString().trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      if (id.isNotEmpty) '_id': id,
      'title': title,
      'name': title,
      'url': url,
      'secure_url': url,
      if (s3Key != null && s3Key!.isNotEmpty) 's3Key': s3Key,
      if (storageProvider != null && storageProvider!.isNotEmpty) 'storageProvider': storageProvider,
      if (fileName != null && fileName!.isNotEmpty) 'fileName': fileName,
      if (originalFileName != null && originalFileName!.isNotEmpty) 'originalFileName': originalFileName,
      if (uploadStatus != null && uploadStatus!.isNotEmpty) 'uploadStatus': uploadStatus,
      if (size != null && size! > 0) 'size': size,
      if (size != null && size! > 0) 'fileSize': size,
      if (size != null && size! > 0) 'videoBytes': size,
      if (size != null && size! > 0) 'formattedSize': formattedSize,
      if (durationInSeconds != null && durationInSeconds! > 0) 'duration': durationInSeconds!.round(),
      if (durationInSeconds != null && durationInSeconds! > 0) 'videoDuration': durationInSeconds!.round(),
      if (formattedDuration != null) 'formattedDuration': formattedDuration,
      'subtitle': displaySubtitle,
      if (category != null && category!.isNotEmpty) 'category': category,
      if (contentType != null && contentType!.isNotEmpty) 'contentType': contentType,
      'resource_type': resourceType ?? 'video',
      if (publicId != null && publicId!.isNotEmpty) 'public_id': publicId,
    };
  }
}
