import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/service/course/course_api_service.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';
import 'package:dio/dio.dart';
import 'package:homeopathy/utils/app_colors.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:universal_html/html.dart' as html;
import '../course_content_screen.dart';
import 'package:video_player/video_player.dart';
import 'dart:io';
import 'package:homeopathy/admin/service/course/live_records_service.dart';

enum VideoUploadState {
  selected,
  uploading,
  uploaded,
  processing,
  ready,
  error,
  cancelled,
}

class AddLessonDialog extends StatefulWidget {
  /// Temporary UI restriction: Controls whether WebM (.webm) format is visible in the video format dropdown.
  /// Set to false to temporarily hide WebM from the Add Lesson modal dropdown while preserving all
  /// backend, upload, validation, metadata resolution, and playback implementations intact.
  /// Set to true to re-enable WebM selection in the future.
  static bool enableWebmFormat = false;

  final bool isEdit;
  final String? courseId;
  final String? courseTitle;
  final String? initialModuleId;
  final String? initialModuleTitle;
  final String? initialLessonId;
  final String? initialLessonTitle;
  final dynamic lesson;
  final String? initialCategory;
  final String? initialLessonType;
  final String? initialStatus;
  final String? initialDurationOrPages;
  final String? initialMediaUrl;
  final String? initialMeetingUrl;
  final List<LessonAttachmentItem>? initialAttachments;
  final Function(Map<String, dynamic> updatedData)? onUpdate;

  const AddLessonDialog({
    super.key,
    this.isEdit = false,
    this.courseId,
    this.courseTitle,
    this.initialModuleId,
    this.initialModuleTitle,
    this.initialLessonId,
    this.initialLessonTitle,
    this.lesson,
    this.initialCategory,
    this.initialLessonType,
    this.initialStatus,
    this.initialDurationOrPages,
    this.initialMediaUrl,
    this.initialMeetingUrl,
    this.initialAttachments,
    this.onUpdate,
  });

  @override
  State<AddLessonDialog> createState() => _AddLessonDialogState();
}

class LessonAttachmentItem {
  static int _idCounter = 0;
  final String id;
  String name;
  String category;
  int sizeInBytes;
  String? localPath;
  Uint8List? bytes;
  String? publicId;
  String? secureUrl;
  String? resourceType;
  Map<String, dynamic>? s3Metadata;
  CancelToken? s3CancelToken;
  bool isUploaded;
  bool isUploading;

  // Optimized Video Upload Tracking Fields
  VideoUploadState uploadState;
  double uploadPercent;
  int bytesUploaded;
  double uploadSpeedBytesPerSec;
  double etaSeconds;
  String? errorMessage;
  CloudinaryCancelToken? cancelToken;
  CloudinaryVideoMetadata? videoMetadata;
  PlatformFile? originalFile;
  String? localBlobUrl;

  LessonAttachmentItem({
    String? id,
    required this.name,
    this.category = 'Video Part 1',
    this.sizeInBytes = 0,
    this.localPath,
    this.bytes,
    this.publicId,
    this.secureUrl,
    this.resourceType,
    this.s3Metadata,
    this.s3CancelToken,
    this.isUploaded = false,
    this.isUploading = false,
    this.uploadState = VideoUploadState.selected,
    this.uploadPercent = 0.0,
    this.bytesUploaded = 0,
    this.uploadSpeedBytesPerSec = 0.0,
    this.etaSeconds = 0.0,
    this.errorMessage,
    this.cancelToken,
    this.videoMetadata,
    this.originalFile,
    this.localBlobUrl,
  }) : id = (id != null && id.isNotEmpty)
           ? id
           : 'att_${DateTime.now().microsecondsSinceEpoch}_${++_idCounter}';

  bool get isVideo =>
      category.toLowerCase().contains('video') ||
      category.startsWith('Video Part') ||
      name.toLowerCase().endsWith('.mp4') ||
      name.toLowerCase().endsWith('.webm') ||
      name.toLowerCase().endsWith('.mov') ||
      name.toLowerCase().endsWith('.avi') ||
      name.toLowerCase().endsWith('.mkv');
}

class _AddLessonDialogState extends State<AddLessonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _moduleController = TextEditingController();
  final _titleController = TextEditingController();
  final _typeController = TextEditingController();
  final _durationController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _selectedModuleId;
  String _selectedCategory = 'Recorded Video';
  final _platformController = TextEditingController();
  bool _recordSession = false;

  final List<LessonAttachmentItem> _attachments = [];
  final List<LessonAttachmentItem> _videoAttachments = [];
  final List<LessonAttachmentItem> _pdfAttachments = [];
  final List<LessonAttachmentItem> _assignmentAttachments = [];

  bool _isPlayingVideo = false;
  // Controllers for each video attachment
  final Map<String, VideoPlayerController> _videoControllers = {};
  int _activeVideoPartIndex = 0;
  final _meetingUrlController = TextEditingController();

  String? _selectedFileName;
  String? _selectedFilePath;
  bool _isNewFileSelected = false;
  String? _selectedVideoFormat;

  String _normalizeCategory(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Recorded Video';
    final str = raw.trim().toLowerCase();
    if (str == 'live' || str.contains('live')) return 'Live Class';
    if (str == 'document' ||
        str == 'pdf' ||
        str.contains('pdf') ||
        str.contains('note') ||
        str.contains('doc')) {
      return 'PDF Notes';
    }
    if (str == 'assignment' || str.contains('assign')) return 'Assignment';
    if (str == 'video' || str.contains('video') || str.contains('recorded')) {
      return 'Recorded Video';
    }
    return 'Recorded Video';
  }

  dynamic _lessonField(String key) {
    final source = widget.lesson;
    if (source == null) return null;
    if (source is Map) return source[key];

    try {
      switch (key) {
        case 'title':
          return (source as dynamic).title;
        case 'durationOrPages':
          return (source as dynamic).durationOrPages;
        case 'description':
          return (source as dynamic).description;
        case 'meetingUrl':
          return (source as dynamic).meetingUrl;
        case 'lessonType':
          return (source as dynamic).rawType;
        case 'status':
          return (source as dynamic).status;
        case 'mediaUrlOrPath':
          return (source as dynamic).mediaUrlOrPath;
        case 'videoFormat':
          return (source as dynamic).videoFormat;
      }
    } catch (_) {}
    return null;
  }

  String _mediaItemName(dynamic item, String fallback) {
    if (item is String) return item;
    if (item is Map) {
      return (item['name'] ??
              item['title'] ??
              item['url'] ??
              item['secure_url'] ??
              item['secureUrl'] ??
              fallback)
          .toString();
    }
    return fallback;
  }

  String _resolveActualVideoFormat(LessonAttachmentItem? item) {
    if (item == null) return '';
    final converted =
        item.s3Metadata?['convertedFormat'] ??
        item.s3Metadata?['targetFormat'] ??
        item.s3Metadata?['videoFormat'];
    if (converted != null && converted.toString().trim().isNotEmpty) {
      return converted.toString().trim().toLowerCase().replaceAll('.', '');
    }

    final url = (item.secureUrl ?? item.s3Metadata?['url'] ?? '')
        .toString()
        .toLowerCase();
    if (url.isNotEmpty) {
      final cleanUrl = url.split('?').first;
      if (cleanUrl.endsWith('.mp4')) return 'mp4';
      if (cleanUrl.endsWith('.webm')) return 'webm';
      if (cleanUrl.endsWith('.mov')) return 'mov';
      if (cleanUrl.endsWith('.avi')) return 'avi';
    }

    final s3Key = (item.s3Metadata?['s3Key'] ?? item.s3Metadata?['key'] ?? '')
        .toString()
        .toLowerCase();
    if (s3Key.isNotEmpty) {
      final cleanKey = s3Key.split('?').first;
      if (cleanKey.endsWith('.mp4')) return 'mp4';
      if (cleanKey.endsWith('.webm')) return 'webm';
      if (cleanKey.endsWith('.mov')) return 'mov';
      if (cleanKey.endsWith('.avi')) return 'avi';
    }

    final ct = (item.s3Metadata?['contentType'] ?? '').toString().toLowerCase();
    if (ct.contains('mp4')) return 'mp4';
    if (ct.contains('webm')) return 'webm';

    final name = item.name.toLowerCase();
    if (name.endsWith('.mp4')) return 'mp4';
    if (name.endsWith('.webm')) return 'webm';
    if (name.endsWith('.mov')) return 'mov';
    if (name.endsWith('.avi')) return 'avi';

    final origName =
        (item.originalFile?.name ??
                item.s3Metadata?['fileName'] ??
                item.s3Metadata?['originalFileName'] ??
                '')
            .toString()
            .toLowerCase();
    if (origName.endsWith('.mp4')) return 'mp4';
    if (origName.endsWith('.webm')) return 'webm';

    return '';
  }

  void _addLessonAttachments(dynamic items, String category) {
    if (items is! List) return;
    for (final item in items) {
      final name = _mediaItemName(item, category);
      if (name.trim().isEmpty) continue;

      if (category.toLowerCase().contains('video')) {
        final rawKey = (item is Map)
            ? (item['s3Key'] ?? item['key'])?.toString().trim()
            : null;
        final rawUrl = (item is Map)
            ? (item['secure_url'] ??
                    item['secureUrl'] ??
                    item['url'] ??
                    item['videoUrl'])
                ?.toString()
                .trim()
            : (item is String ? item.trim() : null);
        if (rawUrl != null &&
            (DocumentViewerUtils.isMeetingUrl(rawUrl) ||
                DocumentViewerUtils.isMeetingUrl(name))) {
          continue;
        }
        if (rawKey != null &&
            !DocumentViewerUtils.isValidVideoS3Key(rawKey) &&
            (rawUrl == null || rawUrl.isEmpty)) {
          continue;
        }
      }
      String? publicId;
      String? secureUrl;
      String? resType;
      Map<String, dynamic>? storageMetadata;
      if (item is Map) {
        publicId = (item['public_id'] ?? item['publicId'])?.toString();
        secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'])
            ?.toString();
        resType = (item['resource_type'] ?? item['resourceType'])?.toString();
        final provider = (item['storageProvider'] ?? item['storage_provider'])
            ?.toString();
        final s3Key = (item['s3Key'] ?? item['key'])?.toString();
        if (provider == 's3' || (s3Key != null && s3Key.isNotEmpty)) {
          storageMetadata = {
            'storageProvider': 's3',
            if (s3Key != null && s3Key.isNotEmpty) 's3Key': s3Key,
            if (resType != null && resType.isNotEmpty) 'resourceType': resType,
            if (secureUrl != null && secureUrl.isNotEmpty)
              'secureUrl': secureUrl,
            if (item['url'] != null) 'url': item['url'],
            'fileName': (item['fileName'] ?? item['originalFileName'] ?? name)
                .toString(),
            'originalFileName':
                (item['originalFileName'] ?? item['fileName'] ?? name)
                    .toString(),
            if (item['contentType'] != null) 'contentType': item['contentType'],
            if (item['size'] != null) 'size': item['size'],
            if (item['fileSize'] != null) 'fileSize': item['fileSize'],
            if (item['uploadStatus'] != null)
              'uploadStatus': item['uploadStatus'],
          };
        }
        if (secureUrl != null && secureUrl.isNotEmpty) {
          final parsed = CloudinaryUploadService.parseCloudinaryUrl(secureUrl);
          if (publicId == null || publicId.isEmpty) {
            publicId = parsed?['public_id'];
          }
          if (resType == null || resType.isEmpty) {
            resType = parsed?['resource_type'];
          }
        }
      }

      // Resource identity is S3 key, Cloudinary public ID, or URL.
      final alreadyExists = _attachments.any((a) {
        if (a.category != category) return false;
        final aS3 = (a.s3Metadata?['s3Key'] ?? a.s3Metadata?['key'])
            ?.toString()
            .trim();
        final curS3 = (storageMetadata?['s3Key'] ?? storageMetadata?['key'])
            ?.toString()
            .trim();
        if (aS3 != null &&
            aS3.isNotEmpty &&
            curS3 != null &&
            curS3.isNotEmpty) {
          return aS3 == curS3;
        }
        if (publicId != null && publicId.isNotEmpty) {
          return a.publicId == publicId;
        }
        return secureUrl != null &&
            secureUrl.isNotEmpty &&
            a.secureUrl == secureUrl;
      });

      if (!alreadyExists) {
        if (category == 'Assignment' &&
            publicId != null &&
            publicId.isNotEmpty) {
          _attachments.removeWhere(
            (a) => a.category == 'PDF Notes' && a.publicId == publicId,
          );
        }
        final hasS3Key =
            storageMetadata != null &&
            (storageMetadata['s3Key'] != null &&
                storageMetadata['s3Key'].toString().trim().isNotEmpty);
        _attachments.add(
          LessonAttachmentItem(
            name: name,
            category: category,
            publicId: publicId,
            secureUrl: secureUrl,
            resourceType: resType,
            s3Metadata: storageMetadata,
            isUploaded: (secureUrl != null && secureUrl.isNotEmpty) || hasS3Key,
            uploadState: hasS3Key
                ? VideoUploadState.ready
                : (secureUrl != null && secureUrl.isNotEmpty
                      ? VideoUploadState.uploaded
                      : VideoUploadState.selected),
          ),
        );
      }
    }
  }

  static List<Map<String, dynamic>> _dedupeMediaItems(
    List<Map<String, dynamic>> list,
  ) {
    final seen = <String>{};
    final result = <Map<String, dynamic>>[];
    for (final item in list) {
      final s3Key = (item['s3Key'] ?? item['key'])?.toString().trim();
      final pubId = (item['public_id'] ?? item['publicId'])?.toString().trim();
      final itemId = item['id']?.toString().trim();
      final title = (item['title'] ?? item['name'] ?? item['fileName'])
          ?.toString()
          .trim();
      final secUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'])
          ?.toString()
          .trim();

      String? key;
      if (s3Key != null && s3Key.isNotEmpty) {
        key = 's3:$s3Key';
      } else if (pubId != null && pubId.isNotEmpty) {
        key = 'id:$pubId';
      } else if (itemId != null && itemId.isNotEmpty) {
        key = 'item:$itemId';
      } else if (title != null && title.isNotEmpty) {
        final size = (item['size'] ?? item['fileSize'] ?? '')
            ?.toString()
            .trim();
        key = 'file:$title:$size';
      } else if (secUrl != null && secUrl.isNotEmpty) {
        key = 'url:$secUrl';
      }

      if (key == null || seen.add(key)) {
        result.add(item);
      }
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    final lessonTitle = _lessonField('title')?.toString() ?? '';
    final lessonDuration = _lessonField('durationOrPages')?.toString() ?? '';
    final lessonDescription = _lessonField('description')?.toString() ?? '';
    final lessonMeetingUrl = _lessonField('meetingUrl')?.toString() ?? '';
    final lessonMediaUrl = _lessonField('mediaUrlOrPath')?.toString() ?? '';

    if (widget.initialModuleId != null && widget.initialModuleId!.isNotEmpty) {
      _selectedModuleId = widget.initialModuleId;
    }
    if (widget.initialModuleTitle != null &&
        widget.initialModuleTitle!.isNotEmpty) {
      _moduleController.text = widget.initialModuleTitle!;
    }
    if (widget.initialLessonTitle != null &&
        widget.initialLessonTitle!.isNotEmpty) {
      _titleController.text = widget.initialLessonTitle!;
    } else if (lessonTitle.isNotEmpty) {
      _titleController.text = lessonTitle;
    }
    if (widget.initialDurationOrPages != null &&
        widget.initialDurationOrPages!.isNotEmpty) {
      _durationController.text = widget.initialDurationOrPages!;
    } else if (lessonDuration.isNotEmpty) {
      _durationController.text = lessonDuration;
    }

    if (lessonDescription.isNotEmpty) {
      _descriptionController.text = lessonDescription;
    }
    final rawMeeting = (widget.initialMeetingUrl != null &&
            widget.initialMeetingUrl!.isNotEmpty)
        ? widget.initialMeetingUrl!
        : lessonMeetingUrl;
    if (rawMeeting.isNotEmpty &&
        DocumentViewerUtils.isMeetingUrl(rawMeeting) &&
        !DocumentViewerUtils.isMediaOrRecordingUrl(rawMeeting)) {
      _meetingUrlController.text = rawMeeting;
    } else {
      _meetingUrlController.text = '';
    }

    final rawRecord =
        _lessonField('recordSession') ??
        _lessonField('record') ??
        _lessonField('isRecording');
    if (rawRecord is bool) {
      _recordSession = rawRecord;
    } else if (rawRecord != null) {
      _recordSession = rawRecord.toString().toLowerCase() == 'true';
    }

    String? categorySource = widget.initialCategory ?? widget.initialLessonType;
    if (widget.lesson != null) {
      if (widget.lesson is Map) {
        categorySource ??=
            widget.lesson['lessonType']?.toString() ??
            widget.lesson['type']?.toString();
      } else {
        categorySource ??= _lessonField('lessonType')?.toString();
      }
    }
    _selectedCategory = _normalizeCategory(categorySource);

    final candMedia = (widget.initialMediaUrl != null &&
            widget.initialMediaUrl!.isNotEmpty)
        ? widget.initialMediaUrl!
        : lessonMediaUrl;
    final candMediaLower = candMedia.toLowerCase().split('?').first;
    final isCandVideo = candMediaLower.endsWith('.mp4') ||
        candMediaLower.endsWith('.webm') ||
        candMediaLower.endsWith('.m4v') ||
        candMediaLower.endsWith('.mov') ||
        candMediaLower.endsWith('.avi') ||
        candMediaLower.endsWith('.mkv');
    if (isCandVideo && !DocumentViewerUtils.isMeetingUrl(candMedia)) {
      _selectedFileName = candMedia;
    }

    if (widget.initialAttachments != null &&
        widget.initialAttachments!.isNotEmpty) {
      _attachments.addAll(widget.initialAttachments!);
    } else if (widget.isEdit) {
      final source = widget.lesson;
      if (source is Map) {
        _addLessonAttachments(source['videoParts'], 'Video Part 1');
        _addLessonAttachments(
          source['pdfNotes'] ?? source['pdfFiles'],
          'PDF Notes',
        );
        _addLessonAttachments(
          source['assignmentFiles'] ?? source['assignments'],
          'Assignment',
        );
        _addLessonAttachments(source['attachments'], 'Attachment');
      } else if (source != null) {
        try {
          final model = source as dynamic;
          _addLessonAttachments(model.videoParts, 'Video Part 1');
          _addLessonAttachments(model.pdfFiles, 'PDF Notes');
          _addLessonAttachments(model.assignmentFiles, 'Assignment');
          _addLessonAttachments(model.attachments, 'Attachment');
        } catch (_) {}
      }
      if (_attachments.isEmpty &&
          lessonMediaUrl.isNotEmpty &&
          _selectedCategory == 'Recorded Video' &&
          isCandVideo &&
          !DocumentViewerUtils.isMeetingUrl(lessonMediaUrl)) {
        _attachments.add(
          LessonAttachmentItem(name: lessonMediaUrl, category: 'Video Part 1'),
        );
      }
    }

    for (var att in _attachments) {
      final cat = att.category.toLowerCase();
      final name = att.name.toLowerCase();
      if (cat.contains('video') ||
          cat.startsWith('video part') ||
          cat == 'recorded video' ||
          name.endsWith('.mp4') ||
          name.endsWith('.webm') ||
          name.endsWith('.mov') ||
          name.endsWith('.avi') ||
          name.endsWith('.mkv')) {
        if (!_videoAttachments.contains(att)) {
          _videoAttachments.add(att);
        }
      } else if (cat == 'assignment' || cat.contains('assign')) {
        if (!_assignmentAttachments.contains(att)) {
          _assignmentAttachments.add(att);
        }
      } else if (cat == 'pdf notes' ||
          cat == 'pdf' ||
          cat.contains('pdf note')) {
        if (!_pdfAttachments.contains(att)) {
          _pdfAttachments.add(att);
        }
      }
    }

    final initialFormat = _lessonField(
      'videoFormat',
    )?.toString().toLowerCase().replaceAll('.', '').trim();
    if (initialFormat == 'mp4' || initialFormat == 'webm') {
      _selectedVideoFormat = initialFormat;
    }
    if (_selectedVideoFormat == null) {
      for (var att in _videoAttachments) {
        final actual = _resolveActualVideoFormat(att);
        if (actual == 'webm' || actual == 'mp4') {
          _selectedVideoFormat = actual;
          break;
        }
      }
    }
    // Temporary UI restriction: if WebM format is disabled and the selected format
    // is WebM when the modal opens, fall back safely to MP4 without breaking form state or validation.
    if (!AddLessonDialog.enableWebmFormat && _selectedVideoFormat == 'webm') {
      _selectedVideoFormat = 'mp4';
    }
  }

  @override
  void dispose() {
    _moduleController.dispose();
    _titleController.dispose();
    _typeController.dispose();
    _durationController.dispose();
    _descriptionController.dispose();
    _meetingUrlController.dispose();
    _platformController.dispose();
    // Dispose video controllers
    for (var controller in _videoControllers.values) {
      controller.dispose();
    }
    // Cancel uploads and revoke blob URLs
    for (final item in [
      ..._attachments,
      ..._videoAttachments,
      ..._pdfAttachments,
    ]) {
      item.cancelToken?.cancel();
      item.s3CancelToken?.cancel('Dialog disposed');
      if (kIsWeb && item.localBlobUrl != null) {
        try {
          html.Url.revokeObjectUrl(item.localBlobUrl!);
        } catch (_) {}
      }
    }
    super.dispose();
  }

  bool _isPickingFile = false;
  bool _isSaving = false;
  bool _isUploading = false;

  /// Names of non-video files (PDF notes, assignments, attachments) that have
  /// no stored location: their upload failed or never finished.
  List<String> _filesNotUploaded() {
    bool hasLocation(LessonAttachmentItem a) {
      final key = (a.s3Metadata?['s3Key'] ?? a.s3Metadata?['key'] ?? '')
          .toString()
          .trim();
      final url = (a.secureUrl ?? '').trim();
      return key.isNotEmpty || url.startsWith('http') || url.contains('/');
    }

    final files = <LessonAttachmentItem>{
      ..._pdfAttachments,
      ..._assignmentAttachments,
      ..._attachments.where((a) => !_videoAttachments.contains(a)),
    };
    return files
        .where((a) => a.errorMessage != null || !hasLocation(a))
        .map((a) => a.name)
        .toList();
  }

  bool get isUploading =>
      _isUploading ||
      _attachments.any((a) => a.isUploading) ||
      _videoAttachments.any((a) => a.isUploading) ||
      _pdfAttachments.any((a) => a.isUploading) ||
      _assignmentAttachments.any((a) => a.isUploading);

  Future<void> _uploadVideoDirectSignedAsync(
    LessonAttachmentItem item,
    PlatformFile file,
  ) async {
    item.uploadState = VideoUploadState.uploading;
    item.isUploading = true;
    item.uploadPercent = 0.0;
    item.errorMessage = null;

    final cancelToken = CloudinaryCancelToken();
    item.cancelToken = cancelToken;
    final s3Cancel = CancelToken();
    item.s3CancelToken = s3Cancel;

    if (mounted) {
      setState(() {
        _isUploading = true;
      });
    }

    try {
      debugPrint(
        '[AddLessonDialog] Starting direct signed video upload for ${file.name} (${file.size} bytes)',
      );

      final startTime = DateTime.now();
      final metadata = await S3MediaUploadService.instance.uploadVideo(
        file: file,
        cancelToken: s3Cancel,
        onProgress: (progress) {
          if (mounted) {
            final elapsed =
                DateTime.now().difference(startTime).inMilliseconds / 1000.0;
            final uploaded = (file.size * progress).round();
            setState(() {
              item.uploadPercent = progress * 100;
              item.bytesUploaded = uploaded;
              if (elapsed > 0 && uploaded > 0) {
                final speed = uploaded / elapsed;
                item.uploadSpeedBytesPerSec = speed;
                final remaining = file.size - uploaded;
                item.etaSeconds = speed > 0 ? (remaining / speed) : 0.0;
              }
            });
          }
        },
      );

      if (mounted) {
        // State 1: Uploaded (Storage received all bytes)
        setState(() {
          item.uploadPercent = 100.0;
          item.uploadState = VideoUploadState.uploaded;
        });

        // State 2: Processing
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted && !cancelToken.isCancelled && !s3Cancel.isCancelled) {
          setState(() {
            item.uploadState = VideoUploadState.processing;
          });
          await Future.delayed(const Duration(milliseconds: 500));
        }

        // State 3: Ready
        if (mounted && !cancelToken.isCancelled && !s3Cancel.isCancelled) {
          setState(() {
            item.s3Metadata = metadata;
            item.secureUrl = (metadata['secureUrl'] ?? metadata['url'])
                ?.toString();
            item.resourceType = 'video';
            item.isUploaded = true;
            item.isUploading = false;
            item.localPath = null;
            item.bytes = null;
            item.uploadState = VideoUploadState.ready;
            _isUploading =
                _attachments.any((a) => a.isUploading) ||
                _videoAttachments.any((a) => a.isUploading) ||
                _pdfAttachments.any((a) => a.isUploading) ||
                _assignmentAttachments.any((a) => a.isUploading);
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Video ready: ${item.name}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
      debugPrint('[AddLessonDialog] S3 multipart video upload completed.');
    } catch (e) {
      debugPrint(
        '[AddLessonDialog] Direct signed upload error for ${item.name}: $e',
      );
      if (mounted) {
        setState(() {
          item.isUploading = false;
          if (cancelToken.isCancelled || s3Cancel.isCancelled) {
            item.uploadState = VideoUploadState.cancelled;
            item.errorMessage = 'Upload cancelled by user.';
          } else {
            item.uploadState = VideoUploadState.error;
            String rawError = e.toString().replaceAll('Exception: ', '');
            if (e is DioException) {
              final respData = e.response?.data;
              if (respData is Map) {
                final msg =
                    respData['message'] ?? respData['error'] ?? respData['msg'];
                if (msg != null && msg.toString().trim().isNotEmpty) {
                  rawError = msg.toString().trim();
                }
              } else if (respData is String && respData.trim().isNotEmpty) {
                rawError = respData.trim();
              }
            }
            if (rawError.contains('401') ||
                rawError.toLowerCase().contains('unauthorized')) {
              item.errorMessage = 'Authorization failed. Please sign in again.';
            } else if (rawError.contains('SocketException') ||
                rawError.toLowerCase().contains('network') ||
                rawError.toLowerCase().contains('connection')) {
              item.errorMessage =
                  'Network connection interrupted. Please check your connection and retry.';
            } else if (rawError.contains('413')) {
              item.errorMessage = 'File size exceeds server upload limit.';
            } else {
              item.errorMessage = rawError;
            }
          }
          _isUploading =
              _attachments.any((a) => a.isUploading) ||
              _videoAttachments.any((a) => a.isUploading) ||
              _pdfAttachments.any((a) => a.isUploading) ||
              _assignmentAttachments.any((a) => a.isUploading);
        });
      }
    }
  }

  void _cancelVideoUpload(LessonAttachmentItem item) {
    if (item.cancelToken != null && !item.cancelToken!.isCancelled) {
      item.cancelToken!.cancel();
    }
    item.s3CancelToken?.cancel('Upload cancelled');
    setState(() {
      item.isUploading = false;
      item.uploadState = VideoUploadState.cancelled;
      item.errorMessage = 'Upload cancelled.';
      _isUploading =
          _attachments.any((a) => a.isUploading) ||
          _videoAttachments.any((a) => a.isUploading) ||
          _pdfAttachments.any((a) => a.isUploading) ||
          _assignmentAttachments.any((a) => a.isUploading);
    });
  }

  void _retryVideoUpload(LessonAttachmentItem item) {
    if (item.isUploading || item.isUploaded) return;
    if (item.originalFile != null) {
      if (item.s3CancelToken != null && !item.s3CancelToken!.isCancelled) {
        item.s3CancelToken!.cancel('Retrying upload');
      }
      setState(() {
        item.errorMessage = null;
        item.uploadPercent = 0.0;
        item.bytesUploaded = 0;
        item.uploadSpeedBytesPerSec = 0.0;
        item.etaSeconds = 0.0;
        item.uploadState = VideoUploadState.uploading;
      });
      _uploadVideoDirectSignedAsync(item, item.originalFile!);
    }
  }

  void _retryPdfUpload(LessonAttachmentItem item) {
    if (item.originalFile != null) {
      setState(() {
        item.errorMessage = null;
        item.uploadPercent = 0.0;
        item.isUploading = true;
      });
      _uploadAttachmentAsync(
        item,
        item.originalFile!,
        'homeopathy/lessons/notes',
      );
    }
  }

  Future<void> _uploadAttachmentAsync(
    LessonAttachmentItem item,
    PlatformFile file,
    String folder,
  ) async {
    item.isUploading = true;
    final cancelToken = CancelToken();
    item.s3CancelToken = cancelToken;
    if (mounted) {
      setState(() {
        _isUploading = true;
      });
    }
    try {
      final fileName = file.name;
      final ext = (file.extension != null && file.extension!.isNotEmpty)
          ? file.extension!.toLowerCase()
          : (fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '');
      final isVideo =
          item.category.toLowerCase().contains('video') ||
          ['mp4', 'webm', 'avi', 'mov', 'mkv', 'flv', 'wmv'].contains(ext);
      final isPdf = ext == 'pdf';
      final isImage = [
        'jpg',
        'jpeg',
        'png',
        'gif',
        'webp',
      ].contains(ext);
      final String s3ResourceType = isVideo
          ? 'video'
          : (isPdf ? 'pdf' : (isImage ? 'image' : 'document'));

      final metadata = isVideo
          ? await S3MediaUploadService.instance.uploadVideo(
              file: file,
              cancelToken: cancelToken,
              onProgress: (progress) {
                if (mounted) {
                  setState(() => item.uploadPercent = progress * 100);
                }
              },
            )
          : await S3MediaUploadService.instance.uploadObject(
              file: file,
              resourceType: s3ResourceType,
              cancelToken: cancelToken,
              onProgress: (progress) {
                if (mounted) {
                  setState(() => item.uploadPercent = progress * 100);
                }
              },
            );
      if (mounted) {
        setState(() {
          if (metadata['storageProvider'] == 's3') {
            item.s3Metadata = metadata;
          }
          if (metadata['public_id'] != null) {
            item.publicId = metadata['public_id'].toString();
          }
          item.secureUrl = (metadata['secureUrl'] ?? metadata['url'])
              ?.toString();
          item.resourceType = metadata['resourceType']?.toString();
          item.isUploaded = true;
          item.isUploading = false;
          item.errorMessage = null;
          _isUploading =
              _attachments.any((a) => a.isUploading) ||
              _videoAttachments.any((a) => a.isUploading) ||
              _pdfAttachments.any((a) => a.isUploading) ||
              _assignmentAttachments.any((a) => a.isUploading);
        });
        if (!_isUploading) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
      }
      debugPrint("Uploaded media to S3: ${item.name}");
    } catch (e) {
      debugPrint("Upload error for ${item.name}: $e");
      if (mounted) {
        setState(() {
          item.isUploading = false;
          if (cancelToken.isCancelled) {
            item.errorMessage = 'Upload cancelled.';
          } else {
            item.errorMessage = e.toString().replaceAll('Exception: ', '');
          }
          _isUploading =
              _attachments.any((a) => a.isUploading) ||
              _videoAttachments.any((a) => a.isUploading) ||
              _pdfAttachments.any((a) => a.isUploading) ||
              _assignmentAttachments.any((a) => a.isUploading);
        });
      }
    } finally {
      item.isUploading = false;
      if (mounted) {
        setState(() {
          _isUploading =
              _attachments.any((a) => a.isUploading) ||
              _videoAttachments.any((a) => a.isUploading) ||
              _pdfAttachments.any((a) => a.isUploading) ||
              _assignmentAttachments.any((a) => a.isUploading);
        });
        if (!_isUploading) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        }
      }
    }
  }

  Future<void> _pickVideoFiles() async {
    if (_isPickingFile) return;
    if (_selectedVideoFormat == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select a video format (MP4 or WebM) before choosing a video file.',
            ),
            backgroundColor: Colors.redAccent,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    _isPickingFile = true;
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
        final newItems = <LessonAttachmentItem>[];
        final uploadTasks =
            <({LessonAttachmentItem item, PlatformFile file})>[];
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
          String? filePath;
          try {
            if (!kIsWeb) {
              filePath = file.path;
            }
          } catch (_) {
            filePath = null;
          }
          String? blobUrl;
          if (kIsWeb && file.bytes != null && file.bytes!.isNotEmpty) {
            try {
              final mimeType = expectedExt == 'webm'
                  ? 'video/webm'
                  : 'video/mp4';
              final blob = html.Blob([file.bytes], mimeType);
              blobUrl = html.Url.createObjectUrlFromBlob(blob);
            } catch (_) {}
          }
          final item = LessonAttachmentItem(
            name: file.name,
            category:
                'Video Part ${_videoAttachments.length + newItems.length + 1}',
            sizeInBytes: file.size,
            localPath: filePath,
            bytes: null,
            originalFile: file,
            localBlobUrl: blobUrl,
            uploadState: VideoUploadState.selected,
            isUploading: true,
          );
          newItems.add(item);
          uploadTasks.add((item: item, file: file));
        }

        if (newItems.isNotEmpty) {
          setState(() {
            _attachments.removeWhere(
              (a) =>
                  a.category.startsWith('Video Part') ||
                  a.category == 'Recorded Video' ||
                  _videoAttachments.contains(a),
            );
            for (final oldItem in _videoAttachments) {
              oldItem.cancelToken?.cancel();
              if (kIsWeb && oldItem.localBlobUrl != null) {
                try {
                  html.Url.revokeObjectUrl(oldItem.localBlobUrl!);
                } catch (_) {}
              }
            }
            _videoAttachments.clear();
            _videoAttachments.addAll(newItems);
            _attachments.addAll(newItems);
            if (newItems.isNotEmpty) {
              _selectedFileName = newItems.last.name;
            }
            _isNewFileSelected = true;
            _isUploading = true;
          });

          for (final task in uploadTasks) {
            _uploadVideoDirectSignedAsync(task.item, task.file);
          }
        }
      }
    } catch (e) {
      debugPrint("Error picking video files: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  bool _isDuplicatePdf(PlatformFile file) {
    final fileName = file.name.trim().toLowerCase();
    for (final existing in _pdfAttachments) {
      if (!kIsWeb &&
          file.path != null &&
          file.path!.isNotEmpty &&
          existing.localPath != null &&
          existing.localPath!.isNotEmpty &&
          file.path == existing.localPath) {
        return true;
      }
      final existingName = existing.name.trim().toLowerCase();
      if (existingName == fileName) {
        if (file.size > 0 &&
            existing.sizeInBytes > 0 &&
            file.size == existing.sizeInBytes) {
          return true;
        }
        if (file.size <= 0 || existing.sizeInBytes <= 0) {
          return true;
        }
      }
    }
    return false;
  }

  Future<void> _pickPdfFiles() async {
    if (_isPickingFile) return;
    _isPickingFile = true;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'ppt',
          'pptx',
          'txt',
          'jpg',
          'jpeg',
          'png',
          'webp',
        ],
        allowMultiple: true,
        withData: kIsWeb,
        withReadStream: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final newItems = <LessonAttachmentItem>[];
        final uploadTasks =
            <({LessonAttachmentItem item, PlatformFile file})>[];
        for (var file in result.files) {
          if (_isDuplicatePdf(file)) {
            continue;
          }
          String? filePath;
          try {
            if (!kIsWeb) {
              filePath = file.path;
            }
          } catch (_) {
            filePath = null;
          }
          final item = LessonAttachmentItem(
            name: file.name,
            category: 'PDF Notes',
            sizeInBytes: file.size,
            localPath: filePath,
            bytes: file.bytes,
            originalFile: file,
            isUploading: true,
          );
          newItems.add(item);
          uploadTasks.add((item: item, file: file));
        }

        if (newItems.isNotEmpty) {
          setState(() {
            _pdfAttachments.addAll(newItems);
            _attachments.addAll(newItems);
            _isUploading = true;
          });

          for (final task in uploadTasks) {
            _uploadAttachmentAsync(
              task.item,
              task.file,
              'homeopathy/lessons/notes',
            );
          }
        }
      }
    } catch (e) {
      debugPrint("Error picking PDF files: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  Future<void> _pickAssignmentFiles() async {
    if (_isPickingFile) return;
    _isPickingFile = true;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'doc',
          'docx',
          'ppt',
          'pptx',
          'xls',
          'xlsx',
          'zip',
          'rar',
          'txt',
          'jpg',
          'jpeg',
          'png',
          'webp',
        ],
        allowMultiple: true,
        withData: kIsWeb,
        withReadStream: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final newItems = <LessonAttachmentItem>[];
        final uploadTasks =
            <({LessonAttachmentItem item, PlatformFile file})>[];
        for (var file in result.files) {
          // Defensive validation: on Flutter Web, the file picker must provide
          // either bytes (withData: true) or a readStream. Without one of these
          // the S3 upload service cannot read the file and throws
          // "File bytes are missing." Show a friendly message and skip the file.
          final bool hasReadable = (file.bytes != null) ||
              (file.readStream != null) ||
              (!kIsWeb && file.path != null && file.path!.isNotEmpty);
          if (!hasReadable) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Unable to read the selected file. Please re-select it and try again.',
                  ),
                  backgroundColor: Colors.redAccent,
                  duration: Duration(seconds: 4),
                ),
              );
            }
            continue; // skip unreadable files
          }

          String? filePath;
          try {
            if (!kIsWeb) {
              filePath = file.path;
            }
          } catch (_) {
            filePath = null;
          }
          final item = LessonAttachmentItem(
            name: file.name,
            category: 'Assignment',
            sizeInBytes: file.size,
            localPath: filePath,
            bytes: file.bytes,
            originalFile: file,
            isUploading: true,
          );
          newItems.add(item);
          uploadTasks.add((item: item, file: file));
        }

        setState(() {
          _attachments.removeWhere(
            (a) =>
                a.category == 'Assignment' ||
                _assignmentAttachments.contains(a),
          );
          _assignmentAttachments.clear();
          _assignmentAttachments.addAll(newItems);
          _attachments.addAll(newItems);
          _isUploading = true;
        });

        for (final task in uploadTasks) {
          _uploadAttachmentAsync(
            task.item,
            task.file,
            'homeopathy/lessons/assignments',
          );
        }
      }
    } catch (e) {
      debugPrint("Error picking assignment files: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  Future<void> _replaceActiveVideo([int? targetIndex]) async {
    if (_isPickingFile) return;
    if (_selectedVideoFormat == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select a video format (MP4 or WebM) before choosing a video file.',
            ),
            backgroundColor: Colors.redAccent,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }
    _isPickingFile = true;
    try {
      final expectedExt = _selectedVideoFormat!
          .toLowerCase()
          .replaceAll('.', '')
          .trim();
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [expectedExt],
        allowMultiple: false,
        withData: false,
        withReadStream: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final picked = result.files.first;
        String fileExt = (picked.extension ?? '').trim().toLowerCase();
        if (fileExt.isEmpty && picked.name.contains('.')) {
          fileExt = picked.name.split('.').last.trim().toLowerCase();
        }
        if (fileExt != expectedExt) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Invalid file format: "${picked.name}". Selected format is ${_selectedVideoFormat!.toUpperCase()} (.$expectedExt). Please choose a .$expectedExt file.',
                ),
                backgroundColor: Colors.redAccent,
                duration: const Duration(seconds: 4),
              ),
            );
          }
          return;
        }

        if (picked.size <= 0) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Selected video "${picked.name}" is empty (0 bytes).',
                ),
                backgroundColor: Colors.redAccent,
                duration: const Duration(seconds: 4),
              ),
            );
          }
          return;
        }
        String? filePath;
        try {
          if (!kIsWeb) {
            filePath = picked.path;
          }
        } catch (_) {
          filePath = null;
        }

        String? blobUrl;
        if (kIsWeb && picked.bytes != null && picked.bytes!.isNotEmpty) {
          try {
            final mimeType = expectedExt == 'webm' ? 'video/webm' : 'video/mp4';
            final blob = html.Blob([picked.bytes], mimeType);
            blobUrl = html.Url.createObjectUrlFromBlob(blob);
          } catch (_) {}
        }

        final int idx = targetIndex ?? _activeVideoPartIndex;
        final partNumber = (idx >= 0 && idx < _videoAttachments.length)
            ? (idx + 1)
            : 1;

        final pickedItem = LessonAttachmentItem(
          name: picked.name,
          category: 'Video Part $partNumber',
          sizeInBytes: picked.size,
          localPath: filePath,
          bytes: null,
          originalFile: picked,
          localBlobUrl: blobUrl,
          uploadState: VideoUploadState.selected,
          isUploading: true,
        );

        setState(() {
          _selectedFileName = picked.name;
          _selectedFilePath = filePath;
          _isNewFileSelected = true;
          _isUploading = true;

          if (idx >= 0 && idx < _videoAttachments.length) {
            final oldItem = _videoAttachments[idx];
            oldItem.cancelToken?.cancel();
            if (kIsWeb && oldItem.localBlobUrl != null) {
              try {
                html.Url.revokeObjectUrl(oldItem.localBlobUrl!);
              } catch (_) {}
            }
            _videoAttachments[idx] = pickedItem;
            final attIdx = _attachments.indexOf(oldItem);
            if (attIdx != -1) {
              _attachments[attIdx] = pickedItem;
            } else {
              _attachments.insert(0, pickedItem);
            }
          } else {
            _videoAttachments.add(pickedItem);
            _attachments.insert(0, pickedItem);
            _activeVideoPartIndex = _videoAttachments.length - 1;
          }
        });

        _uploadVideoDirectSignedAsync(pickedItem, picked);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Replaced with '${picked.name}' - uploading video...",
              ),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error replacing video: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  void _removeActiveVideo([int? targetIndex]) {
    final int idx = targetIndex ?? _activeVideoPartIndex;
    if (idx < 0 || idx >= _videoAttachments.length) return;

    final removed = _videoAttachments[idx];
    removed.cancelToken?.cancel();
    if (kIsWeb && removed.localBlobUrl != null) {
      try {
        html.Url.revokeObjectUrl(removed.localBlobUrl!);
      } catch (_) {}
    }

    setState(() {
      _videoAttachments.removeAt(idx);
      _attachments.remove(removed);
      if (_videoAttachments.isEmpty) {
        _selectedFileName = null;
        _selectedFilePath = null;
        _isNewFileSelected = false;
        _activeVideoPartIndex = 0;
      } else if (_activeVideoPartIndex >= _videoAttachments.length) {
        _activeVideoPartIndex = _videoAttachments.length - 1;
        _selectedFileName = _videoAttachments[_activeVideoPartIndex].name;
      }
      _isUploading = isUploading;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Video removed"),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _replacePdfFile(int index) async {
    if (_isPickingFile || index < 0 || index >= _pdfAttachments.length) return;
    _isPickingFile = true;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'txt'],
        allowMultiple: false,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final picked = result.files.first;
        String? filePath;
        try {
          if (!kIsWeb) {
            filePath = picked.path;
          }
        } catch (_) {
          filePath = null;
        }

        final pickedItem = LessonAttachmentItem(
          name: picked.name,
          category: 'PDF Notes',
          sizeInBytes: picked.size,
          localPath: filePath,
          bytes: picked.bytes,
          originalFile: picked,
          isUploading: true,
        );

        setState(() {
          final oldItem = _pdfAttachments[index];
          oldItem.s3CancelToken?.cancel('Replaced');
          oldItem.cancelToken?.cancel();
          _pdfAttachments[index] = pickedItem;
          final attIdx = _attachments.indexOf(oldItem);
          if (attIdx != -1) {
            _attachments[attIdx] = pickedItem;
          } else {
            _attachments.insert(0, pickedItem);
          }
          if (_selectedFileName != null &&
              (_selectedFileName == oldItem.name ||
                  (oldItem.secureUrl != null &&
                      _selectedFileName == oldItem.secureUrl))) {
            _selectedFileName = picked.name;
            _selectedFilePath = filePath;
            _isNewFileSelected = true;
          }
          _isUploading = true;
        });

        _uploadAttachmentAsync(pickedItem, picked, 'homeopathy/lessons/notes');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Replaced PDF with '${picked.name}' - uploading to Cloudinary...",
              ),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error replacing PDF: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  Future<void> _replaceAssignmentFile(int index) async {
    if (_isPickingFile || index < 0 || index >= _assignmentAttachments.length) {
      return;
    }
    _isPickingFile = true;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'doc', 'docx', 'zip', 'rar', 'txt'],
        allowMultiple: false,
        withData: kIsWeb,
        withReadStream: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final picked = result.files.first;
        String? filePath;
        try {
          if (!kIsWeb) {
            filePath = picked.path;
          }
        } catch (_) {
          filePath = null;
        }

        final pickedItem = LessonAttachmentItem(
          name: picked.name,
          category: 'Assignment',
          sizeInBytes: picked.size,
          localPath: filePath,
          bytes: picked.bytes,
          originalFile: picked,
          isUploading: true,
        );

        setState(() {
          final oldItem = _assignmentAttachments[index];
          oldItem.s3CancelToken?.cancel('Replaced');
          oldItem.cancelToken?.cancel();
          _assignmentAttachments[index] = pickedItem;
          final attIdx = _attachments.indexOf(oldItem);
          if (attIdx != -1) {
            _attachments[attIdx] = pickedItem;
          } else {
            _attachments.insert(0, pickedItem);
          }
          if (_selectedFileName != null &&
              (_selectedFileName == oldItem.name ||
                  (oldItem.secureUrl != null &&
                      _selectedFileName == oldItem.secureUrl))) {
            _selectedFileName = picked.name;
            _selectedFilePath = filePath;
            _isNewFileSelected = true;
          }
          _isUploading = true;
        });

        _uploadAttachmentAsync(
          pickedItem,
          picked,
          'homeopathy/lessons/assignments',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Replaced Assignment with '${picked.name}' - uploading to S3...",
              ),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error replacing assignment file: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  VideoPlayerController? _getControllerForUrl(String? url, String? localPath) {
    final key = url ?? localPath;
    if (key == null || key.isEmpty) return null;
    if (_videoControllers.containsKey(key)) {
      return _videoControllers[key];
    }
    VideoPlayerController controller;
    if (url != null && url.isNotEmpty) {
      controller = VideoPlayerController.networkUrl(Uri.parse(url));
    } else {
      controller = VideoPlayerController.file(File(localPath!));
    }
    _videoControllers[key] = controller;
    controller
        .initialize()
        .then((_) {
          if (mounted) setState(() {});
        })
        .catchError((e) {
          debugPrint("Error initializing video player: $e");
        });
    return controller;
  }

  Widget _buildInlineVideoPreviewPlayer(
    bool isDark,
    Color textColor,
    Color secColor,
  ) {
    final List<LessonAttachmentItem> videoItems = _videoAttachments.isNotEmpty
        ? _videoAttachments
        : _attachments
              .where(
                (a) =>
                    a.category.startsWith('Video Part') ||
                    [
                      'mp4',
                      'webm',
                      'avi',
                      'mov',
                      'mkv',
                      'flv',
                      'wmv',
                    ].any((ext) => a.name.toLowerCase().endsWith(ext)),
              )
              .toList();

    LessonAttachmentItem? activeItem;
    final safeIndex = _activeVideoPartIndex < videoItems.length
        ? _activeVideoPartIndex
        : 0;
    if (videoItems.isNotEmpty && safeIndex < videoItems.length) {
      activeItem = videoItems[safeIndex];
    }

    final bool hasValidActiveVideo = activeItem != null &&
        (activeItem.localBlobUrl != null ||
            (activeItem.secureUrl != null &&
                activeItem.secureUrl!.isNotEmpty &&
                !DocumentViewerUtils.isMeetingUrl(activeItem.secureUrl!)) ||
            (activeItem.s3Metadata?['s3Key'] != null &&
                DocumentViewerUtils.isValidVideoS3Key(
                    activeItem.s3Metadata!['s3Key'])));

    final bool hasNewPickedVideo = _isNewFileSelected &&
        (_selectedFilePath != null || _selectedFileName != null);

    if (!hasValidActiveVideo && !hasNewPickedVideo) {
      return GestureDetector(
        onTap: _pickVideoFiles,
        child: Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.video_library_rounded,
                size: 44,
                color: AppColors.primary,
              ),
              const SizedBox(height: 10),
              Text(
                "No Video File Selected Yet",
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Click 'Choose Videos' above to select a video file for this lesson.",
                style: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final String activeTitle = activeItem?.name ?? _selectedFileName ?? 'Video';
    final double sizeMb = activeItem != null && activeItem.sizeInBytes > 0
        ? (activeItem.sizeInBytes / (1024 * 1024))
        : 25.0;
    final String sizeString = '${sizeMb.toStringAsFixed(1)} MB';

    final previewUrl = activeItem?.localBlobUrl ?? activeItem?.secureUrl;
    final controller = _getControllerForUrl(
      previewUrl,
      activeItem?.localPath ?? _selectedFilePath,
    );
    final isInitialized = controller?.value.isInitialized ?? false;
    final duration = controller?.value.duration ?? Duration.zero;
    final position = controller?.value.position ?? Duration.zero;
    final isPlaying = controller?.value.isPlaying ?? false;

    String formatDuration(Duration d) {
      final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
      final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
      if (d.inHours > 0) {
        final hours = d.inHours.toString().padLeft(2, '0');
        return '$hours:$minutes:$seconds';
      }
      return '$minutes:$seconds';
    }

    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "PREVIEW",
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    activeTitle,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Builder(
                  builder: (context) {
                    final actualFmt = _resolveActualVideoFormat(activeItem);
                    if (actualFmt.isEmpty) return const SizedBox.shrink();
                    final isMp4 = actualFmt == 'mp4';
                    return Container(
                      key: const ValueKey('video_actual_format_badge'),
                      margin: const EdgeInsets.only(left: 6, right: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isMp4
                            ? const Color(0xFF0284C7).withValues(alpha: 0.2)
                            : const Color(0xFFD97706).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isMp4
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFFFBBF24),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        actualFmt.toUpperCase(),
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isMp4
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFFFBBF24),
                        ),
                      ),
                    );
                  },
                ),
                if (_isNewFileSelected) ...[
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: Colors.green.shade400,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      "New File",
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade300,
                      ),
                    ),
                  ),
                ],
                IconButton(
                  icon: const Icon(
                    Icons.sync_rounded,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  onPressed: () => _replaceActiveVideo(safeIndex),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(),
                  tooltip: "Replace Video File",
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: Colors.redAccent,
                  ),
                  onPressed: () => _removeActiveVideo(safeIndex),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(),
                  tooltip: "Remove Video",
                ),
                IconButton(
                  icon: const Icon(
                    Icons.fullscreen_rounded,
                    size: 20,
                    color: Colors.white70,
                  ),
                  onPressed: () {},
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: "Fullscreen",
                ),
              ],
            ),
          ),

          // Video Player Screen
          GestureDetector(
            onTap: () {
              if (controller != null && isInitialized) {
                setState(() {
                  if (controller.value.isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }
                });
              }
            },
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (controller != null && isInitialized)
                    SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: controller.value.size.width,
                          height: controller.value.size.height,
                          child: VideoPlayer(controller),
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.ondemand_video_rounded,
                      size: 72,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  if (controller == null || !isInitialized)
                    const CircularProgressIndicator(color: AppColors.primary),
                  if (isInitialized)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(
                          alpha: isPlaying ? 0.4 : 0.9,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.4),
                            blurRadius: 16,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 32,
                        color: Colors.white,
                      ),
                    ),
                  Positioned(
                    bottom: 12,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isInitialized
                            ? "${formatDuration(position)} / ${formatDuration(duration)}"
                            : "Loading...",
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        sizeString,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Timeline Scrubber & Part Tabs & Upload Progress
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _isPlayingVideo ? 0.32 : 0.0,
                    backgroundColor: const Color(0xFF334155),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                    minHeight: 4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      "Parts:",
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white60,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(_videoAttachments.length, (
                            index,
                          ) {
                            final bool isActivePart =
                                _activeVideoPartIndex == index;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text("Part ${index + 1}"),
                                selected: isActivePart,
                                selectedColor: AppColors.primary,
                                backgroundColor: const Color(0xFF1E293B),
                                labelStyle: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isActivePart
                                      ? Colors.white
                                      : Colors.white70,
                                ),
                                side: BorderSide(
                                  color: isActivePart
                                      ? AppColors.primary
                                      : const Color(0xFF334155),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                onSelected: (bool selected) {
                                  if (selected) {
                                    setState(() {
                                      _activeVideoPartIndex = index;
                                      _isPlayingVideo = false;
                                    });
                                  }
                                },
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
                if (activeItem != null) ...[
                  const SizedBox(height: 10),
                  _buildVideoUploadStatusSection(activeItem, controller),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoUploadStatusSection(
    LessonAttachmentItem item,
    VideoPlayerController? controller,
  ) {
    final state = item.uploadState;
    final isUploading = state == VideoUploadState.uploading;
    final isUploaded = state == VideoUploadState.uploaded;
    final isProcessing = state == VideoUploadState.processing;
    final isReady =
        state == VideoUploadState.ready ||
        (item.isUploaded && !isUploading && !isUploaded && !isProcessing);
    final isError = state == VideoUploadState.error;
    final isCancelled = state == VideoUploadState.cancelled;
    final is4k =
        (controller != null &&
        controller.value.isInitialized &&
        controller.value.size.height >= 2160);
    final isOver100Mb = item.sizeInBytes > 100 * 1024 * 1024;

    Color badgeBg;
    Color badgeText;
    String badgeTitle;
    IconData badgeIcon;
    String statusTitle;

    if (isUploading) {
      badgeBg = const Color(0xFF0284C7).withValues(alpha: 0.2);
      badgeText = const Color(0xFF38BDF8);
      badgeTitle = 'UPLOADING';
      badgeIcon = Icons.cloud_upload_rounded;
      statusTitle = 'Uploading video...';
    } else if (isUploaded) {
      badgeBg = const Color(0xFF059669).withValues(alpha: 0.2);
      badgeText = const Color(0xFF34D399);
      badgeTitle = 'UPLOADED';
      badgeIcon = Icons.done_all_rounded;
      statusTitle = '✓ Upload completed';
    } else if (isProcessing) {
      badgeBg = const Color(0xFFD97706).withValues(alpha: 0.2);
      badgeText = const Color(0xFFFBBF24);
      badgeTitle = 'PROCESSING';
      badgeIcon = Icons.hourglass_top_rounded;
      statusTitle = 'Processing video...';
    } else if (isReady) {
      badgeBg = const Color(0xFF16A34A).withValues(alpha: 0.2);
      badgeText = const Color(0xFF4ADE80);
      badgeTitle = 'READY';
      badgeIcon = Icons.check_circle_rounded;
      statusTitle = '✓ Video ready';
    } else if (isError) {
      badgeBg = const Color(0xFFDC2626).withValues(alpha: 0.2);
      badgeText = const Color(0xFFF87171);
      badgeTitle = 'ERROR';
      badgeIcon = Icons.error_outline_rounded;
      statusTitle = 'Upload failed';
    } else if (isCancelled) {
      badgeBg = const Color(0xFFD97706).withValues(alpha: 0.2);
      badgeText = const Color(0xFFFBBF24);
      badgeTitle = 'CANCELLED';
      badgeIcon = Icons.cancel_outlined;
      statusTitle = 'Upload cancelled';
    } else {
      badgeBg = const Color(0xFF475569).withValues(alpha: 0.2);
      badgeText = const Color(0xFF94A3B8);
      badgeTitle = 'SELECTED';
      badgeIcon = Icons.movie_outlined;
      statusTitle = 'Video selected for upload';
    }

    final double uploadedMb = item.bytesUploaded / (1024 * 1024);
    final double totalMb = item.sizeInBytes > 0
        ? (item.sizeInBytes / (1024 * 1024))
        : 0.0;
    final double speedMb = item.uploadSpeedBytesPerSec / (1024 * 1024);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isUploading
              ? const Color(0xFF0284C7).withValues(alpha: 0.4)
              : isError
              ? const Color(0xFFDC2626).withValues(alpha: 0.4)
              : isReady
              ? const Color(0xFF16A34A).withValues(alpha: 0.4)
              : const Color(0xFF334155),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, size: 13, color: badgeText),
                    const SizedBox(width: 4),
                    Text(
                      badgeTitle,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: badgeText,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  statusTitle,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isUploading)
                Text(
                  '${item.uploadPercent.toStringAsFixed(0)}%',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF38BDF8),
                  ),
                ),
            ],
          ),
          Builder(
            builder: (context) {
              final actualFmt = _resolveActualVideoFormat(item);
              if (actualFmt.isEmpty || _selectedVideoFormat == null) {
                return const SizedBox.shrink();
              }
              final isMatch = actualFmt == _selectedVideoFormat!.toLowerCase();
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(
                      isMatch
                          ? Icons.check_circle_outline_rounded
                          : Icons.info_outline_rounded,
                      size: 14,
                      color: isMatch
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFFFBBF24),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isMatch
                            ? 'Output format: ${actualFmt.toUpperCase()}'
                            : 'Uploaded: ${actualFmt.toUpperCase()} • Selected Output: ${_selectedVideoFormat!.toUpperCase()} (Transcoding required server-side)',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: isMatch
                              ? Colors.white70
                              : const Color(0xFFFDE68A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (isUploading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (item.uploadPercent / 100.0).clamp(0.0, 1.0),
                backgroundColor: const Color(0xFF0F172A),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.primary,
                ),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${uploadedMb.toStringAsFixed(1)} MB / ${totalMb.toStringAsFixed(1)} MB',
                  style: GoogleFonts.inter(fontSize: 11, color: Colors.white70),
                ),
                if (speedMb > 0)
                  Text(
                    'Upload speed: ${speedMb.toStringAsFixed(1)} MB/s • Estimated remaining: ${item.etaSeconds.round()}s',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: Colors.white70,
                    ),
                  ),
                TextButton(
                  onPressed: () => _cancelVideoUpload(item),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (isProcessing) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const LinearProgressIndicator(
                backgroundColor: Color(0xFF0F172A),
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFBBF24)),
                minHeight: 4,
              ),
            ),
          ],
          if (isError) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.errorMessage ??
                        'Upload failed. Please check network connection.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFFF87171),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _retryVideoUpload(item),
                  icon: const Icon(Icons.refresh_rounded, size: 14),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (isCancelled) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.errorMessage ??
                        'Upload was cancelled. Click Retry to upload directly to Cloudinary.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFFFBBF24),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _retryVideoUpload(item),
                  icon: const Icon(Icons.cloud_upload_rounded, size: 14),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (isOver100Mb) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_sync_rounded,
                    color: Color(0xFF38BDF8),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Large video detected. Uploading using chunked upload.',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFFBAE6FD),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (is4k) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Colors.amber,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'This video is ${totalMb.toStringAsFixed(1)} MB and 4K resolution. 1080p is recommended for faster upload and student playback.',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.amber.shade200,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Attempt to access CourseContentProvider safely to enable fallback mock behaviour
    CourseContentProvider? provider;
    try {
      provider = context.watch<CourseContentProvider>();
    } catch (_) {
      provider = null;
    }

    final isDark = provider?.isDarkMode ?? false;
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1F2937);
    final secColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563);
    final labelColor = isDark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF374151);
    final border = BorderSide(
      color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
    );

    // Changed to Colors.white for an exact match with the screenshot's crisp UI
    final fieldBg = isDark ? const Color(0xFF0F172A) : Colors.white;

    // Modules list from live provider state
    final modulesList = provider?.modules ?? [];

    if (_selectedModuleId == null && modulesList.isNotEmpty) {
      _selectedModuleId = modulesList.first.id;
    }

    return Dialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 10,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 650,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // =============================================================
                // 1. HEADER SECTION
                // =============================================================
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.isEdit ? "Edit Lesson Details" : "Add Lesson",
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE5E7EB),
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 18),
                        color: secColor,
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(),
                        tooltip: "Close",
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // =============================================================
                // 2. FORM BODY (Vertical Scrollable)
                // =============================================================
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isUploading) ...[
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
                                    "Files are still uploading to Cloudinary, please wait a moment...",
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

                        // A. Target Module Field (Read-only / Fixed Context)
                        Text(
                          "Target Module",
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: labelColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _moduleController,
                          readOnly: true,
                          enabled: false,
                          style: GoogleFonts.inter(
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF475569),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFF1F5F9),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            prefixIcon: const Icon(
                              Icons.folder_special_rounded,
                              size: 18,
                              color: Color(0xFF64748B),
                            ),
                            suffixIcon: const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Icon(
                                Icons.lock_outline_rounded,
                                size: 18,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            suffixIconConstraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            hintText: "Module 1 — Introduction to Homeopathy",
                            hintStyle: GoogleFonts.inter(
                              color: isDark
                                  ? const Color(0xFF64748B)
                                  : const Color(0xFF9CA3AF),
                              fontSize: 15,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            disabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // B. Lesson Title
                        Text(
                          "Lesson Title",
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: labelColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _titleController,
                          style: GoogleFonts.inter(
                            color: textColor,
                            fontSize: 15,
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? "Title is required"
                              : null,
                          decoration: _getInputDecoration(fieldBg, border)
                              .copyWith(
                                hintText:
                                    "e.g. Understanding Miasms in Practice",
                                hintStyle: GoogleFonts.inter(
                                  color: isDark
                                      ? const Color(0xFF64748B)
                                      : const Color(0xFF9CA3AF),
                                  fontSize: 15,
                                ),
                              ),
                        ),

                        const SizedBox(height: 16),

                        // B2. Duration & Description Row
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Duration",
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: labelColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _durationController,
                                    style: GoogleFonts.inter(
                                      color: textColor,
                                      fontSize: 14,
                                    ),
                                    decoration:
                                        _getInputDecoration(
                                          fieldBg,
                                          border,
                                        ).copyWith(
                                          prefixIcon: const Icon(
                                            Icons.timer_outlined,
                                            size: 20,
                                            color: AppColors.primary,
                                          ),
                                          hintText: "e.g. 45 mins or 15 pages",
                                          hintStyle: GoogleFonts.inter(
                                            color: isDark
                                                ? const Color(0xFF64748B)
                                                : const Color(0xFF9CA3AF),
                                            fontSize: 14,
                                          ),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        Text(
                          "Lesson Overview & Notes",
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: labelColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 2,
                          style: GoogleFonts.inter(
                            color: textColor,
                            fontSize: 14,
                          ),
                          decoration: _getInputDecoration(fieldBg, border)
                              .copyWith(
                                hintText:
                                    "Enter summary notes or lesson overview...",
                              ),
                        ),

                        const SizedBox(height: 20),

                        Text(
                          "Multi-Resource Attachments & Materials",
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: labelColor,
                          ),
                        ),
                        Text(
                          "Attach multiple resources simultaneously (Live Link, Video files, PDF Notes, and Assignments)",
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: secColor,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // =============================================================
                        // SECTION 1: Live Class Stream URL & Session Config
                        // =============================================================
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.sensors_rounded,
                                    size: 18,
                                    color: Colors.redAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "1. Live Class Stream URL / Meeting Link",
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: textColor,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _meetingUrlController,
                                style: GoogleFonts.inter(
                                  color: textColor,
                                  fontSize: 14,
                                ),
                                decoration: _getInputDecoration(fieldBg, border)
                                    .copyWith(
                                      prefixIcon: const Icon(
                                        Icons.link_rounded,
                                        size: 18,
                                        color: Colors.redAccent,
                                      ),
                                      hintText:
                                          "https://us02web.zoom.us/j/987654321",
                                    ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(
                                          0xFF1E293B,
                                        ).withValues(alpha: 0.6)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _recordSession
                                        ? AppColors.primary.withValues(
                                            alpha: 0.6,
                                          )
                                        : border.color,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _recordSession = !_recordSession;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Checkbox(
                                          value: _recordSession,
                                          activeColor: AppColors.primary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          onChanged: (val) {
                                            setState(() {
                                              _recordSession = val ?? false;
                                            });
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  "Record",
                                                  style: GoogleFonts.inter(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: textColor,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: _recordSession
                                                        ? AppColors.primary
                                                              .withValues(
                                                                alpha: 0.12,
                                                              )
                                                        : (isDark
                                                              ? Colors.white10
                                                              : Colors.black12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    _recordSession
                                                        ? "Queued for Live Records"
                                                        : "Record Session",
                                                    style: GoogleFonts.inter(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: _recordSession
                                                          ? AppColors.primary
                                                          : secColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              "Flag this session for recording and automatically make it available in Live Records.",
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                color: secColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // =============================================================
                        // SECTION 2: Recorded Video Upload & Preview
                        // =============================================================
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final isCompact = constraints.maxWidth < 540;
                                  final dropdownWidget = Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF0F172A)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: _selectedVideoFormat == null
                                            ? (isDark
                                                  ? const Color(0xFF475569)
                                                  : const Color(0xFFCBD5E1))
                                            : AppColors.primary,
                                        width: 1,
                                      ),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        key: const ValueKey(
                                          'video_format_dropdown',
                                        ),
                                        value:
                                            (!AddLessonDialog
                                                    .enableWebmFormat &&
                                                _selectedVideoFormat == 'webm')
                                            ? 'mp4'
                                            : _selectedVideoFormat,
                                        hint: Text(
                                          'Select Format',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: secColor,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 16,
                                          color: AppColors.primary,
                                        ),
                                        dropdownColor: isDark
                                            ? const Color(0xFF1E293B)
                                            : Colors.white,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                        isDense: true,
                                        items: [
                                          const DropdownMenuItem<String>(
                                            key: ValueKey(
                                              'video_format_option_mp4',
                                            ),
                                            value: 'mp4',
                                            child: Text('MP4 (.mp4)'),
                                          ),
                                          /* if (AddLessonDialog.enableWebmFormat)
                                            const DropdownMenuItem<String>(
                                              key: ValueKey(
                                                'video_format_option_webm',
                                              ),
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

                                  final chooseVideosButton = GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _selectedVideoFormat == null
                                        ? () {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  AddLessonDialog
                                                          .enableWebmFormat
                                                      ? 'Please select a video format (MP4 or WebM) before choosing a video file.'
                                                      : 'Please select a video format (MP4) before choosing a video file.',
                                                ),
                                                backgroundColor:
                                                    Colors.redAccent,
                                                duration: const Duration(
                                                  seconds: 3,
                                                ),
                                              ),
                                            );
                                          }
                                        : null,
                                    child: OutlinedButton.icon(
                                      key: const ValueKey(
                                        'choose_videos_button',
                                      ),
                                      onPressed: _selectedVideoFormat == null
                                          ? null
                                          : _pickVideoFiles,
                                      icon: Icon(
                                        Icons.video_library_rounded,
                                        size: 16,
                                        color: _selectedVideoFormat == null
                                            ? (isDark
                                                  ? Colors.white38
                                                  : Colors.black38)
                                            : AppColors.primary,
                                      ),
                                      label: Text(
                                        "Choose Videos",
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: _selectedVideoFormat == null
                                              ? (isDark
                                                    ? Colors.white38
                                                    : Colors.black38)
                                              : AppColors.primary,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                          color: _selectedVideoFormat == null
                                              ? (isDark
                                                    ? const Color(0xFF334155)
                                                    : const Color(0xFFCBD5E1))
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

                                  final controls = Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      dropdownWidget,
                                      const SizedBox(width: 8),
                                      chooseVideosButton,
                                    ],
                                  );

                                  if (isCompact) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.play_circle_fill_rounded,
                                              size: 18,
                                              color: AppColors.primary,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                "2. Recorded Video File Picker & Preview",
                                                style: GoogleFonts.inter(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: textColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            dropdownWidget,
                                            chooseVideosButton,
                                          ],
                                        ),
                                      ],
                                    );
                                  }

                                  return Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.play_circle_fill_rounded,
                                              size: 18,
                                              color: AppColors.primary,
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Text(
                                                "2. Recorded Video File Picker & Preview",
                                                style: GoogleFonts.inter(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: textColor,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      controls,
                                    ],
                                  );
                                },
                              ),
                              _buildInlineVideoPreviewPlayer(
                                isDark,
                                textColor,
                                secColor,
                              ),
                            ],
                          ),
                        ),

                        // =============================================================
                        // SECTION 3: PDF Notes & Reference Documents
                        // =============================================================
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.picture_as_pdf_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            "3. PDF Notes & Study Documents (${_pdfAttachments.length})",
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: textColor,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _pickPdfFiles,
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    label: Text(
                                      "Add PDF Notes",
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: AppColors.primary,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_pdfAttachments.isEmpty)
                                Text(
                                  "No PDF notes attached yet. Click 'Add PDF Notes' to upload files.",
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: secColor,
                                    fontStyle: FontStyle.italic,
                                  ),
                                )
                              else
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _pdfAttachments.length,
                                  separatorBuilder: (_, index) =>
                                      const SizedBox(height: 6),
                                  itemBuilder: (context, index) {
                                    final item = _pdfAttachments[index];
                                    return Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF1E293B)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: border.color),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.picture_as_pdf_rounded,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.name,
                                                  style: GoogleFonts.inter(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: textColor,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                if (item.publicId != null &&
                                                    item.publicId!.isNotEmpty)
                                                  Text(
                                                    "Cloudinary: ${item.publicId}",
                                                    style: GoogleFonts.inter(
                                                      fontSize: 10,
                                                      color:
                                                          Colors.green.shade600,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  )
                                                else if (item.s3Metadata !=
                                                        null &&
                                                    (item.s3Metadata!['s3Key'] ??
                                                            item.s3Metadata!['key']) !=
                                                        null)
                                                  Text(
                                                    "S3: ${item.s3Metadata!['s3Key'] ?? item.s3Metadata!['key']}",
                                                    style: GoogleFonts.inter(
                                                      fontSize: 10,
                                                      color:
                                                          Colors.green.shade600,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          if (item.isUploading)
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 6,
                                              ),
                                              child: SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              ),
                                            )
                                          else if (item.errorMessage != null &&
                                              item.errorMessage!.isNotEmpty)
                                            Tooltip(
                                              message:
                                                  "${item.errorMessage!} (Click to retry)",
                                              child: IconButton(
                                                icon: const Icon(
                                                  Icons.refresh_rounded,
                                                  size: 18,
                                                  color: Colors.redAccent,
                                                ),
                                                tooltip: "Retry upload",
                                                onPressed: () =>
                                                    _retryPdfUpload(item),
                                              ),
                                            )
                                          else if (item.isUploaded ||
                                              (item.secureUrl != null &&
                                                  item.secureUrl!.isNotEmpty) ||
                                              (item.s3Metadata != null &&
                                                  (item.s3Metadata!['s3Key'] ??
                                                          item.s3Metadata!['key']) !=
                                                      null))
                                            Tooltip(
                                              message: item.s3Metadata != null
                                                  ? "Synced to S3 (${item.s3Metadata?['s3Key'] ?? 'ready'})"
                                                  : "Synced to Cloudinary (${item.publicId ?? 'ready'})",
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                    ),
                                                child: Icon(
                                                  Icons.cloud_done_rounded,
                                                  size: 16,
                                                  color: Colors.green.shade500,
                                                ),
                                              ),
                                            ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.sync_rounded,
                                              size: 18,
                                              color: AppColors.primary,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                            constraints: const BoxConstraints(),
                                            tooltip: "Replace PDF File",
                                            onPressed: () =>
                                                _replacePdfFile(index),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: Colors.redAccent,
                                            ),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            tooltip: "Remove PDF",
                                            onPressed: () {
                                              setState(() {
                                                final removed = _pdfAttachments
                                                    .removeAt(index);
                                                removed.s3CancelToken?.cancel(
                                                  'Upload cancelled',
                                                );
                                                removed.cancelToken?.cancel();
                                                _attachments.remove(removed);
                                                _attachments.removeWhere(
                                                  (a) =>
                                                      identical(a, removed) ||
                                                      (a.category ==
                                                              'PDF Notes' &&
                                                          a.id == removed.id),
                                                );
                                                if (_selectedFileName != null &&
                                                    (_selectedFileName ==
                                                            removed.name ||
                                                        (removed.secureUrl !=
                                                                null &&
                                                            _selectedFileName ==
                                                                removed
                                                                    .secureUrl))) {
                                                  _selectedFileName = null;
                                                  _selectedFilePath = null;
                                                  _isNewFileSelected = false;
                                                }
                                                _isUploading =
                                                    _attachments.any(
                                                      (a) => a.isUploading,
                                                    ) ||
                                                    _videoAttachments.any(
                                                      (a) => a.isUploading,
                                                    ) ||
                                                    _pdfAttachments.any(
                                                      (a) => a.isUploading,
                                                    ) ||
                                                    _assignmentAttachments.any(
                                                      (a) => a.isUploading,
                                                    );
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),

                        // =============================================================
                        // SECTION 4: Assignment & Task Worksheets
                        // =============================================================
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.assignment_turned_in_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            "4. Assignment / Task Worksheets (${_assignmentAttachments.length})",
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: textColor,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _pickAssignmentFiles,
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    label: Text(
                                      "Add Worksheet",
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: AppColors.primary,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_assignmentAttachments.isEmpty)
                                Text(
                                  "No assignment worksheets attached yet.",
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: secColor,
                                    fontStyle: FontStyle.italic,
                                  ),
                                )
                              else
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _assignmentAttachments.length,
                                  separatorBuilder: (_, index) =>
                                      const SizedBox(height: 6),
                                  itemBuilder: (context, index) {
                                    final item = _assignmentAttachments[index];
                                    return Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF1E293B)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: border.color),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.assignment_turned_in_rounded,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  item.name,
                                                  style: GoogleFonts.inter(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: textColor,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                if (item.publicId != null &&
                                                    item.publicId!.isNotEmpty)
                                                  Text(
                                                    "Cloudinary: ${item.publicId}",
                                                    style: GoogleFonts.inter(
                                                      fontSize: 10,
                                                      color:
                                                          Colors.green.shade600,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                              ],
                                            ),
                                          ),
                                          if (item.isUploading)
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 6,
                                              ),
                                              child: SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              ),
                                            )
                                          else if (item.isUploaded ||
                                              (item.secureUrl != null &&
                                                  item.secureUrl!.isNotEmpty))
                                            Tooltip(
                                              message:
                                                  "Synced to Cloudinary (${item.publicId ?? 'ready'})",
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                    ),
                                                child: Icon(
                                                  Icons.cloud_done_rounded,
                                                  size: 16,
                                                  color: Colors.green.shade500,
                                                ),
                                              ),
                                            ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.sync_rounded,
                                              size: 18,
                                              color: AppColors.primary,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                            constraints: const BoxConstraints(),
                                            tooltip: "Replace Assignment",
                                            onPressed: () =>
                                                _replaceAssignmentFile(index),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: Colors.redAccent,
                                            ),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            onPressed: () {
                                              setState(() {
                                                final removed =
                                                    _assignmentAttachments
                                                        .removeAt(index);
                                                _attachments.remove(removed);
                                                if (_selectedFileName != null &&
                                                    (_selectedFileName ==
                                                            removed.name ||
                                                        (removed.secureUrl !=
                                                                null &&
                                                            _selectedFileName ==
                                                                removed
                                                                    .secureUrl))) {
                                                  _selectedFileName = null;
                                                  _selectedFilePath = null;
                                                  _isNewFileSelected = false;
                                                }
                                                _isUploading =
                                                    _attachments.any(
                                                      (a) => a.isUploading,
                                                    ) ||
                                                    _videoAttachments.any(
                                                      (a) => a.isUploading,
                                                    ) ||
                                                    _pdfAttachments.any(
                                                      (a) => a.isUploading,
                                                    ) ||
                                                    _assignmentAttachments.any(
                                                      (a) => a.isUploading,
                                                    );
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // =============================================================
                // 3. FOOTER SECTION (Action Buttons)
                // =============================================================
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE5E7EB),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        "Cancel",
                        style: GoogleFonts.inter(
                          color: secColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    ElevatedButton(
                      onPressed:
                          (_isSaving ||
                              isUploading ||
                              _videoAttachments.any(
                                (a) =>
                                    a.uploadState ==
                                        VideoUploadState.uploading ||
                                    a.uploadState ==
                                        VideoUploadState.uploaded ||
                                    a.uploadState ==
                                        VideoUploadState.processing ||
                                    a.uploadState == VideoUploadState.error ||
                                    a.uploadState ==
                                        VideoUploadState.cancelled ||
                                    (!a.isUploaded &&
                                        a.uploadState !=
                                            VideoUploadState.ready),
                              ) ||
                              _titleController.text.trim().isEmpty)
                          ? null
                          : () async {
                              // A file that did not reach S3 would be saved as
                              // just its name: students then see a broken,
                              // duplicated entry. Block the save instead.
                              final notUploaded = _filesNotUploaded();
                              if (notUploaded.isNotEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: Colors.red.shade700,
                                    content: Text(
                                      'These files were not uploaded: '
                                      '${notUploaded.join(', ')}. Remove them and add them again before saving.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              if (_formKey.currentState!.validate()) {
                                _formKey.currentState!.save();
                                setState(() => _isSaving = true);
                                try {
                                  String targetModuleId =
                                      widget.initialModuleId ?? '';
                                  if (targetModuleId.isEmpty &&
                                      _selectedModuleId != null &&
                                      _selectedModuleId!.isNotEmpty) {
                                    targetModuleId = _selectedModuleId!;
                                  }
                                  if (targetModuleId.isEmpty &&
                                      modulesList.isNotEmpty) {
                                    final typedModuleName = _moduleController
                                        .text
                                        .trim()
                                        .toLowerCase();
                                    final matchedModule = modulesList
                                        .firstWhere(
                                          (m) =>
                                              m.id == typedModuleName ||
                                              m.title.trim().toLowerCase() ==
                                                  typedModuleName ||
                                              m.title.toLowerCase().contains(
                                                typedModuleName,
                                              ),
                                          orElse: () => modulesList.first,
                                        );
                                    targetModuleId = matchedModule.id;
                                  }

                                  final targetCourseId =
                                      widget.courseId ??
                                      (widget.lesson is Map
                                          ? widget.lesson['courseId']
                                          : null) ??
                                      provider?.courseId;
                                  final lessonTitle = _titleController.text
                                      .trim();
                                  final durationOrPages =
                                      _durationController.text.trim().isNotEmpty
                                      ? _durationController.text.trim()
                                      : '45 mins';
                                  final description = _descriptionController
                                      .text
                                      .trim();
                                  final rawMeetingUrl = _meetingUrlController.text
                                      .trim();
                                  final meetingUrl = (DocumentViewerUtils.isMeetingUrl(rawMeetingUrl) &&
                                          !DocumentViewerUtils.isMediaOrRecordingUrl(rawMeetingUrl))
                                      ? rawMeetingUrl
                                      : '';

                                  final bool hasVideo =
                                      _videoAttachments.isNotEmpty ||
                                      (_selectedFileName != null &&
                                          _selectedFileName!.isNotEmpty &&
                                          DocumentViewerUtils.isMediaOrRecordingUrl(_selectedFileName));
                                  final bool hasPdfNotes =
                                      _pdfAttachments.isNotEmpty;
                                  final bool hasAssignment =
                                      _assignmentAttachments.isNotEmpty;

                                  final bool isStillUploading = isUploading;
                                  if (isStillUploading) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Files are still uploading to Cloudinary, please wait a moment...',
                                        ),
                                        backgroundColor: Colors.orange,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    return;
                                  }
                                  ScaffoldMessenger.of(
                                    context,
                                  ).hideCurrentSnackBar();

                                  final List<Map<String, dynamic>>
                                  videoPartsList = _videoAttachments
                                      .map(
                                        (a) => <String, dynamic>{
                                          'url':
                                              (a.secureUrl != null &&
                                                  a.secureUrl!.isNotEmpty)
                                              ? a.secureUrl!
                                              : (a.s3Metadata?['s3Key'] ??
                                                    a.name),
                                          'title': a.name,
                                          'category': 'Recorded Video',
                                          if (a.publicId != null &&
                                              a.publicId!.isNotEmpty)
                                            'public_id': a.publicId!,
                                          if (a.secureUrl != null &&
                                              a.secureUrl!.isNotEmpty)
                                            'secure_url': a.secureUrl!,
                                          'resource_type':
                                              a.resourceType ?? 'video',
                                          'videoUrl': a.secureUrl ?? '',
                                          'videoPublicId':
                                              a.publicId ??
                                              a.videoMetadata?.videoPublicId ??
                                              '',
                                          'videoResourceType':
                                              a.resourceType ?? 'video',
                                          if (a.s3Metadata != null)
                                            ...a.s3Metadata!,
                                          if (a.videoMetadata != null &&
                                              a.videoMetadata!.videoDuration >
                                                  0)
                                            'videoDuration':
                                                a.videoMetadata!.videoDuration,
                                          if (a.videoMetadata != null &&
                                              a.videoMetadata!.videoWidth > 0)
                                            'videoWidth':
                                                a.videoMetadata!.videoWidth,
                                          if (a.videoMetadata != null &&
                                              a.videoMetadata!.videoHeight > 0)
                                            'videoHeight':
                                                a.videoMetadata!.videoHeight,
                                          if (_selectedVideoFormat != null &&
                                              _selectedVideoFormat!.isNotEmpty)
                                            'videoFormat': _selectedVideoFormat!
                                          else if (a.videoMetadata != null &&
                                              a
                                                  .videoMetadata!
                                                  .videoFormat
                                                  .isNotEmpty)
                                            'videoFormat':
                                                a.videoMetadata!.videoFormat
                                          else if (_resolveActualVideoFormat(
                                            a,
                                          ).isNotEmpty)
                                            'videoFormat':
                                                _resolveActualVideoFormat(a),
                                          if (a.videoMetadata != null &&
                                              a.videoMetadata!.videoBytes > 0)
                                            'videoBytes':
                                                a.videoMetadata!.videoBytes
                                          else if (a.sizeInBytes > 0)
                                            'videoBytes': a.sizeInBytes,
                                        },
                                      )
                                      .toList();

                                  if (videoPartsList.isEmpty &&
                                      _selectedFileName != null &&
                                      _selectedFileName!.isNotEmpty &&
                                      _selectedCategory == 'Recorded Video') {
                                    final selectedAttachment = _attachments
                                        .where(
                                          (a) => a.name == _selectedFileName,
                                        )
                                        .firstOrNull;
                                    final effectiveUrl =
                                        (selectedAttachment?.secureUrl !=
                                                null &&
                                            selectedAttachment!
                                                .secureUrl!
                                                .isNotEmpty)
                                        ? selectedAttachment.secureUrl!
                                        : _selectedFileName!;
                                    final vMeta =
                                        selectedAttachment?.videoMetadata;
                                    final vSize =
                                        selectedAttachment?.sizeInBytes ?? 0;
                                    videoPartsList.add(<String, dynamic>{
                                      'url': effectiveUrl,
                                      'title': _selectedFileName!,
                                      'category': 'Recorded Video',
                                      if (selectedAttachment
                                              ?.publicId
                                              ?.isNotEmpty ==
                                          true)
                                        'public_id':
                                            selectedAttachment!.publicId!,
                                      if (effectiveUrl.isNotEmpty)
                                        'secure_url': effectiveUrl,
                                      'resource_type':
                                          selectedAttachment?.resourceType ??
                                          'video',
                                      if (selectedAttachment?.s3Metadata !=
                                          null)
                                        ...selectedAttachment!.s3Metadata!,
                                      'videoUrl': effectiveUrl,
                                      'videoPublicId':
                                          selectedAttachment?.publicId ??
                                          vMeta?.videoPublicId ??
                                          '',
                                      'videoResourceType':
                                          selectedAttachment?.resourceType ??
                                          'video',
                                      if (vMeta != null &&
                                          vMeta.videoDuration > 0)
                                        'videoDuration': vMeta.videoDuration,
                                      if (vMeta != null && vMeta.videoWidth > 0)
                                        'videoWidth': vMeta.videoWidth,
                                      if (vMeta != null &&
                                          vMeta.videoHeight > 0)
                                        'videoHeight': vMeta.videoHeight,
                                      if (_selectedVideoFormat != null &&
                                          _selectedVideoFormat!.isNotEmpty)
                                        'videoFormat': _selectedVideoFormat!
                                      else if (vMeta != null &&
                                          vMeta.videoFormat.isNotEmpty)
                                        'videoFormat': vMeta.videoFormat,
                                      if (vMeta != null && vMeta.videoBytes > 0)
                                        'videoBytes': vMeta.videoBytes
                                      else if (vSize > 0)
                                        'videoBytes': vSize,
                                    });
                                  }
                                  if (videoPartsList.isEmpty &&
                                      widget.initialMediaUrl != null &&
                                      widget.initialMediaUrl!.isNotEmpty &&
                                      !_isNewFileSelected &&
                                      _selectedCategory == 'Recorded Video' &&
                                      _videoAttachments.isNotEmpty &&
                                      DocumentViewerUtils.isMediaOrRecordingUrl(widget.initialMediaUrl!) &&
                                      !DocumentViewerUtils.isMeetingUrl(widget.initialMediaUrl!)) {
                                    final parsed =
                                        CloudinaryUploadService.parseCloudinaryUrl(
                                          widget.initialMediaUrl!,
                                        );
                                    videoPartsList.add({
                                      'url': widget.initialMediaUrl!,
                                      'title': widget.initialMediaUrl!,
                                      if (parsed?['public_id'] != null)
                                        'public_id': parsed!['public_id']!,
                                      'secure_url':
                                          parsed?['secure_url'] ??
                                          widget.initialMediaUrl!,
                                      'resource_type':
                                          parsed?['resource_type'] ?? 'video',
                                    });
                                  }

                                  final List<Map<String, dynamic>>
                                  pdfNotesList = _dedupeMediaItems(
                                    _pdfAttachments
                                        .map(
                                          (a) => <String, dynamic>{
                                            'url':
                                                (a.secureUrl != null &&
                                                    a.secureUrl!.isNotEmpty)
                                                ? a.secureUrl!
                                                : (a.s3Metadata?['s3Key'] ??
                                                      a.name),
                                            'id': a.id,
                                            'title': a.name,
                                            'name': a.name,
                                            'fileName': a.name,
                                            'category': 'pdf_note',
                                            if (a.publicId != null &&
                                                a.publicId!.isNotEmpty)
                                              'public_id': a.publicId!,
                                            if (a.secureUrl != null &&
                                                a.secureUrl!.isNotEmpty)
                                              'secure_url': a.secureUrl!,
                                            'resource_type':
                                                a.resourceType ?? 'raw',
                                            if (a.s3Metadata != null)
                                              ...a.s3Metadata!,
                                            if (a.localPath != null)
                                              'localPath': a.localPath!,
                                            if (a.bytes != null)
                                              'bytes': a.bytes,
                                          },
                                        )
                                        .toList(),
                                  );
                                  final List<Map<String, dynamic>>
                                  assignmentFilesList = _dedupeMediaItems(
                                    _assignmentAttachments
                                        .map(
                                          (a) => <String, dynamic>{
                                            'url':
                                                (a.secureUrl != null &&
                                                    a.secureUrl!.isNotEmpty)
                                                ? a.secureUrl!
                                                : a.name,
                                            'title': a.name,
                                            'category': 'assignment',
                                            if (a.publicId != null &&
                                                a.publicId!.isNotEmpty)
                                              'public_id': a.publicId!,
                                            if (a.secureUrl != null &&
                                                a.secureUrl!.isNotEmpty)
                                              'secure_url': a.secureUrl!,
                                            'resource_type':
                                                a.resourceType ??
                                                (a.name.toLowerCase().endsWith('.pdf')
                                                    ? 'pdf'
                                                    : 'document'),
                                            if (a.s3Metadata != null)
                                              ...a.s3Metadata!,
                                            if (a.localPath != null)
                                              'localPath': a.localPath!,
                                            if (a.bytes != null)
                                              'bytes': a.bytes,
                                          },
                                        )
                                        .toList(),
                                  );

                                  debugPrint(
                                    '========== LESSON RESOURCE DEBUG ==========',
                                  );
                                  debugPrint('PDF NOTES:');
                                  for (
                                    var i = 0;
                                    i < pdfNotesList.length;
                                    i++
                                  ) {
                                    debugPrint(
                                      '${i + 1}. ${pdfNotesList[i]['title']}',
                                    );
                                  }
                                  debugPrint('ASSIGNMENTS:');
                                  for (
                                    var i = 0;
                                    i < assignmentFilesList.length;
                                    i++
                                  ) {
                                    debugPrint(
                                      '${i + 1}. ${assignmentFilesList[i]['title']}',
                                    );
                                  }
                                  debugPrint(
                                    '===========================================',
                                  );
                                  final List<Map<String, dynamic>>
                                  pureAttachmentsList = _dedupeMediaItems(
                                    _attachments
                                        .where(
                                          (a) =>
                                              !_videoAttachments.contains(a) &&
                                              !_pdfAttachments.contains(a) &&
                                              !_assignmentAttachments.contains(
                                                a,
                                              ),
                                        )
                                        .map(
                                          (a) => <String, dynamic>{
                                            'url':
                                                (a.secureUrl != null &&
                                                    a.secureUrl!.isNotEmpty)
                                                ? a.secureUrl!
                                                : a.name,
                                            'title': a.name,
                                            if (a.publicId != null &&
                                                a.publicId!.isNotEmpty)
                                              'public_id': a.publicId!,
                                            if (a.secureUrl != null &&
                                                a.secureUrl!.isNotEmpty)
                                              'secure_url': a.secureUrl!,
                                            'resource_type':
                                                a.resourceType ?? 'raw',
                                            if (a.s3Metadata != null)
                                              ...a.s3Metadata!,
                                            if (a.localPath != null)
                                              'localPath': a.localPath!,
                                            if (a.bytes != null)
                                              'bytes': a.bytes,
                                          },
                                        )
                                        .toList(),
                                  );

                                  String effectiveCategory = _selectedCategory;
                                  if (meetingUrl.isNotEmpty) {
                                    effectiveCategory = 'Live Class';
                                  } else if (hasVideo) {
                                    effectiveCategory = 'Recorded Video';
                                  } else if (hasPdfNotes) {
                                    effectiveCategory = 'PDF Notes';
                                  } else if (hasAssignment) {
                                    effectiveCategory = 'Assignment';
                                  }
                                  final String normalizedLessonType =
                                      CourseApiService.normalizeLessonType(
                                        effectiveCategory,
                                      );

                                  final allMediaItems = <Map<String, dynamic>>[
                                    ...videoPartsList,
                                    ...pdfNotesList,
                                    ...assignmentFilesList,
                                    ...pureAttachmentsList,
                                  ];
                                  final hasS3Media = allMediaItems.any((item) {
                                    final s3Key =
                                        (item['s3Key'] ?? item['key'] ?? '')
                                            .toString()
                                            .trim();
                                    return s3Key.isNotEmpty &&
                                        (item['storageProvider']
                                                    ?.toString()
                                                    .toLowerCase() ==
                                                's3' ||
                                            item['s3Key'] != null ||
                                            item['key'] != null);
                                  });

                                  String mediaUrlOrPath = '';
                                  if (hasS3Media) {
                                    mediaUrlOrPath = '';
                                  } else if (effectiveCategory ==
                                          'Recorded Video' &&
                                      videoPartsList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        videoPartsList.first['secure_url'] ??
                                        videoPartsList.first['url'] ??
                                        '';
                                  } else if (effectiveCategory == 'PDF Notes' &&
                                      pdfNotesList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        pdfNotesList.first['secure_url'] ??
                                        pdfNotesList.first['url'] ??
                                        '';
                                  } else if (effectiveCategory ==
                                          'Assignment' &&
                                      assignmentFilesList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        assignmentFilesList
                                            .first['secure_url'] ??
                                        assignmentFilesList.first['url'] ??
                                        '';
                                  } else if (pdfNotesList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        pdfNotesList.first['secure_url'] ??
                                        pdfNotesList.first['url'] ??
                                        '';
                                  } else if (assignmentFilesList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        assignmentFilesList
                                            .first['secure_url'] ??
                                        assignmentFilesList.first['url'] ??
                                        '';
                                  } else if (videoPartsList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        videoPartsList.first['secure_url'] ??
                                        videoPartsList.first['url'] ??
                                        '';
                                  } else if (pureAttachmentsList.isNotEmpty) {
                                    mediaUrlOrPath =
                                        pureAttachmentsList
                                            .first['secure_url'] ??
                                        pureAttachmentsList.first['url'] ??
                                        '';
                                  }

                                  if (DocumentViewerUtils.isMeetingUrl(mediaUrlOrPath)) {
                                    mediaUrlOrPath = '';
                                  }

                                  final LessonAttachmentItem? primaryVideo =
                                      _videoAttachments.isNotEmpty
                                      ? _videoAttachments.first
                                      : null;
                                  final String? explicitVideoUrl = (hasVideo &&
                                          primaryVideo?.secureUrl != null &&
                                          primaryVideo!.secureUrl!.trim().isNotEmpty &&
                                          !DocumentViewerUtils.isMeetingUrl(primaryVideo.secureUrl!))
                                      ? primaryVideo.secureUrl!.trim()
                                      : (hasVideo &&
                                              videoPartsList.isNotEmpty &&
                                              videoPartsList.first['secure_url'] != null &&
                                              !DocumentViewerUtils.isMeetingUrl(videoPartsList.first['secure_url']))
                                          ? videoPartsList.first['secure_url'].toString().trim()
                                          : null;
                                  bool apiSuccess = false;

                                  if (widget.isEdit &&
                                      targetCourseId != null &&
                                      targetCourseId.isNotEmpty &&
                                      targetModuleId.isNotEmpty &&
                                      widget.initialLessonId != null &&
                                      widget.initialLessonId!.isNotEmpty) {
                                    try {
                                      final apiService = CourseApiService();
                                      await apiService.updateLesson(
                                        courseId: targetCourseId,
                                        moduleId: targetModuleId,
                                        lessonId: widget.initialLessonId!,
                                        lessonTitle: lessonTitle,
                                        lessonType: normalizedLessonType,
                                        durationOrPages: durationOrPages,
                                        status:
                                            widget.initialStatus ?? 'Published',
                                        mediaUrlOrPath: mediaUrlOrPath,
                                        videoParts: videoPartsList,
                                        videoUrl: explicitVideoUrl,
                                        videoPublicId:
                                            primaryVideo?.publicId ??
                                            primaryVideo
                                                ?.videoMetadata
                                                ?.videoPublicId,
                                        videoResourceType:
                                            primaryVideo?.resourceType ??
                                            'video',
                                        videoDuration: primaryVideo
                                            ?.videoMetadata
                                            ?.videoDuration,
                                        videoWidth: primaryVideo
                                            ?.videoMetadata
                                            ?.videoWidth,
                                        videoHeight: primaryVideo
                                            ?.videoMetadata
                                            ?.videoHeight,
                                        videoFormat:
                                            _selectedVideoFormat ??
                                            primaryVideo
                                                ?.videoMetadata
                                                ?.videoFormat,
                                        videoBytes:
                                            primaryVideo
                                                ?.videoMetadata
                                                ?.videoBytes ??
                                            primaryVideo?.sizeInBytes,
                                        meetingUrl: meetingUrl,
                                        hasVideo: hasVideo,
                                        hasPdfNotes: hasPdfNotes,
                                        hasAssignment: hasAssignment,
                                        pdfNotes: pdfNotesList,
                                        assignmentFiles: assignmentFilesList,
                                        attachments: pureAttachmentsList,
                                        description: description,
                                      );

                                      if (provider != null) {
                                        await provider.fetchLessonsForModule(
                                          targetModuleId,
                                        );
                                      }
                                      apiSuccess = true;
                                    } catch (e) {
                                      debugPrint(
                                        "API updateLesson exception: $e",
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Failed to update lesson: $e',
                                            ),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    }
                                  } else if (!widget.isEdit &&
                                      targetCourseId != null &&
                                      targetCourseId.isNotEmpty &&
                                      targetModuleId.isNotEmpty) {
                                    try {
                                      final apiService = CourseApiService();
                                      await apiService.addLesson(
                                        courseId: targetCourseId,
                                        moduleId: targetModuleId,
                                        lessonTitle: lessonTitle,
                                        lessonType: normalizedLessonType,
                                        durationOrPages: durationOrPages,
                                        status: 'Published',
                                        mediaUrlOrPath: mediaUrlOrPath,
                                        videoParts: videoPartsList,
                                        videoUrl: explicitVideoUrl,
                                        videoPublicId:
                                            primaryVideo?.publicId ??
                                            primaryVideo
                                                ?.videoMetadata
                                                ?.videoPublicId,
                                        videoResourceType:
                                            primaryVideo?.resourceType ??
                                            'video',
                                        videoDuration: primaryVideo
                                            ?.videoMetadata
                                            ?.videoDuration,
                                        videoWidth: primaryVideo
                                            ?.videoMetadata
                                            ?.videoWidth,
                                        videoHeight: primaryVideo
                                            ?.videoMetadata
                                            ?.videoHeight,
                                        videoFormat:
                                            _selectedVideoFormat ??
                                            primaryVideo
                                                ?.videoMetadata
                                                ?.videoFormat,
                                        videoBytes:
                                            primaryVideo
                                                ?.videoMetadata
                                                ?.videoBytes ??
                                            primaryVideo?.sizeInBytes,
                                        fileOrLink: mediaUrlOrPath,
                                        meetingUrl: meetingUrl,
                                        hasVideo: hasVideo,
                                        hasPdfNotes: hasPdfNotes,
                                        hasAssignment: hasAssignment,
                                        pdfNotes: pdfNotesList,
                                        assignmentFiles: assignmentFilesList,
                                        attachments: pureAttachmentsList,
                                        description: description,
                                      );

                                      if (provider != null) {
                                        await provider.fetchLessonsForModule(
                                          targetModuleId,
                                        );
                                      }
                                      apiSuccess = true;
                                    } catch (e) {
                                      debugPrint("API addLesson exception: $e");
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Failed to add lesson: $e',
                                            ),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    }
                                  } else if (provider != null &&
                                      targetModuleId.isNotEmpty) {
                                    if (widget.isEdit &&
                                        widget.initialLessonId != null) {
                                      provider.renameLesson(
                                        targetModuleId,
                                        widget.initialLessonId!,
                                        lessonTitle,
                                      );
                                    } else {
                                      final newLesson = LessonItem(
                                        id: "l-${DateTime.now().millisecondsSinceEpoch}",
                                        title: lessonTitle,
                                        type:
                                            CourseContentProvider.parseLessonType(
                                              normalizedLessonType,
                                            ),
                                        durationText: durationOrPages,
                                        status: 'Published',
                                        isLocked: false,
                                        videoParts: videoPartsList,
                                        attachments: pureAttachmentsList
                                            .map(
                                              (a) => {
                                                'name':
                                                    a['title'] ??
                                                    a['name'] ??
                                                    '',
                                                'url':
                                                    a['secure_url'] ??
                                                    a['url'] ??
                                                    '',
                                                if (a['public_id'] != null)
                                                  'public_id': a['public_id'],
                                                if (a['secure_url'] != null)
                                                  'secure_url': a['secure_url'],
                                              },
                                            )
                                            .toList(),
                                        pdfFiles: pdfNotesList
                                            .map(
                                              (p) => {
                                                'name':
                                                    p['title'] ??
                                                    p['name'] ??
                                                    '',
                                                'url':
                                                    p['secure_url'] ??
                                                    p['url'] ??
                                                    '',
                                                if (p['public_id'] != null)
                                                  'public_id': p['public_id'],
                                                if (p['secure_url'] != null)
                                                  'secure_url': p['secure_url'],
                                              },
                                            )
                                            .toList(),
                                        assignmentFiles: assignmentFilesList
                                            .map(
                                              (asgn) => {
                                                'name':
                                                    asgn['title'] ??
                                                    asgn['name'] ??
                                                    '',
                                                'url':
                                                    asgn['secure_url'] ??
                                                    asgn['url'] ??
                                                    '',
                                                if (asgn['public_id'] != null)
                                                  'public_id':
                                                      asgn['public_id'],
                                                if (asgn['secure_url'] != null)
                                                  'secure_url':
                                                      asgn['secure_url'],
                                              },
                                            )
                                            .toList(),
                                        meetingUrl: meetingUrl,
                                        mediaUrlOrPath: mediaUrlOrPath,
                                        fileOrLink: mediaUrlOrPath,
                                        rawType: normalizedLessonType,
                                        durationOrPages: durationOrPages,
                                        description: description,
                                        hasVideo: hasVideo,
                                        hasPdfNotes: hasPdfNotes,
                                        hasAssignment: hasAssignment,
                                      );
                                      provider.addLesson(
                                        targetModuleId,
                                        newLesson,
                                      );
                                    }
                                    apiSuccess = true;
                                  }

                                  if (apiSuccess) {
                                    if (_recordSession) {
                                      try {
                                        final effectiveCourseTitle =
                                            widget.courseTitle ??
                                            (widget.lesson is Map
                                                ? (widget.lesson['courseTitle'] ??
                                                          widget
                                                              .lesson['courseName'])
                                                      ?.toString()
                                                : null) ??
                                            'Homeopathy Masterclass';
                                        final effectiveModuleName =
                                            _moduleController.text
                                                .trim()
                                                .isNotEmpty
                                            ? _moduleController.text.trim()
                                            : (widget.initialModuleTitle ??
                                                  'Live Class Module');
                                        final effectiveLessonId =
                                            widget.initialLessonId ??
                                            'l-${DateTime.now().millisecondsSinceEpoch}';

                                        await LiveRecordsService.instance
                                            .createRecording(
                                              courseName: effectiveCourseTitle,
                                              moduleName: effectiveModuleName,
                                              lessonTitle: lessonTitle,
                                              streamUrl: meetingUrl,
                                              status: 'pending',
                                              courseId: targetCourseId,
                                              moduleId: targetModuleId,
                                              lessonId: effectiveLessonId,
                                            );
                                      } catch (e) {
                                        debugPrint(
                                          "Error triggering POST /api/recordings: $e",
                                        );
                                      }
                                    }

                                    String? topS3Key;
                                    String? topStorageProvider;
                                    for (final vp in videoPartsList) {
                                      final k = (vp['s3Key'] ?? vp['key'])
                                          ?.toString()
                                          .trim();
                                      if (k != null && k.isNotEmpty) {
                                        topS3Key = k;
                                        topStorageProvider =
                                            vp['storageProvider']
                                                ?.toString()
                                                .trim() ??
                                            's3';
                                        break;
                                      }
                                    }

                                    widget.onUpdate?.call({
                                      'title': lessonTitle,
                                      'category': normalizedLessonType,
                                      'lessonType': normalizedLessonType,
                                      'durationOrPages': durationOrPages,
                                      'description': description,
                                      'meetingUrl': meetingUrl,
                                      'recordSession': _recordSession,
                                      'record': _recordSession,
                                      'isRecording': _recordSession,
                                      'hasVideo': hasVideo,
                                      'hasPdfNotes': hasPdfNotes,
                                      'hasAssignment': hasAssignment,
                                      'videoParts': videoPartsList,
                                      if (_selectedVideoFormat != null &&
                                          _selectedVideoFormat!.isNotEmpty)
                                        'videoFormat': _selectedVideoFormat!,
                                      if (topS3Key != null) ...{
                                        's3Key': topS3Key,
                                        'videoS3Key': topS3Key,
                                        'storageProvider':
                                            topStorageProvider ?? 's3',
                                      },
                                      'pdfNotes': pdfNotesList,
                                      'pdfFiles': pdfNotesList,
                                      'assignmentFiles': assignmentFilesList,
                                      'assignments': assignmentFilesList,
                                      'attachments': pureAttachmentsList,
                                    });

                                    if (context.mounted) {
                                      Navigator.pop(context, true);
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            widget.isEdit
                                                ? "Lesson '$lessonTitle' updated successfully!"
                                                : "Lesson '$lessonTitle' added successfully!",
                                            style: GoogleFonts.inter(),
                                          ),
                                          backgroundColor: AppColors.primary,
                                          behavior: SnackBarBehavior.floating,
                                          width: 320,
                                        ),
                                      );
                                    }
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _isSaving = false);
                                  }
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.primary.withValues(
                          alpha: 0.6,
                        ),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              widget.isEdit ? "Update" : "Add Lesson",
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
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

  // Input Field Decoration Helper
  InputDecoration _getInputDecoration(Color fieldBg, BorderSide border) {
    return InputDecoration(
      filled: true,
      fillColor: fieldBg,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ), // Adjusted vertical padding for cleaner look
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: border,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
