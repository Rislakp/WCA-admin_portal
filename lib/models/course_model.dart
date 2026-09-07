import '../core/constants/api_constants.dart';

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

  String? get courseBanner {
    final b = _courseBanner?.trim();
    if (b == null || b.isEmpty) return null;
    if (b.startsWith('http://') || b.startsWith('https://') || b.startsWith('data:') || b.startsWith('blob:')) {
      return b;
    }
    // If it's an icon name key (e.g. 'menu_book', 'school', 'auto_stories') without extension or slashes, return null
    if (!b.contains('.') && !b.contains('/')) {
      return null;
    }
    final baseUrl = ApiConstants.baseUrl.replaceAll('/api', '');
    if (b.startsWith('/')) {
      return '$baseUrl$b';
    }
    if (b.startsWith('uploads/')) {
      return '$baseUrl/$b';
    }
    return '$baseUrl/uploads/$b';
  }

  String get courseId => id;

  const CourseModel({
    required this.id,
    required this.title,
    required this.instructor,
    this.category = '',
    required this.price,
    this.duration = '~10 Months',
    required this.students,
    required this.status,
    required this.description,
    required this.image,
    String? courseBanner,
  }) : _courseBanner = courseBanner;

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
    );
  }

  Map<String, dynamic> toJson() {
    return {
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
      'banner': courseBanner,
    };
  }

  factory CourseModel.fromJson(Map<String, dynamic> json) {
    final rawBanner = (json['courseBanner'] ??
        json['banner'] ??
        json['bannerUrl'] ??
        json['course_banner'] ??
        json['thumbnail'] ??
        json['thumbnailUrl'] ??
        json['imageUrl'] ??
        json['image_url'] ??
        json['courseImage'] ??
        json['course_image'] ??
        json['coverImage'] ??
        json['cover_image']) as String?;

    return CourseModel(
      id: (json['courseId'] ?? json['id'] ?? json['_id'] ?? '') as String,
      title: (json['courseTitle'] ?? json['title'] ?? json['name'] ?? '') as String,
      instructor: (json['instructor'] ?? 'Dr. Renu Sharma') as String,
      category: (json['category'] ?? 'PG Entrance') as String,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      duration: (json['duration'] ?? '~10 Months') as String,
      students: (json['students'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'Published') as String,
      description: (json['description'] ?? '') as String,
      image: (json['image'] ?? 'menu_book') as String,
      courseBanner: rawBanner,
    );
  }
}

