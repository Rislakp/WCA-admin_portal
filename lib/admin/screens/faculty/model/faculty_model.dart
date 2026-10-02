library;

/// Model for Faculty Members in Homeopathy Admin Portal
class FacultyModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String department;
  final String role;
  final String status;
  final String? qualification;
  final String? dateOfBirth;
  final String? profileImage;
  final DateTime joinedDate;
  final int totalClasses;

  const FacultyModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.department,
    required this.role,
    required this.status,
    this.qualification,
    this.dateOfBirth,
    this.profileImage,
    required this.joinedDate,
    this.totalClasses = 0,
  });

  /// Get initials for avatar badge (e.g., "Dr. Albert Allen" -> "AA")
  String get avatarText {
    final cleanName = name
        .replaceAll(RegExp(r'^(Dr\.|Prof\.|Mr\.|Mrs\.|Ms\.)\s+'), '')
        .trim();
    final parts = cleanName.split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'F';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Returns a non-empty HTTP image URL from the JSON map, or null if absent / empty.
  static String? _parseImageUrl(Map<String, dynamic> json) {
    for (final key in const [
      'avatarUrl',
      'profileImage',
      'avatar',
      'image',
      'imageUrl',
      'photo',
    ]) {
      final val = json[key]?.toString().trim();
      if (val != null && val.isNotEmpty) return val;
    }
    return null;
  }

  factory FacultyModel.fromJson(Map<String, dynamic> json) {
    String parseDate(dynamic value) {
      if (value == null) return '';
      if (value is String) return value;
      return value.toString();
    }

    DateTime parseDateTime(dynamic value) {
      if (value == null) return DateTime.now();
      if (value is DateTime) return value;
      try {
        return DateTime.parse(value.toString());
      } catch (_) {
        return DateTime.now();
      }
    }

    return FacultyModel(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      name:
          json['fullName']?.toString() ??
          json['name']?.toString() ??
          json['full_name']?.toString() ??
          'Unknown',
      email: json['email']?.toString() ?? '',
      phone:
          json['phone']?.toString() ??
          json['contactNumber']?.toString() ??
          json['phoneNumber']?.toString() ??
          '',
      department:
          json['department']?.toString() ??
          json['subject']?.toString() ??
          'Classical Homeopathy',
      role:
          json['role']?.toString() ??
          json['designation']?.toString() ??
          'Lecturer',
      status: json['status']?.toString() ?? 'Active',
      qualification: json['qualification']?.toString(),
      dateOfBirth: parseDate(json['dateOfBirth'] ?? json['dob']),
      profileImage: _parseImageUrl(json),
      joinedDate: parseDateTime(json['joinedDate'] ?? json['createdAt']),
      totalClasses: json['totalClasses'] is num
          ? (json['totalClasses'] as num).toInt()
          : 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': name,
      'name': name,
      'email': email,
      'phone': phone,
      'department': department,
      'role': role,
      'status': status,
      if (qualification != null) 'qualification': qualification,
      if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
      if (profileImage != null) 'avatarUrl': profileImage,
      if (profileImage != null) 'profileImage': profileImage,
      if (profileImage != null) 'avatar': profileImage,
      'joinedDate': joinedDate.toIso8601String(),
      'totalClasses': totalClasses,
    };
  }

  FacultyModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? department,
    String? role,
    String? status,
    String? qualification,
    String? dateOfBirth,
    String? profileImage,
    DateTime? joinedDate,
    int? totalClasses,
  }) {
    return FacultyModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      department: department ?? this.department,
      role: role ?? this.role,
      status: status ?? this.status,
      qualification: qualification ?? this.qualification,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      profileImage: profileImage ?? this.profileImage,
      joinedDate: joinedDate ?? this.joinedDate,
      totalClasses: totalClasses ?? this.totalClasses,
    );
  }
}
