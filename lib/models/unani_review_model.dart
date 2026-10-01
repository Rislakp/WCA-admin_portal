class UnaniReview {
  final String id;
  final String name;
  final String subtitle;
  final String review;
  final double rating;
  final String? profileImage;
  final int displayOrder;
  final bool isActive;
  final String courseId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UnaniReview({
    required this.id,
    required this.name,
    this.subtitle = '',
    required this.review,
    this.rating = 5.0,
    this.profileImage,
    this.displayOrder = 0,
    this.isActive = true,
    this.courseId = '',
    this.createdAt,
    this.updatedAt,
  });

  factory UnaniReview.fromJson(Map<String, dynamic> json) {
    final rawId = json['_id'] ?? json['id'] ?? '';
    final rawName = json['name'] ?? json['studentName'] ?? '';
    final rawSubtitle = json['subtitle'] ?? json['designation'] ?? json['studentSubtitle'] ?? '';
    final rawReview = json['review'] ?? json['text'] ?? json['reviewText'] ?? json['content'] ?? '';
    
    double parsedRating = 5.0;
    if (json['rating'] != null) {
      if (json['rating'] is num) {
        parsedRating = (json['rating'] as num).toDouble();
      } else {
        parsedRating = double.tryParse(json['rating'].toString()) ?? 5.0;
      }
    }

    int parsedDisplayOrder = 0;
    if (json['displayOrder'] != null) {
      if (json['displayOrder'] is num) {
        parsedDisplayOrder = (json['displayOrder'] as num).toInt();
      } else {
        parsedDisplayOrder = int.tryParse(json['displayOrder'].toString()) ?? 0;
      }
    } else if (json['order'] != null) {
      if (json['order'] is num) {
        parsedDisplayOrder = (json['order'] as num).toInt();
      } else {
        parsedDisplayOrder = int.tryParse(json['order'].toString()) ?? 0;
      }
    }

    bool parsedIsActive = true;
    if (json['isActive'] != null) {
      if (json['isActive'] is bool) {
        parsedIsActive = json['isActive'] as bool;
      } else if (json['isActive'] is String) {
        parsedIsActive = (json['isActive'] as String).toLowerCase() == 'true';
      }
    } else if (json['status'] != null) {
      parsedIsActive = json['status'].toString().toLowerCase() == 'active';
    }

    String? parsedImage = json['profileImage'] ?? json['image'] ?? json['avatarUrl'] ?? json['avatar'];
    if (parsedImage != null && parsedImage.trim().isEmpty) {
      parsedImage = null;
    }

    DateTime? parsedCreatedAt;
    if (json['createdAt'] != null) {
      parsedCreatedAt = DateTime.tryParse(json['createdAt'].toString());
    }

    DateTime? parsedUpdatedAt;
    if (json['updatedAt'] != null) {
      parsedUpdatedAt = DateTime.tryParse(json['updatedAt'].toString());
    }

    return UnaniReview(
      id: rawId.toString(),
      name: rawName.toString(),
      subtitle: rawSubtitle.toString(),
      review: rawReview.toString(),
      rating: parsedRating,
      profileImage: parsedImage?.toString(),
      displayOrder: parsedDisplayOrder,
      isActive: parsedIsActive,
      courseId: (json['courseId'] ?? '').toString(),
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'name': name,
      'subtitle': subtitle,
      'review': review,
      'rating': rating,
      'profileImage': profileImage,
      'displayOrder': displayOrder,
      'isActive': isActive,
      if (courseId.isNotEmpty) 'courseId': courseId,
    };
  }

  UnaniReview copyWith({
    String? id,
    String? name,
    String? subtitle,
    String? review,
    double? rating,
    String? profileImage,
    int? displayOrder,
    bool? isActive,
    String? courseId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UnaniReview(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      review: review ?? this.review,
      rating: rating ?? this.rating,
      profileImage: profileImage ?? this.profileImage,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      courseId: courseId ?? this.courseId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
