import '../utils/document_viewer_utils.dart';

class CourseModel {
  final String id;
  final String title;
  final String instructor;
  final String category;
  final double price;
  final String duration;
  final int students;
  final String status; // 'Published', 'Draft', 'Archived'
  final String description;
  final String image; // Icon or illustration code/identifier
  final String? _courseBanner;
  final Map<String, dynamic>? thumbnailMedia;
  final String? mongoId;
  final String? sourceCourseId;
  final String? clonedFromCourseId;
  final String? batchTag;
  final bool isDraft;
  final bool isActive;
  final DateTime? createdAt;

  Map<String, dynamic>? get bannerMedia => thumbnailMedia;

  String? get bannerUrl => courseBanner;
  String? get thumbnail => courseBanner;

  String? get courseBanner {
    // Prefer _courseBanner; fall back to image only when it looks like a file path/URL.
    final raw = _courseBanner?.trim().isNotEmpty == true
        ? _courseBanner
        : (image.contains('.') || image.contains('/') ? image : null);
    final b = raw?.trim();
    if (b == null || b.isEmpty) return null;
    // Pure icon-name keys (no extension, no slash) are not images.
    if (!b.contains('.') && !b.contains('/')) return null;
    // Already absolute — return as-is.
    if (b.startsWith('http://') ||
        b.startsWith('https://') ||
        b.startsWith('data:') ||
        b.startsWith('blob:')) {
      return b;
    }
    // Delegate all relative-path resolution to the canonical utility so there
    // is a single source of truth across the entire app.
    return DocumentViewerUtils.resolveUrl(b);
  }

  String? get effectiveSourceCourseId {
    final s = sourceCourseId?.trim();
    if (s != null && s.isNotEmpty) return s;
    final c = clonedFromCourseId?.trim();
    if (c != null && c.isNotEmpty) return c;
    return null;
  }

  String get courseId => id;
  bool get isPublished =>
      !isDraft && isActive && status.trim().toLowerCase() == 'published';

  const CourseModel({
    required this.id,
    required this.title,
    required this.instructor,
    this.category = '',
    required this.price,
    this.duration = '',
    required this.students,
    required this.status,
    required this.description,
    required this.image,
    String? courseBanner,
    Map<String, dynamic>? thumbnailMedia,
    Map<String, dynamic>? bannerMedia,
    this.mongoId,
    this.sourceCourseId,
    this.clonedFromCourseId,
    this.batchTag,
    this.isDraft = false,
    this.isActive = true,
    this.createdAt,
    // ignore: prefer_initializing_formals
  }) : _courseBanner = courseBanner,
       thumbnailMedia = thumbnailMedia ?? bannerMedia;

  CourseModel copyWith({
    String? id,
    String? title,
    String? instructor,
    String? category,
    double? price,
    String? duration,
    int? students,
    String? status,
    String? description,
    String? image,
    String? courseBanner,
    Map<String, dynamic>? thumbnailMedia,
    Map<String, dynamic>? bannerMedia,
    String? mongoId,
    String? sourceCourseId,
    String? clonedFromCourseId,
    String? batchTag,
    bool? isDraft,
    bool? isActive,
    DateTime? createdAt,
    bool clearBannerMedia = false,
  }) {
    return CourseModel(
      id: id ?? this.id,
      title: title ?? this.title,
      instructor: instructor ?? this.instructor,
      category: category ?? this.category,
      price: price ?? this.price,
      duration: duration ?? this.duration,
      students: students ?? this.students,
      status: status ?? this.status,
      description: description ?? this.description,
      image: image ?? this.image,
      courseBanner: courseBanner ?? _courseBanner,
      thumbnailMedia: clearBannerMedia
          ? null
          : (thumbnailMedia ?? bannerMedia ?? this.thumbnailMedia),
      mongoId: mongoId ?? this.mongoId,
      sourceCourseId: sourceCourseId ?? this.sourceCourseId,
      clonedFromCourseId: clonedFromCourseId ?? this.clonedFromCourseId,
      batchTag: batchTag ?? this.batchTag,
      isDraft: isDraft ?? this.isDraft,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (mongoId != null) '_id': mongoId,
      'courseId': id,
      'id': id,
      'courseTitle': title,
      'title': title,
      'instructor': instructor,
      'category': category,
      'price': price,
      'duration': duration,
      'students': students,
      'status': status,
      'description': description,
      'image': image,
      'courseBanner': courseBanner,
      'thumbnailMedia': thumbnailMedia,
      if (sourceCourseId != null) 'sourceCourseId': sourceCourseId,
      if (clonedFromCourseId != null) 'clonedFromCourseId': clonedFromCourseId,
      if (batchTag != null) 'batchTag': batchTag,
      'isDraft': isDraft,
      'isActive': isActive,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    // Safely extract banner URL — handle non-String values from backend gracefully.
    String? rawBanner;
    for (final key in const [
      'courseBanner',
      'banner',
      'bannerUrl',
      'course_banner',
      'thumbnail',
      'thumbnailUrl',
      'imageUrl',
      'image_url',
      'courseImage',
      'course_image',
      'coverImage',
      'cover_image',
      'fileUrl',
      'url',
      'secure_url',
      'secureUrl',
      'documentUrl',
      'path',
      'image', // last resort: some backends return URL in the image field
    ]) {
      final v = json[key];
      if (v is String && v.trim().isNotEmpty) {
        rawBanner = v.trim();
        break;
      }
    }

    int studentCount = 0;
    for (final key in const [
      'students',
      'studentsCount',
      'students_count',
      'studentCount',
      'student_count',
      'enrolledStudents',
      'enrolled_students',
      'enrollmentCount',
      'enrollment_count',
      'enrollments',
      'enrolledCount',
      'enrolled_count',
    ]) {
      final val = json[key];
      if (val is num) {
        studentCount = val.toInt();
        break;
      } else if (val is List) {
        studentCount = val.length;
        break;
      } else if (val is String) {
        final parsed = int.tryParse(val.trim());
        if (parsed != null) {
          studentCount = parsed;
          break;
        }
      }
    }

    String? extractRefId(dynamic raw) {
      if (raw == null) return null;
      if (raw is Map) {
        final v = (raw['_id'] ?? raw['id'] ?? raw['courseId'])?.toString().trim();
        return (v != null && v.isNotEmpty) ? v : null;
      }
      final v = raw.toString().trim();
      return v.isEmpty || v.toLowerCase() == 'null' ? null : v;
    }

    final rawStatus = (json['status'] ?? '').toString();
    final bool parsedIsDraft = json['isDraft'] == true ||
        json['is_draft'] == true ||
        rawStatus.trim().toLowerCase() == 'draft';
    final bool parsedIsActive =
        json['isActive'] != false && json['active'] != false;
    final DateTime? parsedCreatedAt = json['createdAt'] != null ||
            json['created_at'] != null
        ? DateTime.tryParse(
            (json['createdAt'] ?? json['created_at']).toString(),
          )
        : null;

    return CourseModel(
      id: (json['courseId'] ?? json['id'] ?? json['_id'] ?? '') as String,
      title:
          (json['courseTitle'] ?? json['title'] ?? json['name'] ?? '')
              as String,
      instructor: (json['instructor'] ?? '') as String,
      category: (json['category'] ?? '') as String,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      duration: (json['duration'] ?? '') as String,
      students: studentCount,
      status: rawStatus,
      description: (json['description'] ?? '') as String,
      image: (json['image'] ?? '') as String,
      courseBanner: rawBanner,
      thumbnailMedia: json['thumbnailMedia'] is Map
          ? Map<String, dynamic>.from(json['thumbnailMedia'] as Map)
          : json['bannerMedia'] is Map
          ? Map<String, dynamic>.from(json['bannerMedia'] as Map)
          : null,
      mongoId: extractRefId(json['_id']),
      sourceCourseId: extractRefId(
        json['sourceCourseId'] ?? json['source_course_id'],
      ),
      clonedFromCourseId: extractRefId(
        json['clonedFromCourseId'] ?? json['cloned_from_course_id'],
      ),
      batchTag: json['batchTag']?.toString().trim(),
      isDraft: parsedIsDraft,
      isActive: parsedIsActive,
      createdAt: parsedCreatedAt,
    );
  }
}
