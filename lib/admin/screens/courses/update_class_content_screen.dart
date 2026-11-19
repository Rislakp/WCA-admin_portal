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
import 'widgets/pdf_preview_screen.dart';
import 'widgets/word_preview_screen.dart';

/// Neutral color constants for charcoal / dark slate professional styling
class _NeutralColors {
  static const Color darkSlate = Color(0xFF1E293B); // Primary dark slate
  static const Color charcoal = Color(0xFF0F172A); // Deep charcoal
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate50 = Color(0xFFF8FAFC);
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

  String _assetKey(String category, String fileName) => '${category}_$fileName';

  Map<String, dynamic>? _getAsset(String category, String fileName) {
    return _uploadedAssets[_assetKey(category, fileName)];
  }

  bool _hasAsset(String category, String fileName) {
    return _uploadedAssets.containsKey(_assetKey(category, fileName));
  }

  bool _isUploading(String category, String fileName) {
    return _uploadingFileNames.contains(_assetKey(category, fileName));
  }

  Future<void> _uploadPickedFile(
    PlatformFile file,
    String folder,
    String resourceType, {
    String category = 'attachment',
  }) async {
    final key = _assetKey(category, file.name);
    setState(() {
      _uploadingFileNames.add(key);
      _uploadedAssets.remove(key);
    });
    try {
      final name = file.name;
      final extension = (file.extension != null && file.extension!.isNotEmpty)
          ? file.extension!.toLowerCase()
          : (name.contains('.') ? name.split('.').last.toLowerCase() : '');

      final isVideo = resourceType == 'video' ||
          ['mp4', 'webm', 'avi', 'mov', 'mkv', 'flv', 'wmv'].contains(extension);
      final isPdf = extension == 'pdf' || resourceType == 'pdf';
      final isImage = ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(extension);

      final Map<String, dynamic> asset;
      if (isVideo) {
        asset = await S3MediaUploadService.instance.uploadVideo(file: file);
      } else {
        final s3Type = isPdf ? 'pdf' : (isImage ? 'image' : 'document');
        asset = await S3MediaUploadService.instance.uploadObject(
          file: file,
          resourceType: s3Type,
        );
      }
      if (mounted) {
        setState(() {
          _uploadedAssets[key] = asset;
          _uploadingFileNames.remove(key);
        });
        if (_uploadingFileNames.isEmpty) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
      }
    } catch (e) {
      debugPrint("Error uploading ${file.name}: $e");
      if (mounted) {
        setState(() {
          _uploadedAssets.remove(key);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Failed to upload '${file.name}': ${e.toString().replaceAll('Exception: ', '')}",
            ),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploadingFileNames.remove(key);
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
  String? _selectedVideoFormat;
  bool _isPickingVideo = false;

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

    String rawMeeting = widget.initialMeetingUrl ?? '';
    String? mediaUrl = widget.initialMediaUrl;

    if (widget.lesson != null && widget.lesson is Map) {
      final map = widget.lesson as Map<String, dynamic>;
      if (map['meetingUrl'] != null &&
          map['meetingUrl'].toString().trim().isNotEmpty) {
        rawMeeting = map['meetingUrl'].toString().trim();
      } else if (map['liveLink'] != null &&
          map['liveLink'].toString().trim().isNotEmpty) {
        rawMeeting = map['liveLink'].toString().trim();
      } else if (map['meetingLink'] != null &&
          map['meetingLink'].toString().trim().isNotEmpty) {
        rawMeeting = map['meetingLink'].toString().trim();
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
            _existingVideoParts.add(_existingFileRecord(vp, 'Video'));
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
            _existingPdfNotes.add(_existingFileRecord(pdf, 'Document'));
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
            _existingAttachments.add(_existingFileRecord(a, 'Attachment'));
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
              _existingAttachments.add(_existingFileRecord(a, 'Attachment'));
            } else if (a is String && a.isNotEmpty) {
              _existingAttachments.add({'title': a, 'url': a});
            }
          }
        }
      }
    }

    final String initialMeeting = (DocumentViewerUtils.isMeetingUrl(rawMeeting) &&
            !DocumentViewerUtils.isMediaOrRecordingUrl(rawMeeting))
        ? rawMeeting
        : '';
    _meetingUrlController = TextEditingController(text: initialMeeting);

    if (mediaUrl != null && mediaUrl.isNotEmpty) {
      final cleanMediaLower = mediaUrl.toLowerCase().split('?').first;
      if (cleanMediaLower.endsWith('.pdf') ||
          cleanMediaLower.endsWith('.doc') ||
          cleanMediaLower.endsWith('.docx') ||
          cleanMediaLower.endsWith('.txt')) {
        _existingNotesPath = mediaUrl;
      } else if (cleanMediaLower.endsWith('.mp4') ||
          cleanMediaLower.endsWith('.mov') ||
          cleanMediaLower.endsWith('.avi') ||
          cleanMediaLower.endsWith('.mkv') ||
          cleanMediaLower.endsWith('.webm')) {
        _existingVideoPath = mediaUrl;
      } else if (DocumentViewerUtils.isMeetingUrl(mediaUrl) &&
          !DocumentViewerUtils.isMediaOrRecordingUrl(mediaUrl) &&
          initialMeeting.isEmpty) {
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

    // Detect videoFormat from widget.lesson or existing video parts
    if (widget.lesson != null) {
      if (widget.lesson is Map) {
        final map = widget.lesson as Map<String, dynamic>;
        final initialFormat = (map['videoFormat'] ?? map['format'])
            ?.toString()
            .toLowerCase()
            .replaceAll('.', '')
            .trim();
        if (initialFormat == 'mp4' || initialFormat == 'webm') {
          _selectedVideoFormat = initialFormat;
        }
      } else {
        try {
          final dynamic vf = (widget.lesson as dynamic).videoFormat;
          if (vf != null) {
            final f = vf.toString().toLowerCase().replaceAll('.', '').trim();
            if (f == 'mp4' || f == 'webm') {
              _selectedVideoFormat = f;
            }
          }
        } catch (_) {}
      }
    }

    if (_selectedVideoFormat == null) {
      for (final vp in _existingVideoParts) {
        final title = (vp['title'] ?? vp['fileName'] ?? vp['name'] ?? '')
            .toString()
            .toLowerCase();
        final url = (vp['secure_url'] ?? vp['secureUrl'] ?? vp['url'] ?? '')
            .toString()
            .toLowerCase();
        if (title.endsWith('.webm') ||
            url.endsWith('.webm') ||
            url.contains('.webm?')) {
          _selectedVideoFormat = 'webm';
          break;
        } else if (title.endsWith('.mp4') ||
            url.endsWith('.mp4') ||
            url.contains('.mp4?')) {
          _selectedVideoFormat = 'mp4';
          break;
        }
      }
    }

    if (_selectedVideoFormat == null && _existingVideoPath != null) {
      final p = _existingVideoPath!.toLowerCase();
      if (p.endsWith('.webm') || p.contains('.webm?')) {
        _selectedVideoFormat = 'webm';
      } else if (p.endsWith('.mp4') || p.contains('.mp4?')) {
        _selectedVideoFormat = 'mp4';
      }
    }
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

  Map<String, dynamic> _existingFileRecord(dynamic value, String fallback) {
    if (value is Map) {
      final record = Map<String, dynamic>.from(value);
      record['title'] =
          (value['title'] ??
                  value['name'] ??
                  value['fileName'] ??
                  value['filename'] ??
                  fallback)
              .toString();
      return record;
    }
    final reference = value?.toString() ?? '';
    return {
      'title': reference.isNotEmpty ? reference : fallback,
      'url': reference,
    };
  }

  Future<({String url, String fileName})> _resolveExistingFile(
    Map<dynamic, dynamic> reference,
  ) => DocumentViewerUtils.resolveStoredDocument(
    reference: reference,
    signS3Key: (key) =>
        CourseApiService().getS3MediaAccessUrl(key, courseId: widget.courseId),
  );

  Future<void> _previewExistingFile(Map<String, dynamic> reference) async {
    final tab = WebTabHandler.create();
    try {
      final file = await _resolveExistingFile(reference);
      if (!mounted) {
        tab.close();
        return;
      }
      final title = (reference['title'] ?? file.fileName).toString();
      final mimeType = (reference['mimeType'] ?? reference['mimetype'] ?? '').toString();
      final s3Key = (reference['s3Key'] ?? reference['key'])?.toString();
      final isWord = DocumentViewerUtils.isWordDocument(file.fileName, mimeType: mimeType) ||
          DocumentViewerUtils.isWordDocument(title, mimeType: mimeType) ||
          DocumentViewerUtils.isWordDocument(file.url, mimeType: mimeType);
      if (isWord) {
        final isLegacy = DocumentViewerUtils.isLegacyDoc(file.fileName, mimeType: mimeType) ||
            DocumentViewerUtils.isLegacyDoc(file.url, mimeType: mimeType);
        WordPreviewDialog.show(
          context,
          url: file.url,
          title: title,
          fileName: file.fileName,
          mimeType: mimeType,
          downloadUrl: getDownloadUrl(file.url),
          isLegacyDoc: isLegacy,
          s3Key: s3Key,
          courseId: widget.courseId,
          refreshUrl: (s3Key != null && s3Key.isNotEmpty)
              ? () => CourseApiService().getS3MediaAccessUrl(s3Key, courseId: widget.courseId)
              : null,
          tabHandler: tab,
        );
        return;
      }
      final isPdf = DocumentViewerUtils.isPdf(file.fileName, mimeType: mimeType, url: file.url) ||
          DocumentViewerUtils.isPdf(title, mimeType: mimeType);
      if (isPdf) {
        PDFPreviewScreen.show(
          context,
          pdfUrl: file.url,
          title: title,
          mimeType: mimeType,
          downloadUrl: getDownloadUrl(file.url),
          s3Key: s3Key,
          courseId: widget.courseId,
          tabHandler: tab,
        );
      } else {
        await DocumentViewerUtils.launchDocumentUrl(
          context,
          file.url,
          title: title,
          tabHandler: tab,
        );
      }
    } catch (error) {
      tab.close();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Document unavailable: $error')));
    }
  }

  Future<void> _downloadExistingFile(Map<String, dynamic> reference) async {
    try {
      final file = await _resolveExistingFile(reference);
      if (!mounted) return;
      await DocumentViewerUtils.downloadFile(
        context,
        file.url,
        fileName: file.fileName,
        title: (reference['title'] ?? file.fileName).toString(),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Document unavailable: $error')));
    }
  }

  Future<void> _pickVideoFiles() async {
    if (_isPickingVideo) return;
    if (_selectedVideoFormat == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select a video format (MP4 or WebM) before adding a video file.',
            ),
            backgroundColor: Colors.redAccent,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    _isPickingVideo = true;
    try {
      final expectedExt = _selectedVideoFormat!
          .toLowerCase()
          .replaceAll('.', '')
          .trim();
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [expectedExt],
        allowMultiple: true,
        withData: false,
        withReadStream: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final existingNames = _videoFiles
            .map((f) => f.name.toLowerCase())
            .toSet();
        int addedCount = 0;

        for (var file in result.files) {
          String fileExt = (file.extension ?? '').trim().toLowerCase();
          if (fileExt.isEmpty && file.name.contains('.')) {
            fileExt = file.name.split('.').last.trim().toLowerCase();
          }

          if (fileExt != expectedExt) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Invalid file format: "${file.name}". Selected format is ${_selectedVideoFormat!.toUpperCase()} (.$expectedExt). Please choose a .$expectedExt file.',
                  ),
                  backgroundColor: Colors.redAccent,
                  duration: const Duration(seconds: 4),
                ),
              );
            }
            continue;
          }

          if (file.size <= 0) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Selected video "${file.name}" is empty (0 bytes).',
                  ),
                  backgroundColor: Colors.redAccent,
                  duration: const Duration(seconds: 4),
                ),
              );
            }
            continue;
          }

          if (!existingNames.contains(file.name.toLowerCase())) {
            existingNames.add(file.name.toLowerCase());
            setState(() {
              _videoFiles.add(file);
            });
            _uploadPickedFile(
              file,
              'homeopathy/lessons/videos',
              'video',
              category: 'video',
            );
            addedCount++;
          }
        }

        if (addedCount > 0 && mounted) {
          _showSuccessSnackBar("Added $addedCount video file(s).");
        }
      }
    } catch (e) {
      debugPrint("Error picking video files: $e");
    } finally {
      _isPickingVideo = false;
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
              _uploadPickedFile(
                file,
                'homeopathy/lessons/notes',
                'pdf',
                category: 'notes',
              );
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
              final ext = (file.extension != null && file.extension!.isNotEmpty)
                  ? file.extension!.toLowerCase()
                  : (file.name.contains('.')
                        ? file.name.split('.').last.toLowerCase()
                        : '');
              final resType = ext == 'pdf' ? 'pdf' : 'document';
              _uploadPickedFile(
                file,
                'homeopathy/lessons/assignments',
                resType,
                category: 'assignment',
              );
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

    final failedVideos = _videoFiles.where((f) => !_hasAsset('video', f.name)).toList();
    final failedNotes = _pdfFiles.where((f) => !_hasAsset('notes', f.name)).toList();
    final failedAssignments = _assignmentFiles.where((f) => !_hasAsset('assignment', f.name)).toList();
    if (failedVideos.isNotEmpty || failedNotes.isNotEmpty || failedAssignments.isNotEmpty) {
      final failedName = failedVideos.isNotEmpty
          ? failedVideos.first.name
          : (failedNotes.isNotEmpty ? failedNotes.first.name : failedAssignments.first.name);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Upload incomplete for '$failedName'. Please wait or re-select the file before saving.",
          ),
          backgroundColor: Colors.redAccent,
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
      final rawMeeting = _meetingUrlController.text.trim();
      final meetingUrl = (DocumentViewerUtils.isMeetingUrl(rawMeeting) &&
              !DocumentViewerUtils.isMediaOrRecordingUrl(rawMeeting))
          ? rawMeeting
          : '';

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
            if (vp['videoFormat'] != null) 'videoFormat': vp['videoFormat'],
          };
        }),
        ..._videoFiles.map((f) {
          final asset = _getAsset('video', f.name);
          String? partFormat = _selectedVideoFormat;
          final ext = (f.extension ?? '').toLowerCase();
          if (ext == 'mp4' || ext == 'webm') {
            partFormat = ext;
          }
          return <String, dynamic>{
            'url': asset?['secureUrl'] ?? f.name,
            'title': f.name,
            if (asset?['storageProvider'] == 's3') 'storageProvider': 's3',
            if (asset?['s3Key'] != null) 's3Key': asset!['s3Key'],
            if (asset != null) ...asset,
            'resource_type': asset?['resourceType'] ?? 'video',
            if (partFormat != null) 'videoFormat': partFormat,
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
          final asset = _getAsset('notes', f.name);
          return <String, dynamic>{
            'url': asset?['secureUrl'] ?? f.name,
            'title': f.name,
            if (asset?['storageProvider'] == 's3') 'storageProvider': 's3',
            if (asset?['s3Key'] != null) 's3Key': asset!['s3Key'],
            if (asset != null) ...asset,
            'resource_type': asset?['resourceType'] ?? 'pdf',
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
          final asset = _getAsset('assignment', f.name);
          return <String, dynamic>{
            'url': asset?['secureUrl'] ?? f.name,
            'title': f.name,
            if (asset?['storageProvider'] == 's3') 'storageProvider': 's3',
            if (asset?['s3Key'] != null) 's3Key': asset!['s3Key'],
            if (asset != null) ...asset,
            'resource_type':
                asset?['resourceType'] ??
                (f.name.toLowerCase().endsWith('.pdf') ? 'pdf' : 'document'),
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
                : '');

      final Map<String, dynamic> body = {
        "lessonTitle": title,
        "lessonType": normalizedLessonType,
        "instructor": instructor,
        "durationOrPages": durationOrPages,
        "description": description,
        "visibility": _selectedVisibility,
        "status": status,
        "meetingUrl": meetingUrl,
        "hasVideo": hasVideo,
        "hasPdfNotes": hasPdfNotes,
        "hasAssignment": hasAssignment,
        "videoParts": videoParts,
        if (_selectedVideoFormat != null) "videoFormat": _selectedVideoFormat,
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
            mediaUrlOrPath: body['mediaUrlOrPath'],
            videoParts: videoParts,
            videoFormat: _selectedVideoFormat,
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
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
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
                            color: AppColors.primary,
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
                                color: AppColors.primary,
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
                            _buildDurationField(),
                            const SizedBox(height: 18),
                            _buildVisibilityField(),
                          ] else ...[
                            _buildTitleField(),
                            const SizedBox(height: 18),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildDurationField()),
                              ],
                            ),
                            const SizedBox(height: 18),
                            _buildVisibilityField(),
                          ],

                          const SizedBox(height: 24),

                          // 2. LESSON DESCRIPTION BOX
                          Row(
                            children: const [
                              Icon(
                                Icons.description_outlined,
                                size: 18,
                                color: AppColors.primary,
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
                                  color: AppColors.primary,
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
                                color: AppColors.primary,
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
                                  foregroundColor: AppColors.primary,
                                  side: const BorderSide(
                                    color: AppColors.primary,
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
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 26,
                                    vertical: 14,
                                  ),
                                  elevation: 2,
                                  shadowColor: AppColors.primary.withValues(
                                    alpha: 0.25,
                                  ),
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
              color: AppColors.primary,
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
                color: AppColors.primary,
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
              color: AppColors.primary,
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
                color: AppColors.primary,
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
              color: AppColors.primary,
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
                color: AppColors.primary,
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
              const Icon(
                Icons.sensors_rounded,
                size: 20,
                color: AppColors.primary,
              ),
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
              prefixIcon: const Icon(
                Icons.link_rounded,
                size: 18,
                color: AppColors.primary,
              ),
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
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 540;
              final dropdownWidget = Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _selectedVideoFormat == null
                        ? const Color(0xFFCBD5E1)
                        : AppColors.primary,
                    width: 1,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const ValueKey('video_format_dropdown'),
                    value: _selectedVideoFormat,
                    hint: Text(
                      'Select Format',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _NeutralColors.slate500,
                      ),
                    ),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    dropdownColor: Colors.white,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _NeutralColors.charcoal,
                    ),
                    isDense: true,
                    items: const [
                      DropdownMenuItem<String>(
                        key: ValueKey('video_format_option_mp4'),
                        value: 'mp4',
                        child: Text('MP4 (.mp4)'),
                      ),
                      /* DropdownMenuItem<String>(
                        key: ValueKey('video_format_option_webm'),
                        value: 'webm',
                        child: Text('WebM (.webm)'),
                      ),*/
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedVideoFormat = val;
                      });
                    },
                  ),
                ),
              );

              final addVideoButton = GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _selectedVideoFormat == null
                    ? () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please select a video format (MP4 or WebM) before adding a video file.',
                            ),
                            backgroundColor: Colors.redAccent,
                            duration: Duration(seconds: 3),
                          ),
                        );
                      }
                    : null,
                child: OutlinedButton.icon(
                  key: const ValueKey('add_video_button'),
                  onPressed: _selectedVideoFormat == null
                      ? null
                      : _pickVideoFiles,
                  icon: Icon(
                    Icons.video_call_rounded,
                    size: 16,
                    color: _selectedVideoFormat == null
                        ? Colors.black38
                        : AppColors.primary,
                  ),
                  label: Text(
                    'Add Video File',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _selectedVideoFormat == null
                          ? Colors.black38
                          : AppColors.primary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: _selectedVideoFormat == null
                          ? const Color(0xFFCBD5E1)
                          : AppColors.primary,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                  ),
                ),
              );

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.play_circle_fill_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Recorded Video Files (Optional)',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: _NeutralColors.charcoal,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [dropdownWidget, addVideoButton],
                    ),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.play_circle_fill_rounded,
                        size: 20,
                        color: AppColors.primary,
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
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      dropdownWidget,
                      const SizedBox(width: 8),
                      addVideoButton,
                    ],
                  ),
                ],
              );
            },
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
                        color: AppColors.primary,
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
                        onPressed: () => _previewExistingFile(vp),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Download
                      IconButton(
                        tooltip: 'Download video',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _downloadExistingFile(vp),
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: AppColors.primary,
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
                        color: AppColors.primary,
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
                                              : AppColors.primary),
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
                      if (_isUploading('video', file.name))
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_hasAsset('video', file.name))
                        Tooltip(
                          message:
                              "Synced to S3 (${_getAsset('video', file.name)!['s3Key']})",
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
                        onPressed: () => setState(() {
                          final removed = _videoFiles.removeAt(index);
                          _uploadedAssets.remove(_assetKey('video', removed.name));
                        }),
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
                      color: AppColors.primary,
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
                    color: AppColors.primary,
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
                  color: AppColors.primary,
                ),
                label: Text(
                  'Add PDF Note',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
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
                        color: AppColors.primary,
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
                        onPressed: () => _previewExistingFile(pdf),
                        icon: const Icon(
                          Icons.visibility_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Download PDF
                      IconButton(
                        tooltip: 'Download PDF',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _downloadExistingFile(pdf),
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: AppColors.primary,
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
                        color: AppColors.primary,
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
                                  _isUploading('notes', file.name)
                                      ? 'Uploading to S3...'
                                      : (_hasAsset('notes', file.name)
                                            ? 'Uploaded'
                                            : 'New file'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        _isUploading('notes', file.name)
                                        ? Colors.orange
                                        : (_hasAsset('notes', file.name)
                                              ? Colors.green
                                              : AppColors.primary),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_hasAsset('notes', file.name)) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${_getAsset('notes', file.name)!['s3Key']})',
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
                      if (_isUploading('notes', file.name))
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_hasAsset('notes', file.name))
                        Tooltip(
                          message:
                              "Synced to S3 (${_getAsset('notes', file.name)!['s3Key']})",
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
                        onPressed: () => setState(() {
                          final removed = _pdfFiles.removeAt(index);
                          _uploadedAssets.remove(_assetKey('notes', removed.name));
                        }),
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
                      color: AppColors.primary,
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
                    color: AppColors.primary,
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
                  color: AppColors.primary,
                ),
                label: Text(
                  'Add Assignment',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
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
                        color: AppColors.primary,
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
                        onPressed: () => _previewExistingFile(att),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Download
                      IconButton(
                        tooltip: 'Download attachment',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _downloadExistingFile(att),
                        icon: const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: AppColors.primary,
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
                        color: AppColors.primary,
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
                                  _isUploading('assignment', file.name)
                                      ? 'Uploading to S3...'
                                      : (_hasAsset('assignment', file.name)
                                            ? 'Uploaded'
                                            : 'New file'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        _isUploading('assignment', file.name)
                                        ? Colors.orange
                                        : (_hasAsset('assignment', file.name)
                                              ? Colors.green
                                              : AppColors.primary),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_hasAsset('assignment', file.name)) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${_getAsset('assignment', file.name)!['s3Key']})',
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
                      if (_isUploading('assignment', file.name))
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_hasAsset('assignment', file.name))
                        Tooltip(
                          message:
                              "Synced to S3 (${_getAsset('assignment', file.name)!['s3Key']})",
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
                        onPressed: () => setState(() {
                          final removed = _assignmentFiles.removeAt(index);
                          _uploadedAssets.remove(_assetKey('assignment', removed.name));
                        }),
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
