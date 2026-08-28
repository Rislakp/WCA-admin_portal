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

  String get courseId => id;

  const CourseModel({
    required this.id,
    required this.title,
    required this.instructor,
    required this.category,
    required this.price,
    this.duration = '~10 Months',
    required this.students,
    required this.status,
    required this.description,
    required this.image,
  });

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
    };
  }

  factory CourseModel.fromJson(Map<String, dynamic> json) {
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
    );
  }
}
