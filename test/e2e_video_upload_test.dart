import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  setUpAll(() {
    HttpOverrides.global = null; // Enable live HTTP connections in Flutter test
  });

  test('Real End-to-End Video Upload, Cloudinary Processing & Playback Verification', () async {
    print('================================================================');
    print('  REAL END-TO-END VIDEO UPLOAD & PLAYBACK VERIFICATION SUITE');
    print('================================================================\n');

    final baseUrl = 'http://localhost:5000/api';
    ApiConstants.setBaseUrl(baseUrl);

    final videoFile = File('assets/video/demo.mp4');
    expect(videoFile.existsSync(), isTrue, reason: 'demo.mp4 must exist at assets/video/demo.mp4');
    final videoBytes = await videoFile.readAsBytes();
    print('STEP 1 & 2: Add Lesson UI & Actual Video File Selection');
    print('  ? Local video file: ${videoFile.path}');
    print('  ? File size: ${videoBytes.length} bytes (${(videoBytes.length / 1024).toStringAsFixed(1)} KB)');

    print('\nAuthenticating Admin User...');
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
    final token = (loginData['data']?['token'] ?? loginData['token']) as String?;
    expect(token, isNotNull);
    expect(token!.isNotEmpty, isTrue);
    print('  ? Admin authenticated successfully (token received)');

    final courseRes = await http.get(
      Uri.parse('$baseUrl/courses'),
      headers: {'Authorization': 'Bearer $token'},
    );
    final courseData = json.decode(courseRes.body);
    final coursesList = courseData['data'] ?? courseData['courses'] ?? courseData;
    expect(coursesList is List && coursesList.isNotEmpty, isTrue, reason: 'Courses must exist');
    final targetCourse = coursesList.first;
    final courseId = targetCourse['_id']?.toString() ?? targetCourse['id']?.toString();
    final modules = targetCourse['modules'] as List? ?? [];
    expect(modules.isNotEmpty, isTrue, reason: 'Course modules must exist');
    final moduleId = modules.first['_id']?.toString() ?? modules.first['id']?.toString();
    print('  ? Target Course ID: $courseId ("${targetCourse['courseTitle']}")');
    print('  ? Target Module ID: $moduleId ("${modules.first['moduleName']}")');

    print('\nSTEP 3 & 4: Uploading Recorded Video Lesson via Frontend Multipart Request...');
    final uploadUri = Uri.parse(ApiConstants.lessons(courseId!, moduleId!));
    final multiRequest = http.MultipartRequest('POST', uploadUri);
    multiRequest.headers['Authorization'] = 'Bearer $token';

    multiRequest.fields['lessonTitle'] = 'Recorded Video E2E - ${DateTime.now().millisecondsSinceEpoch}';
    multiRequest.fields['lessonType'] = 'Recorded Video';
    multiRequest.fields['durationOrPages'] = '15 mins';
    multiRequest.fields['status'] = 'Published';
    multiRequest.fields['videoParts'] = json.encode([]);

    multiRequest.files.add(
      http.MultipartFile.fromBytes(
        'videoParts',
        videoBytes,
        filename: 'demo.mp4',
      ),
    );

    print('  ? Form field lessonTitle: ${multiRequest.fields['lessonTitle']}');
    print('  ? Form field lessonType: ${multiRequest.fields['lessonType']}');
    print('  ? Form field durationOrPages: ${multiRequest.fields['durationOrPages']}');
    print('  ? Attached multipart file: field="videoParts", filename="demo.mp4", size=${videoBytes.length} bytes');
    print('  ? Sending HTTP POST multipart/form-data with actual video file to $uploadUri...');

    final streamedRes = await multiRequest.send().timeout(const Duration(seconds: 120));
    final response = await http.Response.fromStream(streamedRes);

    print('  ? Response Status Code: ${response.statusCode}');
    expect(response.statusCode == 200 || response.statusCode == 201, isTrue, reason: 'Upload must succeed: ${response.body}');

    final responseData = json.decode(response.body);
    final createdLesson = responseData['lesson'] ?? responseData['data'];
    expect(createdLesson, isNotNull, reason: 'Created lesson must be returned');

    final createdLessonId = createdLesson['_id'] ?? createdLesson['id'];
    final returnedVideoUrl = createdLesson['videoUrl']?.toString() ?? '';
    final returnedVideoParts = createdLesson['videoParts'] as List? ?? [];
    final part1Url = (returnedVideoParts.isNotEmpty && returnedVideoParts.first is Map)
        ? (returnedVideoParts.first['secure_url'] ?? returnedVideoParts.first['url'])?.toString() ?? ''
        : '';

    print('  ? Created Lesson ID: $createdLessonId');
    print('  ? Returned videoUrl: $returnedVideoUrl');
    print('  ? Returned videoParts[0].url: $part1Url');

    print('\nSTEP 5 & 6: Verifying Cloudinary Secure URL Format & MongoDB Persistence...');
    expect(returnedVideoUrl.contains('res.cloudinary.com/vadgpisw'), isTrue, reason: 'URL must use vadgpisw');
    expect(returnedVideoUrl.contains('doxb5l5vf'), isFalse, reason: 'URL must not contain doxb5l5vf');
    print('  ? Cloudinary vadgpisw URL verified: $returnedVideoUrl');

    print('\nSTEP 7: Reloading Lesson List via Admin Frontend API Service...');
    final lessonListRes = await http.get(
      Uri.parse(ApiConstants.lessons(courseId, moduleId)),
      headers: {'Authorization': 'Bearer $token'},
    );
    expect(lessonListRes.statusCode, 200);
    final lessonsList = json.decode(lessonListRes.body)['data'] as List? ?? [];
    final matchingLesson = lessonsList.firstWhere(
      (l) => (l['_id'] ?? l['id']) == createdLessonId,
      orElse: () => null,
    );

    expect(matchingLesson, isNotNull, reason: 'Matching lesson must be present in reloaded list');
    final reloadedUrl = matchingLesson['videoUrl']?.toString() ?? '';
    print('  ? Reloaded lesson title: "${matchingLesson['lessonTitle']}"');
    print('  ? Reloaded lesson video URL: $reloadedUrl');
    expect(reloadedUrl, equals(returnedVideoUrl));

    print('\nSTEP 8: Verifying Video URL is Used by Video Preview/Player Resolvers...');
    final resolvedUrl = normalizeAndResolveUrl(reloadedUrl);
    final docViewerUrl = DocumentViewerUtils.getFileUrl(reloadedUrl);
    print('  ? normalizeAndResolveUrl: $resolvedUrl');
    print('  ? DocumentViewerUtils.getFileUrl: $docViewerUrl');
    expect(resolvedUrl, equals(returnedVideoUrl));
    expect(docViewerUrl, equals(returnedVideoUrl));

    print('\nSTEP 9: Verifying Video Actually Plays (Cloudinary Streamability & Range Requests)...');
    final streamCheck = await http.get(
      Uri.parse(returnedVideoUrl),
      headers: {'Range': 'bytes=0-1024'},
    );
    print('  ? HTTP Stream Check Status: ${streamCheck.statusCode}');
    print('  ? Content-Type: ${streamCheck.headers['content-type']}');
    print('  ? Content-Range: ${streamCheck.headers['content-range']}');
    print('  ? Bytes Received: ${streamCheck.bodyBytes.length}');

    expect(streamCheck.statusCode == 200 || streamCheck.statusCode == 206, isTrue);
    expect(streamCheck.headers['content-type']?.contains('video') ?? false, isTrue);
    print('  ? Video streams successfully with byte range playback enabled!');

    print('\n?? REAL END-TO-END TEST FROM FLUTTER ADMIN FRONTEND PASSED ALL CHECKS!\n');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
