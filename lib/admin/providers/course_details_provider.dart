import 'package:flutter/material.dart';
import 'package:homeopathy/admin/models/course_details_model.dart';
import 'package:homeopathy/admin/screens/activity_history/models/activity_log_model.dart';
import 'package:homeopathy/admin/screens/activity_history/service/activity_history_service.dart';

class CourseDetailsProvider extends ChangeNotifier {
  bool _isLoading = false;
  Course? _courseData;
  List<VersionHistory> _versionHistory = [];

  bool get isLoading => _isLoading;
  Course? get courseData => _courseData;
  List<VersionHistory> get versionHistory => _versionHistory;

  // FETCH COURSE DETAILS
  Future<void> fetchCourseDetails(String courseId) async {
    _isLoading = true;
    notifyListeners();

    try {
      await Future.delayed(const Duration(milliseconds: 600));

      final modules = [
        const Module(
          id: 'MOD-01',
          title: 'Module 1 - Introduction to Homeopathy Principles',
          lessons: [
            Lesson(
              id: 'LES-101',
              title: 'Welcome & Course Overview',
              subtitle: 'Video • 12 mins',
              type: LessonType.video,
              status: 'Published',
              isLocked: false,
            ),
            Lesson(
              id: 'LES-102',
              title: 'History of Dr. Samuel Hahnemann',
              subtitle: 'PDF Document • 4.5 MB',
              type: LessonType.pdf,
              status: 'Published',
              isLocked: false,
            ),
            Lesson(
              id: 'LES-103',
              title: 'Live Q&A: Foundational Concepts',
              subtitle: 'Live Session • Aug 15, 2:00 PM',
              type: LessonType.live,
              status: 'Draft',
              isLocked: true,
            ),
          ],
        ),
        const Module(
          id: 'MOD-02',
          title: 'Module 2 - The Law of Similars & Vital Force',
          lessons: [
            Lesson(
              id: 'LES-201',
              title: 'Understanding the Law of Similars',
              subtitle: 'Video • 35 mins',
              type: LessonType.video,
              status: 'Published',
              isLocked: false,
            ),
            Lesson(
              id: 'LES-202',
              title: 'Vital Force Concept Deep-dive',
              subtitle: 'Video • 42 mins',
              type: LessonType.video,
              status: 'Published',
              isLocked: false,
            ),
            Lesson(
              id: 'LES-203',
              title: 'Self-Assessment: Principles Test',
              subtitle: 'PDF Document • 1.2 MB',
              type: LessonType.pdf,
              status: 'Published',
              isLocked: false,
            ),
          ],
        ),
      ];

      _courseData = Course(
        id: '64e5c7a912ab34cd56ef7890',
        courseId: courseId.isNotEmpty ? courseId : 'CRS-000412',
        title: 'Classical Homeopathy Foundations',
        description:
            'Master the fundamental laws, concepts of Vital Force, Potentization, and chronic disease theory in classical homeopathic medicine. Designed for advanced clinical practice.',
        instructorName: 'Dr. Renu Sharma',
        instructorAvatar: 'DR',
        duration: '32 Hours',
        students: 425,
        price: 2499.00,
        status: 'Published',
        isBestseller: true,
        category: 'Materia Medica',
        modules: modules,
      );

      try {
        final auditPage = await ActivityHistoryService().fetchHistory(
          tab: HistoryTab.admin,
          type: 'course',
          search: courseId,
          limit: 20,
        );
        _versionHistory = auditPage.items.map((entry) {
          final ts = entry.formattedDateIST.trim().isNotEmpty
              ? entry.formattedDateIST.trim()
              : entry.formattedISTDateTime;
          return VersionHistory(
            id: entry.id,
            action: entry.description.trim().isNotEmpty
                ? entry.description.trim()
                : entry.title,
            author: entry.actorName.trim().isNotEmpty
                ? entry.actorName.trim()
                : 'Admin',
            timestamp: ts,
          );
        }).toList();
      } catch (_) {
        _versionHistory = [];
      }
    } catch (e) {
      debugPrint('Error fetching course details: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // DELETE COURSE
  Future<bool> deleteCourse(String courseId) async {
    _isLoading = true;
    notifyListeners();

    try {
      await Future.delayed(const Duration(seconds: 1));
      _courseData = null;
      _versionHistory.clear();
      return true;
    } catch (e) {
      debugPrint('Error deleting course $courseId: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // UPDATE COURSE STATUS
  Future<void> updateCourseStatus(String courseId, String status) async {
    if (_courseData == null || _courseData!.courseId != courseId) return;

    _isLoading = true;
    notifyListeners();

    try {
      await Future.delayed(const Duration(milliseconds: 400));
      _courseData = _courseData!.copyWith(status: status);
    } catch (e) {
      debugPrint('Error updating status: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ADD LESSON
  Future<void> addLesson(String moduleId, Lesson lesson) async {
    if (_courseData == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      await Future.delayed(const Duration(milliseconds: 300));

      final updatedModules = _courseData!.modules.map((module) {
        if (module.id == moduleId) {
          final updatedLessons = List<Lesson>.from(module.lessons)..add(lesson);
          return module.copyWith(lessons: updatedLessons);
        }
        return module;
      }).toList();

      _courseData = _courseData!.copyWith(modules: updatedModules);
    } catch (e) {
      debugPrint('Error adding lesson: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // DELETE LESSON
  Future<void> deleteLesson(String moduleId, String lessonId) async {
    if (_courseData == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      await Future.delayed(const Duration(milliseconds: 300));

      final targetModuleId = moduleId.trim();
      final targetLessonId = lessonId.trim();

      final updatedModules = _courseData!.modules.map((module) {
        final normModuleId = module.id.trim();
        if (normModuleId == targetModuleId ||
            normModuleId.isEmpty ||
            targetModuleId.isEmpty) {
          final updatedLessons = List<Lesson>.from(module.lessons)
            ..removeWhere(
              (l) =>
                  l.id.trim() == targetLessonId ||
                  l.id.trim().contains(targetLessonId) ||
                  targetLessonId.contains(l.id.trim()),
            );
          return module.copyWith(lessons: updatedLessons);
        }
        return module;
      }).toList();

      _courseData = _courseData!.copyWith(modules: updatedModules);
    } catch (e) {
      debugPrint('Error deleting lesson: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
