import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({'auth_token': 'test_token'});
    final tempDir = await Directory.systemTemp.createTemp('hive_test');
    Hive.init(tempDir.path);
    await Hive.openBox('auth_box');
  });

  test('E2E Real Image Upload, Cloudinary URL Extraction, Model Parsing & UI Display Verification', () async {
    print('================================================================');
    print('  REAL END-TO-END IMAGE UPLOAD, CLOUDINARY & UI VERIFICATION');
    print('================================================================\n');

    final baseUrl = 'http://localhost:5000/api';
    ApiConstants.setBaseUrl(baseUrl);

    // STEP 1: Select a real JPG/PNG image
    final imageFile = File('assets/images/WCA_LOGO.jpg');
    expect(imageFile.existsSync(), isTrue, reason: 'WCA_LOGO.jpg must exist in assets/images');
    final imageBytes = await imageFile.readAsBytes();
    print('STEP 1: Real JPG/PNG Image Selected:');
    print('  - Path: ${imageFile.path}');
    print('  - Size: ${imageBytes.length} bytes (${(imageBytes.length / 1024).toStringAsFixed(1)} KB)');
    expect(imageBytes.isNotEmpty, isTrue);

    // STEP 2 & 3: Upload via CloudinaryUploadService (verifying actual file bytes in multipart request)
    print('\nSTEP 2 & 3: Uploading via CloudinaryUploadService with actual image file bytes...');
    final platformFile = PlatformFile(
      name: 'WCA_LOGO.jpg',
      size: imageBytes.length,
      bytes: imageBytes,
      path: imageFile.path,
    );

    final asset = await CloudinaryUploadService.uploadFile(
      file: platformFile,
      folder: 'homeopathy/courses/banners',
      resourceTypeOverride: 'image',
    );

    print('  - Cloudinary Asset URL: ${asset.url}');
    print('  - Cloudinary Secure URL: ${asset.secureUrl}');
    print('  - Public ID: ${asset.publicId}');
    print('  - Resource Type: ${asset.resourceType}');

    // STEP 4: Confirm frontend receives real Cloudinary URL from API
    print('\nSTEP 4: Verifying Real Cloudinary URL returned by backend:');
    expect(asset.secureUrl.isNotEmpty, isTrue);
    expect(asset.secureUrl.startsWith('https://res.cloudinary.com'), isTrue,
        reason: 'URL must be a real HTTPS Cloudinary URL');
    expect(asset.secureUrl.contains('vadgpisw'), isTrue,
        reason: 'Cloudinary URL must contain the correct cloud name vadgpisw');
    print('  ? Valid Cloudinary Secure URL received: ${asset.secureUrl}');

    // STEP 5: Confirm image URL is stored in the correct model/state & persisted to DB
    print('\nSTEP 5: Creating / Updating Course with real Cloudinary banner URL...');
    // Authenticate Admin
    final loginRes = await http.post(
      Uri.parse('$baseUrl/admin/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'email': 'admin@whitecodeacademy.com',
        'password': 'WhiteCode@Admin2026',
      }),
    );
    expect(loginRes.statusCode, 200, reason: 'Admin login must succeed');
    final loginData = json.decode(loginRes.body);
    final token = (loginData['data']?['token'] ?? loginData['token']) as String;
    expect(token.isNotEmpty, isTrue);

    SharedPreferences.setMockInitialValues({
      'token': token,
      'admin_token': token,
      'auth_token': token,
    });

    final courseService = CourseApiService();
    final newCourseTitle = 'Image E2E Test Course - ${DateTime.now().millisecondsSinceEpoch}';
    final createdCourse = await courseService.createCourse(
      courseTitle: newCourseTitle,
      instructor: 'Dr. Hahnemann',
      category: 'Materia Medica',
      price: 1999,
      duration: '6 Months',
      status: 'Published',
      description: 'E2E test course for banner image verification',
      courseBanner: asset.secureUrl,
    );

    print('  - Created Course ID: ${createdCourse.id}');
    print('  - Created Course Title: ${createdCourse.title}');
    print('  - CourseModel.courseBanner: ${createdCourse.courseBanner}');
    print('  - CourseModel.bannerUrl: ${createdCourse.bannerUrl}');
    print('  - CourseModel.thumbnail: ${createdCourse.thumbnail}');

    expect(createdCourse.courseBanner, equals(asset.secureUrl));
    expect(createdCourse.bannerUrl, equals(asset.secureUrl));
    expect(createdCourse.thumbnail, equals(asset.secureUrl));
    print('  ? Image URL correctly stored in CourseModel');

    // STEP 6: Confirm image preview URL resolves cleanly
    print('\nSTEP 6: Testing Image Preview URL resolution:');
    final resolvedPreview = DocumentViewerUtils.resolveUrl(createdCourse.courseBanner!);
    print('  - DocumentViewerUtils.resolveUrl: $resolvedPreview');
    expect(resolvedPreview, equals(asset.secureUrl));
    print('  ? Image preview URL matches the Cloudinary URL exactly without corruption');

    // STEP 7: Confirm image still displays after page refresh / reloading the course from backend
    print('\nSTEP 7: Reloading course from Backend API (Simulating Refresh):');
    final reloadedCourse = await courseService.getCourseById(createdCourse.id);
    print('  - Reloaded Course ID: ${reloadedCourse.id}');
    print('  - Reloaded Course Banner: ${reloadedCourse.courseBanner}');
    print('  - Reloaded Banner URL: ${reloadedCourse.bannerUrl}');
    print('  - Reloaded Thumbnail: ${reloadedCourse.thumbnail}');

    expect(reloadedCourse.courseBanner, equals(asset.secureUrl));
    expect(reloadedCourse.bannerUrl, equals(asset.secureUrl));
    expect(reloadedCourse.thumbnail, equals(asset.secureUrl));
    print('  ? Banner image persisted in MongoDB and restored faithfully on course reload!');

    // Cleanup the test course
    try {
      await courseService.deleteCourse(createdCourse.id);
      print('\nCleanup: Test course ${createdCourse.id} deleted successfully.');
    } catch (_) {}

    print('\n================================================================');
    print('  ALL 7 E2E IMAGE UPLOAD & DISPLAY VERIFICATION CHECKS PASSED!');
    print('================================================================\n');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
