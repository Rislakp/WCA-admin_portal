import 'dart:math';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/admin/service/course/course_api_service.dart';
import 'package:homeopathy/utils/course_batch_deduplicator.dart';
import 'package:provider/provider.dart';
import '../model/student_model.dart';
import '../provider/student_provider.dart';
import '../subscription/subscription_ui_models.dart';

class AddEditStudentDialog extends StatefulWidget {
  final StudentModel? student;
  final StudentProvider? studentProvider;

  const AddEditStudentDialog({super.key, this.student, this.studentProvider});

  @override
  State<AddEditStudentDialog> createState() => _AddEditStudentDialogState();
}

class _AddEditStudentDialogState extends State<AddEditStudentDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _dobController;
  late TextEditingController _qualificationController;
  late TextEditingController _passwordController;
  late TextEditingController _collegeController;

  List<String> _selectedCourseIds = [];
  String _selectedSubscription = 'Quarterly';
  String _selectedStatus = 'Active';
  DateTime? _subscriptionStartDate;
  DateTime? _subscriptionExpiryDate;
  late TextEditingController _subStartController;
  late TextEditingController _subExpiryController;
  List<CourseModel> _courseOptions = [];
  bool _isLoadingCourses = true;
  String? _courseLoadError;

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _apiError; // inline error banner text

  final List<String> _subscriptions = [
    'Quarterly',
    'Half Yearly',
    'Yearly',
    'None',
  ];

  final List<String> _statuses = [
    'Active',
    'Pending',
    'Expired',
    'Inactive',
    'Trial',
  ];

  List<String> get _uniqueSubscriptions => _subscriptions.toSet().toList();
  List<String> get _uniqueStatuses => _statuses.toSet().toList();

  String get _computedSubscriptionStatus {
    return SubscriptionDateHelper.computeStatus(
      plan: _selectedSubscription,
      startDate: _subscriptionStartDate,
      expiryDate: _subscriptionExpiryDate,
      referenceDate: SubscriptionUiStore.sampleReferenceDate,
    );
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    final student = widget.student;

    _nameController = TextEditingController(text: student?.name ?? '');
    _emailController = TextEditingController(text: student?.email ?? '');
    _phoneController = TextEditingController(text: student?.phone ?? '');
    _dobController = TextEditingController(text: student?.dateOfBirth ?? '');
    if (student != null && student.courseIds.isNotEmpty) {
      _selectedCourseIds = List.from(student.courseIds);
    }
    _qualificationController = TextEditingController(
      text: student?.qualification ?? '',
    );
    // For "Add" mode, pre-fill a secure temporary password the admin can change.
    _passwordController = TextEditingController(
      text: student == null ? _generateTempPassword() : '',
    );
    _collegeController = TextEditingController(
      text: student?.collegeName ?? student?.college ?? '',
    );

    if (student != null) {
      final uiSub = SubscriptionUiStore.instance.resolveForStudent(student);
      _selectedSubscription =
          SubscriptionPlanSpec.allPlans.contains(uiSub.plan)
              ? uiSub.plan
              : SubscriptionPlanSpec.normalizePlanName(student.subscription);
      if (!_subscriptions.contains(_selectedSubscription)) {
        _subscriptions.add(_selectedSubscription);
      }
      _subscriptionStartDate = uiSub.startDate;
      _subscriptionExpiryDate = uiSub.expiryDate;
      if (student.status.isNotEmpty) {
        if (!_statuses.contains(student.status)) {
          _statuses.add(student.status);
        }
        _selectedStatus = student.status;
      }
    } else {
      _selectedSubscription = 'Quarterly';
      _subscriptionStartDate = SubscriptionUiStore.sampleReferenceDate;
      _subscriptionExpiryDate = SubscriptionDateHelper.calculateExpiryDate(
        _subscriptionStartDate,
        _selectedSubscription,
      );
    }

    _subStartController = TextEditingController(
      text: SubscriptionDateHelper.formatShort(_subscriptionStartDate),
    );
    _subExpiryController = TextEditingController(
      text: SubscriptionDateHelper.formatShort(_subscriptionExpiryDate),
    );

    _loadCourses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _qualificationController.dispose();
    _passwordController.dispose();
    _collegeController.dispose();
    _subStartController.dispose();
    _subExpiryController.dispose();
    super.dispose();
  }

  Future<void> _loadCourses() async {
    try {
      final List<CourseModel> rawCourses = widget.studentProvider != null
          ? (await _loadCoursesFromStudentProvider())
          : await CourseApiService().getCourses();
      if (!mounted) return;

      // Handle legacy single course fallback against full catalog
      final student = widget.student;
      if (student != null &&
          _selectedCourseIds.isEmpty &&
          student.course.isNotEmpty) {
        final legacyCourse = rawCourses
            .where((c) => c.title == student.course)
            .firstOrNull;
        if (legacyCourse != null) {
          _selectedCourseIds = [legacyCourse.id];
        }
      }

      final filteredCourses = CourseBatchDeduplicator.deduplicateLatestPublished(
        rawCourses,
        alwaysIncludeIds: student != null ? _selectedCourseIds : const [],
      );

      setState(() {
        _courseOptions = filteredCourses;
        _isLoadingCourses = false;
        _courseLoadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingCourses = false;
        _courseLoadError = 'Unable to load courses';
      });
    }
  }

  Future<List<CourseModel>> _loadCoursesFromStudentProvider() async {
    final provider = widget.studentProvider!;
    await provider.loadCourseOptions();
    return provider.courseOptions;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Generates a secure 12-character temporary password:
  /// uppercase + lowercase + digits + special chars.
  String _generateTempPassword() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789!@#\$%';
    final rng = Random.secure();
    return List.generate(12, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  /// Formats a [DateTime] to the API's expected `dd/MM/yyyy` format.
  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return '$d/$m/$y';
  }

  /// Parses a `dd/MM/yyyy` string back to a [DateTime] for the date picker.
  DateTime? _parseDate(String value) {
    final parts = value.split('/');
    if (parts.length != 3) return null;
    return DateTime.tryParse('${parts[2]}-${parts[1]}-${parts[0]}');
  }

  // ── Date picker ───────────────────────────────────────────────────────────
  Future<void> _pickDate() async {
    final initial = _parseDate(_dobController.text) ?? DateTime(2000, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1940),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      helpText: 'Select Date of Birth',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.adminBlue,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      _dobController.text = _formatDate(picked);
    }
  }

  void _onPlanChanged(String plan) {
    setState(() {
      _selectedSubscription = plan;
      if (plan == 'None') {
        _subscriptionStartDate = null;
        _subscriptionExpiryDate = null;
      } else {
        _subscriptionStartDate ??= SubscriptionUiStore.sampleReferenceDate;
        _subscriptionExpiryDate = SubscriptionDateHelper.calculateExpiryDate(
          _subscriptionStartDate,
          plan,
        );
      }
      _subStartController.text =
          SubscriptionDateHelper.formatShort(_subscriptionStartDate);
      _subExpiryController.text =
          SubscriptionDateHelper.formatShort(_subscriptionExpiryDate);
    });
  }

  Future<void> _pickSubscriptionStartDate() async {
    if (_selectedSubscription == 'None') return;
    final initial =
        _subscriptionStartDate ?? SubscriptionUiStore.sampleReferenceDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select Subscription Starting Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _subscriptionStartDate = picked;
        _subscriptionExpiryDate = SubscriptionDateHelper.calculateExpiryDate(
          picked,
          _selectedSubscription,
        );
        _subStartController.text =
            SubscriptionDateHelper.formatShort(_subscriptionStartDate);
        _subExpiryController.text =
            SubscriptionDateHelper.formatShort(_subscriptionExpiryDate);
      });
    }
  }

  Future<void> _pickSubscriptionExpiryDate() async {
    if (_selectedSubscription == 'None') return;
    final initial =
        _subscriptionExpiryDate ??
        SubscriptionDateHelper.calculateExpiryDate(
          _subscriptionStartDate ?? SubscriptionUiStore.sampleReferenceDate,
          _selectedSubscription,
        ) ??
        SubscriptionUiStore.sampleReferenceDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Select Subscription Expiry Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _subscriptionExpiryDate = picked;
        _subExpiryController.text =
            SubscriptionDateHelper.formatShort(_subscriptionExpiryDate);
      });
    }
  }

  // ── Save (Add mode → API) / Update (Edit mode → local) ───────────────────
  Future<void> _save() async {
    // Clear any previous API error and validate the form.
    setState(() => _apiError = null);
    if (!_formKey.currentState!.validate() || _selectedCourseIds.isEmpty) return;

    final isEdit = widget.student != null;
    final List<String> finalCourseIds = List<String>.from(_selectedCourseIds);

    // Build enrolledCourses & legacy course title cleanly
    final List<EnrolledCourse> resolvedEnrolledCourses = [];
    String legacyCourseName = '';
    for (final cid in finalCourseIds) {
      final courseObj = _courseOptions.where((c) => c.id == cid).firstOrNull;
      if (courseObj != null) {
        if (legacyCourseName.isEmpty) legacyCourseName = courseObj.title;
        resolvedEnrolledCourses.add(
          EnrolledCourse(
            id: courseObj.id,
            title: courseObj.title,
            category: courseObj.category,
            price: courseObj.price,
            batchTag: courseObj.batchTag ?? '',
            createdAt: courseObj.createdAt,
          ),
        );
      }
    }

    if (isEdit) {
      // ── Edit mode: update student ─────────────────────────────────────────
      final name = _nameController.text.trim();
      final words = name.split(' ');
      String avatar = '';
      if (words.isNotEmpty) {
        avatar += words[0][0].toUpperCase();
        if (words.length > 1 && words[1].isNotEmpty) {
          avatar += words[1][0].toUpperCase();
        }
      }
      if (avatar.isEmpty) avatar = 'ST';

      final updatedStudent = StudentModel(
        id: widget.student!.id,
        studentId: widget.student!.studentId,
        name: name,
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        collegeName: _collegeController.text.trim(),
        course: legacyCourseName,
        courseIds: finalCourseIds,
        enrolledCourses: resolvedEnrolledCourses,
        batchTag: widget.student!.batchTag,
        subscription: _selectedSubscription,
        subscriptionDetails: widget.student!.subscriptionDetails.copyWith(
          type: _selectedSubscription,
          status: _computedSubscriptionStatus,
          startDate: _subscriptionStartDate,
          expiryDate: _subscriptionExpiryDate,
        ),
        status: _selectedStatus,
        isApproved: widget.student!.isApproved,
        accountStatus: widget.student!.accountStatus,
        avatarText: avatar,
        qualification: _qualificationController.text.trim(),
        dateOfBirth: _dobController.text.trim().isEmpty
            ? null
            : _dobController.text.trim(),
      );

      SubscriptionUiStore.instance.saveStudentSubscription(
        student: updatedStudent,
        plan: _selectedSubscription,
        startDate: _subscriptionStartDate,
        expiryDate: _subscriptionExpiryDate,
        statusOverride: _computedSubscriptionStatus,
      );

      if (mounted) Navigator.of(context).pop(updatedStudent);
      return;
    }

    // ── Add mode: call the real API ────────────────────────────────────────
    setState(() => _isLoading = true);

    try {
      final provider =
          widget.studentProvider ?? context.read<StudentProvider>();
      final String primaryCourseId =
          finalCourseIds.isNotEmpty ? finalCourseIds.first : '';

      final newStudent = await provider.registerStudentViaApi(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phoneNumber: _phoneController.text.trim(),
        contactNumber: _phoneController.text.trim(),
        collegeName: _collegeController.text.trim(),
        qualification: _qualificationController.text.trim(),
        courseId: primaryCourseId,
        course: legacyCourseName,
        subscription: _selectedSubscription,
        status: _selectedStatus,
        dateOfBirth: _dobController.text.trim(),
        courseIds: finalCourseIds,
        subscriptionStartDate: _subscriptionStartDate,
        subscriptionExpiresAt: _subscriptionExpiryDate,
      );

      SubscriptionUiStore.instance.saveStudentSubscription(
        student: newStudent,
        plan: _selectedSubscription,
        startDate: _subscriptionStartDate,
        expiryDate: _subscriptionExpiryDate,
        statusOverride: _computedSubscriptionStatus,
      );

      // Pop with the new student so student_body.dart can show the snackbar.
      if (mounted) Navigator.of(context).pop(newStudent);
    } catch (e) {
      // Surface the error inline (no pop — the admin stays in the dialog).
      final raw = e.toString().replaceAll('Exception: ', '');
      setState(() {
        _apiError = raw;
        _isLoading = false;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isEdit = widget.student != null;
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isNarrowMobile = screenWidth < 560;

    return Dialog(
      insetPadding: isNarrowMobile
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Container(
        padding: EdgeInsets.all(isNarrowMobile ? 16 : 24),
        constraints: BoxConstraints(
          maxWidth: screenWidth < 600 ? screenWidth * 0.94 : 580,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ───────────────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        isEdit ? 'Edit Student Details' : 'Add New Student',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFF9CA3AF)),
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.of(context).pop(),
                      splashRadius: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isEdit
                      ? 'Update the student profile and configuration details.'
                      : 'Fill in the information below to enroll a new student.',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 20),

                // ── Inline API error banner ───────────────────────────────
                if (_apiError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFFCA5A5),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Color(0xFFEF4444),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _apiError!,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Color(0xFFB91C1C),
                              height: 1.4,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _apiError = null),
                          child: const Icon(
                            Icons.close,
                            color: Color(0xFFEF4444),
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // ── Full Name ─────────────────────────────────────────────
                _fieldLabel('Full Name'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  enabled: !_isLoading,
                  decoration: _inputDecoration(
                    'Enter full name',
                    Icons.person_outline,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // ── Email + Phone ─────────────────────────────────────────
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isMobile = constraints.maxWidth < 450;
                    if (isMobile) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildEmailField(),
                          const SizedBox(height: 16),
                          _buildPhoneField(),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildEmailField()),
                        const SizedBox(width: 16),
                        Expanded(child: _buildPhoneField()),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                // ── Date of Birth + Qualification ─────────────────────────
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isMobile = constraints.maxWidth < 450;
                    if (isMobile) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDobField(),
                          const SizedBox(height: 16),
                          _buildQualificationField(),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildDobField()),
                        const SizedBox(width: 16),
                        Expanded(child: _buildQualificationField()),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),


                // ── Temporary Password (Add mode only) ─────────────────────
                if (!isEdit) ...[
                  _fieldLabel('Temporary Password'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    enabled: !_isLoading,
                    decoration:
                        _inputDecoration(
                          'Auto-generated or enter custom',
                          Icons.lock_outline,
                        ).copyWith(
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF9CA3AF),
                                  size: 18,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  color: Color(0xFF9CA3AF),
                                  size: 18,
                                ),
                                onPressed: () => setState(() {
                                  _passwordController.text =
                                      _generateTempPassword();
                                }),
                                tooltip: 'Regenerate password',
                              ),
                            ],
                          ),
                        ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Password is required';
                      }
                      if (value.length < 8) {
                        return 'Password must be at least 8 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'A secure temporary password has been auto-generated. '
                    'The student should change it after first login.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
                  ),
                  const SizedBox(height: 16),
                ],


                // ── College Name ──────────────────────────────────────────
                _buildCollegeField(),
                const SizedBox(height: 16),

                // ── Courses (Multi-Select) ──────────────────────────────────
                _fieldLabel('Courses'),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _isLoadingCourses
                      ? const Text('Loading courses...')
                      : _courseLoadError != null
                          ? Text(_courseLoadError!, style: const TextStyle(color: Colors.red))
                          : Wrap(
                              spacing: 8.0,
                              runSpacing: 4.0,
                              children: _courseOptions.map((course) {
                                final isSelected = _selectedCourseIds.contains(course.id);
                                return FilterChip(
                                  label: Text(course.title),
                                  selected: isSelected,
                                  onSelected: _isLoading
                                      ? null
                                      : (bool selected) {
                                          setState(() {
                                            if (selected) {
                                              if (!_selectedCourseIds
                                                  .contains(course.id)) {
                                                _selectedCourseIds
                                                    .add(course.id);
                                              }
                                            } else {
                                              _selectedCourseIds
                                                  .remove(course.id);
                                            }
                                          });
                                        },
                                  selectedColor: AppColors.primary.withValues(alpha: 0.2),
                                  checkmarkColor: AppColors.primary,
                                );
                              }).toList(),
                            ),
                ),
                if (_selectedCourseIds.isEmpty && !_isLoadingCourses)
                  const Padding(
                    padding: EdgeInsets.only(top: 8.0, left: 12.0),
                    child: Text('Please select at least one course', style: TextStyle(color: Color(0xFFB91C1C), fontSize: 12)),
                  ),
                const SizedBox(height: 16),

                // ── Student Approval / Account Status ────────────────────
                _buildStatusDropdown(),
                const SizedBox(height: 20),

                // ── Dedicated Subscription Details Section ────────────────
                _buildSubscriptionDetailsSection(),

                const SizedBox(height: 28),

                // ── Action Buttons ────────────────────────────────────────
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        side: const BorderSide(color: Color(0xFFD1D5DB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: Color(0xFF374151),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        disabledBackgroundColor: const Color.fromARGB(
                          255,
                          47,
                          16,
                          185,
                        ).withValues(alpha: 0.6),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              isEdit ? 'Update Student' : 'Save Student',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Reusable field builders ───────────────────────────────────────────────

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: Color(0xFF374151),
      ),
    );
  }

  Widget _buildEmailField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Email Address'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          enabled: !_isLoading,
          decoration: _inputDecoration('email@example.com', Icons.mail_outline),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter an email';
            }
            final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
            if (!emailRegex.hasMatch(value.trim())) {
              return 'Please enter a valid email';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildPhoneField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Phone Number'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          enabled: !_isLoading,
          decoration: _inputDecoration('9876543210', Icons.phone_outlined),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter a phone number';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDobField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Date of Birth'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _dobController,
          readOnly: true,
          enabled: !_isLoading,
          onTap: _pickDate,
          decoration: _inputDecoration('dd/mm/yyyy', Icons.cake_outlined)
              .copyWith(
                suffixIcon: const Icon(
                  Icons.calendar_today_outlined,
                  color: Color(0xFF9CA3AF),
                  size: 18,
                ),
              ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please select date of birth';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildQualificationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Qualification'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _qualificationController,
          enabled: !_isLoading,
          decoration: _inputDecoration(
            'Enter qualification (e.g., BHMS)',
            Icons.school_outlined,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter a qualification';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildCollegeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('College Name'),
        const SizedBox(height: 6),
        TextFormField(
          controller: _collegeController,
          enabled: !_isLoading,
          decoration: _inputDecoration(
            'Enter college name',
            Icons.account_balance_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildSubscriptionDetailsSection() {
    final spec = SubscriptionPlanSpec.fromName(_selectedSubscription);
    final computedStatus = _computedSubscriptionStatus;
    final bool hasPlan = _selectedSubscription != 'None';

    return Container(
      key: const ValueKey('add_student_subscription_section'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF8F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryBorder.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.card_membership_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Subscription Details',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              WcaStatusBadge.subscription(computedStatus, compact: true),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hasPlan
                ? 'Expiry date auto-calculates for ${spec.name} (${spec.durationLabel}).'
                : 'No active subscription selected.',
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 14),
          _buildSubscriptionDropdown(),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 430;
              final startField = _buildSubscriptionDateField(
                label: 'Starting Date',
                controller: _subStartController,
                enabled: !_isLoading && hasPlan,
                onTap: _pickSubscriptionStartDate,
              );
              final expiryField = _buildSubscriptionDateField(
                label: 'Expiry Date',
                controller: _subExpiryController,
                enabled: !_isLoading && hasPlan,
                onTap: _pickSubscriptionExpiryDate,
              );
              if (isMobile) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    startField,
                    const SizedBox(height: 12),
                    expiryField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: startField),
                  const SizedBox(width: 14),
                  Expanded(child: expiryField),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionDateField({
    required String label,
    required TextEditingController controller,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: true,
          enabled: enabled,
          onTap: enabled ? onTap : null,
          decoration: _inputDecoration(
            '-',
            Icons.calendar_today_outlined,
          ).copyWith(
            suffixIcon: Icon(
              Icons.edit_calendar_outlined,
              color: enabled ? AppColors.primary : const Color(0xFF9CA3AF),
              size: 18,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubscriptionDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Subscription Plan'),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: ValueKey('add_sub_plan_$_selectedSubscription'),
          initialValue: _selectedSubscription,
          isExpanded: true,
          decoration: _inputDecoration(
            'Select plan',
            Icons.workspace_premium_outlined,
          ),
          items: _uniqueSubscriptions.map((sub) {
            final spec = SubscriptionPlanSpec.fromName(sub);
            final text = sub == 'None' ? 'None' : '$sub (${spec.durationLabel})';
            return DropdownMenuItem<String>(value: sub, child: Text(text));
          }).toList(),
          onChanged: _isLoading
              ? null
              : (val) {
                  if (val != null) {
                    _onPlanChanged(val);
                  }
                },
        ),
      ],
    );
  }

  Widget _buildStatusDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Student Approval Status'),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _selectedStatus,
          isExpanded: true,
          decoration: _inputDecoration(
            'Select status',
            Icons.verified_user_outlined,
          ),
          items: _uniqueStatuses.map((status) {
            return DropdownMenuItem<String>(value: status, child: Text(status));
          }).toList(),
          onChanged: _isLoading
              ? null
              : (val) {
                  if (val != null) setState(() => _selectedStatus = val);
                },
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String hintText, IconData icon) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 16),
      prefixIcon: Icon(icon, color: const Color(0xFF9CA3AF), size: 18),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: const Color(0xFFE5E7EB).withValues(alpha: 0.5)),
      ),
    );
  }
}
