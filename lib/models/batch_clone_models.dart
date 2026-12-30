import 'package:intl/intl.dart';

/// Formats a local/IST [DateTime] into a naive IST ISO-8601 string (`yyyy-MM-ddTHH:mm:ss`)
/// without a trailing UTC `Z` suffix as expected by the drip schedule APIs.
String formatNaiveIstDateTime(DateTime dt) =>
    DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(dt);

/// Parses a backend IST/ISO timestamp into a [DateTime] without shifting naive IST strings.
DateTime? parseIstDateTime(dynamic raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  final parsed = DateTime.tryParse(s);
  if (parsed == null) return null;
  if (s.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(s)) {
    // Convert explicit UTC/offset timestamps into IST (UTC+05:30) wall-clock fields.
    final utc = parsed.toUtc();
    return utc.add(const Duration(hours: 5, minutes: 30));
  }
  return parsed;
}

/// Typed response for `PATCH /api/admin/courses/:courseId/modules/:moduleId/access`.
class ModuleAccessUpdateResponse {
  final String courseId;
  final String moduleId;
  final String accessState;
  final DateTime? unlockAt;
  final bool isLocked;
  final String? message;

  const ModuleAccessUpdateResponse({
    required this.courseId,
    required this.moduleId,
    required this.accessState,
    this.unlockAt,
    required this.isLocked,
    this.message,
  });

  factory ModuleAccessUpdateResponse.fromJson(
    Map<String, dynamic> json, {
    required String fallbackCourseId,
    required String fallbackModuleId,
  }) {
    final Map<String, dynamic> payload = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : (json['module'] is Map
            ? Map<String, dynamic>.from(json['module'] as Map)
            : json);

    final String accessState =
        (payload['accessState'] ?? payload['defaultAccessState'] ?? 'unlocked')
            .toString()
            .trim()
            .toLowerCase();

    return ModuleAccessUpdateResponse(
      courseId: (payload['courseId'] ?? fallbackCourseId).toString().trim(),
      moduleId:
          (payload['moduleId'] ?? payload['_id'] ?? payload['id'] ?? fallbackModuleId)
              .toString()
              .trim(),
      accessState: accessState,
      unlockAt: parseIstDateTime(payload['unlockAt'] ?? payload['defaultUnlockAt']),
      isLocked: payload['isLocked'] == true || accessState == 'locked',
      message: (payload['message'] ?? json['message'])?.toString().trim(),
    );
  }
}

/// Typed response for
/// `PATCH /api/admin/courses/:courseId/modules/:moduleId/lessons/:lessonId/access`.
class LessonAccessUpdateResponse {
  final String courseId;
  final String moduleId;
  final String lessonId;
  final String accessState;
  final DateTime? unlockAt;
  final bool isLocked;
  final String? message;

  const LessonAccessUpdateResponse({
    required this.courseId,
    required this.moduleId,
    required this.lessonId,
    required this.accessState,
    this.unlockAt,
    required this.isLocked,
    this.message,
  });

  factory LessonAccessUpdateResponse.fromJson(
    Map<String, dynamic> json, {
    required String fallbackCourseId,
    required String fallbackModuleId,
    required String fallbackLessonId,
    String? fallbackAccessState,
  }) {
    final Map<String, dynamic> payload = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : (json['lesson'] is Map
            ? Map<String, dynamic>.from(json['lesson'] as Map)
            : json);

    String rawAccess =
        (payload['accessState'] ?? payload['defaultAccessState'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

    final bool hasExplicitIsLocked = payload.containsKey('isLocked');
    final bool explicitLocked = payload['isLocked'] == true;

    if (rawAccess != 'unlocked' &&
        rawAccess != 'locked' &&
        rawAccess != 'scheduled') {
      if (hasExplicitIsLocked) {
        rawAccess = explicitLocked ? 'locked' : 'unlocked';
      } else if (fallbackAccessState != null &&
          fallbackAccessState.isNotEmpty) {
        rawAccess = fallbackAccessState;
      } else {
        rawAccess = 'unlocked';
      }
    }

    final DateTime? parsedUnlockAt = parseIstDateTime(
      payload['unlockAt'] ?? payload['defaultUnlockAt'],
    );
    final bool isLocked =
        hasExplicitIsLocked ? explicitLocked : (rawAccess == 'locked');

    return LessonAccessUpdateResponse(
      courseId: (payload['courseId'] ?? fallbackCourseId).toString().trim(),
      moduleId: (payload['moduleId'] ?? fallbackModuleId).toString().trim(),
      lessonId: (payload['lessonId'] ??
              payload['_id'] ??
              payload['id'] ??
              fallbackLessonId)
          .toString()
          .trim(),
      accessState: rawAccess,
      unlockAt: rawAccess == 'scheduled' ? parsedUnlockAt : null,
      isLocked: isLocked,
      message: (payload['message'] ?? json['message'])?.toString().trim(),
    );
  }
}
