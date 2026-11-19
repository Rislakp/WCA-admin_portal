import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';
import 'package:homeopathy/models/video_part_model.dart';
import '../widgets/pdf_preview_screen.dart';
import '../widgets/word_preview_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'add_lessons/add_lesson_dialog.dart';
import 'widgets/unified_lesson_action_modal.dart';

// MODELS

Future<({String url, String fileName})> _resolveCourseContentFile(
  Map<dynamic, dynamic> reference,
  String? courseId,
) => DocumentViewerUtils.resolveStoredDocument(
  reference: reference,
  signS3Key: (key) => CourseApiService().getS3MediaAccessUrl(
    key,
    courseId: courseId,
  ),
);

String _resolvedMediaUrl(Map<dynamic, dynamic> item) {
  final docUrl = getDocumentUrl(item);
  if (docUrl.isNotEmpty) return docUrl;
  return (item['fileUrl'] ??
          item['url'] ??
          item['documentUrl'] ??
          item['document_url'] ??
          item['secure_url'] ??
          item['secureUrl'] ??
          item['videoUrl'] ??
          item['pdfUrl'] ??
          item['path'] ??
          item['fileOrLink'] ??
          '')
      .toString();
}

Map<String, dynamic> _normalizeMediaItem(Map<dynamic, dynamic> item) {
  final normalized = Map<String, dynamic>.from(item);
  final url = _resolvedMediaUrl(item);
  if (url.isNotEmpty) normalized['url'] = url;
  return normalized;
}

enum LessonType { video, document, liveClass, quiz, assignment }

class LessonItem {
  final String id;
  final String title;
  final LessonType type;
  final String durationText; // E.g., "Recorded Video • 14:20"
  final String status; // "Published", "Draft"
  final bool isLocked;
  final List<Map<String, dynamic>> videoParts;
  final List<Map<String, dynamic>> attachments;
  final List<Map<String, dynamic>> pdfFiles;
  final List<Map<String, dynamic>> assignmentFiles;
  final String meetingUrl;
  final String mediaUrlOrPath;
  final String fileOrLink;
  final String rawType;
  final String durationOrPages;
  final String description;
  final bool hasVideo;
  final bool hasPdfNotes;
  final bool hasAssignment;

  bool get hasMeetingUrl => meetingUrl.trim().isNotEmpty;

  LessonItem({
    required this.id,
    required this.title,
    required this.type,
    required this.durationText,
    required this.status,
    this.isLocked = false,
    this.videoParts = const [],
    this.attachments = const [],
    this.pdfFiles = const [],
    this.assignmentFiles = const [],
    this.meetingUrl = '',
    this.mediaUrlOrPath = '',
    this.fileOrLink = '',
    this.rawType = '',
    this.durationOrPages = '',
    this.description = '',
    this.hasVideo = false,
    this.hasPdfNotes = false,
    this.hasAssignment = false,
  });

  LessonItem copyWith({
    String? id,
    String? title,
    LessonType? type,
    String? durationText,
    String? status,
    bool? isLocked,
    List<Map<String, dynamic>>? videoParts,
    List<Map<String, dynamic>>? attachments,
    List<Map<String, dynamic>>? pdfFiles,
    List<Map<String, dynamic>>? assignmentFiles,
    String? meetingUrl,
    String? mediaUrlOrPath,
    String? fileOrLink,
    String? rawType,
    String? durationOrPages,
    String? description,
    bool? hasVideo,
    bool? hasPdfNotes,
    bool? hasAssignment,
  }) {
    return LessonItem(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      durationText: durationText ?? this.durationText,
      status: status ?? this.status,
      isLocked: isLocked ?? this.isLocked,
      videoParts: videoParts ?? this.videoParts,
      attachments: attachments ?? this.attachments,
      pdfFiles: pdfFiles ?? this.pdfFiles,
      assignmentFiles: assignmentFiles ?? this.assignmentFiles,
      meetingUrl: meetingUrl ?? this.meetingUrl,
      mediaUrlOrPath: mediaUrlOrPath ?? this.mediaUrlOrPath,
      fileOrLink: fileOrLink ?? this.fileOrLink,
      rawType: rawType ?? this.rawType,
      durationOrPages: durationOrPages ?? this.durationOrPages,
      description: description ?? this.description,
      hasVideo: hasVideo ?? this.hasVideo,
      hasPdfNotes: hasPdfNotes ?? this.hasPdfNotes,
      hasAssignment: hasAssignment ?? this.hasAssignment,
    );
  }
}

class ModuleContent {
  final String id;
  final String title;
  final String duration;
  final String description;
  final List<LessonItem> lessons;

  ModuleContent({
    required this.id,
    required this.title,
    this.duration = '',
    this.description = '',
    required this.lessons,
  });
}

class TimelineItem {
  final String id;
  final String action;
  final String author;
  final String timeAgo;

  TimelineItem({
    required this.id,
    required this.action,
    required this.author,
    required this.timeAgo,
  });
}

// =============================================================================
// PROVIDER STATE MANAGEMENT
// =============================================================================

class CourseContentProvider extends ChangeNotifier {
  // Modules list initialized as empty array for live backend API binding
  final List<ModuleContent> _modules = [];

  // Timeline logs initialized as empty array
  final List<TimelineItem> _timeline = [];

  // Interactivity & API Loading States
  bool _isDarkMode = false;
  String _searchQuery = "";
  String? courseId;
  bool _isLoading = false;
  String? _errorMessage;
  bool _disposed = false;

  // Getters
  List<ModuleContent> get modules => _modules;
  List<TimelineItem> get timeline => _timeline;
  bool get isDarkMode => _isDarkMode;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  static LessonItem _parseLessonItemFromMap(Map<String, dynamic> map) {
    final id = (map['_id'] ?? map['id'] ?? map['lessonId'] ?? '').toString();
    final title =
        (map['lessonTitle'] ?? map['title'] ?? map['name'] ?? 'Untitled Lesson')
            .toString();
    final rawType = (map['lessonType'] ?? map['type'] ?? 'Recorded Video')
        .toString();
    final durationOrPages =
        (map['durationOrPages'] ?? map['duration'] ?? map['pages'] ?? '')
            .toString();
    final status = (map['status'] ?? 'Published').toString();
    final isLocked = map['isLocked'] == true;
    final mediaUrlOrPath =
        (map['mediaUrlOrPath'] ??
                map['mediaUrl'] ??
                map['fileUrl'] ??
                map['documentUrl'] ??
                map['document_url'] ??
                map['url'] ??
                map['secure_url'] ??
                '')
            .toString();
    final fileOrLink = (map['fileOrLink'] ?? '').toString();
    String meetingUrl =
        (map['meetingUrl'] ?? map['liveLink'] ?? map['meetingLink'] ?? '')
            .toString()
            .trim();
    if (meetingUrl.isEmpty) {
      if (DocumentViewerUtils.isMeetingUrl(mediaUrlOrPath)) {
        meetingUrl = mediaUrlOrPath;
      } else if (DocumentViewerUtils.isMeetingUrl(fileOrLink)) {
        meetingUrl = fileOrLink;
      }
    }
    final description = (map['description'] ?? '').toString();
    final hasVideo = map['hasVideo'] == true;
    final hasPdfNotes = map['hasPdfNotes'] == true;
    final hasAssignment = map['hasAssignment'] == true;

    String durationText = rawType;
    if (durationOrPages.isNotEmpty) {
      durationText = '$rawType • $durationOrPages';
    }

    final parsedType = _parseLessonType(rawType);

    // Parse videoParts array
    final List<Map<String, dynamic>> parsedVideoParts = [];
    if (map['videoParts'] is List && (map['videoParts'] as List).isNotEmpty) {
      for (var vp in map['videoParts']) {
        if (vp is Map) {
          final normalized = _normalizeMediaItem(vp);
          if (DocumentViewerUtils.hasValidResourceContent(
            normalized,
            meetingUrl: meetingUrl,
          )) {
            parsedVideoParts.add(normalized);
          }
        } else if (vp is String && vp.trim().isNotEmpty) {
          final str = vp.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          parsedVideoParts.add({
            'title': str,
            'subtitle': 'Video Part',
            'url': mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : str,
          });
        }
      }
    }

    // Synthesize default video part only if this lesson was uploaded as a pure video with no multi-resource flags
    final isMultiResource =
        hasVideo || hasPdfNotes || hasAssignment || meetingUrl.isNotEmpty;
    if (parsedVideoParts.isEmpty &&
        !isMultiResource &&
        parsedType == LessonType.video) {
      final defaultUrl = mediaUrlOrPath.isNotEmpty
          ? mediaUrlOrPath
          : (fileOrLink.isNotEmpty ? fileOrLink : '');
      if (defaultUrl.isNotEmpty &&
          !DocumentViewerUtils.isMeetingUrl(defaultUrl) &&
          (meetingUrl.isEmpty || defaultUrl != meetingUrl)) {
        parsedVideoParts.add({
          'title': 'Part 1 — $title',
          'subtitle': durationOrPages.isNotEmpty
              ? durationOrPages
              : 'HD Video Content',
          'url': defaultUrl,
        });
      }
    }

    // Parse attachments array (generic)
    final List<Map<String, dynamic>> parsedAttachments = [];
    if (map['attachments'] is List && (map['attachments'] as List).isNotEmpty) {
      for (var att in map['attachments']) {
        if (att is Map) {
          final normalized = _normalizeMediaItem(att);
          if (DocumentViewerUtils.hasValidResourceContent(
            normalized,
            meetingUrl: meetingUrl,
          )) {
            parsedAttachments.add(normalized);
          }
        } else if (att is String && att.trim().isNotEmpty) {
          final str = att.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          parsedAttachments.add({
            'name': str,
            'size': 'Document File',
            'url': str,
          });
        }
      }
    }

    // Parse dedicated pdfFiles array
    final List<Map<String, dynamic>> parsedPdfFiles = [];
    dynamic rawPdfKey = map['pdfFiles'];
    if (rawPdfKey == null || (rawPdfKey is List && rawPdfKey.isEmpty)) {
      rawPdfKey = map['pdfNotes'];
    }
    if (rawPdfKey == null || (rawPdfKey is List && rawPdfKey.isEmpty)) {
      rawPdfKey = map['pdfAttachments'];
    }

    if (rawPdfKey is List && rawPdfKey.isNotEmpty) {
      for (var pdf in rawPdfKey) {
        if (pdf is Map) {
          final normalized = _normalizeMediaItem(pdf);
          if (DocumentViewerUtils.hasValidResourceContent(
            normalized,
            meetingUrl: meetingUrl,
          )) {
            parsedPdfFiles.add(normalized);
          }
        } else if (pdf is String && pdf.trim().isNotEmpty) {
          final str = pdf.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          parsedPdfFiles.add({'name': str, 'size': 'PDF Notes', 'url': str});
        }
      }
    }

    // Parse dedicated assignmentFiles array
    final List<Map<String, dynamic>> parsedAssignmentFiles = [];
    dynamic rawAssKey = map['assignmentFiles'];
    if (rawAssKey == null || (rawAssKey is List && rawAssKey.isEmpty)) {
      rawAssKey = map['assignments'];
    }
    if (rawAssKey == null || (rawAssKey is List && rawAssKey.isEmpty)) {
      rawAssKey = map['taskFiles'];
    }

    if (rawAssKey is List && rawAssKey.isNotEmpty) {
      for (var asgn in rawAssKey) {
        if (asgn is Map) {
          final normalized = _normalizeMediaItem(asgn);
          if (DocumentViewerUtils.hasValidResourceContent(
            normalized,
            meetingUrl: meetingUrl,
          )) {
            parsedAssignmentFiles.add(normalized);
          }
        } else if (asgn is String && asgn.trim().isNotEmpty) {
          final str = asgn.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          parsedAssignmentFiles.add({
            'name': str,
            'size': 'Assignment',
            'url': str,
          });
        }
      }
    }

    // Synthesize default attachment only for pure (non-multi-resource) document/assignment/quiz lessons
    if (parsedAttachments.isEmpty &&
        parsedPdfFiles.isEmpty &&
        parsedAssignmentFiles.isEmpty &&
        !isMultiResource &&
        meetingUrl.isEmpty &&
        (parsedType == LessonType.document ||
            parsedType == LessonType.assignment ||
            parsedType == LessonType.quiz)) {
      final fileName = fileOrLink.isNotEmpty
          ? fileOrLink
          : (mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : '');
      final isMeeting = DocumentViewerUtils.isMeetingUrl(fileName) ||
          (meetingUrl.isNotEmpty && fileName == meetingUrl);
      if (fileName.isNotEmpty && !isMeeting) {
        parsedAttachments.add({
          'name': fileName,
          'size': durationOrPages.isNotEmpty
              ? durationOrPages
              : '1.8 MB • PDF Document',
          'url': fileName,
        });
      }
    }

    // Deduplicate and strictly separate pdfFiles, assignmentFiles, and generic attachments
    final Set<String> seenPdfUrls = {};
    for (var f in parsedPdfFiles) {
      final u = (f['secure_url'] ?? f['url'] ?? f['name'] ?? '')
          .toString()
          .trim();
      if (u.isNotEmpty) seenPdfUrls.add(u);
    }
    final Set<String> seenAsgnUrls = {};
    for (var f in parsedAssignmentFiles) {
      final u = (f['secure_url'] ?? f['url'] ?? f['name'] ?? '')
          .toString()
          .trim();
      if (u.isNotEmpty) seenAsgnUrls.add(u);
    }

    final List<Map<String, dynamic>> pureAttachments = [];
    for (var att in parsedAttachments) {
      final cat = (att['category'] ?? att['type'] ?? '')
          .toString()
          .toLowerCase();
      final u = (att['secure_url'] ?? att['url'] ?? att['name'] ?? '')
          .toString()
          .trim();

      final isAssignment = cat.contains('assign') || cat.contains('task');
      final isPdfNote =
          !isAssignment && (cat.contains('pdf') || cat.contains('note'));

      if (isAssignment) {
        if (u.isNotEmpty && !seenAsgnUrls.contains(u)) {
          seenAsgnUrls.add(u);
          parsedAssignmentFiles.add(att);
        }
      } else if (isPdfNote) {
        if (u.isNotEmpty && !seenPdfUrls.contains(u)) {
          seenPdfUrls.add(u);
          parsedPdfFiles.add(att);
        }
      } else {
        if (u.isNotEmpty &&
            !seenPdfUrls.contains(u) &&
            !seenAsgnUrls.contains(u)) {
          pureAttachments.add(att);
        }
      }
    }
    parsedAttachments.clear();
    parsedAttachments.addAll(pureAttachments);

    return LessonItem(
      id: id,
      title: title,
      type: parsedType,
      durationText: durationText,
      status: status,
      isLocked: isLocked,
      videoParts: parsedVideoParts,
      attachments: parsedAttachments,
      pdfFiles: parsedPdfFiles,
      assignmentFiles: parsedAssignmentFiles,
      meetingUrl: meetingUrl,
      mediaUrlOrPath: mediaUrlOrPath,
      fileOrLink: fileOrLink,
      rawType: rawType,
      durationOrPages: durationOrPages,
      description: description,
      hasVideo: hasVideo,
      hasPdfNotes: hasPdfNotes,
      hasAssignment: hasAssignment,
    );
  }

  Future<void> fetchModules([String? targetCourseId]) async {
    final cid = targetCourseId ?? courseId;
    if (cid != null && cid.isNotEmpty) {
      courseId = cid;
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
      try {
        final apiModules = await CourseApiService().getModules(cid);
        _modules.clear();
        for (var item in apiModules) {
          List<dynamic> rawLessonList = [];

          try {
            final liveLessons = await CourseApiService().getLessons(
              courseId: cid,
              moduleId: item.id,
            );
            if (liveLessons.isNotEmpty) {
              rawLessonList = liveLessons;
            } else {
              rawLessonList = item.lessons;
            }
          } catch (err) {
            debugPrint('Error loading lessons for module ${item.id}: $err');
            rawLessonList = item.lessons;
          }

          final List<LessonItem> parsedLessons = [];
          for (var l in rawLessonList) {
            if (l is LessonItem) {
              parsedLessons.add(l);
            } else if (l is Map) {
              parsedLessons.add(
                _parseLessonItemFromMap(Map<String, dynamic>.from(l)),
              );
            }
          }

          _modules.add(
            ModuleContent(
              id: item.id,
              title: item.title,
              duration: item.duration,
              description: item.description,
              lessons: parsedLessons,
            ),
          );
        }
      } catch (e) {
        debugPrint('Error fetching modules: $e');
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      } finally {
        _isLoading = false;
        notifyListeners();
      }
    } else {
      _modules.clear();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchLessonsForModule(String moduleId) async {
    final cid = courseId;
    if (cid == null || cid.isEmpty || moduleId.isEmpty) return;

    try {
      final rawLessons = await CourseApiService().getLessons(
        courseId: cid,
        moduleId: moduleId,
      );

      final List<LessonItem> parsedLessons = [];
      for (dynamic l in rawLessons) {
        if (l is Map) {
          parsedLessons.add(
            _parseLessonItemFromMap(Map<String, dynamic>.from(l)),
          );
        } else if (l is LessonItem) {
          parsedLessons.add(l);
        }
      }

      final modIndex = _modules.indexWhere((m) => m.id == moduleId);
      if (modIndex != -1) {
        _modules[modIndex] = ModuleContent(
          id: _modules[modIndex].id,
          title: _modules[modIndex].title,
          duration: _modules[modIndex].duration,
          description: _modules[modIndex].description,
          lessons: parsedLessons,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error in fetchLessonsForModule ($moduleId): $e');
    }
  }

  Future<void> refreshModules() async {
    await fetchModules(courseId);
  }

  static LessonType parseLessonType(String? typeStr) =>
      _parseLessonType(typeStr);

  static LessonType _parseLessonType(String? typeStr) {
    final lower = (typeStr ?? '').toLowerCase();
    if (lower.contains('video') || lower.contains('recorded')) {
      return LessonType.video;
    } else if (lower.contains('live')) {
      return LessonType.liveClass;
    } else if (lower.contains('quiz')) {
      return LessonType.quiz;
    } else if (lower.contains('assignment')) {
      return LessonType.assignment;
    } else {
      return LessonType.document;
    }
  }

  void updateModuleName(String moduleId, String newTitle) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      _modules[modIndex] = ModuleContent(
        id: _modules[modIndex].id,
        title: newTitle,
        duration: _modules[modIndex].duration,
        description: _modules[modIndex].description,
        lessons: _modules[modIndex].lessons,
      );
      notifyListeners();
    }
  }

  void addModuleLocal(String moduleName) {
    _modules.add(
      ModuleContent(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: moduleName,
        lessons: [],
      ),
    );
    notifyListeners();
  }

  void deleteModuleItem(String moduleId) {
    _modules.removeWhere((m) => m.id == moduleId);
    notifyListeners();
  }

  int get totalLessonsCount {
    int total = 0;
    for (var module in _modules) {
      total += module.lessons.length;
    }
    return total;
  }

  // Filtered modules based on search query
  List<ModuleContent> get filteredModules {
    if (_searchQuery.isEmpty) return _modules;

    List<ModuleContent> filteredList = [];
    for (var module in _modules) {
      final matchingLessons = module.lessons
          .where(
            (l) => l.title.toLowerCase().contains(_searchQuery.toLowerCase()),
          )
          .toList();

      if (matchingLessons.isNotEmpty ||
          module.title.toLowerCase().contains(_searchQuery.toLowerCase())) {
        filteredList.add(
          ModuleContent(
            id: module.id,
            title: module.title,
            lessons: matchingLessons.isNotEmpty
                ? matchingLessons
                : module.lessons,
          ),
        );
      }
    }
    return filteredList;
  }

  // Actions
  void toggleDarkMode() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  void updateSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void addLesson(String moduleId, LessonItem lesson) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      _modules[modIndex].lessons.add(lesson);

      // Auto-append dynamic timeline log
      _timeline.insert(
        0,
        TimelineItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          action:
              "Added lesson '${lesson.title}' to ${_modules[modIndex].title.split(' — ')[0]}",
          author: "Super Admin",
          timeAgo: "Just now",
        ),
      );

      notifyListeners();
    }
  }

  void deleteLesson(String moduleId, String lessonId) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere(
        (l) => l.id == lessonId,
      );
      if (lessonIndex != -1) {
        final removedLessonName = _modules[modIndex].lessons[lessonIndex].title;
        _modules[modIndex].lessons.removeAt(lessonIndex);

        // Log delete in version history
        _timeline.insert(
          0,
          TimelineItem(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            action:
                "Deleted lesson '$removedLessonName' from ${_modules[modIndex].title.split(' — ')[0]}",
            author: "Super Admin",
            timeAgo: "Just now",
          ),
        );

        notifyListeners();
      }
    }
  }

  void toggleLock(String moduleId, String lessonId) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere(
        (l) => l.id == lessonId,
      );
      if (lessonIndex != -1) {
        final lesson = _modules[modIndex].lessons[lessonIndex];
        final newLockedState = !lesson.isLocked;

        _modules[modIndex].lessons[lessonIndex] = lesson.copyWith(
          isLocked: newLockedState,
        );

        // Log locked status update in history
        _timeline.insert(
          0,
          TimelineItem(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            action:
                "${newLockedState ? 'Locked' : 'Unlocked'} lesson '${lesson.title}'",
            author: "Super Admin",
            timeAgo: "Just now",
          ),
        );

        notifyListeners();
      }
    }
  }

  void renameLesson(String moduleId, String lessonId, String newTitle) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere(
        (l) => l.id == lessonId,
      );
      if (lessonIndex != -1) {
        final lesson = _modules[modIndex].lessons[lessonIndex];
        _modules[modIndex].lessons[lessonIndex] = lesson.copyWith(
          title: newTitle,
        );

        // Log rename update in version history
        _timeline.insert(
          0,
          TimelineItem(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            action: "Renamed lesson to '$newTitle'",
            author: "Super Admin",
            timeAgo: "Just now",
          ),
        );

        notifyListeners();
      }
    }
  }

  Future<void> updateLessonAsync({
    required String moduleId,
    required String lessonId,
    String? newTitle,
    String? newType,
    String? newStatus,
    String? durationOrPages,
    String? mediaUrlOrPath,
    List<dynamic>? videoParts,
  }) async {
    final cid = courseId;
    if (cid != null &&
        cid.isNotEmpty &&
        moduleId.isNotEmpty &&
        lessonId.isNotEmpty) {
      try {
        final String? validLessonType = newType != null
            ? CourseApiService.normalizeLessonType(newType)
            : null;
        debugPrint(
          '================ UPDATE LESSON ASYNC DEBUG ================',
        );
        debugPrint(
          'Raw newType: $newType -> Normalized lessonType: $validLessonType',
        );
        debugPrint(
          '===========================================================',
        );

        final res = await CourseApiService().updateLesson(
          courseId: cid,
          moduleId: moduleId,
          lessonId: lessonId,
          lessonTitle: newTitle,
          lessonType: validLessonType,
          status: newStatus,
          durationOrPages: durationOrPages,
          mediaUrlOrPath: mediaUrlOrPath,
          videoParts: videoParts,
        );

        final modIndex = _modules.indexWhere((m) => m.id == moduleId);
        if (modIndex != -1) {
          final lessonIndex = _modules[modIndex].lessons.indexWhere(
            (l) => l.id == lessonId,
          );
          if (lessonIndex != -1) {
            final old = _modules[modIndex].lessons[lessonIndex];
            final freshTitle =
                res['lessonTitle'] ?? res['title'] ?? newTitle ?? old.title;
            final freshTypeStr =
                res['lessonType'] ?? res['type'] ?? newType ?? old.rawType;
            final freshStatus = res['status'] ?? newStatus ?? old.status;
            final freshDuration =
                res['durationOrPages'] ??
                res['duration'] ??
                durationOrPages ??
                old.durationOrPages;
            final freshMedia =
                res['mediaUrlOrPath'] ??
                res['fileOrLink'] ??
                mediaUrlOrPath ??
                old.mediaUrlOrPath;

            _modules[modIndex].lessons[lessonIndex] = old.copyWith(
              title: freshTitle,
              status: freshStatus,
              type: _parseLessonType(freshTypeStr),
              rawType: freshTypeStr,
              durationOrPages: freshDuration,
              durationText: freshDuration.isNotEmpty
                  ? '$freshTypeStr • $freshDuration'
                  : freshTypeStr,
              mediaUrlOrPath: freshMedia,
            );
            notifyListeners();
          }
        }
        await fetchLessonsForModule(moduleId);
        return;
      } catch (e) {
        debugPrint('API updateLesson failed: $e');
      }
    }

    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere(
        (l) => l.id == lessonId,
      );
      if (lessonIndex != -1) {
        final old = _modules[modIndex].lessons[lessonIndex];
        _modules[modIndex].lessons[lessonIndex] = old.copyWith(
          title: newTitle ?? old.title,
          status: newStatus ?? old.status,
          rawType: newType ?? old.rawType,
        );
        notifyListeners();
      }
    }
  }

  Future<void> deleteLessonAsync(String moduleId, String lessonId) async {
    final cid = courseId;
    if (cid != null && cid.isNotEmpty) {
      final modIndex = _modules.indexWhere((m) => m.id == moduleId);
      LessonItem? backupLesson;
      int? backupIndex;
      if (modIndex != -1) {
        final idx = _modules[modIndex].lessons.indexWhere(
          (l) => l.id == lessonId,
        );
        if (idx != -1) {
          backupLesson = _modules[modIndex].lessons[idx];
          backupIndex = idx;
        }
      }

      deleteLesson(
        moduleId,
        lessonId,
      ); // Optimistically remove from state instantly

      try {
        await CourseApiService().deleteLesson(
          courseId: cid,
          moduleId: moduleId,
          lessonId: lessonId,
        );
        await fetchLessonsForModule(moduleId);
        return;
      } catch (e) {
        if (backupLesson != null &&
            backupIndex != null &&
            modIndex != -1 &&
            modIndex < _modules.length) {
          _modules[modIndex].lessons.insert(backupIndex, backupLesson);
          notifyListeners();
        }
        debugPrint('API deleteLesson failed: $e');
        rethrow;
      }
    }
    deleteLesson(moduleId, lessonId);
  }
}

// =============================================================================
// MAIN VIEW SCREEN
// =============================================================================

class CourseContentScreen extends StatefulWidget {
  final String? courseId;
  const CourseContentScreen({super.key, this.courseId});

  @override
  State<CourseContentScreen> createState() => _CourseContentScreenState();
}

class _CourseContentScreenState extends State<CourseContentScreen> {
  late CourseContentProvider _provider;
  final Set<String> _collapsedModules = {};
  final Set<String> _expandedLessons = {};

  @override
  void initState() {
    super.initState();
    _provider = CourseContentProvider();
    if (widget.courseId != null) {
      _provider.courseId = widget.courseId;
    }
    _fetchModules(widget.courseId);
  }

  Future<void> _fetchModules([String? courseId]) async {
    await _provider.fetchModules(courseId ?? widget.courseId);
  }

  @override
  void didUpdateWidget(covariant CourseContentScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.courseId != oldWidget.courseId) {
      _provider.courseId = widget.courseId;
      _fetchModules(widget.courseId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<CourseContentProvider>(
        builder: (context, provider, child) {
          final isDark = provider.isDarkMode;

          final scaffoldBgColor = isDark
              ? const Color(0xFF0F172A)
              : AppColors.background;

          final cardBgColor = isDark
              ? const Color(0xFF1E293B)
              : AppColors.surface;

          final primaryTextColor = isDark
              ? Colors.white
              : AppColors.textPrimary;

          final secondaryTextColor = isDark
              ? const Color(0xFF94A3B8)
              : AppColors.textSecondary;

          final borderColor = isDark
              ? const Color(0xFF334155)
              : AppColors.border;

          final dividerColor = isDark
              ? const Color(0xFF334155)
              : AppColors.divider;

          return Scaffold(
            backgroundColor: scaffoldBgColor,
            body: SafeArea(
              child: Column(
                children: [
                  // Top Navigation Bar
                  _buildTopBar(
                    context,
                    provider,
                    cardBgColor,
                    primaryTextColor,
                    secondaryTextColor,
                    borderColor,
                  ),

                  // Main Body
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _fetchModules(provider.courseId),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(24),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth >= 1024;

                            if (isWide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Left Column (65%)
                                  Expanded(
                                    flex: 65,
                                    child: _buildLeftColumn(
                                      context,
                                      provider,
                                      cardBgColor,
                                      primaryTextColor,
                                      secondaryTextColor,
                                      borderColor,
                                      dividerColor,
                                      false,
                                    ),
                                  ),
                                  const SizedBox(width: 24),
                                  // Right Column (35%)
                                  Expanded(
                                    flex: 35,
                                    child: _buildRightColumn(
                                      context,
                                      provider,
                                      cardBgColor,
                                      primaryTextColor,
                                      secondaryTextColor,
                                      borderColor,
                                      dividerColor,
                                    ),
                                  ),
                                ],
                              );
                            } else {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildLeftColumn(
                                    context,
                                    provider,
                                    cardBgColor,
                                    primaryTextColor,
                                    secondaryTextColor,
                                    borderColor,
                                    dividerColor,
                                    true,
                                  ),
                                  const SizedBox(height: 24),
                                  _buildRightColumn(
                                    context,
                                    provider,
                                    cardBgColor,
                                    primaryTextColor,
                                    secondaryTextColor,
                                    borderColor,
                                    dividerColor,
                                  ),
                                ],
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // =============================================================================
  // UI WIDGET: TOP BAR
  // =============================================================================

  Widget _buildTopBar(
    BuildContext context,
    CourseContentProvider provider,
    Color cardBgColor,
    Color primaryTextColor,
    Color secondaryTextColor,
    Color borderColor,
  ) {
    final showSmall = MediaQuery.of(context).size.width < 1100;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: cardBgColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.arrow_back, color: primaryTextColor),
            tooltip: 'Back',
          ),
          const SizedBox(width: 8),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Course Content Manager",
                  style: GoogleFonts.inter(
                    fontSize: isMobile ? 18 : 22,
                    fontWeight: FontWeight.w800,
                    color: primaryTextColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Classical Homeopathy Foundations",
                  style: GoogleFonts.inter(
                    color: secondaryTextColor,
                    fontSize: isMobile ? 11 : 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Central Search input
          if (!showSmall) ...[
            SizedBox(
              width: 280,
              height: 40,
              child: TextField(
                onChanged: provider.updateSearchQuery,
                style: GoogleFonts.inter(color: primaryTextColor, fontSize: 15),
                decoration: InputDecoration(
                  hintText: "Search content...",
                  hintStyle: GoogleFonts.inter(
                    color: secondaryTextColor,
                    fontSize: 15,
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    size: 18,
                    color: secondaryTextColor,
                  ),
                  filled: true,
                  fillColor: provider.isDarkMode
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 0,
                    horizontal: 16,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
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
            ),
            const SizedBox(width: 16),
          ],

          IconButton(
            onPressed: provider.toggleDarkMode,
            icon: Icon(
              provider.isDarkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              color: primaryTextColor,
            ),
            tooltip: 'Toggle Theme',
          ),

          IconButton(
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    "Syncing curriculum items from live server...",
                    style: GoogleFonts.inter(),
                  ),
                  behavior: SnackBarBehavior.floating,
                  width: 320,
                ),
              );
              await provider.refreshModules();
            },
            icon: Icon(Icons.sync_rounded, color: primaryTextColor),
            tooltip: 'Sync Changes',
          ),

          if (!isMobile) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: cardBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: AppColors.primaryDark,
                    child: Text(
                      "DR",
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    "Dr. Renu Sharma",
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: primaryTextColor,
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

  // =============================================================================
  // UI WIDGET: LEFT COLUMN
  // =============================================================================

  Widget _buildLeftColumn(
    BuildContext context,
    CourseContentProvider provider,
    Color cardBgColor,
    Color primaryTextColor,
    Color secondaryTextColor,
    Color borderColor,
    Color dividerColor,
    bool showInlineSearch,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Title section
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Course Content",
                    style: GoogleFonts.inter(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: primaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "${provider.modules.length} modules • ${provider.totalLessonsCount} lessons • Live Classes, Videos, Notes, Assignments, Quizzes & Resources",
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      color: secondaryTextColor,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: () => _showAddModuleDialog(context, provider),
              icon: const Icon(Icons.add, size: 18, color: Colors.white),
              label: Text(
                "+ Add Module",
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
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

        if (showInlineSearch) ...[
          TextField(
            onChanged: provider.updateSearchQuery,
            style: GoogleFonts.inter(color: primaryTextColor, fontSize: 15),
            decoration: InputDecoration(
              hintText: "Search content...",
              hintStyle: GoogleFonts.inter(
                color: secondaryTextColor,
                fontSize: 15,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: 18,
                color: secondaryTextColor,
              ),
              filled: true,
              fillColor: provider.isDarkMode
                  ? const Color(0xFF1E293B)
                  : const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(
                vertical: 0,
                horizontal: 16,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: borderColor),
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
          const SizedBox(height: 20),
        ],

        // 2. Modules list & States
        if (provider.isLoading)
          Container(
            padding: const EdgeInsets.all(40),
            width: double.infinity,
            decoration: BoxDecoration(
              color: cardBgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (provider.errorMessage != null)
          Container(
            padding: const EdgeInsets.all(24),
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Error loading modules: ${provider.errorMessage}",
                        style: GoogleFonts.inter(
                          color: const Color(0xFF991B1B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: () => provider.refreshModules(),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(
                      "Retry",
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (provider.filteredModules.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            width: double.infinity,
            decoration: BoxDecoration(
              color: cardBgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.view_module_outlined,
                    size: 44,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "No modules added yet",
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: primaryTextColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  provider.searchQuery.isNotEmpty
                      ? "No content matching '${provider.searchQuery}'."
                      : "No modules added yet. Click '+ Add Module' to create your first content module.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: provider.filteredModules.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final module = provider.filteredModules[index];
              final isModuleExpanded = !_collapsedModules.contains(module.id);

              return Container(
                decoration: BoxDecoration(
                  color: cardBgColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                  boxShadow: provider.isDarkMode ? [] : AppColors.softShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Module Header Card Segment (Collapsible)
                    InkWell(
                      onTap: () {
                        setState(() {
                          if (isModuleExpanded) {
                            _collapsedModules.add(module.id);
                          } else {
                            _collapsedModules.remove(module.id);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: provider.isDarkMode
                              ? const Color(0xFF2E3B4E)
                              : const Color(0xFFF8FAFC),
                          border: isModuleExpanded
                              ? Border(bottom: BorderSide(color: borderColor))
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isModuleExpanded
                                      ? Icons.keyboard_arrow_down_rounded
                                      : Icons.keyboard_arrow_right_rounded,
                                  size: 22,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        module.title,
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: primaryTextColor,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          "${module.lessons.length} lessons",
                                          style: GoogleFonts.inter(
                                            color: AppColors.primary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (module.duration.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.withValues(
                                              alpha: 0.15,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            module.duration,
                                            style: GoogleFonts.inter(
                                              color: Colors.amber.shade800,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () async {
                                        final success = await showDialog<bool>(
                                          context: context,
                                          builder: (dialogCtx) =>
                                              ChangeNotifierProvider.value(
                                                value: provider,
                                                child: AddLessonDialog(
                                                  courseId: provider.courseId,
                                                  initialModuleId: module.id,
                                                  initialModuleTitle:
                                                      module.title,
                                                ),
                                              ),
                                        );
                                        if (success == true) {
                                          await provider.fetchLessonsForModule(
                                            module.id,
                                          );
                                          if (mounted) setState(() {});
                                        }
                                      },
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 16,
                                        color: AppColors.primary,
                                      ),
                                      label: Text(
                                        'Add Lesson',
                                        style: GoogleFonts.inter(
                                          color: AppColors.primary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        backgroundColor: AppColors.primary
                                            .withValues(alpha: 0.08),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: Color(0xFF4B5563),
                                      ),
                                      tooltip: 'Edit Module Title',
                                      onPressed: () => _showEditModuleDialog(
                                        context,
                                        provider.courseId ?? '',
                                        module,
                                        () => provider.refreshModules(),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: Color(0xFFEF4444),
                                      ),
                                      tooltip: 'Delete Module',
                                      onPressed: () => _showDeleteModuleDialog(
                                        context,
                                        provider.courseId ?? '',
                                        module,
                                        () => provider.refreshModules(),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (module.description.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.only(left: 30),
                                child: Text(
                                  module.description,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: secondaryTextColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Lessons inside module list (Collapsible Body)
                    if (isModuleExpanded) ...[
                      if (module.lessons.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 24,
                            horizontal: 16,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_stories_outlined,
                                  size: 32,
                                  color: secondaryTextColor.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  "No lessons available",
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: secondaryTextColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Click 'Add Lesson' above to add content to this module.",
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: secondaryTextColor.withValues(
                                      alpha: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: module.lessons.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, lessonIdx) {
                              final lesson = module.lessons[lessonIdx];
                              final isLessonExpanded = _expandedLessons
                                  .contains(lesson.id);

                              return Container(
                                decoration: BoxDecoration(
                                  color: provider.isDarkMode
                                      ? const Color(0xFF1E293B)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isLessonExpanded
                                        ? AppColors.primary
                                        : borderColor,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    // Single Compact Horizontal Lesson Item Row
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          if (isLessonExpanded) {
                                            _expandedLessons.remove(lesson.id);
                                          } else {
                                            _expandedLessons.add(lesson.id);
                                          }
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(10),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        child: LayoutBuilder(
                                          builder: (context, constraints) {
                                            final isNarrow =
                                                constraints.maxWidth < 620;

                                            if (isNarrow) {
                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          lesson.title,
                                                          style: GoogleFonts.inter(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color:
                                                                primaryTextColor,
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      Icon(
                                                        isLessonExpanded
                                                            ? Icons
                                                                  .keyboard_arrow_up_rounded
                                                            : Icons
                                                                  .keyboard_arrow_down_rounded,
                                                        size: 20,
                                                        color:
                                                            secondaryTextColor,
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Icon(
                                                            Icons
                                                                .timer_outlined,
                                                            size: 13,
                                                            color:
                                                                secondaryTextColor,
                                                          ),
                                                          const SizedBox(
                                                            width: 4,
                                                          ),
                                                          Text(
                                                            lesson.durationText,
                                                            style: GoogleFonts.inter(
                                                              fontSize: 12,
                                                              color:
                                                                  secondaryTextColor,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 10,
                                                          ),
                                                          _buildStatusBadge(
                                                            lesson.status,
                                                          ),
                                                        ],
                                                      ),
                                                      UnifiedLessonActionModal.buildActionButtons(
                                                        context: context,
                                                        isLocked:
                                                            lesson.isLocked,
                                                        onToggleLock: () =>
                                                            provider.toggleLock(
                                                              module.id,
                                                              lesson.id,
                                                            ),
                                                        onView: () =>
                                                            _handleViewLesson(
                                                              context,
                                                              provider,
                                                              module,
                                                              lesson,
                                                            ),
                                                        onEdit: () =>
                                                            _handleEditLesson(
                                                              context,
                                                              provider,
                                                              module,
                                                              lesson,
                                                            ),
                                                        onDelete: () =>
                                                            _handleDeleteLesson(
                                                              context,
                                                              provider,
                                                              module,
                                                              lesson,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              );
                                            }

                                            return Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    lesson.title,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: primaryTextColor,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.timer_outlined,
                                                      size: 13,
                                                      color: secondaryTextColor,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      lesson.durationText,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 12,
                                                        color:
                                                            secondaryTextColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(width: 12),
                                                _buildStatusBadge(
                                                  lesson.status,
                                                ),
                                                const SizedBox(width: 10),
                                                Icon(
                                                  isLessonExpanded
                                                      ? Icons
                                                            .keyboard_arrow_up_rounded
                                                      : Icons
                                                            .keyboard_arrow_down_rounded,
                                                  size: 20,
                                                  color: secondaryTextColor,
                                                ),
                                                const SizedBox(width: 6),
                                                UnifiedLessonActionModal.buildActionButtons(
                                                  context: context,
                                                  isLocked: lesson.isLocked,
                                                  onToggleLock: () =>
                                                      provider.toggleLock(
                                                        module.id,
                                                        lesson.id,
                                                      ),
                                                  onView: () =>
                                                      _handleViewLesson(
                                                        context,
                                                        provider,
                                                        module,
                                                        lesson,
                                                      ),
                                                  onEdit: () =>
                                                      _handleEditLesson(
                                                        context,
                                                        provider,
                                                        module,
                                                        lesson,
                                                      ),
                                                  onDelete: () =>
                                                      _handleDeleteLesson(
                                                        context,
                                                        provider,
                                                        module,
                                                        lesson,
                                                      ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),

                                    // Indented Sub-Section for Multi-part Videos / PDF Materials
                                    if (isLessonExpanded)
                                      _buildLessonSubSection(
                                        context,
                                        lesson,
                                        provider.isDarkMode,
                                        primaryTextColor,
                                        secondaryTextColor,
                                        borderColor,
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // =============================================================================
  // UI WIDGET: RIGHT COLUMN (SIDEBAR)
  // =============================================================================

  Widget _buildRightColumn(
    BuildContext context,
    CourseContentProvider provider,
    Color cardBgColor,
    Color primaryTextColor,
    Color secondaryTextColor,
    Color borderColor,
    Color dividerColor,
  ) {
    return Column(
      children: [
        // 1. Version History Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
            boxShadow: provider.isDarkMode ? [] : AppColors.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Version History",
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Last Modified: Recently",
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: secondaryTextColor,
                ),
              ),
              const SizedBox(height: 16),
              Divider(color: dividerColor),
              const SizedBox(height: 16),

              // Timeline List Builder
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: provider.timeline.length,
                itemBuilder: (context, index) {
                  final item = provider.timeline[index];
                  final isLast = index == provider.timeline.length - 1;

                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Timeline dot and connecting vertical line
                        Column(
                          children: [
                            Container(
                              height: 12,
                              width: 12,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981), // Green dot
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (!isLast)
                              Expanded(
                                child: Container(width: 2, color: dividerColor),
                              ),
                          ],
                        ),
                        const SizedBox(width: 16),

                        // Timeline Content Details
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.action,
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: primaryTextColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "${item.author} • ${item.timeAgo}",
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: secondaryTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // 2. Quick Actions Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
            boxShadow: provider.isDarkMode ? [] : AppColors.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Quick Actions",
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(height: 16),

              // Edit Course Outlined Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          "Routing to Course Editor...",
                          style: GoogleFonts.inter(),
                        ),
                      ),
                    );
                  },
                  icon: Icon(Icons.edit, size: 16, color: primaryTextColor),
                  label: Text(
                    "Edit Course",
                    style: GoogleFonts.inter(
                      color: primaryTextColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Manage Videos Outlined Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          "Opening Video Library Manager...",
                          style: GoogleFonts.inter(),
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.video_library_rounded,
                    size: 16,
                    color: primaryTextColor,
                  ),
                  label: Text(
                    "Manage Videos",
                    style: GoogleFonts.inter(
                      color: primaryTextColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Delete Course Solid Light Red Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    _showDeleteCourseDialog(context);
                  },
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: Color(0xFFB91C1C),
                  ),
                  label: Text(
                    "Delete Course",
                    style: GoogleFonts.inter(
                      color: const Color(0xFFB91C1C),
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFEE2E2),
                    foregroundColor: const Color(0xFFB91C1C),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLessonSubSection(
    BuildContext context,
    LessonItem lesson,
    bool isDark,
    Color primaryTextColor,
    Color secondaryTextColor,
    Color borderColor,
  ) {
    final subBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFFFFFFF);

    // Collect all resource sections that have content
    final List<Widget> sections = [];

    // ── 1. Live Meeting / Stream Link ─────────────────────────────────────────
    if (lesson.meetingUrl.trim().isNotEmpty) {
      sections.add(
        _buildResourceSectionHeader(
          icon: Icons.videocam_rounded,
          iconColor: const Color(0xFF6366F1),
          label: 'Live Class Link',
          primaryTextColor: primaryTextColor,
        ),
      );
      sections.add(const SizedBox(height: 6));
      sections.add(
        _buildSubPartRow(
          context,
          title: 'Join Meeting Link',
          subtitle: lesson.meetingUrl,
          isDark: isDark,
          primaryTextColor: primaryTextColor,
          secondaryTextColor: secondaryTextColor,
          borderColor: borderColor,
          isPdf: false,
          isLink: true,
          onAction: () async {
            final uri = Uri.tryParse(lesson.meetingUrl);
            if (uri != null && await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } else if (context.mounted) {
              DocumentViewerUtils.launchDocumentUrl(
                context,
                lesson.meetingUrl,
                title: 'Meeting Link',
              );
            }
          },
        ),
      );
    }

    // ── 2. Recorded Video Parts ───────────────────────────────────────────────
    final validVideoParts = lesson.videoParts
        .where((vp) => DocumentViewerUtils.hasValidResourceContent(
              vp,
              meetingUrl: lesson.meetingUrl,
            ))
        .toList();
    if (validVideoParts.isNotEmpty) {
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 14));
      sections.add(
        _buildResourceSectionHeader(
          icon: Icons.play_circle_fill_rounded,
          iconColor: AppColors.primary,
          label: 'Recorded Video Parts (${validVideoParts.length})',
          primaryTextColor: primaryTextColor,
        ),
      );
      sections.add(const SizedBox(height: 6));
      for (var idx = 0; idx < validVideoParts.length; idx++) {
        final vp = validVideoParts[idx];
        final videoModel = VideoPartModel.fromJson(vp);
        final vpTitle = videoModel.title; final _ = (vp['title'] ?? vp['name'] ?? 'Part ${idx + 1}')
            .toString();
        final vpSubtitle = videoModel.displaySubtitle;
        final _ =
            (vp['subtitle'] ?? vp['duration'] ?? vp['category'] ?? '')
                .toString();
        final vpUrl = videoModel.url;

        if (idx > 0) sections.add(const SizedBox(height: 6));
        sections.add(
          _buildSubPartRow(
            context,
            title: vpTitle,
            subtitle: vpSubtitle.isNotEmpty ? vpSubtitle : 'HD Video Content',
            isDark: isDark,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryTextColor,
            borderColor: borderColor,
            isPdf: false,
            onAction: () async {
              final resolvedKey = (videoModel.s3Key ??
                      vp['s3Key'] ??
                      vp['key'] ??
                      vp['objectKey'] ??
                      DocumentViewerUtils.extractS3VideoKey(
                        lesson.mediaUrlOrPath,
                      ) ??
                      DocumentViewerUtils.extractS3VideoKey(
                        lesson.fileOrLink,
                      ))
                  ?.toString()
                  .trim();
              final target = vpUrl.isNotEmpty
                  ? vpUrl
                  : (lesson.mediaUrlOrPath.isNotEmpty
                      ? lesson.mediaUrlOrPath
                      : (resolvedKey ?? ''));
              final isMeeting = target.contains('meet.google.com') ||
                  target.contains('tel.meet') ||
                  target.contains('zoom.us') ||
                  target.contains('teams.microsoft.com');
              if (isMeeting) {
                final uri = Uri.tryParse(target);
                if (uri != null && await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                  return;
                }
              }
              final rawDur = vp['durationInSeconds'] ??
                  vp['duration'] ??
                  vp['durationSeconds'] ??
                  vp['durationOrPages'] ??
                  lesson.durationOrPages;
              final initialDur =
                  MediaDurationFormatter.parseDuration(rawDur)?.inSeconds;
              if (context.mounted) {
                VideoPlayerModal.show(
                  context,
                  videoUrl: target,
                  s3Key: resolvedKey,
                  courseId: widget.courseId,
                  title: vpTitle,
                  initialDurationSeconds: initialDur,
                );
              }
            },
          ),
        );
      }
    }

    // ── 3. PDF Notes ──────────────────────────────────────────────────────────
    final allPdfs = lesson.pdfFiles
        .where((pdf) => DocumentViewerUtils.hasValidResourceContent(
              pdf,
              meetingUrl: lesson.meetingUrl,
            ))
        .toList();
    if (allPdfs.isNotEmpty) {
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 14));
      sections.add(
        _buildResourceSectionHeader(
          icon: Icons.picture_as_pdf_rounded,
          iconColor: AppColors.primary,
          label: 'PDF Notes (${allPdfs.length})',
          primaryTextColor: primaryTextColor,
        ),
      );
      sections.add(const SizedBox(height: 6));
      for (var idx = 0; idx < allPdfs.length; idx++) {
        final pdf = allPdfs[idx];
        final pdfTitle = (pdf['name'] ?? pdf['title'] ?? 'Notes ${idx + 1}')
            .toString();
        final pdfSubtitle = formatResourceSize(
          pdf['size'] ?? pdf['fileSize'] ?? pdf['bytes'] ?? pdf['subtitle'],
          fallback: 'PDF Document',
        );
        final pdfResourceType =
            (pdf['resource_type'] ?? pdf['resourceType'] ?? 'raw').toString();
        final pdfMimeType =
            (pdf['mimetype'] ?? pdf['mimeType'] ?? pdf['mime_type'] ?? '')
                .toString();
        final pdfPublicId = (pdf['public_id'] ?? pdf['publicId'] ?? '')
            .toString();
        if (idx > 0) sections.add(const SizedBox(height: 6));
        sections.add(
          _buildSubPartRow(
            context,
            title: pdfTitle,
            subtitle: pdfSubtitle,
            isDark: isDark,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryTextColor,
            borderColor: borderColor,
            isPdf: true,
            onPreview: () async {
              final tab = WebTabHandler.create();
              try {
                final file = await _resolveCourseContentFile(pdf, widget.courseId);
                if (!context.mounted) {
                  tab.close();
                  return;
                }
                final pdfKey = (pdf['s3Key'] ?? pdf['key'])?.toString();
                if (DocumentViewerUtils.isWordDocument(file.fileName, mimeType: pdfMimeType) ||
                    DocumentViewerUtils.isWordDocument(file.url, mimeType: pdfMimeType)) {
                  WordPreviewDialog.show(
                    context,
                    url: file.url,
                    title: pdfTitle,
                    fileName: file.fileName,
                    mimeType: pdfMimeType,
                    downloadUrl: getDownloadUrl(file.url),
                    isLegacyDoc: DocumentViewerUtils.isLegacyDoc(file.fileName, mimeType: pdfMimeType) ||
                        DocumentViewerUtils.isLegacyDoc(file.url, mimeType: pdfMimeType),
                    s3Key: pdfKey,
                    courseId: widget.courseId,
                    refreshUrl: pdfKey != null && pdfKey.isNotEmpty
                        ? () => CourseApiService().getS3MediaAccessUrl(pdfKey, courseId: widget.courseId)
                        : null,
                    tabHandler: tab,
                  );
                  return;
                }
                PDFPreviewScreen.show(
                  context,
                  pdfUrl: file.url,
                  title: pdfTitle,
                  mimeType: pdfMimeType,
                  resourceType: pdfResourceType,
                  publicId: pdfPublicId,
                  downloadUrl: getDownloadUrl(file.url),
                  s3Key: pdfKey,
                  courseId: widget.courseId,
                  tabHandler: tab,
                );
              } catch (error) {
                tab.close();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unable to preview this file: $error')),
                );
              }
            },
            onAction: () async {
              try {
                final file = await _resolveCourseContentFile(pdf, widget.courseId);
                if (!context.mounted) return;
                DocumentViewerUtils.downloadFile(
                  context,
                  getDownloadUrl(file.url),
                  fileName: file.fileName,
                  title: pdfTitle,
                );
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unable to download this file: $error')),
                );
              }
            },
          ),
        );
      }
    }

    // ── 4. Assignment Files ───────────────────────────────────────────────────
    final allAssignments = [
      ...lesson.assignmentFiles.where((a) => DocumentViewerUtils.hasValidResourceContent(
            a,
            meetingUrl: lesson.meetingUrl,
          )),
      ...lesson.attachments.where((a) {
        if (!DocumentViewerUtils.hasValidResourceContent(
              a,
              meetingUrl: lesson.meetingUrl,
            )) {
          return false;
        }
        final cat = (a['category'] ?? '').toString().toLowerCase();
        final name = (a['name'] ?? a['title'] ?? '').toString().toLowerCase();
        return cat.contains('assign') ||
            name.contains('assign') ||
            cat.contains('task') ||
            name.contains('task') ||
            cat.contains('worksheet') ||
            name.contains('worksheet') ||
            name.contains('homework');
      }),
    ];
    if (allAssignments.isNotEmpty) {
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 14));
      sections.add(
        _buildResourceSectionHeader(
          icon: Icons.assignment_rounded,
          iconColor: AppColors.primary,
          label: 'Assignment Files (${allAssignments.length})',
          primaryTextColor: primaryTextColor,
        ),
      );
      sections.add(const SizedBox(height: 6));
      for (var idx = 0; idx < allAssignments.length; idx++) {
        final asgn = allAssignments[idx];
        final asgnTitle =
            (asgn['name'] ?? asgn['title'] ?? 'Assignment ${idx + 1}')
                .toString();
        final asgnSubtitle = formatResourceSize(
          asgn['size'] ?? asgn['fileSize'] ?? asgn['bytes'] ?? asgn['subtitle'],
          fallback: 'Assignment Worksheet',
        );
        final asgnResourceType =
            (asgn['resource_type'] ?? asgn['resourceType'] ?? 'raw').toString();
        final asgnMimeType =
            (asgn['mimetype'] ?? asgn['mimeType'] ?? asgn['mime_type'] ?? '')
                .toString();
        final asgnPublicId = (asgn['public_id'] ?? asgn['publicId'] ?? '')
            .toString();
        // Treat as PDF if the URL ends with .pdf OR resource_type is raw with a pdf mime
        final isPdfAsgn =
            (asgn['fileName'] ?? asgn['originalFileName'] ?? asgnTitle)
                    .toString()
                    .toLowerCase()
                    .endsWith('.pdf') ||
            asgnMimeType.contains('pdf');
        if (idx > 0) sections.add(const SizedBox(height: 6));
        sections.add(
          _buildSubPartRow(
            context,
            title: asgnTitle,
            subtitle: asgnSubtitle,
            isDark: isDark,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryTextColor,
            borderColor: borderColor,
            isPdf: true,
            isAssignment: true,
            onPreview: () async {
              final tab = WebTabHandler.create();
              try {
                final file = await _resolveCourseContentFile(asgn, widget.courseId);
                if (!context.mounted) {
                  tab.close();
                  return;
                }
                final isWord = DocumentViewerUtils.isWordDocument(
                      asgn['fileName'] ?? asgn['originalFileName'] ?? asgnTitle,
                      mimeType: asgnMimeType,
                    ) ||
                    DocumentViewerUtils.isWordDocument(file.fileName, mimeType: asgnMimeType) ||
                    DocumentViewerUtils.isWordDocument(file.url, mimeType: asgnMimeType);

                if (isWord) {
                  final isLegacy = DocumentViewerUtils.isLegacyDoc(
                        asgn['fileName'] ?? asgn['originalFileName'] ?? asgnTitle,
                        mimeType: asgnMimeType,
                      ) ||
                      DocumentViewerUtils.isLegacyDoc(file.fileName, mimeType: asgnMimeType) ||
                      DocumentViewerUtils.isLegacyDoc(file.url, mimeType: asgnMimeType);

                  final asgnKey = (asgn['s3Key'] ?? asgn['key'])?.toString();
                  WordPreviewDialog.show(
                    context,
                    url: file.url,
                    title: asgnTitle,
                    fileName: file.fileName.isNotEmpty ? file.fileName : asgnTitle,
                    mimeType: asgnMimeType,
                    downloadUrl: getDownloadUrl(file.url),
                    isLegacyDoc: isLegacy,
                    s3Key: asgnKey,
                    courseId: widget.courseId,
                    refreshUrl: asgnKey != null && asgnKey.isNotEmpty
                        ? () => CourseApiService().getS3MediaAccessUrl(asgnKey, courseId: widget.courseId)
                        : null,
                    tabHandler: tab,
                  );
                  return;
                }

                if (isPdfAsgn) {
                  final asgnKey = (asgn['s3Key'] ?? asgn['key'])?.toString();
                  PDFPreviewScreen.show(
                    context,
                    pdfUrl: file.url,
                    title: asgnTitle,
                    mimeType: asgnMimeType,
                    resourceType: asgnResourceType,
                    publicId: asgnPublicId,
                    downloadUrl: getDownloadUrl(file.url),
                    s3Key: asgnKey,
                    courseId: widget.courseId,
                    tabHandler: tab,
                  );
                } else {
                  DocumentViewerUtils.launchDocumentUrl(
                    context,
                    file.url,
                    title: asgnTitle,
                    tabHandler: tab,
                  );
                }
              } catch (error) {
                tab.close();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unable to preview this file: $error')),
                );
              }
            },
            onAction: () async {
              try {
                final file = await _resolveCourseContentFile(asgn, widget.courseId);
                if (!context.mounted) return;
                DocumentViewerUtils.downloadFile(
                  context,
                  getDownloadUrl(file.url),
                  fileName: file.fileName,
                  title: asgnTitle,
                );
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unable to download this file: $error')),
                );
              }
            },
          ),
        );
      }
    }

    // ── Generic attachments (not categorised above) ───────────────────────────
    final uncategorised = lesson.attachments.where((a) {
      if (!DocumentViewerUtils.hasValidResourceContent(
            a,
            meetingUrl: lesson.meetingUrl,
          )) {
        return false;
      }
      final aUrl = (a['url'] ?? a['secure_url'] ?? '').toString();
      final aPublicId = (a['public_id'] ?? a['publicId'] ?? '').toString();
      final isAccidentalPdfDuplicate = allPdfs.any((pdf) {
        final pdfUrl = (pdf['url'] ?? pdf['secure_url'] ?? '').toString();
        final pdfPublicId = (pdf['public_id'] ?? pdf['publicId'] ?? '')
            .toString();
        if (aUrl.isNotEmpty && pdfUrl.isNotEmpty && aUrl == pdfUrl) return true;
        if (aPublicId.isNotEmpty &&
            pdfPublicId.isNotEmpty &&
            aPublicId == pdfPublicId)
          return true;
        return false;
      });
      return !isAccidentalPdfDuplicate;
    }).toList();
    if (uncategorised.isNotEmpty) {
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 14));
      sections.add(
        _buildResourceSectionHeader(
          icon: Icons.attach_file_rounded,
          iconColor: secondaryTextColor,
          label: 'Attachments (${uncategorised.length})',
          primaryTextColor: primaryTextColor,
        ),
      );
      sections.add(const SizedBox(height: 6));
      for (var idx = 0; idx < uncategorised.length; idx++) {
        final att = uncategorised[idx];
        final attTitle =
            (att['name'] ?? att['title'] ?? 'Attachment ${idx + 1}').toString();
        final attSubtitle = formatResourceSize(
          att['size'] ??
              att['fileSize'] ??
              att['bytes'] ??
              att['subtitle'] ??
              att['category'],
          fallback: 'File Attachment',
        );
        final attResourceType =
            (att['resource_type'] ?? att['resourceType'] ?? '').toString();
        final attMimeType =
            (att['mimetype'] ?? att['mimeType'] ?? att['mime_type'] ?? '')
                .toString();
        final attPublicId = (att['public_id'] ?? att['publicId'] ?? '')
            .toString();
        final isPdfAtt =
            (att['fileName'] ?? att['originalFileName'] ?? attTitle)
                    .toString()
                    .toLowerCase()
                    .endsWith('.pdf') ||
            attMimeType.contains('pdf');
        if (idx > 0) sections.add(const SizedBox(height: 6));
        sections.add(
          _buildSubPartRow(
            context,
            title: attTitle,
            subtitle: attSubtitle,
            isDark: isDark,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryTextColor,
            borderColor: borderColor,
            isPdf: isPdfAtt,
            onPreview: () async {
              final tab = WebTabHandler.create();
              try {
                final file = await _resolveCourseContentFile(att, widget.courseId);
                if (!context.mounted) {
                  tab.close();
                  return;
                }
                final isWord = DocumentViewerUtils.isWordDocument(
                      att['fileName'] ?? att['originalFileName'] ?? attTitle,
                      mimeType: attMimeType,
                    ) ||
                    DocumentViewerUtils.isWordDocument(file.fileName, mimeType: attMimeType) ||
                    DocumentViewerUtils.isWordDocument(file.url, mimeType: attMimeType);

                if (isWord) {
                  final isLegacy = DocumentViewerUtils.isLegacyDoc(
                        att['fileName'] ?? att['originalFileName'] ?? attTitle,
                        mimeType: attMimeType,
                      ) ||
                      DocumentViewerUtils.isLegacyDoc(file.fileName, mimeType: attMimeType) ||
                      DocumentViewerUtils.isLegacyDoc(file.url, mimeType: attMimeType);

                  final attKey = (att['s3Key'] ?? att['key'])?.toString();
                  WordPreviewDialog.show(
                    context,
                    url: file.url,
                    title: attTitle,
                    fileName: file.fileName.isNotEmpty ? file.fileName : attTitle,
                    mimeType: attMimeType,
                    downloadUrl: getDownloadUrl(file.url),
                    isLegacyDoc: isLegacy,
                    s3Key: attKey,
                    courseId: widget.courseId,
                    refreshUrl: attKey != null && attKey.isNotEmpty
                        ? () => CourseApiService().getS3MediaAccessUrl(attKey, courseId: widget.courseId)
                        : null,
                    tabHandler: tab,
                  );
                  return;
                }

                if (isPdfAtt) {
                  final attKey = (att['s3Key'] ?? att['key'])?.toString();
                  PDFPreviewScreen.show(
                    context,
                    pdfUrl: file.url,
                    title: attTitle,
                    mimeType: attMimeType,
                    resourceType: attResourceType,
                    publicId: attPublicId,
                    downloadUrl: getDownloadUrl(file.url),
                    s3Key: attKey,
                    courseId: widget.courseId,
                    tabHandler: tab,
                  );
                } else {
                  DocumentViewerUtils.launchDocumentUrl(
                    context,
                    file.url,
                    title: attTitle,
                    tabHandler: tab,
                  );
                }
              } catch (error) {
                tab.close();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unable to preview this file: $error')),
                );
              }
            },
            onAction: () async {
              try {
                final file = await _resolveCourseContentFile(att, widget.courseId);
                if (!context.mounted) return;
                DocumentViewerUtils.downloadFile(
                  context,
                  getDownloadUrl(file.url),
                  fileName: file.fileName,
                  title: attTitle,
                );
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unable to download this file: $error')),
                );
              }
            },
          ),
        );
      }
    }

    // Empty state
    if (sections.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(left: 20, right: 12, top: 4, bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: subBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              Icons.folder_open_rounded,
              size: 16,
              color: secondaryTextColor,
            ),
            const SizedBox(width: 8),
            Text(
              'No resources uploaded yet',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: secondaryTextColor,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(left: 20, right: 12, top: 4, bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: subBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: sections,
      ),
    );
  }

  /// Small section header row used inside the multi-resource sub-section.
  Widget _buildResourceSectionHeader({
    required IconData icon,
    required Color iconColor,
    required String label,
    required Color primaryTextColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: iconColor),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: primaryTextColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSubPartRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool isDark,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required Color borderColor,
    required VoidCallback onAction,
    VoidCallback? onPreview,
    bool isPdf = false,
    bool isLink = false,
    bool isAssignment = false,
  }) {
    final IconData rowIcon = isLink
        ? Icons.link_rounded
        : isAssignment
        ? Icons.assignment_rounded
        : isPdf
        ? Icons.picture_as_pdf_rounded
        : Icons.play_circle_fill_rounded;
    final Color rowColor = isLink
        ? const Color(0xFF6366F1)
        : isAssignment
        ? const Color(0xFFF59E0B)
        : isPdf
        ? Colors.redAccent
        : AppColors.primary;
    final String actionLabel = isLink
        ? 'Open'
        : isPdf || isAssignment
        ? 'Download'
        : 'Play';
    final IconData actionIcon = isLink
        ? Icons.open_in_new_rounded
        : isPdf || isAssignment
        ? Icons.download_rounded
        : Icons.play_arrow_rounded;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onAction,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderColor.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(rowIcon, size: 18, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: primaryTextColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (onPreview != null) ...[
                OutlinedButton.icon(
                  onPressed: onPreview,
                  icon: const Icon(Icons.visibility_outlined, size: 14),
                  label: Text(
                    'Preview',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: const BorderSide(color: Color(0xFFF59E0B)),
                    foregroundColor: const Color(0xFFF59E0B),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              OutlinedButton.icon(
                onPressed: onAction,
                icon: Icon(actionIcon, size: 14),
                label: Text(
                  actionLabel,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: rowColor),
                  foregroundColor: rowColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleViewLesson(
    BuildContext context,
    CourseContentProvider provider,
    ModuleContent module,
    LessonItem lesson,
  ) {
    final List<Map<String, dynamic>> videosList = [];
    for (var vp in lesson.videoParts) {
      if (!DocumentViewerUtils.hasValidResourceContent(
            vp,
            meetingUrl: lesson.meetingUrl,
          )) {
        continue;
      }
      final videoModel = VideoPartModel.fromJson(vp);
      videosList.add({
        ...videoModel.toJson(),
        'title': videoModel.title,
        'size': videoModel.formattedSize,
        'duration': videoModel.formattedDuration ?? '',
        'subtitle': videoModel.displaySubtitle,
        'url': (vp['url'] ?? vp['secure_url'] ?? vp['path'] ?? '').toString(),
      });
    }

    final List<Map<String, dynamic>> pdfsList = [];
    for (var pdf in lesson.pdfFiles) {
      if (!DocumentViewerUtils.hasValidResourceContent(
            pdf,
            meetingUrl: lesson.meetingUrl,
          )) {
        continue;
      }
      pdfsList.add({
        ...pdf,
        'title': (pdf['name'] ?? pdf['title'] ?? 'PDF Document').toString(),
        'size': formatResourceSize(
          pdf['size'] ?? pdf['fileSize'] ?? pdf['bytes'] ?? pdf['subtitle'],
          fallback: 'PDF Document',
        ),
        'url': (getDocumentUrl(pdf) ?? '').toString(),
      });
    }

    final List<Map<String, dynamic>> assignmentsList = [];
    for (var asgn in lesson.assignmentFiles) {
      if (!DocumentViewerUtils.hasValidResourceContent(
            asgn,
            meetingUrl: lesson.meetingUrl,
          )) {
        continue;
      }
      assignmentsList.add({
        ...asgn,
        'title': (asgn['name'] ?? asgn['title'] ?? 'Assignment Worksheet')
            .toString(),
        'size': formatResourceSize(
          asgn['size'] ?? asgn['fileSize'] ?? asgn['bytes'] ?? asgn['subtitle'],
          fallback: 'Assignment Worksheet',
        ),
        'url': (getDocumentUrl(asgn) ?? '').toString(),
      });
    }

    for (var att in lesson.attachments) {
      if (!DocumentViewerUtils.hasValidResourceContent(
            att,
            meetingUrl: lesson.meetingUrl,
          )) {
        continue;
      }
      final name = (att['name'] ?? att['title'] ?? '').toString();
      final url = (att['url'] ?? att['secure_url'] ?? att['path'] ?? '')
          .toString();
      final isAccidentalPdfDuplicate = lesson.pdfFiles.any((pdf) {
        final pdfUrl = (pdf['url'] ?? pdf['secure_url'] ?? '').toString();
        final pdfPublicId = (pdf['public_id'] ?? pdf['publicId'] ?? '')
            .toString();
        if (url.isNotEmpty && pdfUrl.isNotEmpty && url == pdfUrl) return true;
        if (att['public_id'] != null &&
            pdfPublicId.isNotEmpty &&
            att['public_id'] == pdfPublicId) {
          return true;
        }
        return false;
      });
      if (!isAccidentalPdfDuplicate &&
          !assignmentsList.any((a) => a['url'] == url || a['title'] == name)) {
        assignmentsList.add({
          ...att,
          'title': name.isNotEmpty ? name : 'Attachment Document',
          'size': formatResourceSize(
            att['size'] ??
                att['fileSize'] ??
                att['bytes'] ??
                att['subtitle'] ??
                att['category'],
            fallback: 'Attachment Document',
          ),
          'url': (getDocumentUrl(att) ?? url).toString(),
        });
      }
    }

    UnifiedLessonActionModal.showViewModal(
      context: context,
      title: lesson.title,
      type: _getLessonTypeName(lesson.type),
      duration: lesson.durationText,
      status: lesson.status,
      isLocked: lesson.isLocked,
      moduleTitle: module.title,
      description: lesson.description.isNotEmpty ? lesson.description : null,
      meetingUrl: lesson.meetingUrl.isNotEmpty ? lesson.meetingUrl : null,
      videos: videosList,
      pdfs: pdfsList,
      assignments: assignmentsList,
      courseId: widget.courseId,
      onEditPressed: () => _handleEditLesson(context, provider, module, lesson),
      onDeletePressed: () =>
          _handleDeleteLesson(context, provider, module, lesson),
    );
  }

  Future<void> _handleEditLesson(
    BuildContext context,
    CourseContentProvider provider,
    ModuleContent module,
    LessonItem lesson,
  ) async {
    // Build existing attachment items for prefilling the edit dialog
    final List<LessonAttachmentItem> existingAttachments = [];

    for (var vp in lesson.videoParts) {
      final name = (vp['title'] ?? vp['name'] ?? vp['url'] ?? 'Video')
          .toString();
      final url = (vp['secure_url'] ?? vp['url'])?.toString();
      final pubId = vp['public_id']?.toString();
      if (url != null && DocumentViewerUtils.isMeetingUrl(url)) continue;
      existingAttachments.add(
        LessonAttachmentItem(
          name: name,
          category:
              'Video Part ${existingAttachments.where((a) => a.category.contains('Video')).length + 1}',
          sizeInBytes: 0,
          secureUrl: url,
          publicId: pubId,
          resourceType: 'video',
          isUploaded: url != null && url.isNotEmpty,
        ),
      );
    }
    for (var pdf in lesson.pdfFiles) {
      final name = (pdf['name'] ?? pdf['title'] ?? pdf['url'] ?? 'PDF Notes')
          .toString();
      final url = (pdf['secure_url'] ?? pdf['url'])?.toString();
      final pubId = pdf['public_id']?.toString();
      existingAttachments.add(
        LessonAttachmentItem(
          name: name,
          category: 'PDF Notes',
          sizeInBytes: 0,
          secureUrl: url,
          publicId: pubId,
          resourceType: 'raw',
          isUploaded: url != null && url.isNotEmpty,
        ),
      );
    }
    for (var asgn in lesson.assignmentFiles) {
      final name =
          (asgn['name'] ?? asgn['title'] ?? asgn['url'] ?? 'Assignment')
              .toString();
      final url = (asgn['secure_url'] ?? asgn['url'])?.toString();
      final pubId = asgn['public_id']?.toString();
      existingAttachments.add(
        LessonAttachmentItem(
          name: name,
          category: 'Assignment',
          sizeInBytes: 0,
          secureUrl: url,
          publicId: pubId,
          resourceType: 'raw',
          isUploaded: url != null && url.isNotEmpty,
        ),
      );
    }
    for (var att in lesson.attachments) {
      final name = (att['name'] ?? att['title'] ?? att['url'] ?? 'Attachment')
          .toString();
      final cat = (att['category'] ?? 'Attachment').toString();
      final url = (att['secure_url'] ?? att['url'])?.toString();
      final pubId = att['public_id']?.toString();
      if (!existingAttachments.any(
        (a) =>
            a.name == name ||
            (url != null && url.isNotEmpty && a.secureUrl == url),
      )) {
        existingAttachments.add(
          LessonAttachmentItem(
            name: name,
            category: cat.isNotEmpty ? cat : 'Attachment',
            sizeInBytes: 0,
            secureUrl: url,
            publicId: pubId,
            resourceType: 'raw',
            isUploaded: url != null && url.isNotEmpty,
          ),
        );
      }
    }

    final result = await UnifiedLessonActionModal.showEditModal(
      context: context,
      courseId: provider.courseId,
      moduleId: module.id,
      lessonId: lesson.id,
      currentTitle: lesson.title,
      currentType: _getLessonTypeName(lesson.type),
      currentStatus: lesson.status,
      durationOrPages: lesson.durationOrPages,
      mediaUrl: !DocumentViewerUtils.isMeetingUrl(lesson.mediaUrlOrPath) ? lesson.mediaUrlOrPath : '',
      moduleTitle: module.title,
      meetingUrl: (DocumentViewerUtils.isMeetingUrl(lesson.meetingUrl) && !DocumentViewerUtils.isMediaOrRecordingUrl(lesson.meetingUrl))
          ? lesson.meetingUrl
          : null,
      description: lesson.description.isNotEmpty ? lesson.description : null,
      initialAttachments: existingAttachments.isNotEmpty
          ? existingAttachments
          : null,
      lesson: lesson,
    );

    if (result == true && context.mounted) {
      await provider.fetchLessonsForModule(module.id);
    }
  }

  void _handleDeleteLesson(
    BuildContext context,
    CourseContentProvider provider,
    ModuleContent module,
    LessonItem lesson,
  ) {
    UnifiedLessonActionModal.showDeleteConfirmation(
      context: context,
      title: lesson.title,
      onConfirmDelete: () async {
        try {
          await provider.deleteLessonAsync(module.id, lesson.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  "Lesson deleted successfully",
                  style: GoogleFonts.inter(),
                ),
                backgroundColor: const Color(0xFF10B981),
                behavior: SnackBarBehavior.floating,
                width: 320,
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  "Failed to delete lesson: ${e.toString().replaceAll('Exception: ', '')}",
                  style: GoogleFonts.inter(),
                ),
                backgroundColor: Colors.redAccent,
                behavior: SnackBarBehavior.floating,
                width: 320,
              ),
            );
          }
        }
      },
    );
  }

  // =============================================================================
  // HELPER SUB-METHODS
  // =============================================================================

  String _getLessonTypeName(LessonType type) {
    switch (type) {
      case LessonType.video:
        return 'Video Lesson';
      case LessonType.document:
        return 'PDF Notes';
      case LessonType.liveClass:
        return 'Live Class';
      case LessonType.quiz:
        return 'Quiz';
      case LessonType.assignment:
        return 'Assignment / Task';
    }
  }

  Widget _buildStatusBadge(String status) {
    final isPublished = status.toLowerCase() == "published";
    final bg = isPublished ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7);
    final fg = isPublished ? const Color(0xFF047857) : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 6,
            width: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            status,
            style: GoogleFonts.inter(
              color: fg,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Delete warning dialog
  void _showDeleteCourseDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Entire Course?"),
          content: const Text(
            "Warning: This action is irreversible. All modules, recordings, assessments, and logs related to 'Classical Homeopathy Foundations' will be permanently removed from the system.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      "Course deletion simulation performed successfully!",
                    ),
                    backgroundColor: Colors.red,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                "Confirm Delete",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showEditModuleDialog(
    BuildContext context,
    String courseId,
    ModuleContent module,
    VoidCallback onRefresh,
  ) {
    final textController = TextEditingController(text: module.title);
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Edit Module Name',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: TextField(
            controller: textController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Module Name',
              hintText: 'Enter updated module title',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                final newName = textController.text.trim();
                if (newName.isEmpty) return;
                Navigator.pop(dialogContext);

                try {
                  if (courseId.isNotEmpty) {
                    await CourseApiService().updateModule(
                      courseId: courseId,
                      moduleId: module.id,
                      moduleName: newName,
                    );
                  }
                  await _fetchModules(courseId);
                  onRefresh();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Module updated successfully to "$newName"',
                        ),
                        backgroundColor: AppColors.primary,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to update module: $e'),
                        backgroundColor: const Color(0xFFEF4444),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
              child: Text(
                'Save Changes',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteModuleDialog(
    BuildContext context,
    String courseId,
    ModuleContent module,
    VoidCallback onRefresh,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Delete Module',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: const Color(0xFFEF4444),
            ),
          ),
          content: Text(
            'Are you sure you want to delete this module and all its lessons?',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);

                try {
                  if (courseId.isNotEmpty) {
                    Provider.of<CourseContentProvider>(
                      context,
                      listen: false,
                    ).deleteModuleItem(module.id);
                    await CourseApiService().deleteModule(
                      courseId: courseId,
                      moduleId: module.id,
                    );
                  }
                  await _fetchModules(courseId);
                  onRefresh();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Module deleted successfully'),
                        backgroundColor: Color(0xFF10B981),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to delete module: $e'),
                        backgroundColor: const Color(0xFFEF4444),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
              child: Text(
                'Delete',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAddModuleDialog(
    BuildContext context,
    CourseContentProvider provider,
  ) {
    final nameController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                '+ Add New Module',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              content: TextField(
                controller: nameController,
                autofocus: true,
                enabled: !isLoading,
                decoration: const InputDecoration(
                  labelText: 'Module Name',
                  hintText: 'e.g. Module 1 — Fundamentals of Homeopathy',
                  border: OutlineInputBorder(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLoading
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: isLoading
                      ? null
                      : () async {
                          final moduleName = nameController.text.trim();
                          if (moduleName.isEmpty) return;

                          setDialogState(() => isLoading = true);

                          final targetCourseId =
                              provider.courseId ?? widget.courseId;

                          try {
                            if (targetCourseId != null &&
                                targetCourseId.isNotEmpty) {
                              await CourseApiService().addModule(
                                courseId: targetCourseId,
                                moduleName: moduleName,
                              );
                            }

                            await _fetchModules(targetCourseId);

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Module "$moduleName" created successfully!',
                                  ),
                                  backgroundColor: AppColors.primary,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isLoading = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Failed to create module: $e'),
                                  backgroundColor: const Color(0xFFEF4444),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        },
                  child: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Create Module',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
