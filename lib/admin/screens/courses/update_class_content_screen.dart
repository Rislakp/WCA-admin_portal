import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

/// Neutral color constants for charcoal / dark slate professional styling
class _NeutralColors {
  static const Color darkSlate = Color(0xFF1E293B); // Primary dark slate
  static const Color charcoal = Color(0xFF0F172A); // Deep charcoal
  static const Color slate700 = Color(0xFF334155);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFCBD5E1);
}

class UpdateClassContentScreen extends StatefulWidget {
  final String lessonTitle;
  final String? courseId;
  final String? moduleId;
  final String? lessonId;
  final dynamic lesson;
  final String? initialCategory;
  final String? initialLessonType;
  final String? initialInstructor;
  final String? initialDuration;
  final String? initialDescription;
  final String? initialMediaUrl;
  final String? initialMeetingUrl;
  final String? initialVisibility;
  final String? initialStatus;
  final String? initialScheduleDate;
  final String? initialScheduleTime;
  final VoidCallback onBack;
  final ValueChanged<String>? onSaved;

  const UpdateClassContentScreen({
    super.key,
    required this.lessonTitle,
    this.courseId,
    this.moduleId,
    this.lessonId,
    this.lesson,
    this.initialCategory,
    this.initialLessonType,
    this.initialInstructor,
    this.initialDuration,
    this.initialDescription,
    this.initialMediaUrl,
    this.initialMeetingUrl,
    this.initialVisibility,
    this.initialStatus,
    this.initialScheduleDate,
    this.initialScheduleTime,
    required this.onBack,
    this.onSaved,
  });

  @override
  State<UpdateClassContentScreen> createState() =>
      _UpdateClassContentScreenState();
}

class _UpdateClassContentScreenState extends State<UpdateClassContentScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _instructorController;
  late TextEditingController _durationController;
  late TextEditingController _descriptionController;
  late TextEditingController _meetingUrlController;

  late String _selectedVisibility;

  final List<PlatformFile> _videoFiles = [];
  final List<PlatformFile> _pdfFiles = [];
  final List<PlatformFile> _assignmentFiles = [];

  final Map<String, Map<String, dynamic>> _uploadedAssets = {};
  final Set<String> _uploadingFileNames = {};

  Future<void> _uploadPickedFile(
    PlatformFile file,
    String folder,
    String resourceType,
  ) async {
    setState(() {
      _uploadingFileNames.add(file.name);
    });
    try {
      final Map<String, dynamic> asset;
      final extension = (file.extension ?? '').toLowerCase();
      if (resourceType == 'video') {
        asset = await S3MediaUploadService.instance.uploadVideo(file: file);
      } else if (resourceType == 'raw' ||
          (resourceType == 'pdf' && extension != 'pdf')) {
        final legacy = await CloudinaryUploadService.uploadFile(
          file: file,
          folder: folder,
          resourceTypeOverride: 'raw',
        );
        asset = {
          'url': legacy.url,
          'secureUrl': legacy.secureUrl,
          'title': file.name,
          'fileName': file.name,
          'resourceType': legacy.resourceType,
          'resource_type': legacy.resourceType,
          'public_id': legacy.publicId,
          'storageProvider': 'cloudinary',
        };
      } else {
        asset = await S3MediaUploadService.instance.uploadObject(
          file: file,
          resourceType: resourceType,
        );
      }
      if (mounted) {
        setState(() {
          _uploadedAssets[file.name] = asset;
          _uploadingFileNames.remove(file.name);
        });
        if (_uploadingFileNames.isEmpty) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
      }
      debugPrint("Uploaded ${file.name}.");
    } catch (e) {
      debugPrint("Error uploading ${file.name}: $e");
    } finally {
      if (mounted) {
        setState(() {
          _uploadingFileNames.remove(file.name);
        });
        if (_uploadingFileNames.isEmpty) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
      }
    }
  }

  // Existing server-side files (prefilled from lesson data)
  List<Map<String, dynamic>> _existingVideoParts = [];
  List<Map<String, dynamic>> _existingPdfNotes = [];
  List<Map<String, dynamic>> _existingAttachments = [];

  String? _existingVideoPath;
  String? _existingNotesPath;

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 30);
  bool _isSaving = false;

  final List<String> _visibilities = ['Public', 'Private'];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.lessonTitle);
    _instructorController = TextEditingController(
      text: widget.initialInstructor ?? 'Dr. Renu Sharma',
    );

    if (widget.initialVisibility != null &&
        widget.initialVisibility!.isNotEmpty &&
        _visibilities.contains(widget.initialVisibility)) {
      _selectedVisibility = widget.initialVisibility!;
    } else {
      _selectedVisibility = 'Public';
    }

    String initialMeeting = widget.initialMeetingUrl ?? '';
    String? mediaUrl = widget.initialMediaUrl;

    if (widget.lesson != null && widget.lesson is Map) {
      final map = widget.lesson as Map<String, dynamic>;
      if (map['meetingUrl'] != null &&
          map['meetingUrl'].toString().isNotEmpty) {
        initialMeeting = map['meetingUrl'].toString();
      }
      if (mediaUrl == null || mediaUrl.isEmpty) {
        mediaUrl =
            map['mediaUrlOrPath']?.toString() ?? map['fileOrLink']?.toString();
      }

      // --- PREFILL EXISTING FILE LISTS ---
      // videoParts: list of {title, url} maps from the server
      if (map['videoParts'] is List) {
        for (final vp in (map['videoParts'] as List)) {
          if (vp is Map) {
            _existingVideoParts.add({
              'title':
                  vp['title']?.toString() ?? vp['url']?.toString() ?? 'Video',
              'url': vp['url']?.toString() ?? '',
            });
          } else if (vp is String && vp.isNotEmpty) {
            _existingVideoParts.add({'title': vp, 'url': vp});
          }
        }
      }

      // pdfNotes: may be list of maps {title,url} or plain strings
      final rawPdf =
          map['pdfNotes'] ?? map['pdfFiles'] ?? map['pdfAttachments'];
      if (rawPdf is List) {
        for (final pdf in rawPdf) {
          if (pdf is Map) {
            _existingPdfNotes.add({
              'title':
                  pdf['title']?.toString() ??
                  pdf['url']?.toString() ??
                  'Document',
              'url': pdf['url']?.toString() ?? '',
            });
          } else if (pdf is String && pdf.isNotEmpty) {
            _existingPdfNotes.add({'title': pdf, 'url': pdf});
          }
        }
      }

      // assignmentFiles / attachments
      final rawAssign =
          map['assignmentFiles'] ?? map['assignments'] ?? map['taskFiles'];
      if (rawAssign is List) {
        for (final a in rawAssign) {
          if (a is Map) {
            _existingAttachments.add({
              'title':
                  a['title']?.toString() ??
                  a['url']?.toString() ??
                  'Attachment',
              'url': a['url']?.toString() ?? '',
            });
          } else if (a is String && a.isNotEmpty) {
            _existingAttachments.add({'title': a, 'url': a});
          }
        }
      }
      // Also pick up bare attachments list if assignmentFiles was empty
      if (_existingAttachments.isEmpty) {
        final rawAttach = map['attachments'];
        if (rawAttach is List) {
          for (final a in rawAttach) {
            final String url =
                (a is Map ? (a['url'] ?? a['secure_url'] ?? '') : a).toString();
            final String publicId =
                (a is Map ? (a['public_id'] ?? a['publicId'] ?? '') : '')
                    .toString();
            final isDuplicateOfPdfNote = _existingPdfNotes.any((pdf) {
              final pdfUrl = (pdf['url'] ?? pdf['secure_url'] ?? '').toString();
              final pdfPublicId = (pdf['public_id'] ?? pdf['publicId'] ?? '')
                  .toString();
              if (url.isNotEmpty && pdfUrl.isNotEmpty && url == pdfUrl)
                return true;
              if (publicId.isNotEmpty &&
                  pdfPublicId.isNotEmpty &&
                  publicId == pdfPublicId)
                return true;
              return false;
            });
            if (isDuplicateOfPdfNote) continue;

            if (a is Map) {
              _existingAttachments.add({
                'title': a['title']?.toString() ?? a['name']?.toString() ?? url,
                'url': url,
                'public_id': publicId,
              });
            } else if (a is String && a.isNotEmpty) {
              _existingAttachments.add({'title': a, 'url': a});
            }
          }
        }
      }
    }

    _meetingUrlController = TextEditingController(text: initialMeeting);

    if (mediaUrl != null && mediaUrl.isNotEmpty) {
      if (mediaUrl.endsWith('.pdf') ||
          mediaUrl.endsWith('.doc') ||
          mediaUrl.endsWith('.docx') ||
          mediaUrl.endsWith('.txt')) {
        _existingNotesPath = mediaUrl;
      } else if (mediaUrl.endsWith('.mp4') ||
          mediaUrl.endsWith('.mov') ||
          mediaUrl.endsWith('.avi') ||
          mediaUrl.endsWith('.mkv')) {
        _existingVideoPath = mediaUrl;
      } else if (mediaUrl.startsWith('http') && initialMeeting.isEmpty) {
        _meetingUrlController.text = mediaUrl;
      } else {
        _existingVideoPath = mediaUrl;
      }
    }

    final String rawDuration = widget.initialDuration ?? '45';
    final String digitsOnlyDuration = rawDuration.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    _durationController = TextEditingController(
      text: digitsOnlyDuration.isNotEmpty ? digitsOnlyDuration : '45',
    );

    _descriptionController = TextEditingController(
      text:
          widget.initialDescription ??
          'In this session, we will cover the core fundamental principles of Organon of Medicine, including aphorisms 1-28, case taking protocols, and potency selection.',
    );

    if (widget.initialScheduleDate != null &&
        widget.initialScheduleDate!.isNotEmpty) {
      try {
        _selectedDate = DateTime.parse(widget.initialScheduleDate!);
      } catch (_) {}
    }

    if (widget.initialScheduleTime != null &&
        widget.initialScheduleTime!.isNotEmpty) {
      final parsedTime = _parseTimeOfDay(widget.initialScheduleTime!);
      if (parsedTime != null) {
        _selectedTime = parsedTime;
      }
    }
  }

  TimeOfDay? _parseTimeOfDay(String timeStr) {
    try {
      final clean = timeStr.trim().toUpperCase();
      bool isPm = clean.contains('PM');
      bool isAm = clean.contains('AM');
      String digitsOnly = clean.replaceAll(RegExp(r'[^0-9:]'), '');
      List<String> parts = digitsOnly.split(':');
      if (parts.isNotEmpty) {
        int hour = int.parse(parts[0]);
        int minute = parts.length > 1 ? int.parse(parts[1]) : 0;
        if (isPm && hour < 12) hour += 12;
        if (isAm && hour == 12) hour = 0;
        return TimeOfDay(hour: hour, minute: minute);
      }
    } catch (_) {}
    return null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _instructorController.dispose();
    _durationController.dispose();
    _descriptionController.dispose();
    _meetingUrlController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _NeutralColors.darkSlate,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _NeutralColors.charcoal,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _NeutralColors.darkSlate,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _NeutralColors.charcoal,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _pickVideoFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv'],
        allowMultiple: true,
        withData: false,
        withReadStream: true,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          final existingNames = _videoFiles
              .map((f) => f.name.toLowerCase())
              .toSet();
          for (var file in result.files) {
            if (!existingNames.contains(file.name.toLowerCase())) {
              _videoFiles.add(file);
              _uploadPickedFile(file, 'homeopathy/lessons/videos', 'video');
            }
          }
        });
        _showSuccessSnackBar("Added ${result.files.length} video file(s).");
      }
    } catch (e) {
      debugPrint("Error picking video files: $e");
    }
  }

  Future<void> _pickPdfFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'txt'],
        allowMultiple: true,
        withData: kIsWeb,
        withReadStream: true,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          final existingNames = _pdfFiles
              .map((f) => f.name.toLowerCase())
              .toSet();
          for (var file in result.files) {
            if (!existingNames.contains(file.name.toLowerCase())) {
              _pdfFiles.add(file);
              _uploadPickedFile(file, 'homeopathy/lessons/notes', 'pdf');
            }
          }
        });
        _showSuccessSnackBar("Added ${result.files.length} PDF note(s).");
      }
    } catch (e) {
      debugPrint("Error picking PDF files: $e");
    }
  }

  Future<void> _pickAssignmentFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'zip', 'rar', 'txt'],
        allowMultiple: true,
        withData: kIsWeb,
        withReadStream: true,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          final existingNames = _assignmentFiles
              .map((f) => f.name.toLowerCase())
              .toSet();
          for (var file in result.files) {
            if (!existingNames.contains(file.name.toLowerCase())) {
              _assignmentFiles.add(file);
              _uploadPickedFile(file, 'homeopathy/lessons/assignments', 'raw');
            }
          }
        });
        _showSuccessSnackBar(
          "Added ${result.files.length} assignment file(s).",
        );
      }
    } catch (e) {
      debugPrint("Error picking assignment files: $e");
    }
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: _NeutralColors.darkSlate,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleSave({required bool isPublishing}) async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    if (_uploadingFileNames.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Files are still uploading to S3, please wait a moment...",
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    final title = _titleController.text.trim();
    bool isApiSuccess = false;
    String? apiErrorMessage;

    setState(() => _isSaving = true);
    try {
      final instructor = _instructorController.text.trim();
      final durationInput = _durationController.text.trim();
      final durationOrPages = durationInput.isNotEmpty
          ? (RegExp(r'^\d+$').hasMatch(durationInput)
                ? '$durationInput mins'
                : durationInput)
          : '45 mins';
      final description = _descriptionController.text.trim();
      final status = isPublishing ? 'Published' : 'Draft';
      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
      final timeStr = _selectedTime.format(context);
      final meetingUrl = _meetingUrlController.text.trim();

      // Merge existing server items with newly picked files with full S3 references
      final List<Map<String, dynamic>> videoParts = [
        ..._existingVideoParts.map((vp) {
          final url = (vp['secure_url'] ?? vp['secureUrl'] ?? vp['url'] ?? '')
              .toString();
          final parsed = CloudinaryUploadService.parseCloudinaryUrl(url);
          return <String, dynamic>{
            'url': url,
            'title': (vp['title'] ?? vp['name'] ?? url).toString(),
            'public_id':
                (vp['public_id'] ??
                        vp['publicId'] ??
                        parsed?['public_id'] ??
                        '')
                    .toString(),
            'secure_url': url,
            'resource_type':
                (vp['resource_type'] ??
                        vp['resourceType'] ??
                        parsed?['resource_type'] ??
                        'video')
                    .toString(),
            if (vp['storageProvider'] == 's3') 'storageProvider': 's3',
            if (vp['s3Key'] != null) 's3Key': vp['s3Key'],
            if (vp['fileName'] != null) 'fileName': vp['fileName'],
            if (vp['contentType'] != null) 'contentType': vp['contentType'],
          };
        }),
        ..._videoFiles.map((f) {
          final asset = _uploadedAssets[f.name];
          return <String, dynamic>{
            'url': asset?['secureUrl'] ?? f.name,
            'title': f.name,
            if (asset?['storageProvider'] == 's3') 'storageProvider': 's3',
            if (asset?['s3Key'] != null) 's3Key': asset!['s3Key'],
            if (asset != null) ...asset,
            'resource_type': asset?['resourceType'] ?? 'video',
          };
        }),
      ];
      if (videoParts.isEmpty &&
          _existingVideoPath != null &&
          _existingVideoPath!.isNotEmpty) {
        final parsed = CloudinaryUploadService.parseCloudinaryUrl(
          _existingVideoPath!,
        );
        videoParts.add(<String, dynamic>{
          'url': _existingVideoPath!,
          'title': _existingVideoPath!,
          if (parsed?['public_id'] != null) 'public_id': parsed!['public_id']!,
          'secure_url': parsed?['secure_url'] ?? _existingVideoPath!,
          'resource_type': parsed?['resource_type'] ?? 'video',
        });
      }

      final List<Map<String, dynamic>> pdfNotesList = [
        ..._existingPdfNotes.map((p) {
          final url = (p['secure_url'] ?? p['secureUrl'] ?? p['url'] ?? '')
              .toString();
          final parsed = CloudinaryUploadService.parseCloudinaryUrl(url);
          return <String, dynamic>{
            'url': url,
            'title': (p['title'] ?? p['name'] ?? url).toString(),
            'public_id':
                (p['public_id'] ?? p['publicId'] ?? parsed?['public_id'] ?? '')
                    .toString(),
            'secure_url': url,
            'resource_type':
                (p['resource_type'] ??
                        p['resourceType'] ??
                        parsed?['resource_type'] ??
                        'raw')
                    .toString(),
            if (p['storageProvider'] == 's3') 'storageProvider': 's3',
            if (p['s3Key'] != null) 's3Key': p['s3Key'],
            if (p['fileName'] != null) 'fileName': p['fileName'],
            if (p['contentType'] != null) 'contentType': p['contentType'],
          };
        }),
        ..._pdfFiles.map((f) {
          final asset = _uploadedAssets[f.name];
          return <String, dynamic>{
            'url': asset?['secureUrl'] ?? f.name,
            'title': f.name,
            if (asset?['storageProvider'] == 's3') 'storageProvider': 's3',
            if (asset?['s3Key'] != null) 's3Key': asset!['s3Key'],
            if (asset != null) ...asset,
            'resource_type': asset?['resourceType'] ?? 'raw',
          };
        }),
      ];
      if (pdfNotesList.isEmpty &&
          _existingNotesPath != null &&
          _existingNotesPath!.isNotEmpty) {
        final parsed = CloudinaryUploadService.parseCloudinaryUrl(
          _existingNotesPath!,
        );
        pdfNotesList.add(<String, dynamic>{
          'url': _existingNotesPath!,
          'title': _existingNotesPath!,
          if (parsed?['public_id'] != null) 'public_id': parsed!['public_id']!,
          'secure_url': parsed?['secure_url'] ?? _existingNotesPath!,
          'resource_type': parsed?['resource_type'] ?? 'raw',
        });
      }

      final List<Map<String, dynamic>> assignmentList = [
        ..._existingAttachments.map((a) {
          final url = (a['secure_url'] ?? a['secureUrl'] ?? a['url'] ?? '')
              .toString();
          final parsed = CloudinaryUploadService.parseCloudinaryUrl(url);
          return <String, dynamic>{
            'url': url,
            'title': (a['title'] ?? a['name'] ?? url).toString(),
            'public_id':
                (a['public_id'] ?? a['publicId'] ?? parsed?['public_id'] ?? '')
                    .toString(),
            'secure_url': url,
            'resource_type':
                (a['resource_type'] ??
                        a['resourceType'] ??
                        parsed?['resource_type'] ??
                        'raw')
                    .toString(),
            if (a['storageProvider'] == 's3') 'storageProvider': 's3',
            if (a['s3Key'] != null) 's3Key': a['s3Key'],
            if (a['fileName'] != null) 'fileName': a['fileName'],
            if (a['contentType'] != null) 'contentType': a['contentType'],
          };
        }),
        ..._assignmentFiles.map((f) {
          final asset = _uploadedAssets[f.name];
          return <String, dynamic>{
            'url': asset?['secureUrl'] ?? f.name,
            'title': f.name,
            if (asset?['storageProvider'] == 's3') 'storageProvider': 's3',
            if (asset?['s3Key'] != null) 's3Key': asset!['s3Key'],
            if (asset != null) ...asset,
            'resource_type': asset?['resourceType'] ?? 'raw',
          };
        }),
      ];
      final List<Map<String, dynamic>> allAttachments = [...assignmentList];

      final bool hasVideo = videoParts.isNotEmpty;
      final bool hasPdfNotes = pdfNotesList.isNotEmpty;
      final bool hasAssignment = assignmentList.isNotEmpty;

      String primaryCategory = 'Recorded Video';
      if (meetingUrl.isNotEmpty) {
        primaryCategory = 'Live Class';
      } else if (hasVideo) {
        primaryCategory = 'Recorded Video';
      } else if (hasPdfNotes) {
        primaryCategory = 'PDF Notes';
      } else if (hasAssignment) {
        primaryCategory = 'Assignment';
      }
      final String normalizedLessonType = CourseApiService.normalizeLessonType(
        primaryCategory,
      );

      final String primaryMedia = videoParts.isNotEmpty
          ? (videoParts.first['secure_url'] ?? videoParts.first['url'] ?? '')
          : (pdfNotesList.isNotEmpty
                ? (pdfNotesList.first['secure_url'] ??
                      pdfNotesList.first['url'] ??
                      '')
                : meetingUrl);

      final Map<String, dynamic> body = {
        "lessonTitle": title,
        "lessonType": normalizedLessonType,
        "instructor": instructor,
        "durationOrPages": durationOrPages,
        "description": description,
        "visibility": _selectedVisibility,
        "status": status,
        "scheduleDate": dateStr,
        "scheduleTime": timeStr,
        "meetingUrl": meetingUrl,
        "hasVideo": hasVideo,
        "hasPdfNotes": hasPdfNotes,
        "hasAssignment": hasAssignment,
        "videoParts": videoParts,
        "pdfNotes": pdfNotesList,
        "pdfFiles": pdfNotesList,
        "assignmentFiles": assignmentList,
        "attachments": allAttachments,
        "mediaUrlOrPath": primaryMedia,
      };

      debugPrint('========== RESOURCE CATEGORY DEBUG ==========');
      debugPrint('PDF NOTES:');
      if (pdfNotesList.isEmpty) {
        debugPrint('  (none)');
      } else {
        for (var item in pdfNotesList) {
          debugPrint('  - title: ${item['title']}');
          debugPrint('    url: ${item['url']}');
          debugPrint('    public_id: ${item['public_id']}');
        }
      }
      debugPrint('ATTACHMENTS:');
      if (assignmentList.isEmpty) {
        debugPrint('  (none)');
      } else {
        for (var item in assignmentList) {
          debugPrint('  - title: ${item['title']}');
          debugPrint('    url: ${item['url']}');
          debugPrint('    public_id: ${item['public_id']}');
        }
      }
      debugPrint('=============================================');
      debugPrint('EXACT PAYLOAD BEFORE SAVE: ${json.encode(body)}');

      isApiSuccess = false;
      apiErrorMessage = null;

      if (widget.courseId != null &&
          widget.courseId!.isNotEmpty &&
          widget.moduleId != null &&
          widget.moduleId!.isNotEmpty &&
          widget.lessonId != null &&
          widget.lessonId!.isNotEmpty) {
        try {
          await CourseApiService().updateLesson(
            courseId: widget.courseId!,
            moduleId: widget.moduleId!,
            lessonId: widget.lessonId!,
            lessonTitle: body['lessonTitle'],
            lessonType: body['lessonType'],
            instructor: body['instructor'],
            durationOrPages: body['durationOrPages'],
            description: body['description'],
            status: body['status'],
            visibility: body['visibility'],
            scheduleDate: body['scheduleDate'],
            scheduleTime: body['scheduleTime'],
            mediaUrlOrPath: body['mediaUrlOrPath'],
            videoParts: videoParts,
            meetingUrl: meetingUrl,
            hasVideo: hasVideo,
            hasPdfNotes: hasPdfNotes,
            hasAssignment: hasAssignment,
            pdfNotes: pdfNotesList,
            assignmentFiles: assignmentList,
            attachments: allAttachments,
          );
          isApiSuccess = true;
        } catch (e) {
          debugPrint("API updateLesson exception: $e");
          apiErrorMessage = e.toString();
        }
      } else {
        isApiSuccess = true;
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }

    if (mounted) {
      if (isApiSuccess) {
        widget.onSaved?.call(title);

        final actionText = isPublishing ? 'published' : 'saved as draft';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Lesson "$title" $actionText successfully with multi-resource attachments!',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: _NeutralColors.charcoal,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );

        if (Navigator.canPop(context)) {
          Navigator.pop(context, true);
        } else {
          widget.onBack();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage ?? 'Failed to update lesson. Please try again.',
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 680;

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final timeStr = _selectedTime.format(context);

    return Scaffold(
      backgroundColor: _NeutralColors.slate50,
      body: SafeArea(
        bottom: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 90.0 : 50.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Back Button Toolbar
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Back to Course Details'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _NeutralColors.slate700,
                          side: const BorderSide(color: _NeutralColors.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Header Banner Card
                  Container(
                    padding: EdgeInsets.all(isMobile ? 18 : 24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _NeutralColors.slate200),
                      boxShadow: AppColors.softShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _NeutralColors.slate100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.edit_note_rounded,
                            color: _NeutralColors.darkSlate,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Update Lesson & Multi-Resources',
                                style: AppTextStyles.headlineSmall.copyWith(
                                  color: _NeutralColors.charcoal,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Manage Live links, Recorded videos, PDF Notes, and Assignments simultaneously.',
                                style: AppTextStyles.caption.copyWith(
                                  color: _NeutralColors.slate500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Main Form Grid Card
                  Container(
                    padding: EdgeInsets.all(isMobile ? 18 : 28),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _NeutralColors.slate200),
                      boxShadow: AppColors.softShadow,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. LESSON DETAILS & SETTINGS
                          Row(
                            children: const [
                              Icon(
                                Icons.tune_rounded,
                                size: 18,
                                color: _NeutralColors.darkSlate,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'LESSON DETAILS & SETTINGS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _NeutralColors.slate500,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Divider(
                            height: 1,
                            color: _NeutralColors.slate200,
                          ),
                          const SizedBox(height: 20),

                          // Form Grid Layout
                          if (isMobile) ...[
                            _buildTitleField(),
                            const SizedBox(height: 18),
                            _buildInstructorField(),
                            const SizedBox(height: 18),
                            _buildDateField(dateStr),
                            const SizedBox(height: 18),
                            _buildTimeField(timeStr),
                            const SizedBox(height: 18),
                            _buildDurationField(),
                            const SizedBox(height: 18),
                            _buildVisibilityField(),
                          ] else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildTitleField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildInstructorField()),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildDateField(dateStr)),
                                const SizedBox(width: 16),
                                Expanded(child: _buildTimeField(timeStr)),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildDurationField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildVisibilityField()),
                              ],
                            ),
                          ],

                          const SizedBox(height: 24),

                          // 2. LESSON DESCRIPTION BOX
                          Row(
                            children: const [
                              Icon(
                                Icons.description_outlined,
                                size: 18,
                                color: _NeutralColors.darkSlate,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'LESSON DESCRIPTION',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _NeutralColors.slate500,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Divider(
                            height: 1,
                            color: _NeutralColors.slate200,
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'Description',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: _NeutralColors.charcoal,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _descriptionController,
                            maxLines: 4,
                            decoration: InputDecoration(
                              hintText:
                                  'Provide a detailed summary, key takeaways, and learning objectives for this class...',
                              filled: true,
                              fillColor: _NeutralColors.slate50,
                              contentPadding: const EdgeInsets.all(14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _NeutralColors.slate200,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _NeutralColors.slate200,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _NeutralColors.darkSlate,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 28),

                          // 3. MULTI-RESOURCE INPUT SECTIONS
                          Row(
                            children: const [
                              Icon(
                                Icons.folder_copy_rounded,
                                size: 18,
                                color: _NeutralColors.darkSlate,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'MULTI-RESOURCE ATTACHMENTS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _NeutralColors.slate500,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Divider(
                            height: 1,
                            color: _NeutralColors.slate200,
                          ),
                          const SizedBox(height: 16),

                          // Section A: Live Class URL
                          _buildLiveClassSection(),
                          const SizedBox(height: 20),

                          // Section B: Recorded Video Uploads
                          _buildVideoSection(),
                          const SizedBox(height: 20),

                          // Section C: PDF Notes Uploads
                          _buildPdfNotesSection(),
                          const SizedBox(height: 20),

                          // Section D: Assignment Worksheet Uploads
                          _buildAssignmentSection(),

                          const SizedBox(height: 28),
                          const Divider(
                            height: 1,
                            color: _NeutralColors.slate200,
                          ),
                          const SizedBox(height: 24),

                          if (_uploadingFileNames.isNotEmpty) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.orange.shade400,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.orange,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      "Files are still uploading to S3, please wait a moment...",
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.orange.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // 4. ACTION BUTTONS (Save Draft, Publish Changes)
                          // 4. ACTION BUTTONS (Save Draft, Publish Changes) - Responsive Wrap
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            alignment: WrapAlignment.start,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed:
                                    (_isSaving ||
                                        _uploadingFileNames.isNotEmpty)
                                    ? null
                                    : () => _handleSave(isPublishing: false),
                                icon: const Icon(Icons.save_outlined, size: 18),
                                label: const Text('Save Draft'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _NeutralColors.darkSlate,
                                  side: const BorderSide(
                                    color: _NeutralColors.border,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),

                              ElevatedButton.icon(
                                onPressed:
                                    (_isSaving ||
                                        _uploadingFileNames.isNotEmpty)
                                    ? null
                                    : () => _handleSave(isPublishing: true),
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.publish_rounded,
                                        size: 18,
                                      ),
                                label: Text(
                                  _isSaving
                                      ? 'Publishing...'
                                      : 'Publish Changes',
                                  style: AppTextStyles.button.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _NeutralColors.charcoal,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 26,
                                    vertical: 14,
                                  ),
                                  elevation: 2,
                                  shadowColor: _NeutralColors.charcoal
                                      .withValues(alpha: 0.25),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Class / Lesson Title',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _titleController,
          decoration: InputDecoration(
            hintText: 'e.g. 1.1 Fundamentals of Organon',
            prefixIcon: const Icon(
              Icons.menu_book_outlined,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: _NeutralColors.darkSlate,
                width: 1.5,
              ),
            ),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'Lesson title is required' : null,
        ),
      ],
    );
  }

  Widget _buildInstructorField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Instructor',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _instructorController,
          decoration: InputDecoration(
            hintText: 'e.g. Dr. Renu Sharma',
            prefixIcon: const Icon(
              Icons.person_outline_rounded,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: _NeutralColors.darkSlate,
                width: 1.5,
              ),
            ),
          ),
          validator: (v) => v == null || v.trim().isEmpty
              ? 'Instructor name is required'
              : null,
        ),
      ],
    );
  }

  Widget _buildDateField(String dateStr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Date',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: _NeutralColors.slate50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _NeutralColors.slate200),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 18,
                  color: _NeutralColors.darkSlate,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dateStr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: _NeutralColors.charcoal,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeField(String timeStr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Time',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickTime,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: _NeutralColors.slate50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _NeutralColors.slate200),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 18,
                  color: _NeutralColors.darkSlate,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    timeStr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: _NeutralColors.charcoal,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Duration (mins)',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _durationController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: '45',
            prefixIcon: const Icon(
              Icons.timer_outlined,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: _NeutralColors.darkSlate,
                width: 1.5,
              ),
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Duration is required';
            }
            if (!RegExp(r'^\d+$').hasMatch(v.trim())) {
              return 'Please enter numbers only';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildVisibilityField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Visibility',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _visibilities.contains(_selectedVisibility)
              ? _selectedVisibility
              : _visibilities.first,
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.visibility_outlined,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: _NeutralColors.darkSlate,
                width: 1.5,
              ),
            ),
          ),
          items: _visibilities.map((vis) {
            return DropdownMenuItem(value: vis, child: Text(vis));
          }).toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() => _selectedVisibility = v);
            }
          },
        ),
      ],
    );
  }

  Widget _buildLiveClassSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _NeutralColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _NeutralColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sensors_rounded, size: 20, color: Colors.purple),
              const SizedBox(width: 8),
              Text(
                'Live Class Stream & Meeting Link (Optional)',
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: _NeutralColors.charcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _meetingUrlController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'https://zoom.us/j/123456789 or Google Meet URL',
              prefixIcon: const Icon(Icons.link_rounded, size: 18),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _NeutralColors.slate200),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _NeutralColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _NeutralColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.play_circle_fill_rounded,
                    size: 20,
                    color: Colors.blueAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Recorded Video Files (Optional)',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: _NeutralColors.charcoal,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _pickVideoFiles,
                icon: const Icon(
                  Icons.video_call_rounded,
                  size: 16,
                  color: _NeutralColors.darkSlate,
                ),
                label: Text(
                  'Add Video File',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _NeutralColors.darkSlate),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Existing server-side video parts (prefilled)
          if (_existingVideoParts.isNotEmpty) ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _existingVideoParts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final vp = _existingVideoParts[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _NeutralColors.slate200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.video_library_rounded,
                        color: Colors.blueAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vp['title'] ?? 'Video',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Existing upload',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Preview in browser
                      IconButton(
                        tooltip: 'Open video in browser',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => openDocumentUrl(
                          context,
                          getDocumentUrl(vp),
                          title: vp['title']?.toString(),
                        ),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          size: 18,
                          color: Colors.blueAccent,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Download
                      IconButton(
                        tooltip: 'Download video',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => downloadDocument(
                          context,
                          getDocumentDownloadUrl(vp).isNotEmpty
                              ? getDocumentDownloadUrl(vp)
                              : getDocumentUrl(vp),
                          title: vp['title']?.toString(),
                        ),
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: _NeutralColors.darkSlate,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Remove from list
                      IconButton(
                        tooltip: 'Remove this video',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () =>
                            setState(() => _existingVideoParts.removeAt(index)),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
          ],
          // Newly picked video files
          if (_videoFiles.isNotEmpty) ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _videoFiles.length,
              separatorBuilder: (context, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final file = _videoFiles[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _NeutralColors.slate200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.movie_rounded,
                        color: Colors.blueAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              file.name,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  _uploadingFileNames.contains(file.name)
                                      ? 'Uploading to S3...'
                                      : (_uploadedAssets.containsKey(file.name)
                                            ? 'Uploaded'
                                            : 'New file'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        _uploadingFileNames.contains(file.name)
                                        ? Colors.orange
                                        : (_uploadedAssets.containsKey(
                                                file.name,
                                              )
                                              ? Colors.green
                                              : Colors.blueAccent),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_uploadedAssets.containsKey(file.name)) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${_uploadedAssets[file.name]!['s3Key']})',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green.shade700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_uploadingFileNames.contains(file.name))
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_uploadedAssets.containsKey(file.name))
                        Tooltip(
                          message:
                              "Synced to S3 (${_uploadedAssets[file.name]!['s3Key']})",
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.cloud_done_rounded,
                              size: 16,
                              color: Colors.green.shade500,
                            ),
                          ),
                        ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _videoFiles.removeAt(index)),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          // Legacy single-URL fallback (no list items at all)
          if (_existingVideoParts.isEmpty && _videoFiles.isEmpty) ...[
            if (_existingVideoPath != null && _existingVideoPath!.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _NeutralColors.slate200),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.video_library_rounded,
                      size: 20,
                      color: Colors.blueAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _existingVideoPath!,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Text(
                      'Existing',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              )
            else
              Text(
                'No video attached.',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: _NeutralColors.slate500,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildPdfNotesSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _NeutralColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _NeutralColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.picture_as_pdf_rounded,
                    size: 20,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'PDF Notes & Reference Documents (Optional)',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: _NeutralColors.charcoal,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _pickPdfFiles,
                icon: const Icon(
                  Icons.note_add_rounded,
                  size: 16,
                  color: _NeutralColors.darkSlate,
                ),
                label: Text(
                  'Add PDF Note',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _NeutralColors.darkSlate),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Existing server-side PDF notes (prefilled)
          if (_existingPdfNotes.isNotEmpty) ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _existingPdfNotes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final pdf = _existingPdfNotes[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _NeutralColors.slate200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.redAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pdf['title'] ?? 'Document',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Existing upload',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Preview PDF in browser / in-app viewer
                      IconButton(
                        tooltip: 'Preview PDF',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => openDocumentUrl(
                          context,
                          getDocumentUrl(pdf),
                          title: pdf['title']?.toString(),
                        ),
                        icon: const Icon(
                          Icons.visibility_outlined,
                          size: 18,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Download PDF
                      IconButton(
                        tooltip: 'Download PDF',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => downloadDocument(
                          context,
                          getDocumentDownloadUrl(pdf).isNotEmpty
                              ? getDocumentDownloadUrl(pdf)
                              : getDocumentUrl(pdf),
                          title: pdf['title']?.toString(),
                        ),
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: _NeutralColors.darkSlate,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Remove from list
                      IconButton(
                        tooltip: 'Remove this PDF',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () =>
                            setState(() => _existingPdfNotes.removeAt(index)),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
          ],
          // Newly picked PDF files
          if (_pdfFiles.isNotEmpty) ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _pdfFiles.length,
              separatorBuilder: (context, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final file = _pdfFiles[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _NeutralColors.slate200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.redAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              file.name,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  _uploadingFileNames.contains(file.name)
                                      ? 'Uploading to S3...'
                                      : (_uploadedAssets.containsKey(file.name)
                                            ? 'Uploaded'
                                            : 'New file'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        _uploadingFileNames.contains(file.name)
                                        ? Colors.orange
                                        : (_uploadedAssets.containsKey(
                                                file.name,
                                              )
                                              ? Colors.green
                                              : Colors.redAccent),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_uploadedAssets.containsKey(file.name)) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${_uploadedAssets[file.name]!['s3Key']})',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green.shade700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_uploadingFileNames.contains(file.name))
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_uploadedAssets.containsKey(file.name))
                        Tooltip(
                          message:
                              "Synced to S3 (${_uploadedAssets[file.name]!['s3Key']})",
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.cloud_done_rounded,
                              size: 16,
                              color: Colors.green.shade500,
                            ),
                          ),
                        ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _pdfFiles.removeAt(index)),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          // Legacy single-URL fallback
          if (_existingPdfNotes.isEmpty && _pdfFiles.isEmpty) ...[
            if (_existingNotesPath != null && _existingNotesPath!.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _NeutralColors.slate200),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.picture_as_pdf_rounded,
                      size: 20,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _existingNotesPath!,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Text(
                      'Existing',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              )
            else
              Text(
                'No PDF notes attached.',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: _NeutralColors.slate500,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAssignmentSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _NeutralColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _NeutralColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.assignment_turned_in_rounded,
                    size: 20,
                    color: Colors.orangeAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Assignment & Tasks Worksheets (Optional)',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: _NeutralColors.charcoal,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _pickAssignmentFiles,
                icon: const Icon(
                  Icons.post_add_rounded,
                  size: 16,
                  color: _NeutralColors.darkSlate,
                ),
                label: Text(
                  'Add Assignment',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _NeutralColors.darkSlate),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Existing server-side attachments (prefilled)
          if (_existingAttachments.isNotEmpty) ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _existingAttachments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final att = _existingAttachments[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _NeutralColors.slate200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.assignment_turned_in_rounded,
                        color: Colors.orangeAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              att['title'] ?? 'Attachment',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Existing upload',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Preview / open in browser
                      IconButton(
                        tooltip: 'Open attachment',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => openDocumentUrl(
                          context,
                          getDocumentUrl(att),
                          title: att['title']?.toString(),
                        ),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          size: 18,
                          color: Colors.orangeAccent,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Download
                      IconButton(
                        tooltip: 'Download attachment',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => downloadDocument(
                          context,
                          getDocumentDownloadUrl(att).isNotEmpty
                              ? getDocumentDownloadUrl(att)
                              : getDocumentUrl(att),
                          title: att['title']?.toString(),
                        ),
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: _NeutralColors.darkSlate,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Remove from list
                      IconButton(
                        tooltip: 'Remove this attachment',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => setState(
                          () => _existingAttachments.removeAt(index),
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
          ],
          // Newly picked assignment files
          if (_assignmentFiles.isNotEmpty) ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _assignmentFiles.length,
              separatorBuilder: (context, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final file = _assignmentFiles[index];
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _NeutralColors.slate200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.assignment_rounded,
                        color: Colors.orangeAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              file.name,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  _uploadingFileNames.contains(file.name)
                                      ? 'Uploading to S3...'
                                      : (_uploadedAssets.containsKey(file.name)
                                            ? 'Uploaded'
                                            : 'New file'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        _uploadingFileNames.contains(file.name)
                                        ? Colors.orange
                                        : (_uploadedAssets.containsKey(
                                                file.name,
                                              )
                                              ? Colors.green
                                              : Colors.orangeAccent),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_uploadedAssets.containsKey(file.name)) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${_uploadedAssets[file.name]!['s3Key']})',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green.shade700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_uploadingFileNames.contains(file.name))
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_uploadedAssets.containsKey(file.name))
                        Tooltip(
                          message:
                              "Synced to S3 (${_uploadedAssets[file.name]!['s3Key']})",
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.cloud_done_rounded,
                              size: 16,
                              color: Colors.green.shade500,
                            ),
                          ),
                        ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _assignmentFiles.removeAt(index)),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          if (_existingAttachments.isEmpty && _assignmentFiles.isEmpty)
            Text(
              'No assignment worksheets attached.',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: _NeutralColors.slate500,
              ),
            ),
        ],
      ),
    );
  }
}
