import 'package:homeopathy/utils/media_duration_formatter.dart';

class LiveRecordModel {
  final String id;
  final String courseId;
  final String customCourseId;
  final String courseTitle;
  final String thumbnail;
  final String category;
  final String moduleId;
  final String moduleName;
  final String lessonId;
  final String lessonTitle;
  final String liveClassUrl;
  final String recordingFileUrl;
  /// AWS S3 object key (e.g. "videos/...mp4"). Non-empty for S3-stored recordings.
  final String s3Key;
  /// Storage provider: "s3", "cloudinary", or "" for legacy/unknown.
  final String storageProvider;
  final int duration;
  final double fileSizeMb;
  final String status;
  final DateTime? createdAt;

  const LiveRecordModel({
    required this.id,
    required this.courseId,
    this.customCourseId = '',
    required this.courseTitle,
    this.thumbnail = '',
    this.category = '',
    required this.moduleId,
    required this.moduleName,
    required this.lessonId,
    required this.lessonTitle,
    this.liveClassUrl = '',
    this.recordingFileUrl = '',
    this.s3Key = '',
    this.storageProvider = '',
    this.duration = 0,
    this.fileSizeMb = 0.0,
    this.status = 'Active',
    this.createdAt,
  });

  factory LiveRecordModel.fromJson(Map<String, dynamic> json) {
    // 1. Course Resolution
    String courseIdVal = '';
    String courseTitleVal = 'Unknown Course';
    String thumbnailVal = '';
    String categoryVal = '';

    if (json['course'] is Map) {
      final cMap = Map<String, dynamic>.from(json['course']);
      courseIdVal = cMap['_id']?.toString() ?? cMap['id']?.toString() ?? '';
      courseTitleVal = cMap['title']?.toString() ??
          cMap['courseTitle']?.toString() ??
          cMap['courseName']?.toString() ??
          'Unknown Course';
      thumbnailVal =
          cMap['thumbnail']?.toString() ?? cMap['image']?.toString() ?? '';
      categoryVal = cMap['category']?.toString() ?? '';
    } else if (json['courseId'] is Map) {
      final cMap = Map<String, dynamic>.from(json['courseId']);
      courseIdVal = cMap['_id']?.toString() ?? cMap['id']?.toString() ?? '';
      courseTitleVal = cMap['courseTitle']?.toString() ??
          cMap['courseName']?.toString() ??
          cMap['title']?.toString() ??
          'Unknown Course';
      thumbnailVal =
          cMap['thumbnail']?.toString() ?? cMap['image']?.toString() ?? '';
      categoryVal = cMap['category']?.toString() ?? '';
    } else {
      courseIdVal = json['courseId']?.toString() ?? '';
      courseTitleVal = json['courseTitle']?.toString() ??
          json['courseName']?.toString() ??
          'Unknown Course';
      thumbnailVal = json['thumbnail']?.toString() ?? '';
      categoryVal = json['category']?.toString() ?? '';
    }

    // 2. Module Resolution
    String moduleIdVal = '';
    String moduleNameVal = 'Unknown Module';
    if (json['module'] is Map) {
      final mMap = Map<String, dynamic>.from(json['module']);
      moduleIdVal = mMap['_id']?.toString() ?? mMap['id']?.toString() ?? '';
      moduleNameVal = mMap['moduleTitle']?.toString() ??
          mMap['moduleName']?.toString() ??
          mMap['name']?.toString() ??
          'Unknown Module';
    } else {
      moduleIdVal = json['moduleId']?.toString() ?? '';
      moduleNameVal = json['moduleName']?.toString() ??
          json['moduleTitle']?.toString() ??
          'Unknown Module';
    }

    // 3. Lesson Resolution
    String lessonIdVal = '';
    String lessonTitleVal = 'Unknown Lesson';
    String liveClassUrlVal = '';
    if (json['lesson'] is Map) {
      final lMap = Map<String, dynamic>.from(json['lesson']);
      lessonIdVal = lMap['_id']?.toString() ?? lMap['id']?.toString() ?? '';
      lessonTitleVal = lMap['lessonTitle']?.toString() ??
          lMap['title']?.toString() ??
          'Unknown Lesson';
      liveClassUrlVal = lMap['streamUrl']?.toString() ??
          lMap['meetingUrl']?.toString() ??
          lMap['liveClassUrl']?.toString() ??
          '';
    } else {
      lessonIdVal = json['lessonId']?.toString() ?? '';
      lessonTitleVal = json['lessonTitle']?.toString() ??
          json['title']?.toString() ??
          'Unknown Lesson';
      liveClassUrlVal = json['streamUrl']?.toString() ??
          json['liveClassUrl']?.toString() ??
          json['meetingUrl']?.toString() ??
          '';
    }

    // 4. Recording URL Resolution
    String recordingUrlVal = '';
    if (json['recording'] is Map) {
      final rMap = Map<String, dynamic>.from(json['recording']);
      recordingUrlVal = rMap['recordingFileUrl']?.toString() ??
          rMap['recordingUrl']?.toString() ??
          rMap['fileUrl']?.toString() ??
          rMap['url']?.toString() ??
          rMap['secure_url']?.toString() ??
          rMap['secureUrl']?.toString() ??
          rMap['documentUrl']?.toString() ??
          rMap['document_url']?.toString() ??
          rMap['videoUrl']?.toString() ??
          rMap['path']?.toString() ??
          '';
    } else {
      recordingUrlVal = json['recordingFileUrl']?.toString() ??
          json['recordingUrl']?.toString() ??
          json['fileUrl']?.toString() ??
          json['url']?.toString() ??
          json['secure_url']?.toString() ??
          json['secureUrl']?.toString() ??
          json['documentUrl']?.toString() ??
          json['document_url']?.toString() ??
          json['videoUrl']?.toString() ??
          json['path']?.toString() ??
          '';
    }

    // 5. Duration Resolution
    int durationVal = 0;
    final rawDur = json['duration'] ??
        json['videoDuration'] ??
        json['durationInSeconds'] ??
        json['duration_in_seconds'] ??
        json['durationSeconds'] ??
        json['durationText'] ??
        json['durationOrPages'];
    if (rawDur != null) {
      final parsed = MediaDurationFormatter.parseDuration(rawDur);
      if (parsed != null && parsed.inSeconds > 0) {
        durationVal = parsed.inSeconds;
      }
    }

    // 5b. File Size Resolution (in MB)
    double fileSizeMbVal = 0.0;
    if (json['fileSizeMb'] != null) {
      fileSizeMbVal = double.tryParse(json['fileSizeMb'].toString()) ?? 0.0;
    } else if (json['sizeInMb'] != null) {
      fileSizeMbVal = double.tryParse(json['sizeInMb'].toString()) ?? 0.0;
    } else if (json['fileSize'] != null) {
      final numVal = num.tryParse(json['fileSize'].toString()) ?? 0;
      if (numVal > 10000) {
        fileSizeMbVal = numVal / (1024 * 1024);
      } else {
        fileSizeMbVal = numVal.toDouble();
      }
    } else if (json['size'] != null) {
      final numVal = num.tryParse(json['size'].toString()) ?? 0;
      if (numVal > 10000) {
        fileSizeMbVal = numVal / (1024 * 1024);
      } else {
        fileSizeMbVal = numVal.toDouble();
      }
    }

    // 5c. S3 Key and Storage Provider
    final s3KeyVal = (json['s3Key'] ?? json['key'] ?? json['objectKey'])?.toString().trim() ?? '';
    final storageProviderVal = (json['storageProvider'] ?? json['storage_provider'])?.toString().trim() ?? '';

    // 6. CreatedAt Resolution
    DateTime? parsedDate;
    if (json['createdAt'] != null) {
      parsedDate = DateTime.tryParse(json['createdAt'].toString());
    }

    return LiveRecordModel(
      id: json['_id']?.toString() ??
          json['id']?.toString() ??
          json['recordingId']?.toString() ??
          '',
      courseId: courseIdVal,
      customCourseId: json['customCourseId']?.toString() ?? '',
      courseTitle: courseTitleVal,
      thumbnail: thumbnailVal,
      category: categoryVal,
      moduleId: moduleIdVal,
      moduleName: moduleNameVal,
      lessonId: lessonIdVal,
      lessonTitle: lessonTitleVal,
      liveClassUrl: liveClassUrlVal,
      recordingFileUrl: recordingUrlVal,
      s3Key: s3KeyVal,
      storageProvider: storageProviderVal,
      duration: durationVal,
      fileSizeMb: fileSizeMbVal,
      status: json['status']?.toString() ?? 'pending',
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'courseId': courseId,
      'customCourseId': customCourseId,
      'courseTitle': courseTitle,
      'courseName': courseTitle,
      'thumbnail': thumbnail,
      'category': category,
      'moduleId': moduleId,
      'moduleName': moduleName,
      'lessonId': lessonId,
      'lessonTitle': lessonTitle,
      'liveClassUrl': liveClassUrl,
      'streamUrl': liveClassUrl,
      'recordingFileUrl': recordingFileUrl,
      'recordingUrl': recordingFileUrl,
      if (s3Key.isNotEmpty) 's3Key': s3Key,
      if (s3Key.isNotEmpty) 'key': s3Key,
      if (storageProvider.isNotEmpty) 'storageProvider': storageProvider,
      'duration': duration,
      'fileSizeMb': fileSizeMb,
      'fileSize': fileSizeMb > 0 ? (fileSizeMb * 1024 * 1024).round() : 0,
      'status': status,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  LiveRecordModel copyWith({
    String? id,
    String? courseId,
    String? customCourseId,
    String? courseTitle,
    String? thumbnail,
    String? category,
    String? moduleId,
    String? moduleName,
    String? lessonId,
    String? lessonTitle,
    String? liveClassUrl,
    String? recordingFileUrl,
    String? s3Key,
    String? storageProvider,
    int? duration,
    double? fileSizeMb,
    String? status,
    DateTime? createdAt,
  }) {
    return LiveRecordModel(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      customCourseId: customCourseId ?? this.customCourseId,
      courseTitle: courseTitle ?? this.courseTitle,
      thumbnail: thumbnail ?? this.thumbnail,
      category: category ?? this.category,
      moduleId: moduleId ?? this.moduleId,
      moduleName: moduleName ?? this.moduleName,
      lessonId: lessonId ?? this.lessonId,
      lessonTitle: lessonTitle ?? this.lessonTitle,
      liveClassUrl: liveClassUrl ?? this.liveClassUrl,
      recordingFileUrl: recordingFileUrl ?? this.recordingFileUrl,
      s3Key: s3Key ?? this.s3Key,
      storageProvider: storageProvider ?? this.storageProvider,
      duration: duration ?? this.duration,
      fileSizeMb: fileSizeMb ?? this.fileSizeMb,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// True when this recording has a stored video file — either an S3-backed
  /// recording (s3Key present) or a legacy Cloudinary URL, or any valid HTTP URL.
  bool get hasRecording {
    // S3 recording: s3Key is the authoritative signal
    if (s3Key.isNotEmpty) return true;
    // Fallback: check if recordingFileUrl is a valid URL (Cloudinary legacy, etc.)
    final trimmed = recordingFileUrl.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// True when the recording is stored in S3 (private, needs signed URL access).
  bool get isS3Recording => s3Key.isNotEmpty || storageProvider == 's3';
  bool get hasLiveUrl => liveClassUrl.trim().isNotEmpty;

  String get formattedDuration {
    if (duration <= 0) return 'N/A';
    if (duration < 60) return '$duration sec';
    final mins = duration ~/ 60;
    final secs = duration % 60;
    if (secs == 0) return '$mins min';
    return '${mins}m ${secs}s';
  }

  String get formattedDurationClock {
    if (duration <= 0) return '';
    final hours = duration ~/ 3600;
    final mins = (duration % 3600) ~/ 60;
    final secs = duration % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String get formattedDurationMMSS => formattedDurationClock;

  String get formattedFileSize {
    if (fileSizeMb > 0) {
      return '${fileSizeMb.toStringAsFixed(2)} MB';
    }
    return 'Size unavailable';
  }

  String get formattedDate {
    if (createdAt == null) return '';
    final d = createdAt!;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
