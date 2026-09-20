import 'package:flutter/foundation.dart';
import '../utils/document_viewer_utils.dart';

/// Generates a Cloudinary video thumbnail URL from a Cloudinary videoUrl.
///
/// Example:
/// Input:  https://res.cloudinary.com/vadgpisw/video/upload/v1789644455/homeopathy-media/videos/video1-1789644453280-766590.mp4
/// Output: https://res.cloudinary.com/vadgpisw/video/upload/so_0/homeopathy-media/videos/video1-1789644453280-766590.jpg
String? generateCloudinaryThumbnail(String videoUrl) {
  final clean = videoUrl.trim();
  if (clean.isEmpty) return null;

  String normalized = clean;
  if (normalized.startsWith('//')) {
    normalized = 'https:$normalized';
  } else if (!normalized.startsWith('http://') && !normalized.startsWith('https://')) {
    if (normalized.contains('res.cloudinary.com')) {
      normalized = 'https://$normalized';
    } else {
      return null;
    }
  }

  // Must be a Cloudinary URL and contain /video/upload
  if (!normalized.contains('res.cloudinary.com') || !normalized.contains('/video/upload')) {
    return null;
  }

  try {
    final uploadMatch = RegExp(r'^(https?:\/\/res\.cloudinary\.com\/[^\/]+\/video\/upload\/)(.*)$').firstMatch(normalized);
    if (uploadMatch == null) {
      return null;
    }

    final prefix = uploadMatch.group(1)!;
    var rest = uploadMatch.group(2)!;
    if (rest.isEmpty) return null;

    // Remove query params or fragments if any
    final queryIndex = rest.indexOf('?');
    if (queryIndex != -1) {
      rest = rest.substring(0, queryIndex);
    }

    // Remove version prefix if present (e.g. v1789644455/)
    rest = rest.replaceFirst(RegExp(r'^v\d+\/'), '');

    // Remove video extension (.mp4, .mov, .avi, etc.)
    rest = rest.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');

    if (rest.isEmpty) return null;

    if (rest.startsWith('so_')) {
      return '$prefix$rest.jpg';
    }

    return '${prefix}so_0/$rest.jpg';
  } catch (e) {
    debugPrint('[DemoThumbnail] Error generating Cloudinary thumbnail: $e');
    return null;
  }
}

/// Model representing a Demo Video associated with a specific course.
class DemoVideo {
  final String id;
  final String title;
  final String description;
  final String videoUrl;
  final String? thumbnailUrl;
  final String? thumbnail;
  final String? duration;
  final String courseId;
  final String? courseRef;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  DemoVideo({
    required this.id,
    required this.title,
    required this.description,
    required this.videoUrl,
    this.thumbnailUrl,
    this.thumbnail,
    this.duration,
    required this.courseId,
    this.courseRef,
    this.createdAt,
    this.updatedAt,
  });

  /// Factory constructor to parse DemoVideo from API JSON response.
  factory DemoVideo.fromJson(Map<String, dynamic> json) {
    final rawThumbUrl = json['thumbnailUrl']?.toString().trim();
    final rawThumb = json['thumbnail']?.toString().trim();
    final rawCover = json['coverImage']?.toString().trim();
    final rawPoster = json['posterUrl']?.toString().trim();

    final String? resolvedThumbnailUrl = (rawThumbUrl != null && rawThumbUrl.isNotEmpty)
        ? rawThumbUrl
        : (rawCover != null && rawCover.isNotEmpty ? rawCover : (rawPoster != null && rawPoster.isNotEmpty ? rawPoster : null));

    final String? resolvedThumbnail = (rawThumb != null && rawThumb.isNotEmpty)
        ? rawThumb
        : null;

    DateTime? parsedCreatedAt;
    if (json['createdAt'] != null) {
      try {
        parsedCreatedAt = DateTime.parse(json['createdAt'].toString());
      } catch (_) {}
    }

    DateTime? parsedUpdatedAt;
    if (json['updatedAt'] != null) {
      try {
        parsedUpdatedAt = DateTime.parse(json['updatedAt'].toString());
      } catch (_) {}
    }

    return DemoVideo(
      id: (json['_id'] ?? json['id'] ?? json['demoVideoId'] ?? '').toString().trim(),
      title: (json['title'] ??
              json['videoTitle'] ??
              json['name'] ??
              'Demo Video')
          .toString().trim(),
      description: (json['description'] ??
              json['videoDescription'] ??
              '')
          .toString().trim(),
      videoUrl: (json['videoUrl'] ??
              json['fileUrl'] ??
              json['url'] ??
              json['secure_url'] ??
              json['secureUrl'] ??
              json['documentUrl'] ??
              json['document_url'] ??
              json['mediaUrl'] ??
              json['fileOrLink'] ??
              json['path'] ??
              '')
          .toString().trim(),
      thumbnailUrl: resolvedThumbnailUrl,
      thumbnail: resolvedThumbnail,
      duration: (json['duration'] ??
              json['videoDuration'] ??
              '')
          .toString().trim(),
      courseId: (json['courseId'] ??
              json['course'] ??
              json['course_id'] ??
              '')
          .toString().trim(),
      courseRef: json['courseRef']?.toString().trim() ?? json['course_ref']?.toString().trim(),
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
    );
  }

  /// Effective thumbnail URL applying priority:
  /// 1. thumbnailUrl
  /// 2. thumbnail
  /// 3. generated Cloudinary thumbnail from videoUrl
  /// 4. null (placeholder fallback)
  String? get effectiveThumbnailUrl {
    final t1 = thumbnailUrl?.trim();
    if (t1 != null && t1.isNotEmpty) {
      return DocumentViewerUtils.resolveUrl(t1);
    }

    final t2 = thumbnail?.trim();
    if (t2 != null && t2.isNotEmpty) {
      return DocumentViewerUtils.resolveUrl(t2);
    }

    final generated = generateCloudinaryThumbnail(videoUrl);
    if (generated != null && generated.isNotEmpty) {
      return DocumentViewerUtils.resolveUrl(generated);
    }

    return null;
  }

  /// Resolved video URL.
  String get resolvedVideoUrl {
    if (videoUrl.isEmpty) return '';
    return DocumentViewerUtils.resolveUrl(videoUrl);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      '_id': id,
      'title': title,
      'description': description,
      'videoUrl': videoUrl,
      if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty) 'thumbnailUrl': thumbnailUrl,
      if (thumbnail != null && thumbnail!.isNotEmpty) 'thumbnail': thumbnail,
      if (duration != null && duration!.isNotEmpty) 'duration': duration,
      'courseId': courseId,
      if (courseRef != null && courseRef!.isNotEmpty) 'courseRef': courseRef,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    };
  }

  DemoVideo copyWith({
    String? id,
    String? title,
    String? description,
    String? videoUrl,
    String? thumbnailUrl,
    String? thumbnail,
    String? duration,
    String? courseId,
    String? courseRef,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DemoVideo(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      videoUrl: videoUrl ?? this.videoUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      thumbnail: thumbnail ?? this.thumbnail,
      duration: duration ?? this.duration,
      courseId: courseId ?? this.courseId,
      courseRef: courseRef ?? this.courseRef,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
