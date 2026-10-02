/// Dedicated model for Independent Unani Rank Holder Profiles.
/// Independent from Exam System (no examId dependency).
class UnaniRankHolderModel {
  final String id;
  final String name;
  final String examName;
  final String rankLabel;
  final int year;
  final String category;
  final double? score;
  final double? percentage;
  final String? profileImage;
  final String? description;
  final int displayOrder;
  final bool isActive;
  final String courseId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UnaniRankHolderModel({
    required this.id,
    required this.name,
    required this.examName,
    required this.rankLabel,
    required this.year,
    required this.category,
    this.score,
    this.percentage,
    this.profileImage,
    this.description,
    this.displayOrder = 1,
    this.isActive = true,
    this.courseId = 'unani',
    this.createdAt,
    this.updatedAt,
  });

  factory UnaniRankHolderModel.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse numbers
    double? parseDouble(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    int parseInt(dynamic val, [int fallback = 0]) {
      if (val == null) return fallback;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString()) ?? fallback;
    }

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString());
    }

    final rawImage =
        json['profileImage'] ??
        json['profile_image'] ??
        json['avatarUrl'] ??
        json['avatar'];
    String? imgStr = rawImage?.toString();
    if (imgStr != null && imgStr.trim().isEmpty) imgStr = null;

    return UnaniRankHolderModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? json['studentName'] ?? json['title'] ?? '')
          .toString(),
      examName: (json['examName'] ?? json['exam_name'] ?? json['exam'] ?? '')
          .toString(),
      rankLabel: (json['rankLabel'] ?? json['rank_label'] ?? json['rank'] ?? '')
          .toString(),
      year: parseInt(json['year'], DateTime.now().year),
      category: (json['category'] ?? json['cat'] ?? '').toString(),
      score: parseDouble(json['score']),
      percentage: parseDouble(json['percentage']),
      profileImage: imgStr,
      description: json['description']?.toString(),
      displayOrder: parseInt(
        json['displayOrder'] ?? json['display_order'] ?? json['order'],
        1,
      ),
      isActive: json['isActive'] ?? json['is_active'] ?? json['active'] ?? true,
      courseId: (json['courseId'] ?? json['course_id'] ?? 'unani').toString(),
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'examName': examName,
      'rankLabel': rankLabel,
      'year': year,
      'category': category,
      if (score != null) 'score': score,
      if (percentage != null) 'percentage': percentage,
      'profileImage': profileImage ?? '',
      'description': description ?? '',
      'displayOrder': displayOrder,
      'isActive': isActive,
      'courseId': courseId,
    };
  }

  UnaniRankHolderModel copyWith({
    String? id,
    String? name,
    String? examName,
    String? rankLabel,
    int? year,
    String? category,
    double? score,
    bool clearScore = false,
    double? percentage,
    bool clearPercentage = false,
    String? profileImage,
    bool clearProfileImage = false,
    String? description,
    int? displayOrder,
    bool? isActive,
    String? courseId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UnaniRankHolderModel(
      id: id ?? this.id,
      name: name ?? this.name,
      examName: examName ?? this.examName,
      rankLabel: rankLabel ?? this.rankLabel,
      year: year ?? this.year,
      category: category ?? this.category,
      score: clearScore ? null : (score ?? this.score),
      percentage: clearPercentage ? null : (percentage ?? this.percentage),
      profileImage: clearProfileImage
          ? null
          : (profileImage ?? this.profileImage),
      description: description ?? this.description,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      courseId: courseId ?? this.courseId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Response wrapper containing pagination metadata from API
class UnaniRankFetchResponse {
  final List<UnaniRankHolderModel> ranks;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const UnaniRankFetchResponse({
    required this.ranks,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
}
