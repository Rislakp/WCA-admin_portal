library;

import 'student_batch_helper.dart';

/// Data Models for Students, Enrolled Courses, Subscriptions, and Exam Scores

typedef Student = StudentModel;
typedef Course = EnrolledCourse;
typedef Subscription = StudentSubscription;

/// Represents an enrolled course in a student's profile.
class EnrolledCourse {
  final String id;
  final String title;
  final String category;
  final double price;
  final String batchTag;
  final DateTime? createdAt;

  const EnrolledCourse({
    this.id = '',
    this.title = '',
    this.category = '',
    this.price = 0.0,
    this.batchTag = '',
    this.createdAt,
  });

  factory EnrolledCourse.fromJson(dynamic json) {
    if (json == null) return const EnrolledCourse();
    if (json is String) {
      return EnrolledCourse(title: json);
    }
    if (json is Map<String, dynamic>) {
      final parsedCreatedAt = DateTime.tryParse(
        (json['createdAt'] ??
                json['created_at'] ??
                json['batchStartDate'] ??
                json['batch_start_date'] ??
                '')
            .toString()
            .trim(),
      );
      final parsedBatchTag = StudentBatchHelper.extractRawBatchFromDynamic(
        json['batchLabel'] ??
            json['batch_label'] ??
            json['batchTag'] ??
            json['batch_tag'] ??
            json['batchName'] ??
            json['batch_name'] ??
            json['batch'],
        batchNumber: json['batchNumber'] ?? json['batch_number'],
        month: json['batchMonth'] ?? json['batch_month'],
        year: json['batchYear'] ?? json['batch_year'],
        startDate: parsedCreatedAt?.toIso8601String(),
      );
      return EnrolledCourse(
        id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
        title:
            json['title']?.toString() ??
            json['courseTitle']?.toString() ??
            json['course_name']?.toString() ??
            json['courseName']?.toString() ??
            json['course']?.toString() ??
            json['name']?.toString() ??
            '',
        category: json['category']?.toString() ?? '',
        price: (json['price'] is num)
            ? (json['price'] as num).toDouble()
            : (double.tryParse(json['price']?.toString() ?? '0') ?? 0.0),
        batchTag: parsedBatchTag,
        createdAt: parsedCreatedAt,
      );
    }
    if (json is Map) {
      return EnrolledCourse.fromJson(Map<String, dynamic>.from(json));
    }
    return const EnrolledCourse();
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'category': category,
      'price': price,
      if (batchTag.isNotEmpty) 'batchTag': batchTag,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  EnrolledCourse copyWith({
    String? id,
    String? title,
    String? category,
    double? price,
    String? batchTag,
    DateTime? createdAt,
  }) {
    return EnrolledCourse(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      price: price ?? this.price,
      batchTag: batchTag ?? this.batchTag,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// Represents the subscription status and tier for a student.
class StudentSubscription {
  final String status;
  final String type;
  final DateTime? joinedDate;
  final DateTime? startDate;
  final DateTime? expiryDate;
  final int? remainingDays;
  final int? durationDays;

  const StudentSubscription({
    this.status = 'Active',
    this.type = 'VIP',
    this.joinedDate,
    this.startDate,
    this.expiryDate,
    this.remainingDays,
    this.durationDays,
  });

  static DateTime? _parseDateField(dynamic raw) {
    if (raw == null) return null;
    final str = raw.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return null;
    return DateTime.tryParse(str);
  }

  static int? _parseIntField(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim());
  }

  factory StudentSubscription.fromJson(dynamic json) {
    if (json == null) {
      return const StudentSubscription(status: 'No Subscription', type: 'None');
    }
    if (json is String) {
      final clean = json.trim();
      return StudentSubscription(
        type: clean.isEmpty ? 'None' : clean,
        status: clean.isEmpty ? 'No Subscription' : 'Active',
      );
    }
    if (json is Map) {
      final map = Map<String, dynamic>.from(json);
      final parsedJoined = _parseDateField(
        map['joined_date'] ?? map['joinedDate'],
      );
      final parsedStart = _parseDateField(
        map['start_date'] ??
            map['startDate'] ??
            map['starting_date'] ??
            map['startingDate'],
      );
      final parsedExpiry = _parseDateField(
        map['expiry_date'] ??
            map['expiryDate'] ??
            map['expires_at'] ??
            map['expiresAt'] ??
            map['subscription_expires_at'] ??
            map['subscriptionExpiresAt'],
      );
      final parsedRemaining = _parseIntField(
        map['remaining_days'] ?? map['remainingDays'],
      );
      final parsedDurationDays = _parseIntField(
        map['duration_days'] ??
            map['durationDays'] ??
            map['subscription_duration_days'] ??
            map['subscriptionDurationDays'],
      );

      final rawStatus =
          (map['subscription_status'] ??
                  map['subscriptionStatus'] ??
                  map['status'] ??
                  '')
              .toString()
              .trim();
      final rawType =
          (map['type'] ??
                  map['plan'] ??
                  map['subscription_plan'] ??
                  map['subscriptionPlan'] ??
                  '')
              .toString()
              .trim();

      return StudentSubscription(
        status: rawStatus.isEmpty ? 'Active' : rawStatus,
        type: rawType.isEmpty ? 'None' : rawType,
        joinedDate: parsedJoined,
        startDate: parsedStart ?? parsedJoined,
        expiryDate: parsedExpiry,
        remainingDays: parsedRemaining,
        durationDays: parsedDurationDays,
      );
    }
    return const StudentSubscription(status: 'No Subscription', type: 'None');
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'type': type,
      if (joinedDate != null) 'joined_date': joinedDate!.toIso8601String(),
      if (startDate != null) 'start_date': startDate!.toIso8601String(),
      if (expiryDate != null) 'expiry_date': expiryDate!.toIso8601String(),
      if (remainingDays != null) 'remaining_days': remainingDays,
      if (durationDays != null) 'duration_days': durationDays,
    };
  }

  StudentSubscription copyWith({
    String? status,
    String? type,
    DateTime? joinedDate,
    DateTime? startDate,
    DateTime? expiryDate,
    int? remainingDays,
    int? durationDays,
  }) {
    return StudentSubscription(
      status: status ?? this.status,
      type: type ?? this.type,
      joinedDate: joinedDate ?? this.joinedDate,
      startDate: startDate ?? this.startDate,
      expiryDate: expiryDate ?? this.expiryDate,
      remainingDays: remainingDays ?? this.remainingDays,
      durationDays: durationDays ?? this.durationDays,
    );
  }
}

/// Represents an attended exam score record for a student.
class ExamScore {
  final String examId;
  final String title;
  final double score;
  final double totalMarks;
  final int totalAttempted;
  final int totalCorrect;
  final int totalWrong;
  final double percentage;
  final String status;
  final DateTime? submittedAt;
  final int? attemptNumber;

  const ExamScore({
    this.examId = '',
    required this.title,
    required this.score,
    required this.totalMarks,
    this.totalAttempted = 0,
    this.totalCorrect = 0,
    this.totalWrong = 0,
    this.percentage = 0.0,
    required this.status,
    this.submittedAt,
    this.attemptNumber,
  });

  factory ExamScore.fromJson(Map<String, dynamic> json) {
    final double rawScore = (json['score'] is num)
        ? (json['score'] as num).toDouble()
        : (double.tryParse(json['score']?.toString() ?? '0') ?? 0.0);

    final double rawTotalMarks =
        (json['total_marks'] is num || json['totalMarks'] is num)
        ? ((json['total_marks'] ?? json['totalMarks']) as num).toDouble()
        : (double.tryParse(
                (json['total_marks'] ?? json['totalMarks'])?.toString() ?? '0',
              ) ??
              0.0);

    double calcPct = 0.0;
    if (json['percentage'] is num) {
      calcPct = (json['percentage'] as num).toDouble();
    } else if (json['percentage'] != null) {
      calcPct = double.tryParse(json['percentage'].toString()) ?? 0.0;
    } else if (rawTotalMarks > 0) {
      calcPct = (rawScore / rawTotalMarks) * 100;
    }

    DateTime? parsedDate;
    final dateStr = json['submitted_at'] ?? json['submittedAt'] ?? json['date'];
    if (dateStr != null) {
      parsedDate = DateTime.tryParse(dateStr.toString());
    }

    int? parsedAttemptNumber;
    final rawAttemptNum = json['attempt_number'] ?? json['attemptNumber'];
    if (rawAttemptNum is num && rawAttemptNum.toInt() > 0) {
      parsedAttemptNumber = rawAttemptNum.toInt();
    } else if (rawAttemptNum != null) {
      final parsed = int.tryParse(rawAttemptNum.toString());
      if (parsed != null && parsed > 0) parsedAttemptNumber = parsed;
    }

    return ExamScore(
      examId:
          json['exam_id']?.toString() ??
          json['examId']?.toString() ??
          json['id']?.toString() ??
          '',
      title: json['title']?.toString() ?? 'Exam',
      score: rawScore,
      totalMarks: rawTotalMarks,
      totalAttempted: (json['total_attempted'] ?? json['totalAttempted']) is num
          ? ((json['total_attempted'] ?? json['totalAttempted']) as num).toInt()
          : (int.tryParse(
                  (json['total_attempted'] ?? json['totalAttempted'])
                          ?.toString() ??
                      '0',
                ) ??
                0),
      totalCorrect: (json['total_correct'] ?? json['totalCorrect']) is num
          ? ((json['total_correct'] ?? json['totalCorrect']) as num).toInt()
          : (int.tryParse(
                  (json['total_correct'] ?? json['totalCorrect'])?.toString() ??
                      '0',
                ) ??
                0),
      totalWrong: (json['total_wrong'] ?? json['totalWrong']) is num
          ? ((json['total_wrong'] ?? json['totalWrong']) as num).toInt()
          : (int.tryParse(
                  (json['total_wrong'] ?? json['totalWrong'])?.toString() ??
                      '0',
                ) ??
                0),
      percentage: calcPct,
      status:
          json['status']?.toString() ?? (calcPct >= 50 ? 'Passed' : 'Failed'),
      submittedAt: parsedDate,
      attemptNumber: parsedAttemptNumber,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exam_id': examId,
      'title': title,
      'score': score,
      'total_marks': totalMarks,
      'total_attempted': totalAttempted,
      'total_correct': totalCorrect,
      'total_wrong': totalWrong,
      'percentage': percentage,
      'status': status,
      if (submittedAt != null) 'submitted_at': submittedAt!.toIso8601String(),
      if (attemptNumber != null) 'attempt_number': attemptNumber,
    };
  }

  ExamScore copyWith({
    String? examId,
    String? title,
    double? score,
    double? totalMarks,
    int? totalAttempted,
    int? totalCorrect,
    int? totalWrong,
    double? percentage,
    String? status,
    DateTime? submittedAt,
    int? attemptNumber,
  }) {
    return ExamScore(
      examId: examId ?? this.examId,
      title: title ?? this.title,
      score: score ?? this.score,
      totalMarks: totalMarks ?? this.totalMarks,
      totalAttempted: totalAttempted ?? this.totalAttempted,
      totalCorrect: totalCorrect ?? this.totalCorrect,
      totalWrong: totalWrong ?? this.totalWrong,
      percentage: percentage ?? this.percentage,
      status: status ?? this.status,
      submittedAt: submittedAt ?? this.submittedAt,
      attemptNumber: attemptNumber ?? this.attemptNumber,
    );
  }
}

/// Represents high-level student performance statistics.
class StudentStats {
  final int totalExamsAttended;
  final double averageScore;
  final int passedExams;

  const StudentStats({
    this.totalExamsAttended = 0,
    this.averageScore = 0.0,
    this.passedExams = 0,
  });

  factory StudentStats.fromJson(dynamic json) {
    if (json == null || json is! Map<String, dynamic>) {
      return const StudentStats();
    }
    return StudentStats(
      totalExamsAttended:
          (json['total_exams_attended'] ?? json['totalExamsAttended'] ?? 0)
              is num
          ? ((json['total_exams_attended'] ?? json['totalExamsAttended'])
                    as num)
                .toInt()
          : (int.tryParse(
                  (json['total_exams_attended'] ?? json['totalExamsAttended'])
                          ?.toString() ??
                      '0',
                ) ??
                0),
      averageScore: (json['average_score'] ?? json['averageScore'] ?? 0) is num
          ? ((json['average_score'] ?? json['averageScore']) as num).toDouble()
          : (double.tryParse(
                  (json['average_score'] ?? json['averageScore'])?.toString() ??
                      '0',
                ) ??
                0.0),
      passedExams: (json['passed_exams'] ?? json['passedExams'] ?? 0) is num
          ? ((json['passed_exams'] ?? json['passedExams']) as num).toInt()
          : (int.tryParse(
                  (json['passed_exams'] ?? json['passedExams'])?.toString() ??
                      '0',
                ) ??
                0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'total_exams_attended': totalExamsAttended,
      'average_score': averageScore,
      'passed_exams': passedExams,
    };
  }
}

/// Main Student model representing a student in the admin dashboard.
class StudentModel {
  final String id;
  final String studentId;
  final String name;
  final String email;
  final String phone;
  final String? dateOfBirth;
  final String? qualification;
  final String? collegeName;
  final String? profileImage;
  final bool isApproved;
  final String accountStatus;
  final EnrolledCourse enrolledCourse;
  final List<EnrolledCourse> enrolledCourses;
  final StudentSubscription subscriptionDetails;
  final StudentStats stats;
  final List<ExamScore> attendedExams;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<String> courseIds;
  final String? batchTag;

  // Internal storage for direct string properties if passed directly
  final String? _explicitCourse;
  final String? _explicitSubscription;
  final String? _explicitStatus;
  final String? _explicitAvatarText;

  StudentModel({
    required this.id,
    String? studentId,
    required this.name,
    required this.email,
    required this.phone,
    this.dateOfBirth,
    this.qualification,
    this.collegeName,
    this.profileImage,
    this.isApproved = false,
    this.accountStatus = 'Pending',
    EnrolledCourse? enrolledCourse,
    this.enrolledCourses = const [],
    StudentSubscription? subscriptionDetails,
    StudentStats? stats,
    List<ExamScore>? attendedExams,
    this.createdAt,
    this.updatedAt,
    this.courseIds = const [],
    this.batchTag,
    // Backward compatibility params
    String? course,
    String? subscription,
    String? status,
    String? avatarText,
  }) : studentId = studentId ?? id,
       _explicitCourse = course,
       _explicitSubscription = subscription,
       _explicitStatus = status,
       _explicitAvatarText = avatarText,
       enrolledCourse = enrolledCourse ??
           (enrolledCourses.isNotEmpty
               ? enrolledCourses.first
               : EnrolledCourse(title: course ?? '')),
       subscriptionDetails =
           subscriptionDetails ??
           StudentSubscription(
             status: status ?? (isApproved ? 'Approved' : 'Pending'),
             type: subscription ?? 'VIP',
           ),
       stats = stats ?? const StudentStats(),
       attendedExams = attendedExams ?? const [];

  /// Get course title (backward-compatible primary course)
  String get course {
    if (enrolledCourse.title.isNotEmpty) return enrolledCourse.title;
    final explicit = _explicitCourse;
    if (explicit != null && explicit.isNotEmpty) return explicit;
    return 'General Course';
  }

  /// Get all course titles formatted as comma-separated string
  String get allCoursesDisplay {
    if (enrolledCourses.isNotEmpty) {
      final titles = <String>[];
      final seen = <String>{};
      for (final ec in enrolledCourses) {
        final t = ec.title.trim();
        if (t.isNotEmpty && seen.add(t.toLowerCase())) {
          titles.add(t);
        }
      }
      if (titles.isNotEmpty) return titles.join(', ');
    }
    return course;
  }

  /// Get subscription tier/type (backward-compatible)
  String get subscription {
    if (subscriptionDetails.type.isNotEmpty) return subscriptionDetails.type;
    final explicit = _explicitSubscription;
    if (explicit != null && explicit.isNotEmpty) return explicit;
    return 'VIP';
  }

  /// Returns the explicit status string passed to constructor/copyWith if any.
  String? get explicitStatus => _explicitStatus;

  /// Get subscription/account status (backward-compatible)
  String get status {
    if (isApproved || accountStatus.toLowerCase() == 'approved') {
      return 'Approved';
    }
    if (subscriptionDetails.status.isNotEmpty) {
      return subscriptionDetails.status;
    }
    final explicit = _explicitStatus;
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    return accountStatus.isNotEmpty ? accountStatus : 'Active';
  }

  /// Get college name (safe fallback)
  String get college => collegeName ?? '';

  /// Get joined date (backward-compatible)
  DateTime get joinedDate =>
      subscriptionDetails.joinedDate ?? createdAt ?? DateTime.now();

  /// Alias for attended exams
  List<ExamScore> get exams => attendedExams;

  /// Get avatar text / initials
  String get avatarText {
    final explicit = _explicitAvatarText;
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    return initials;
  }

  /// Derive 2-letter initials from name
  String get initials {
    if (name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    final filtered = parts.where((part) {
      final norm = part.toLowerCase();
      return norm != 'dr.' &&
          norm != 'dr' &&
          norm != 'mr.' &&
          norm != 'mr' &&
          norm != 'ms.' &&
          norm != 'ms';
    }).toList();

    final toUse = filtered.isNotEmpty ? filtered : parts;
    if (toUse.length >= 2) {
      return '${toUse[0][0]}${toUse[1][0]}'.toUpperCase();
    }
    if (toUse[0].length >= 2) {
      return toUse[0].substring(0, 2).toUpperCase();
    }
    return toUse[0][0].toUpperCase();
  }

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    // ID handling
    final id =
        json['id']?.toString() ??
        json['_id']?.toString() ??
        json['student_id']?.toString() ??
        '';
    final studentId = json['student_id']?.toString() ?? id;

    // Contact handling (supports aliases: phone / contact_number / contactNumber / phoneNumber)
    final phone =
        json['phone']?.toString() ??
        json['contact_number']?.toString() ??
        json['contactNumber']?.toString() ??
        json['phoneNumber']?.toString() ??
        '';

    // College handling (supports aliases: collegeName / college_name / college / institution)
    String? collegeName;
    for (final key in [
      'collegeName',
      'college_name',
      'college',
      'collegeAddress',
      'college_address',
      'institution',
      'institutionName',
      'institution_name',
    ]) {
      final val = json[key]?.toString().trim();
      if (val != null && val.isNotEmpty && val.toLowerCase() != 'null') {
        collegeName = val;
        break;
      }
    }

    // Profile Image / Avatar (supports aliases: profile_image / profileImage / avatar)
    final profileImage =
        json['profile_image']?.toString() ??
        json['profileImage']?.toString() ??
        json['avatar']?.toString();

    // Enrolled Course parsing
    EnrolledCourse parsedCourse;
    if (json['enrolled_course'] != null) {
      parsedCourse = EnrolledCourse.fromJson(json['enrolled_course']);
    } else if (json['enrolledCourse'] != null) {
      parsedCourse = EnrolledCourse.fromJson(json['enrolledCourse']);
    } else if (json['course'] != null) {
      parsedCourse = EnrolledCourse.fromJson(json['course']);
    } else if (json['course_name'] != null || json['courseName'] != null) {
      parsedCourse = EnrolledCourse(
        title:
            json['course_name']?.toString() ??
            json['courseName']?.toString() ??
            '',
      );
    } else {
      parsedCourse = const EnrolledCourse();
    }

    // Course IDs and Enrolled Courses parsing
    final List<EnrolledCourse> parsedEnrolledCourses = [];
    final Set<String> seenCourseTitles = {};
    final Set<String> extractedCourseIds = {};

    void addEnrolledCourse(EnrolledCourse course) {
      final cleanTitle = course.title.trim();
      if (cleanTitle.contains(',')) {
        for (final part in cleanTitle.split(',')) {
          final trimmedPart = part.trim();
          if (trimmedPart.isNotEmpty && seenCourseTitles.add(trimmedPart.toLowerCase())) {
            parsedEnrolledCourses.add(EnrolledCourse(id: trimmedPart, title: trimmedPart));
          }
        }
      } else if (cleanTitle.isNotEmpty && seenCourseTitles.add(cleanTitle.toLowerCase())) {
        parsedEnrolledCourses.add(course);
      }
      if (course.id.trim().isNotEmpty && !course.id.contains(',')) {
        extractedCourseIds.add(course.id.trim());
      }
    }

    void extractCourseObjects(dynamic list) {
      if (list is List) {
        for (final item in list) {
          if (item == null) continue;
          if (item is Map) {
            final map = Map<String, dynamic>.from(item);
            final enrolled = EnrolledCourse.fromJson(map);
            addEnrolledCourse(enrolled);
          } else {
            final raw = item.toString().trim();
            if (raw.isNotEmpty) {
              if (raw.contains(',')) {
                for (final part in raw.split(',')) {
                  final trimmedPart = part.trim();
                  if (trimmedPart.isNotEmpty) {
                    addEnrolledCourse(EnrolledCourse(id: trimmedPart, title: trimmedPart));
                  }
                }
              } else {
                addEnrolledCourse(EnrolledCourse(id: raw, title: raw));
              }
            }
          }
        }
      }
    }

    void extractCourseIds(dynamic list) {
      if (list is List) {
        for (final item in list) {
          if (item == null) continue;
          if (item is Map) {
            final id = (item['courseId'] ??
                    item['id'] ??
                    item['_id'] ??
                    item['course_id'] ??
                    '')
                .toString()
                .trim();
            if (id.isNotEmpty) extractedCourseIds.add(id);
          } else {
            final id = item.toString().trim();
            if (id.isNotEmpty) extractedCourseIds.add(id);
          }
        }
      }
    }

    extractCourseObjects(json['enrolled_courses']);
    extractCourseObjects(json['enrolledCourses']);
    extractCourseObjects(json['courses']);

    extractCourseIds(json['courseIds']);
    extractCourseIds(json['registeredCourseIds']);
    extractCourseIds(json['registered_course_ids']);

    if (parsedCourse.title.isNotEmpty) {
      addEnrolledCourse(parsedCourse);
    }

    if (extractedCourseIds.isEmpty) {
      final legacyIds = [
        json['courseId'],
        json['registeredCourseId'],
        json['courseRef'],
        json['course_id'],
        json['registered_course_id'],
        if (json['course'] is Map)
          json['course']['id'] ?? json['course']['_id'],
        if (json['enrolled_course'] is Map)
          json['enrolled_course']['id'] ?? json['enrolled_course']['_id'],
        if (json['enrolledCourse'] is Map)
          json['enrolledCourse']['id'] ?? json['enrolledCourse']['_id'],
      ];
      for (final legacyId in legacyIds) {
        if (legacyId != null && legacyId.toString().trim().isNotEmpty) {
          extractedCourseIds.add(legacyId.toString().trim());
        }
      }
    }
    final List<String> parsedCourseIds = extractedCourseIds.toList();

    final String rawAccStatus =
        (json['account_status'] ?? json['accountStatus'] ?? '')
            .toString()
            .trim();
    final String rawTopStatus = (json['status'] ?? '').toString().trim();
    final dynamic rawApproved = json['is_approved'] ?? json['isApproved'];
    final bool explicitApprovedTrue =
        rawApproved == true ||
        rawApproved == 1 ||
        (rawApproved is String && rawApproved.trim().toLowerCase() == 'true');
    final bool explicitApprovedFalse =
        rawApproved == false ||
        rawApproved == 0 ||
        (rawApproved is String && rawApproved.trim().toLowerCase() == 'false');

    bool parsedIsApproved;
    String parsedAccountStatus;
    final normAcc = rawAccStatus.toLowerCase();
    final normTop = rawTopStatus.toLowerCase();

    if (normAcc == 'rejected') {
      parsedIsApproved = false;
      parsedAccountStatus = 'Rejected';
    } else if (normAcc == 'approved') {
      parsedIsApproved = !explicitApprovedFalse;
      parsedAccountStatus = parsedIsApproved ? 'Approved' : 'Pending';
    } else if (explicitApprovedTrue) {
      parsedIsApproved = true;
      parsedAccountStatus = 'Approved';
    } else if (rawAccStatus.isNotEmpty) {
      parsedIsApproved = false;
      parsedAccountStatus = rawAccStatus;
    } else if (normTop == 'approved') {
      parsedIsApproved = true;
      parsedAccountStatus = 'Approved';
    } else if (normTop == 'rejected') {
      parsedIsApproved = false;
      parsedAccountStatus = 'Rejected';
    } else {
      parsedIsApproved = false;
      parsedAccountStatus = 'Pending';
    }

    // Subscription parsing — strictly separated from account approval status
    final String topSubStatus =
        (json['subscription_status'] ?? json['subscriptionStatus'] ?? '')
            .toString()
            .trim();
    final String topSubPlan =
        (json['subscription_plan'] ??
                json['subscriptionPlan'] ??
                json['plan'] ??
                '')
            .toString()
            .trim();
    final DateTime? topSubStart = StudentSubscription._parseDateField(
      json['subscription_start_date'] ??
          json['subscriptionStartDate'] ??
          json['start_date'] ??
          json['startDate'] ??
          json['starting_date'] ??
          json['startingDate'],
    );
    final DateTime? topSubExpiry = StudentSubscription._parseDateField(
      json['subscription_expires_at'] ??
          json['subscriptionExpiresAt'] ??
          json['expiry_date'] ??
          json['expiryDate'] ??
          json['expires_at'] ??
          json['expiresAt'],
    );
    final int? topRemainingDays = StudentSubscription._parseIntField(
      json['remaining_days'] ?? json['remainingDays'],
    );
    final int? topDurationDays = StudentSubscription._parseIntField(
      json['duration_days'] ??
          json['durationDays'] ??
          json['subscription_duration_days'] ??
          json['subscriptionDurationDays'],
    );

    final String resolvedStatus = rawTopStatus.isNotEmpty
        ? rawTopStatus
        : (json['subscription'] is Map &&
                  json['subscription']['status'] != null &&
                  json['subscription']['status'].toString().trim().isNotEmpty
              ? json['subscription']['status'].toString().trim()
              : parsedAccountStatus);

    StudentSubscription parsedSubscription;
    if (json['subscription'] != null) {
      if (json['subscription'] is String) {
        final rawStr = json['subscription'].toString().trim();
        parsedSubscription = StudentSubscription(
          type: rawStr.isEmpty
              ? (topSubPlan.isNotEmpty ? topSubPlan : 'None')
              : rawStr,
          status: topSubStatus.isNotEmpty ? topSubStatus : resolvedStatus,
          startDate: topSubStart,
          expiryDate: topSubExpiry,
          remainingDays: topRemainingDays,
          durationDays: topDurationDays,
        );
      } else {
        parsedSubscription = StudentSubscription.fromJson(json['subscription']);
        parsedSubscription = parsedSubscription.copyWith(
          type: (parsedSubscription.type == 'None' && topSubPlan.isNotEmpty)
              ? topSubPlan
              : parsedSubscription.type,
          status: topSubStatus.isNotEmpty
              ? topSubStatus
              : (parsedSubscription.status.isNotEmpty
                    ? parsedSubscription.status
                    : resolvedStatus),
          startDate: parsedSubscription.startDate ?? topSubStart,
          expiryDate: parsedSubscription.expiryDate ?? topSubExpiry,
          remainingDays: parsedSubscription.remainingDays ?? topRemainingDays,
          durationDays: parsedSubscription.durationDays ?? topDurationDays,
        );
      }
    } else {
      parsedSubscription = StudentSubscription(
        status: topSubStatus.isNotEmpty
            ? topSubStatus
            : (rawTopStatus.isNotEmpty ? rawTopStatus : 'No Subscription'),
        type: topSubPlan.isNotEmpty ? topSubPlan : 'None',
        startDate: topSubStart,
        expiryDate: topSubExpiry,
        remainingDays: topRemainingDays,
        durationDays: topDurationDays,
      );
    }

    // Stats parsing
    final stats = StudentStats.fromJson(json['stats']);

    // Attended Exams / Test History parsing
    List<ExamScore> exams = [];
    final examsData =
        json['testHistory'] ??
        json['test_history'] ??
        json['attended_exams'] ??
        json['attendedExams'] ??
        json['exams'];
    if (examsData is List) {
      exams = examsData
          .whereType<Map<String, dynamic>>()
          .map((e) => ExamScore.fromJson(e))
          .toList();
    }

    // Dates
    DateTime? createdAt;
    if (json['created_at'] != null || json['createdAt'] != null) {
      createdAt = DateTime.tryParse(
        (json['created_at'] ?? json['createdAt']).toString(),
      );
    }

    DateTime? updatedAt;
    if (json['updated_at'] != null || json['updatedAt'] != null) {
      updatedAt = DateTime.tryParse(
        (json['updated_at'] ?? json['updatedAt']).toString(),
      );
    }

    final parsedBatchTag = StudentBatchHelper.extractRawBatchFromDynamic(
      json['batchLabel'] ??
          json['batch_label'] ??
          json['batchTag'] ??
          json['batch_tag'] ??
          json['batchName'] ??
          json['batch_name'] ??
          json['batch'],
      batchNumber: json['batchNumber'] ?? json['batch_number'],
      month: json['batchMonth'] ?? json['batch_month'],
      year: json['batchYear'] ?? json['batch_year'],
      startDate: json['batchStartDate'] ??
          json['batch_start_date'] ??
          json['batchDate'] ??
          json['batch_date'],
    );

    return StudentModel(
      id: id,
      studentId: studentId,
      name: json['name']?.toString() ?? 'Unnamed Student',
      email: json['email']?.toString() ?? '',
      phone: phone,
      dateOfBirth:
          json['date_of_birth']?.toString() ?? json['dateOfBirth']?.toString(),
      qualification:
          json['qualification']?.toString() ??
          json['qualifications']?.toString() ??
          json['degree']?.toString() ??
          json['education']?.toString(),
      collegeName: collegeName,
      profileImage: profileImage,
      isApproved: parsedIsApproved,
      accountStatus: parsedAccountStatus,
      enrolledCourse: parsedCourse,
      enrolledCourses: parsedEnrolledCourses,
      subscriptionDetails: parsedSubscription,
      stats: stats,
      attendedExams: exams,
      createdAt: createdAt,
      updatedAt: updatedAt,
      courseIds: parsedCourseIds,
      batchTag: parsedBatchTag.isEmpty ? null : parsedBatchTag,
      course: parsedCourse.title,
      subscription: parsedSubscription.type,
      status: resolvedStatus,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'name': name,
      'email': email,
      'phone': phone,
      'contact_number': phone,
      'phoneNumber': phone,
      'is_approved': isApproved,
      'account_status': accountStatus,
      'status': status,
      if (dateOfBirth != null) 'date_of_birth': dateOfBirth,
      if (qualification != null) 'qualification': qualification,
      if (collegeName != null) 'collegeName': collegeName,
      if (collegeName != null) 'college_name': collegeName,
      if (collegeName != null) 'college': collegeName,
      if (profileImage != null) 'profile_image': profileImage,
      if (profileImage != null) 'avatar': profileImage,
      if (batchTag != null && batchTag!.isNotEmpty) 'batchTag': batchTag,
      'enrolled_course': enrolledCourse.toJson(),
      'enrolled_courses': enrolledCourses.map((e) => e.toJson()).toList(),
      'courseIds': courseIds,
      'registeredCourseIds': courseIds,
      'subscription': subscriptionDetails.toJson(),
      'stats': stats.toJson(),
      'attended_exams': attendedExams.map((e) => e.toJson()).toList(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  StudentModel copyWith({
    String? id,
    String? studentId,
    String? name,
    String? email,
    String? phone,
    String? dateOfBirth,
    String? qualification,
    String? collegeName,
    String? profileImage,
    bool? isApproved,
    String? accountStatus,
    EnrolledCourse? enrolledCourse,
    List<EnrolledCourse>? enrolledCourses,
    StudentSubscription? subscriptionDetails,
    StudentStats? stats,
    List<ExamScore>? attendedExams,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? courseIds,
    String? batchTag,
    String? course,
    String? subscription,
    String? status,
    String? avatarText,
  }) {
    final effectiveIsApproved = isApproved ?? this.isApproved;
    final effectiveAccountStatus =
        accountStatus ?? (isApproved == true ? 'Approved' : this.accountStatus);
    final effectiveStatus =
        status ?? (isApproved == true ? 'Approved' : this.status);

    return StudentModel(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      qualification: qualification ?? this.qualification,
      collegeName: collegeName ?? this.collegeName,
      profileImage: profileImage ?? this.profileImage,
      isApproved: effectiveIsApproved,
      accountStatus: effectiveAccountStatus,
      enrolledCourse:
          enrolledCourse ??
          (course != null
              ? EnrolledCourse(title: course)
              : this.enrolledCourse),
      enrolledCourses: enrolledCourses ?? this.enrolledCourses,
      subscriptionDetails:
          subscriptionDetails ??
          (subscription != null || status != null || isApproved != null
              ? this.subscriptionDetails.copyWith(
                  type: subscription,
                  status: effectiveStatus,
                )
              : this.subscriptionDetails),
      stats: stats ?? this.stats,
      attendedExams: attendedExams ?? this.attendedExams,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      courseIds: courseIds ?? this.courseIds,
      batchTag: batchTag ?? this.batchTag,
      course:
          course ??
          (enrolledCourse != null ? enrolledCourse.title : this.course),
      subscription:
          subscription ??
          (subscriptionDetails != null
              ? subscriptionDetails.type
              : this.subscription),
      status: effectiveStatus,
      avatarText: avatarText ?? _explicitAvatarText,
    );
  }
}

/// Pagination metadata from the students API.
class PaginationMeta {
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;

  const PaginationMeta({
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.hasNext = false,
    this.hasPrev = false,
  });

  factory PaginationMeta.fromJson(dynamic json) {
    if (json == null || json is! Map<String, dynamic>) {
      return const PaginationMeta();
    }
    return PaginationMeta(
      total: (json['total'] ?? 0) is num
          ? (json['total'] as num).toInt()
          : (int.tryParse(json['total']?.toString() ?? '0') ?? 0),
      page: (json['page'] ?? 1) is num
          ? (json['page'] as num).toInt()
          : (int.tryParse(json['page']?.toString() ?? '1') ?? 1),
      limit: (json['limit'] ?? 10) is num
          ? (json['limit'] as num).toInt()
          : (int.tryParse(json['limit']?.toString() ?? '10') ?? 10),
      totalPages: (json['total_pages'] ?? json['totalPages'] ?? 1) is num
          ? ((json['total_pages'] ?? json['totalPages']) as num).toInt()
          : (int.tryParse(
                  (json['total_pages'] ?? json['totalPages'])?.toString() ??
                      '1',
                ) ??
                1),
      hasNext: json['has_next'] == true || json['hasNext'] == true,
      hasPrev: json['has_prev'] == true || json['hasPrev'] == true,
    );
  }
}
