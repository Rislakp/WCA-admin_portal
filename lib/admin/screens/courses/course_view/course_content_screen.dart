import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'add_lessons/add_lesson_dialog.dart';
import 'widgets/unified_lesson_action_modal.dart';

// =============================================================================
// MODELS
// =============================================================================

enum LessonType { video, document, liveClass, quiz, assignment }

class LessonItem {
  final String id;
  final String title;
  final LessonType type;
  final String durationText; // E.g., "Recorded Video • 14:20"
  final String status; // "Published", "Draft"
  final bool isLocked;

  LessonItem({
    required this.id,
    required this.title,
    required this.type,
    required this.durationText,
    required this.status,
    this.isLocked = false,
  });

  LessonItem copyWith({
    String? id,
    String? title,
    LessonType? type,
    String? durationText,
    String? status,
    bool? isLocked,
  }) {
    return LessonItem(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      durationText: durationText ?? this.durationText,
      status: status ?? this.status,
      isLocked: isLocked ?? this.isLocked,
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

  // Getters
  List<ModuleContent> get modules => _modules;
  List<TimelineItem> get timeline => _timeline;
  bool get isDarkMode => _isDarkMode;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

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
          final List<LessonItem> parsedLessons = [];
          for (var l in item.lessons) {
            if (l is LessonItem) {
              parsedLessons.add(l);
            } else if (l is Map<String, dynamic>) {
              final id = (l['_id'] ?? l['id'] ?? '').toString();
              final title = (l['lessonTitle'] ?? l['title'] ?? l['name'] ?? 'Untitled Lesson').toString();
              final rawType = (l['lessonType'] ?? l['type'] ?? 'Recorded Video').toString();
              final durationOrPages = (l['durationOrPages'] ?? l['duration'] ?? l['pages'] ?? '').toString();
              final status = (l['status'] ?? 'Published').toString();
              final isLocked = l['isLocked'] == true;

              String durationText = rawType;
              if (durationOrPages.isNotEmpty) {
                durationText = '$rawType • $durationOrPages';
              }

              parsedLessons.add(LessonItem(
                id: id,
                title: title,
                type: _parseLessonType(rawType),
                durationText: durationText,
                status: status,
                isLocked: isLocked,
              ));
            }
          }

          _modules.add(ModuleContent(
            id: item.id,
            title: item.title,
            duration: item.duration,
            description: item.description,
            lessons: parsedLessons,
          ));
        }
        _isLoading = false;
        notifyListeners();
      } catch (e) {
        debugPrint('Error fetching modules: $e');
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
        notifyListeners();
      }
    } else {
      _modules.clear();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshModules() async {
    await fetchModules(courseId);
  }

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
    _modules.add(ModuleContent(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: moduleName,
      lessons: [],
    ));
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
          .where((l) => l.title.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
      
      if (matchingLessons.isNotEmpty || module.title.toLowerCase().contains(_searchQuery.toLowerCase())) {
        filteredList.add(ModuleContent(
          id: module.id,
          title: module.title,
          lessons: matchingLessons.isNotEmpty ? matchingLessons : module.lessons,
        ));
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
      _timeline.insert(0, TimelineItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        action: "Added lesson '${lesson.title}' to ${ _modules[modIndex].title.split(' — ')[0]}",
        author: "Super Admin",
        timeAgo: "Just now",
      ));
      
      notifyListeners();
    }
  }

  void deleteLesson(String moduleId, String lessonId) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere((l) => l.id == lessonId);
      if (lessonIndex != -1) {
        final removedLessonName = _modules[modIndex].lessons[lessonIndex].title;
        _modules[modIndex].lessons.removeAt(lessonIndex);
        
        // Log delete in version history
        _timeline.insert(0, TimelineItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          action: "Deleted lesson '$removedLessonName' from ${_modules[modIndex].title.split(' — ')[0]}",
          author: "Super Admin",
          timeAgo: "Just now",
        ));
        
        notifyListeners();
      }
    }
  }

  void toggleLock(String moduleId, String lessonId) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere((l) => l.id == lessonId);
      if (lessonIndex != -1) {
        final lesson = _modules[modIndex].lessons[lessonIndex];
        final newLockedState = !lesson.isLocked;
        
        _modules[modIndex].lessons[lessonIndex] = lesson.copyWith(isLocked: newLockedState);
        
        // Log locked status update in history
        _timeline.insert(0, TimelineItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          action: "${newLockedState ? 'Locked' : 'Unlocked'} lesson '${lesson.title}'",
          author: "Super Admin",
          timeAgo: "Just now",
        ));

        notifyListeners();
      }
    }
  }

  void renameLesson(String moduleId, String lessonId, String newTitle) {
    final modIndex = _modules.indexWhere((m) => m.id == moduleId);
    if (modIndex != -1) {
      final lessonIndex = _modules[modIndex].lessons.indexWhere((l) => l.id == lessonId);
      if (lessonIndex != -1) {
        final lesson = _modules[modIndex].lessons[lessonIndex];
        _modules[modIndex].lessons[lessonIndex] = lesson.copyWith(title: newTitle);
        
        // Log rename update in version history
        _timeline.insert(0, TimelineItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          action: "Renamed lesson to '$newTitle'",
          author: "Super Admin",
          timeAgo: "Just now",
        ));

        notifyListeners();
      }
    }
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
                  _buildTopBar(context, provider, cardBgColor, primaryTextColor, secondaryTextColor, borderColor),
                  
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
                  hintStyle: GoogleFonts.inter(color: secondaryTextColor, fontSize: 15),
                  prefixIcon: Icon(Icons.search, size: 18, color: secondaryTextColor),
                  filled: true,
                  fillColor: provider.isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],

          IconButton(
            onPressed: provider.toggleDarkMode,
            icon: Icon(
              provider.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: primaryTextColor,
            ),
            tooltip: 'Toggle Theme',
          ),

          IconButton(
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("Syncing curriculum items from live server...", style: GoogleFonts.inter()),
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
                      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    "Dr. Renu Sharma",
                    style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15, color: primaryTextColor),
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
              label: Text("+ Add Module", style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
              hintStyle: GoogleFonts.inter(color: secondaryTextColor, fontSize: 15),
              prefixIcon: Icon(Icons.search, size: 18, color: secondaryTextColor),
              filled: true,
              fillColor: provider.isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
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
                    const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Error loading modules: ${provider.errorMessage}",
                        style: GoogleFonts.inter(color: const Color(0xFF991B1B), fontWeight: FontWeight.w600),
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
                    label: Text("Retry", style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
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
            padding: const EdgeInsets.all(40),
            width: double.infinity,
            decoration: BoxDecoration(
              color: cardBgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Text(
                provider.searchQuery.isNotEmpty
                    ? "No lessons found matching search criteria."
                    : "No modules found for this course. Click '+ Add Module' to create the first module.",
                style: GoogleFonts.inter(color: secondaryTextColor),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: provider.filteredModules.length,
            separatorBuilder: (context, index) => const SizedBox(height: 20),
            itemBuilder: (context, index) {
              final module = provider.filteredModules[index];
              return Container(
                decoration: BoxDecoration(
                  color: cardBgColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                  boxShadow: provider.isDarkMode ? [] : AppColors.softShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Module Header Card Segment
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(
                        color: provider.isDarkMode ? const Color(0xFF2E3B4E) : const Color(0xFFF8FAFC),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(12),
                          topRight: Radius.circular(12),
                        ),
                        border: Border(bottom: BorderSide(color: borderColor)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      module.title,
                                      style: GoogleFonts.inter(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: primaryTextColor,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(20),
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
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(20),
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
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Contextual Add Lesson Button
                                  TextButton.icon(
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (dialogCtx) => ChangeNotifierProvider.value(
                                          value: provider,
                                          child: AddLessonDialog(
                                            courseId: provider.courseId,
                                            initialModuleTitle: module.title,
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.primary),
                                    label: Text(
                                      'Add Lesson',
                                      style: GoogleFonts.inter(
                                        color: AppColors.primary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF4B5563)),
                                    tooltip: 'Edit Module Title',
                                    onPressed: () => _showEditModuleDialog(context, provider.courseId ?? '', module, () => provider.refreshModules()),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                                    tooltip: 'Delete Module',
                                    onPressed: () => _showDeleteModuleDialog(context, provider.courseId ?? '', module, () => provider.refreshModules()),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (module.description.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              module.description,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: secondaryTextColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Lessons inside module list
                    if (module.lessons.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(
                            "No lessons in this module.",
                            style: GoogleFonts.inter(color: secondaryTextColor, fontSize: 15),
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: module.lessons.length,
                        separatorBuilder: (context, index) => Divider(color: dividerColor, height: 1),
                        itemBuilder: (context, lessonIdx) {
                          final lesson = module.lessons[lessonIdx];
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                // Icon Box Container
                                Container(
                                  height: 40,
                                  width: 40,
                                  decoration: BoxDecoration(
                                    color: provider.isDarkMode ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    _getLessonIcon(lesson.type),
                                    color: lesson.type == LessonType.liveClass 
                                        ? const Color(0xFFEF4444) 
                                        : AppColors.primary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 16),

                                // Title & Subtitle Info
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lesson.title,
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: primaryTextColor,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        lesson.durationText,
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          color: secondaryTextColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),

                                // Status Badge
                                _buildStatusBadge(lesson.status),
                                const SizedBox(width: 16),

                                // Unified Actions Bar Row
                                UnifiedLessonActionModal.buildActionButtons(
                                  context: context,
                                  isLocked: lesson.isLocked,
                                  onToggleLock: () {
                                    provider.toggleLock(module.id, lesson.id);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          "Lesson '${lesson.title}' ${!lesson.isLocked ? 'locked' : 'unlocked'}.",
                                          style: GoogleFonts.inter(),
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                        width: 300,
                                      ),
                                    );
                                  },
                                  onView: () {
                                    UnifiedLessonActionModal.showViewModal(
                                      context: context,
                                      title: lesson.title,
                                      type: _getLessonTypeName(lesson.type),
                                      duration: lesson.durationText,
                                      status: lesson.status,
                                      isLocked: lesson.isLocked,
                                      moduleTitle: module.title,
                                      onEditPressed: () {
                                        UnifiedLessonActionModal.showEditModal(
                                          context: context,
                                          currentTitle: lesson.title,
                                          currentType: _getLessonTypeName(lesson.type),
                                          currentStatus: lesson.status,
                                          moduleTitle: module.title,
                                          onSave: (newTitle, newType, newStatus) {
                                            provider.renameLesson(module.id, lesson.id, newTitle);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text("Lesson '$newTitle' updated successfully!", style: GoogleFonts.inter()),
                                                backgroundColor: AppColors.primary,
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                        );
                                      },
                                      onDeletePressed: () {
                                        UnifiedLessonActionModal.showDeleteConfirmation(
                                          context: context,
                                          title: lesson.title,
                                          onConfirmDelete: () {
                                            provider.deleteLesson(module.id, lesson.id);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text("Lesson '${lesson.title}' deleted successfully.", style: GoogleFonts.inter()),
                                                backgroundColor: Colors.redAccent,
                                                behavior: SnackBarBehavior.floating,
                                                width: 320,
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    );
                                  },
                                  onEdit: () {
                                    UnifiedLessonActionModal.showEditModal(
                                      context: context,
                                      currentTitle: lesson.title,
                                      currentType: _getLessonTypeName(lesson.type),
                                      currentStatus: lesson.status,
                                      moduleTitle: module.title,
                                      onSave: (newTitle, newType, newStatus) {
                                        provider.renameLesson(module.id, lesson.id, newTitle);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text("Lesson '$newTitle' updated successfully!", style: GoogleFonts.inter()),
                                            backgroundColor: AppColors.primary,
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      },
                                    );
                                  },
                                  onDelete: () {
                                    UnifiedLessonActionModal.showDeleteConfirmation(
                                      context: context,
                                      title: lesson.title,
                                      onConfirmDelete: () {
                                        provider.deleteLesson(module.id, lesson.id);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text("Lesson '${lesson.title}' deleted successfully.", style: GoogleFonts.inter()),
                                            backgroundColor: Colors.redAccent,
                                            behavior: SnackBarBehavior.floating,
                                            width: 320,
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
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
                "Last updated 2 hours ago by Dr. Anjali Verma",
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: secondaryTextColor,
                  fontStyle: FontStyle.italic,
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
                                child: Container(
                                  width: 2,
                                  color: dividerColor,
                                ),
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
                      SnackBar(content: Text("Routing to Course Editor...", style: GoogleFonts.inter())),
                    );
                  },
                  icon: Icon(Icons.edit, size: 16, color: primaryTextColor),
                  label: Text("Edit Course", style: GoogleFonts.inter(color: primaryTextColor, fontWeight: FontWeight.bold, fontSize: 15)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                      SnackBar(content: Text("Opening Video Library Manager...", style: GoogleFonts.inter())),
                    );
                  },
                  icon: Icon(Icons.video_library_rounded, size: 16, color: primaryTextColor),
                  label: Text("Manage Videos", style: GoogleFonts.inter(color: primaryTextColor, fontWeight: FontWeight.bold, fontSize: 15)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                  icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFFB91C1C)),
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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

  IconData _getLessonIcon(LessonType type) {
    switch (type) {
      case LessonType.video:
        return Icons.play_circle_outline_rounded;
      case LessonType.document:
        return Icons.article_outlined;
      case LessonType.liveClass:
        return Icons.live_tv_rounded;
      case LessonType.quiz:
        return Icons.quiz_outlined;
      case LessonType.assignment:
        return Icons.assignment_outlined;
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
            decoration: BoxDecoration(
              color: fg,
              shape: BoxShape.circle,
            ),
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

  // Preview Info Dialog
  void _showPreviewDialog(BuildContext context, LessonItem lesson, bool isDark) {
    showDialog(
      context: context,
      builder: (context) {
        final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
        final textColor = isDark ? Colors.white : AppColors.textPrimary;
        final secColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

        return AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text("Lesson Preview", style: GoogleFonts.inter(color: textColor, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lesson.title,
                style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18, color: textColor),
              ),
              const SizedBox(height: 8),
              Text(
                "Format: ${lesson.durationText}",
                style: GoogleFonts.inter(color: secColor, fontSize: 15),
              ),
              const SizedBox(height: 16),
              Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_getLessonIcon(lesson.type), size: 40, color: AppColors.primary),
                      const SizedBox(height: 12),
                      Text(
                        "Preview Player Mockup",
                        style: GoogleFonts.inter(color: secColor, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Dismiss", style: GoogleFonts.inter(color: AppColors.primary, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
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
                    content: Text("Course deletion simulation performed successfully!"),
                    backgroundColor: Colors.red,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text("Confirm Delete", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  // Edit title quick dialog
  void _showEditQuickDialog(
    BuildContext context,
    String moduleId,
    LessonItem lesson,
    CourseContentProvider provider,
  ) {
    final titleController = TextEditingController(text: lesson.title);
    
    showDialog(
      context: context,
      builder: (context) {
        final isDark = provider.isDarkMode;
        final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
        final textColor = isDark ? Colors.white : AppColors.textPrimary;
        final border = BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0));
        final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

        return AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text("Edit Lesson Title", style: GoogleFonts.inter(color: textColor, fontWeight: FontWeight.bold, fontSize: 18)),
          content: TextField(
            controller: titleController,
            style: GoogleFonts.inter(color: textColor),
            decoration: InputDecoration(
              filled: true,
              fillColor: fieldBg,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: border,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel", style: GoogleFonts.inter(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                if (titleController.text.trim().isNotEmpty) {
                  provider.renameLesson(
                    moduleId,
                    lesson.id,
                    titleController.text.trim(),
                  );
                  
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Lesson title renamed successfully!", style: GoogleFonts.inter()),
                      backgroundColor: const Color(0xFF10B981),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: Text("Save", style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Edit Module Name', style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18)),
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
              child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                        content: Text('Module updated successfully to "$newName"'),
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
              child: Text('Save Changes', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Delete Module',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18, color: const Color(0xFFEF4444)),
          ),
          content: Text(
            'Are you sure you want to delete "${module.title}"? All associated lessons in this module will be permanently removed.',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);

                try {
                  if (courseId.isNotEmpty) {
                    await CourseApiService().deleteModule(
                      courseId: courseId,
                      moduleId: module.id,
                    );
                  }
                  await _fetchModules(courseId);
                  onRefresh();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Module "${module.title}" deleted successfully.'),
                        backgroundColor: const Color(0xFFEF4444),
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
              child: Text('Delete', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showAddModuleDialog(BuildContext context, CourseContentProvider provider) {
    final nameController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                '+ Add New Module',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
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
                  onPressed: isLoading ? null : () => Navigator.pop(dialogContext),
                  child: Text('Cancel', style: GoogleFonts.inter(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: isLoading
                      ? null
                      : () async {
                          final moduleName = nameController.text.trim();
                          if (moduleName.isEmpty) return;

                          setDialogState(() => isLoading = true);

                          final targetCourseId = provider.courseId ?? widget.courseId;

                          try {
                            if (targetCourseId != null && targetCourseId.isNotEmpty) {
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
                                  content: Text('Module "$moduleName" created successfully!'),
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
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text('Create Module', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

