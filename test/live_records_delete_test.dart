import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/admin/screens/live_records/live_records_screen.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/live_record_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ApiConstants.resetBaseUrl();
  });

  group('Live Records Delete API Endpoint & Model Verification', () {
    test('1. ApiConstants produces correct DELETE endpoint for recording ID', () {
      final endpoint = ApiConstants.recordingById('rec_98765');
      expect(endpoint, contains('/recordings/rec_98765'));
      expect(endpoint, equals('${ApiConstants.baseUrl}/recordings/rec_98765'));
    });

    test('2. LiveRecordModel resolves record ID correctly from MongoDB _id or id', () {
      final model1 = LiveRecordModel.fromJson({
        '_id': 'rec_abc_123',
        'courseName': 'Materia Medica',
        'moduleName': 'Module 1',
        'lessonTitle': 'Arnica Montana',
      });
      expect(model1.id, equals('rec_abc_123'));

      final model2 = LiveRecordModel.fromJson({
        'id': 'rec_def_456',
        'courseName': 'Organon',
        'moduleName': 'Module 2',
        'lessonTitle': 'Aphorism 1',
      });
      expect(model2.id, equals('rec_def_456'));
    });
  });

  group('Live Records Card Delete Button UI & Confirmation Tests', () {
    final sampleRecord = LiveRecordModel(
      id: 'rec_test_001',
      courseId: 'course_1',
      courseTitle: 'Homeopathy Fundamentals',
      moduleId: 'mod_1',
      moduleName: 'Introduction to Repertory',
      lessonId: 'les_1',
      lessonTitle: 'Lesson 1: Repertory Basics',
      liveClassUrl: 'https://meet.google.com/abc-defg-hij',
      status: 'pending',
      createdAt: DateTime(2026, 10, 14),
    );

    testWidgets('3. Renders Delete button next to Start Recording button with trash icon', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'homeopathy_live_records_local_cache_v1': jsonEncode([sampleRecord.toJson()]),
      });

      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveRecordsScreen(),
          ),
        ),
      );

      // Let initial async fetch complete
      await tester.pumpAndSettle();

      // Verify Start Recording button is present
      final startRecordingFinder = find.widgetWithText(ElevatedButton, 'Start Recording');
      expect(startRecordingFinder, findsOneWidget);

      // Verify Delete button is present immediately next to Start Recording
      final deleteButtonFinder = find.widgetWithText(OutlinedButton, 'Delete');
      expect(deleteButtonFinder, findsOneWidget);

      // Verify trash icon exists on the Delete button
      final trashIconFinder = find.descendant(
        of: deleteButtonFinder,
        matching: find.byIcon(Icons.delete_outline_rounded),
      );
      expect(trashIconFinder, findsOneWidget);
    });

    testWidgets('4. Clicking Delete shows confirmation dialog identifying the record', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'homeopathy_live_records_local_cache_v1': jsonEncode([sampleRecord.toJson()]),
      });

      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveRecordsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final deleteButtonFinder = find.widgetWithText(OutlinedButton, 'Delete');
      await tester.tap(deleteButtonFinder);
      await tester.pumpAndSettle();

      // Confirmation dialog should be displayed with lesson title
      expect(find.text('Delete Recording'), findsOneWidget);
      expect(
        find.text('Are you sure you want to delete this live record for "Lesson 1: Repertory Basics"?'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Delete'), findsOneWidget);

      // Clicking Cancel dismisses dialog without deleting
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      // Dialog is gone, and the card is still present
      expect(find.text('Delete Recording'), findsNothing);
      expect(find.text('Lesson 1: Repertory Basics'), findsOneWidget);
    });
  });
}
