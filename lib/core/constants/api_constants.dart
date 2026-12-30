/// API Endpoint Constants for Homeopathy Application
class ApiConstants {
  /// Toggle between Local Development server and Production server.
  /// Set [isLocalDev] to `true` for local development (http://localhost:5000/api)
  /// or `false` for Production (https://homeopathybackend-1.onrender.com/api).
  static bool isLocalDev = false;

  static const String localBaseUrl = 'http://localhost:5000/api';
  static const String prodBaseUrl = 'https://api.whitecoat.academy/api';

  static String? _overrideBaseUrl;

  /// Dynamic runtime override for custom or local backend server.
  static void setBaseUrl(String? customUrl) {
    _overrideBaseUrl = customUrl;
  }

  /// Reset to standard environment configuration.
  static void resetBaseUrl() {
    _overrideBaseUrl = null;
  }

  /// Returns the active base URL depending on [setBaseUrl] override or [isLocalDev] flag.
  static String get baseUrl =>
      _overrideBaseUrl ?? (isLocalDev ? localBaseUrl : prodBaseUrl);
  static String get _apiBaseUrl =>
      '$baseUrl${baseUrl.endsWith('/api') ? '' : '/api'}';

  /// Auth Endpoints
  static String get login => '$baseUrl/auth/login';
  static String get studentLogin => '$baseUrl/auth/student/login';
  static String get adminLogin => '$baseUrl/admin/auth/login';
  static String get adminDashboardStats => '$_apiBaseUrl/admin/dashboard-stats';
  static String get adminActivities => '$_apiBaseUrl/admin/activities';
  static String get adminHistory => '$_apiBaseUrl/admin/history';
  static String get register => '$baseUrl/auth/register';
  static String get me => '$baseUrl/auth/me';

  /// Admin User Role Management Endpoint
  static String userRoleUpdate(String userId) =>
      '$baseUrl/v1/admin/users/$userId/role';

  /// S3 Media and Upload Endpoints (routed via /api/s3-upload)
  static String get s3MediaAccessUrl =>
      '$_apiBaseUrl/s3-upload/media/access-url';
  static String get s3Presign => '$_apiBaseUrl/s3-upload/objects/presign';
  static String get s3Complete => '$_apiBaseUrl/s3-upload/objects/complete';
  static String get s3MultipartInitiate =>
      '$_apiBaseUrl/s3-upload/multipart/initiate';
  static String get s3MultipartPartUrl =>
      '$_apiBaseUrl/s3-upload/multipart/part-url';
  static String get s3MultipartComplete =>
      '$_apiBaseUrl/s3-upload/multipart/complete';
  static String get s3MultipartAbort =>
      '$_apiBaseUrl/s3-upload/multipart/abort';

  /// Feature Endpoints
  static String get uploadVideoSignature => '$baseUrl/upload/video/signature';
  static String get courses => '$baseUrl/courses';
  static String cloneAdminCourse(String sourceCourseId) =>
      '$_apiBaseUrl/admin/courses/${Uri.encodeComponent(sourceCourseId.trim())}/clone';
  static String modules(String courseId) =>
      '$_apiBaseUrl/courses/${courseId.trim()}/modules';
  static String modulesForCourses(List<String> courseIds) => Uri.parse(
    '$_apiBaseUrl/courses/modules',
  ).replace(queryParameters: {'courseIds': courseIds.join(',')}).toString();
  static String moduleById(String courseId, String moduleId) =>
      '$_apiBaseUrl/courses/${courseId.trim()}/modules/${moduleId.trim()}';
  static String lessons(String courseId, String moduleId) =>
      '$_apiBaseUrl/courses/${courseId.trim()}/modules/${moduleId.trim()}/lessons';
  static String lessonById(String courseId, String moduleId, String lessonId) =>
      '$_apiBaseUrl/courses/${courseId.trim()}/modules/${moduleId.trim()}/lessons/${lessonId.trim()}';

  /// Live Recordings
  static String get liveRecordings => '$baseUrl/recordings';
  static String get liveRecords => '$baseUrl/live-records';
  static String recordings(String courseId, String moduleId, String lessonId) =>
      '$_apiBaseUrl/courses/${courseId.trim()}/modules/${moduleId.trim()}/lessons/${lessonId.trim()}/recordings';
  static String recordingById(String id) => '$baseUrl/recordings/${id.trim()}';
  static String recordingStatus(String id) =>
      '$baseUrl/recordings/${id.trim()}/status';
  static String recordingUpload(String id) =>
      '$baseUrl/recordings/${id.trim()}/upload';

  static String get subscriptions => '$baseUrl/subscriptions';
  static String subscriptionById(String id) => '$baseUrl/subscriptions/$id';
  static String get adminNotifications => '$baseUrl/admin/notifications';
  static String adminNotificationRead(String id) =>
      '$baseUrl/admin/notifications/${id.trim()}/read';
  static String get adminNotificationsReadAll =>
      '$baseUrl/admin/notifications/read-all';
  static String sendSubscriptionReminder(String studentId) =>
      '$baseUrl/admin/subscriptions/${studentId.trim()}/send-reminder';
  static String renewStudentSubscription(String studentId) =>
      '$baseUrl/students/${studentId.trim()}/subscription/renew';

  static String get extractMcqs => '$baseUrl/exams/extract-mcqs';
  static String extractJobStatus(String jobId) =>
      '$_apiBaseUrl/exams/extract-jobs/${jobId.trim()}';
  static String get grandMock => '$baseUrl/exams/grand-mock';
  static String get exams => '$baseUrl/exams';
  static String adminExamResults(String examId) =>
      '$_apiBaseUrl/v1/admin/exams/${examId.trim()}/results';
  static String adminExamResultsAlt(String examId) =>
      '$_apiBaseUrl/admin/exams/${examId.trim()}/results';
  static String get testQuestions => '$baseUrl/test-questions';
  static String get studentResults => '$baseUrl/student/results';
  static String get studentExams => '$baseUrl/student/exams';
  static String get demoVideos => '$baseUrl/v1/demo-videos';
  static String demoVideosForCourse(String courseId) =>
      '$baseUrl/v1/demo-videos?courseId=${Uri.encodeComponent(courseId.trim())}';
  static String courseDemoVideos(String courseId) =>
      '$baseUrl/v1/courses/${courseId.trim()}/demo-videos';
  static String courseDemoVideosAlt(String courseId) =>
      '$baseUrl/courses/${courseId.trim()}/demo-videos';
  static String demoVideoById(String id) =>
      '$baseUrl/v1/demo-videos/${id.trim()}';

  /// Student Endpoints
  static String get adminStudents =>
      '$baseUrl${baseUrl.endsWith('/api') ? '' : '/api'}/admin/students';
  static String get students => '$baseUrl/v1/students';
  static String studentById(String id) => '$baseUrl/v1/students/$id';
  static String adminStudentById(String id) =>
      '$_apiBaseUrl/admin/students/$id';
  static String adminStudentResults(String id) =>
      '$_apiBaseUrl/admin/students/${id.trim()}/results';
  static String adminStudentAvatar(String id) =>
      '$_apiBaseUrl/admin/students/${id.trim()}/avatar';
  static String adminStudentApprove(String id) =>
      '$_apiBaseUrl/admin/students/${id.trim()}/approve';
  static String adminStudentReject(String id) =>
      '$_apiBaseUrl/admin/students/${id.trim()}/reject';
  static String get adminQueryStudents => '$_apiBaseUrl/admin/queries/students';
  static String get adminStudentsExport => '$_apiBaseUrl/admin/students/export';

  /// Unani Exam Endpoints
  static String get unaniExams => '$baseUrl/unani-exams';
  static String unaniExamById(String id) => '$baseUrl/unani-exams/${id.trim()}';
  static String get unaniExamHistory => '$baseUrl/unani-exams/history';
  static String unaniExamHistoryById(String id) =>
      '$baseUrl/unani-exams/history/${id.trim()}';
  static String unaniExamRank(String examId) =>
      '$baseUrl/unani-exams/${examId.trim()}/rank';
  static String unaniExamRankImage(String examId) =>
      '$baseUrl/unani-exams/${examId.trim()}/rank-image';
  static String get uploadQuestionImage => '$baseUrl/upload/question-image';
  static String get uploadGenericImage => '$baseUrl/upload';
  static String unaniExamQuestions(String examId) =>
      '$baseUrl/unani-exams/${examId.trim()}/questions';
  static String unaniExamBulkQuestions(String examId) =>
      '$baseUrl/unani-exams/${examId.trim()}/questions/bulk';
  static String unaniExamQuestionById(String examId, String questionId) =>
      '$baseUrl/unani-exams/${examId.trim()}/questions/${questionId.trim()}';
  static String unaniExamStart(String id) =>
      '$baseUrl/unani-exams/${id.trim()}/start';

  /// Unani Independent Rank Holder Endpoints
  static String get adminUnaniRanks => '$baseUrl/admin/unani/ranks';
  static String adminUnaniRankById(String id) =>
      '$baseUrl/admin/unani/ranks/${id.trim()}';
  static String adminUnaniRankStatus(String id) =>
      '$baseUrl/admin/unani/ranks/${id.trim()}/status';
  static String get publicUnaniRanks => '$baseUrl/unani/ranks';

  /// Unani Review Endpoints
  static String get unaniReviews => '$baseUrl/unani/reviews';
  static String get adminUnaniReviews => '$baseUrl/admin/unani/reviews';
  static String adminUnaniReviewById(String id) =>
      '$baseUrl/admin/unani/reviews/${id.trim()}';
  static String adminUnaniReviewStatus(String id) =>
      '$baseUrl/admin/unani/reviews/${id.trim()}/status';

  /// Course Publish & Module/Lesson Access / Drip Schedule Endpoints
  /// (All `/api/admin/...` routes also support `/api/v1/admin/...` aliases)
  static String adminCoursePublish(String courseId) =>
      '$_apiBaseUrl/admin/courses/${Uri.encodeComponent(courseId.trim())}/publish';
  static String adminModuleAccess(String courseId, String moduleId) =>
      '$_apiBaseUrl/admin/courses/${Uri.encodeComponent(courseId.trim())}/modules/${Uri.encodeComponent(moduleId.trim())}/access';
  static String adminLessonAccess(
    String courseId,
    String moduleId,
    String lessonId,
  ) =>
      '$_apiBaseUrl/admin/courses/${Uri.encodeComponent(courseId.trim())}/modules/${Uri.encodeComponent(moduleId.trim())}/lessons/${Uri.encodeComponent(lessonId.trim())}/access';

  /// Student Subscription Sync & Renewal Endpoints
  static String studentSubscription(String studentId) =>
      '$_apiBaseUrl/students/${Uri.encodeComponent(studentId.trim())}/subscription';
  static String studentSubscriptionRenew(String studentId) =>
      '$_apiBaseUrl/students/${Uri.encodeComponent(studentId.trim())}/subscription/renew';
  static String studentSubscriptionHistory(String studentId) =>
      '$_apiBaseUrl/students/${Uri.encodeComponent(studentId.trim())}/subscription/history';

  /// Admin Subscription Notification Endpoints
  static String get adminNotifications => '$_apiBaseUrl/admin/notifications';
  static String adminNotificationRead(String notificationId) =>
      '$_apiBaseUrl/admin/notifications/${Uri.encodeComponent(notificationId.trim())}/read';
  static String get adminNotificationsReadAll =>
      '$_apiBaseUrl/admin/notifications/read-all';
  static String adminSubscriptionSendReminder(String studentId) =>
      '$_apiBaseUrl/admin/subscriptions/${Uri.encodeComponent(studentId.trim())}/send-reminder';
}
