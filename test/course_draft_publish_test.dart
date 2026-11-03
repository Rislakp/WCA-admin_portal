import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/providers/course_provider.dart';
import 'package:homeopathy/services/course_api_service.dart';

class MockCourseApiService extends CourseApiService {
  CourseModel? lastUpdatedCourse;
  String? lastUpdatedStatus;

  @override
  Future<CourseModel> togglePublishStatus(CourseModel course) async {
    final isPublished = course.status.trim().toLowerCase() == 'published';
    final nextStatus = isPublished ? 'Draft' : 'Published';
    lastUpdatedStatus = nextStatus;
    lastUpdatedCourse = course.copyWith(status: nextStatus);
    return lastUpdatedCourse!;
  }
}

void main() {
  group('CourseModel Draft / Publish Status Tests', () {
    test('isPublished returns true for "Published" (case-insensitive)', () {
      const coursePublishedUpper = CourseModel(
        id: 'c1',
        title: 'Course 1',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'Published',
        description: 'Test course',
        image: 'menu_book',
      );
      expect(coursePublishedUpper.isPublished, isTrue);

      const coursePublishedLower = CourseModel(
        id: 'c2',
        title: 'Course 2',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'published',
        description: 'Test course',
        image: 'menu_book',
      );
      expect(coursePublishedLower.isPublished, isTrue);
    });

    test('isPublished returns false for "Draft" and "Archived"', () {
      const courseDraft = CourseModel(
        id: 'c3',
        title: 'Course 3',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'Draft',
        description: 'Draft course',
        image: 'menu_book',
      );
      expect(courseDraft.isPublished, isFalse);

      const courseDraftLower = CourseModel(
        id: 'c4',
        title: 'Course 4',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'draft',
        description: 'Draft course',
        image: 'menu_book',
      );
      expect(courseDraftLower.isPublished, isFalse);

      const courseArchived = CourseModel(
        id: 'c5',
        title: 'Course 5',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'Archived',
        description: 'Archived course',
        image: 'menu_book',
      );
      expect(courseArchived.isPublished, isFalse);
    });

    test('copyWith updates status correctly', () {
      const course = CourseModel(
        id: 'c1',
        title: 'Course 1',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'Draft',
        description: 'Test',
        image: 'menu_book',
      );
      expect(course.status, 'Draft');

      final publishedCourse = course.copyWith(status: 'Published');
      expect(publishedCourse.status, 'Published');
      expect(publishedCourse.isPublished, isTrue);

      final draftAgain = publishedCourse.copyWith(status: 'Draft');
      expect(draftAgain.status, 'Draft');
      expect(draftAgain.isPublished, isFalse);
    });
  });

  group('CourseApiService status toggle tests', () {
    test('togglePublishStatus toggles between Published and Draft', () async {
      final mockApi = MockCourseApiService();
      const coursePublished = CourseModel(
        id: 'c1',
        title: 'Course 1',
        instructor: 'Dr. Smith',
        price: 100,
        students: 10,
        status: 'Published',
        description: 'Test',
        image: 'menu_book',
      );

      final toggledToDraft = await mockApi.togglePublishStatus(coursePublished);
      expect(toggledToDraft.status, 'Draft');
      expect(toggledToDraft.isPublished, isFalse);

      final toggledToPub = await mockApi.togglePublishStatus(toggledToDraft);
      expect(toggledToPub.status, 'Published');
      expect(toggledToPub.isPublished, isTrue);
    });
  });
}

