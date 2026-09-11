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
  final int duration;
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
    this.duration = 0,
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
          'Unknown Course';
      thumbnailVal =
          cMap['thumbnail']?.toString() ?? cMap['image']?.toString() ?? '';
      categoryVal = cMap['category']?.toString() ?? '';
    } else if (json['courseId'] is Map) {
      final cMap = Map<String, dynamic>.from(json['courseId']);
      courseIdVal = cMap['_id']?.toString() ?? cMap['id']?.toString() ?? '';
      courseTitleVal = cMap['courseTitle']?.toString() ??
          cMap['title']?.toString() ??
          'Unknown Course';
      thumbnailVal =
          cMap['thumbnail']?.toString() ?? cMap['image']?.toString() ?? '';
      categoryVal = cMap['category']?.toString() ?? '';
    } else {
      courseIdVal = json['courseId']?.toString() ?? '';
      courseTitleVal = json['courseTitle']?.toString() ?? 'Unknown Course';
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
      liveClassUrlVal = lMap['meetingUrl']?.toString() ??
          lMap['liveClassUrl']?.toString() ??
          '';
    } else {
      lessonIdVal = json['lessonId']?.toString() ?? '';
      lessonTitleVal = json['lessonTitle']?.toString() ?? 'Unknown Lesson';
      liveClassUrlVal = json['liveClassUrl']?.toString() ??
          json['meetingUrl']?.toString() ??
          '';
    }

    // 4. Recording URL Resolution
    String recordingUrlVal = '';
    if (json['recording'] is Map) {
      final rMap = Map<String, dynamic>.from(json['recording']);
      recordingUrlVal = rMap['recordingFileUrl']?.toString() ??
          rMap['url']?.toString() ??
          rMap['recordingUrl']?.toString() ??
          '';
    } else {
      recordingUrlVal = json['recordingFileUrl']?.toString() ??
          json['recordingUrl']?.toString() ??
          json['url']?.toString() ??
          '';
    }

    // 5. Duration Resolution
    int durationVal = 0;
    if (json['duration'] != null) {
      durationVal = num.tryParse(json['duration'].toString())?.toInt() ?? 0;
    }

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
      duration: durationVal,
      status: json['status']?.toString() ?? 'Active',
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'courseId': courseId,
      'customCourseId': customCourseId,
      'courseTitle': courseTitle,
      'thumbnail': thumbnail,
      'category': category,
      'moduleId': moduleId,
      'moduleName': moduleName,
      'lessonId': lessonId,
      'lessonTitle': lessonTitle,
      'liveClassUrl': liveClassUrl,
      'recordingFileUrl': recordingFileUrl,
      'duration': duration,
      'status': status,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  bool get hasRecording => recordingFileUrl.trim().isNotEmpty;
  bool get hasLiveUrl => liveClassUrl.trim().isNotEmpty;

  String get formattedDuration {
    if (duration <= 0) return 'N/A';
    if (duration < 60) return '$duration sec';
    final mins = duration ~/ 60;
    final secs = duration % 60;
    if (secs == 0) return '$mins min';
    return '${mins}m ${secs}s';
  }

  String get formattedDate {
    if (createdAt == null) return '';
    final d = createdAt!;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
