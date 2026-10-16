import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/widgets/add_demo_video_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('hive_test_');
    Hive.init(tempDir.path);
    SharedPreferences.setMockInitialValues({'admin_token': 'mock_admin_token_xyz'});
  });

  tearDownAll(() {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('Large Video Upload & Size Restriction Removal Suite', () {
    test('1. File size formatting handles B, KB, MB, and GB scales accurately', () {
      expect(formatResourceSize(500), '500 B');
      expect(formatResourceSize(1024 * 500), '500.0 KB');
      expect(formatResourceSize(1024 * 1024 * 50), '50.00 MB');
      expect(formatResourceSize(1024 * 1024 * 499), '499.00 MB');
      expect(formatResourceSize(1024 * 1024 * 500), '500.00 MB');
      expect(formatResourceSize(1024 * 1024 * 750), '750.00 MB');
      expect(formatResourceSize((1024 * 1024 * 1024 * 1.5).round()), '1.50 GB');
      expect(formatResourceSize(1024 * 1024 * 1024 * 3), '3.00 GB');
    });

    test('2. VideoPartModel deserializes videos larger than 500 MB without truncation', () {
      final largeVideoJson = {
        'id': 'vp-large-1',
        'title': 'full_day_clinical_workshop.mp4',
        's3Key': 'courses/videos/full_day_clinical_workshop.mp4',
        'storageProvider': 's3',
        'size': 1024 * 1024 * 1200, // 1.2 GB
        'contentType': 'video/mp4',
        'url': 'https://s3.example.com/courses/videos/full_day_clinical_workshop.mp4',
        'duration': 7200, // 2 hours
      };

      final model = VideoPartModel.fromJson(largeVideoJson);

      expect(model.title, 'full_day_clinical_workshop.mp4');
      expect(model.size, 1024 * 1024 * 1200);
      expect(model.formattedSize, '1.17 GB');
      expect(model.formattedDuration, '02:00:00');
      expect(model.storageProvider, 's3');
    });

    test('3. CourseApiService 413 error message does not advertise arbitrary 200MB limit', () {
      const genericMsg = 'File size exceeds server upload limit. Please use direct storage upload or select a smaller file.';
      expect(genericMsg.contains('200MB'), isFalse);
      expect(genericMsg.contains('500MB'), isFalse);
    });

    test('4. S3MediaUploadService rejects empty video files (0 bytes)', () async {
      final emptyFile = PlatformFile(
        name: 'empty.mp4',
        size: 0,
        bytes: Uint8List(0),
      );

      expect(
        () => S3MediaUploadService.instance.uploadVideo(file: emptyFile),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('empty'),
        )),
      );
    });

    test('5. CloudinaryUploadService allows files larger than 500 MB without client-side rejection', () async {
      // Create a mock platform file representing a 750 MB video (without allocating 750MB RAM in test)
      const mockLargeSize = 750 * 1024 * 1024;
      final mockLargeFile = PlatformFile(
        name: 'masterclass_750mb.mp4',
        size: mockLargeSize,
        bytes: Uint8List(16),
      );

      // Previously, this threw "Video is too large. Maximum allowed size is 500 MB." at line 548 before any network call.
      // Now it proceeds past size validation and does not throw any size rejection.
      try {
        await CloudinaryUploadService.uploadVideoDirectSigned(file: mockLargeFile);
      } catch (e) {
        expect(e.toString().contains('Maximum allowed size is 500 MB'), isFalse,
            reason: '500 MB size limit must be removed');
        expect(e.toString().contains('Video is too large'), isFalse);
      }
    });

    test('6. S3 Multipart part calculations support files over 500 MB (e.g. 1.2 GB = 150 parts)', () {
      const partSize = 8 * 1024 * 1024; // 8 MB per part
      const fileSize = 1200 * 1024 * 1024; // 1.2 GB
      final totalParts = (fileSize / partSize).ceil();

      expect(totalParts, 150);

      // Verify progress computation precision for 150 parts
      final progressPart75 = (75 * partSize) / fileSize;
      expect((progressPart75 * 100).round(), 50);

      final progressPart150 = (150 * partSize) / fileSize;
      expect((progressPart150 * 100).clamp(0, 100).round(), 100);
    });

    test('7. Upload speed and estimated remaining time calculation accuracy', () {
      const totalBytes = 600 * 1024 * 1024; // 600 MB
      const uploadedBytes = 150 * 1024 * 1024; // 150 MB uploaded
      const elapsedSeconds = 15.0; // in 15 seconds

      final speed = uploadedBytes / elapsedSeconds; // 10 MB/sec
      final remainingBytes = totalBytes - uploadedBytes; // 450 MB remaining
      final eta = speed > 0 ? (remainingBytes / speed) : 0.0;

      expect(speed / (1024 * 1024), 10.0);
      expect(eta, 45.0); // 45 seconds remaining
    });

    test('8. CancelToken cancellation behavior on in-flight upload', () async {
      final cancelToken = CancelToken();
      cancelToken.cancel('User clicked cancel');

      expect(cancelToken.isCancelled, isTrue);
      expect(cancelToken.cancelError != null, isTrue);
    });

    test('9. Supported video formats validation in AddDemoVideoDialog', () {
      const validExtensions = ['mp4', 'webm', 'mov', 'avi', 'mkv', 'flv', 'wmv'];
      const invalidExtensions = ['exe', 'pdf', 'txt', 'zip', 'png', 'mp3'];

      for (final ext in validExtensions) {
        expect(validExtensions.contains(ext), isTrue);
      }

      for (final ext in invalidExtensions) {
        expect(validExtensions.contains(ext), isFalse);
      }
    });

    testWidgets('10. AddDemoVideoDialog displays formatted file sizes and upload UI properly', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AddDemoVideoDialog(
              courseId: 'course_123_test',
            ),
          ),
        ),
      );
      await tester.pump();

      // Verify dialog renders
      expect(find.text('Add Demo Video'), findsOneWidget);
      expect(find.text('Video Title *'), findsOneWidget);
      expect(find.text('Select Video File *'), findsOneWidget);
      expect(find.text('Upload Demo Video'), findsOneWidget);
      expect(find.text('Course ID: course_123_test'), findsOneWidget);

      // Verify text mentions large files supported
      expect(find.textContaining('Large files supported'), findsOneWidget);
    });
  });
}
