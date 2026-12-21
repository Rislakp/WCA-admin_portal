import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/admin/screens/courses/admin_course_management_screen.dart';
import 'package:homeopathy/admin/screens/courses/course_details_screen.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/admin/screens/courses/widgets/course_card.dart'
    as admin_course_card;
import 'package:homeopathy/admin/screens/courses/widgets/course_grid.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/widgets/course_card.dart' as shared_course_card;

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : (crc >>> 1);
    }
  }
  return crc ^ 0xFFFFFFFF;
}

List<int> _pngChunk(String type, List<int> data) {
  final typeBytes = ascii.encode(type);
  final len = ByteData(4)..setUint32(0, data.length);
  final crcVal = _crc32([...typeBytes, ...data]);
  final crcBytes = ByteData(4)..setUint32(0, crcVal);
  return [
    ...len.buffer.asUint8List(),
    ...typeBytes,
    ...data,
    ...crcBytes.buffer.asUint8List(),
  ];
}

List<int> _buildSolidPng(int width, int height) {
  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 2) // RGB
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);

  final rowBytes = width * 3 + 1;
  final raw = Uint8List(height * rowBytes);
  for (var y = 0; y < height; y++) {
    raw[y * rowBytes] = 0; // filter type 0
    for (var x = 0; x < width; x++) {
      final idx = y * rowBytes + 1 + x * 3;
      raw[idx] = 0x5F;
      raw[idx + 1] = 0x05;
      raw[idx + 2] = 0x15;
    }
  }

  return [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ..._pngChunk('IHDR', ihdr.buffer.asUint8List()),
    ..._pngChunk('IDAT', zlib.encode(raw)),
    ..._pngChunk('IEND', const <int>[]),
  ];
}

final List<int> _square100x100Png = _buildSolidPng(100, 100);
final List<int> _poster90x120Png = _buildSolidPng(90, 120);
final List<int> _wide160x90Png = _buildSolidPng(160, 90);

class _RoutedMockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    if (url.host != 'media.example.test' || url.path.contains('missing')) {
      return _MockHttpClientRequest(statusCode: 404, bodyBytes: const <int>[]);
    }
    final bytes = url.path.contains('square')
        ? _square100x100Png
        : (url.path.contains('poster') ? _poster90x120Png : _wide160x90Png);
    return _MockHttpClientRequest(statusCode: 200, bodyBytes: bytes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  final int statusCode;
  final List<int> bodyBytes;

  _MockHttpClientRequest({required this.statusCode, required this.bodyBytes});

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  Future<HttpClientResponse> close() async {
    return _MockHttpClientResponse(statusCode: statusCode, bodyBytes: bodyBytes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> bodyBytes;

  _MockHttpClientResponse({required this.statusCode, required this.bodyBytes});

  @override
  int get contentLength => bodyBytes.length;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Not Found';

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final chunks = bodyBytes.isEmpty ? const <List<int>>[] : <List<int>>[bodyBytes];
    return Stream<List<int>>.fromIterable(chunks).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _NoopCourseProvider extends CourseProvider {
  _NoopCourseProvider({List<CourseModel>? seededCourses})
    : _seededCourses = seededCourses ?? const <CourseModel>[];

  final List<CourseModel> _seededCourses;

  @override
  List<CourseModel> get courses => _seededCourses;

  @override
  Future<void> fetchCourses({
    bool forceRefresh = false,
    int? page,
    int? limit,
    bool? showAll,
  }) async {}

  @override
  Future<void> loadCourses({bool forceRefresh = false}) async {}

  @override
  Future<void> refreshEnrollmentCounts({bool forceRefresh = false}) async {}

  @override
  int? getKnownEnrollmentCount(String courseId) => 12;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    GoogleFonts.config.httpClient = MockClient(
      (_) => Completer<http.Response>().future,
    );
    tempDir = await Directory.systemTemp.createTemp('course_banner_media_');
    Hive.init(tempDir.path);
    await Hive.openBox('authBox');
  });

  tearDownAll(() async {
    GoogleFonts.config.httpClient = null;
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  const thumbnailMedia = <String, dynamic>{
    'storageProvider': 's3',
    's3Key': 'images/course-1-banner.png',
    'url': 'https://media.example.test/banner.png',
  };

  CourseModel courseWithMedia() => CourseModel(
    id: 'course-1',
    title: 'Banner Course',
    instructor: 'Admin',
    price: 10,
    duration: '6 months',
    students: 0,
    status: 'Published',
    description: 'Course description',
    image: 'menu_book',
    courseBanner: 'https://media.example.test/banner.png',
    thumbnailMedia: thumbnailMedia,
  );

  test('CourseModel preserves thumbnailMedia through JSON and copyWith', () {
    final model = courseWithMedia();
    final parsed = CourseModel.fromJson(model.toJson());

    expect(model.toJson()['thumbnailMedia'], thumbnailMedia);
    expect(parsed.thumbnailMedia, thumbnailMedia);
    expect(parsed.bannerMedia, thumbnailMedia);
    expect(parsed.copyWith(title: 'Edited').thumbnailMedia, thumbnailMedia);
    expect(parsed.copyWith(clearBannerMedia: true).thumbnailMedia, isNull);
    expect(CourseModel.fromJson({'thumbnailMedia': null}).thumbnailMedia, isNull);
    expect(
      CourseModel.fromJson({'bannerMedia': thumbnailMedia}).thumbnailMedia,
      thumbnailMedia,
    );
  });

  test('parses a signed S3 banner returned by the course API', () {
    final course = CourseModel.fromJson({
      'courseId': 'course-1',
      'courseTitle': 'Banner Course',
      'courseBanner': 'https://media.example.test/signed-banner.png',
      'thumbnailMedia': thumbnailMedia,
      'image': 'menu_book',
    });

    expect(course.courseBanner, 'https://media.example.test/signed-banner.png');
    expect(course.thumbnailMedia?['s3Key'], 'images/course-1-banner.png');
    expect(course.toJson(), isNot(contains('bannerUrl')));
    expect(course.toJson(), isNot(contains('thumbnail')));
  });

  test('extracts S3 video keys without converting legacy media', () {
    const key =
        'videos/1790869459766-e523705a-Recording-2026-08-20-135459.mp4';

    expect(DocumentViewerUtils.extractS3VideoKey(key), key);
    expect(
      DocumentViewerUtils.extractS3VideoKey(
        'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/$key',
      ),
      key,
    );
    expect(
      DocumentViewerUtils.extractS3VideoKey(
        'https://res.cloudinary.com/example/video/upload/legacy.mp4',
      ),
      isNull,
    );
    expect(
      DocumentViewerUtils.extractS3VideoKey(
        'https://homeopathybackend-1.onrender.com/uploads/videos/legacy.mp4',
      ),
      isNull,
    );
  });

  test('requests fresh signed S3 access URL using the backend endpoint', () async {
    const key =
        'videos/1790869459766-e523705a-Recording-2026-08-20-135459.mp4';
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'success': true,
          's3Key': key,
          'expiresIn': 900,
          'url':
              'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/$key?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Signature=test-signature&X-Amz-Expires=900',
        }),
        200,
      );
    });

    final signedUrl = await http.runWithClient(
      () => CourseApiService().getS3MediaAccessUrl(key),
      () => client,
    );

    expect(requests, hasLength(1));
    expect(requests.single.method, 'GET');
    expect(
      requests.single.url.path,
      '/api/s3-upload/media/access-url',
    );
    expect(requests.single.url.queryParameters['s3Key'], key);
    expect(requests.single.headers.keys, isNot(contains('AWS_ACCESS_KEY_ID')));
    expect(requests.single.headers.keys, isNot(contains('AWS_SECRET_ACCESS_KEY')));
    expect(Uri.parse(signedUrl).queryParameters['X-Amz-Signature'], 'test-signature');
  });

  test('course create and update requests use canonical S3 media fields', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add(request);
      return http.Response(
        jsonEncode({
          'data': {
            ...body,
            'courseId': 'course-1',
            'courseTitle': body['courseTitle'] ?? 'Banner Course',
            'instructor': body['instructor'] ?? 'Admin',
            'category': body['category'] ?? '',
            'price': body['price'] ?? 10,
            'duration': body['duration'] ?? '6 months',
            'students': 0,
            'status': body['status'] ?? 'Published',
            'description': body['description'] ?? 'Course description',
            'image': 'menu_book',
          },
        }),
        request.method == 'POST' ? 201 : 200,
      );
    });
    final service = CourseApiService();
    final legacyCourse = CourseModel(
      id: 'legacy-course',
      title: 'Legacy Banner Course',
      instructor: 'Admin',
      price: 10,
      duration: '6 months',
      students: 0,
      status: 'Published',
      description: 'Legacy Cloudinary image',
      image: 'menu_book',
      courseBanner: 'https://res.cloudinary.com/example/image/upload/banner.png',
    );

    await http.runWithClient(() async {
      final created = await service.createCourse(course: courseWithMedia());
      await service.updateCourse(course: created.copyWith(title: 'Updated'));
      await service.updateCourse(
        course: created.copyWith(clearBannerMedia: true),
      );
      await service.createCourse(course: legacyCourse);
    }, () => client);

    expect(requests, hasLength(4));
    expect(requests[0].method, 'POST');
    expect(requests[1].method, 'PUT');
    expect(requests[2].method, 'PUT');
    final createdBody = jsonDecode(requests[0].body) as Map<String, dynamic>;
    final updatedBody = jsonDecode(requests[1].body) as Map<String, dynamic>;
    final clearedBody = jsonDecode(requests[2].body) as Map<String, dynamic>;
    final legacyBody = jsonDecode(requests[3].body) as Map<String, dynamic>;
    expect(createdBody['thumbnailMedia'], thumbnailMedia);
    expect(updatedBody['thumbnailMedia'], thumbnailMedia);
    expect(clearedBody, containsPair('thumbnailMedia', null));
    expect(createdBody, isNot(contains('bannerMedia')));
    expect(createdBody, isNot(contains('thumbnail')));
    expect(createdBody, isNot(contains('bannerUrl')));
    expect(legacyBody['courseBanner'], legacyCourse.courseBanner);
    expect(legacyBody, isNot(contains('thumbnailMedia')));
  });

  test('lesson create preserves S3 video and PDF keys in request metadata', () async {
    const videoKey = 'videos/module-video.mp4';
    const pdfKey = 'pdfs/module-notes.pdf';
    late Map<String, dynamic> requestBody;
    final client = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            '_id': 'lesson-1',
            'lessonTitle': 'S3 lesson',
            'videoParts': requestBody['videoParts'],
            'pdfNotes': requestBody['pdfNotes'],
          },
        }),
        201,
      );
    });

    await http.runWithClient(
      () => CourseApiService().addLesson(
        courseId: 'CRS-000040',
        moduleId: 'module-1',
        lessonTitle: 'S3 lesson',
        lessonType: 'Recorded Video',
        videoParts: const [
          {
            'storageProvider': 's3',
            's3Key': videoKey,
            'resourceType': 'video',
            'contentType': 'video/mp4',
            'title': 'module-video.mp4',
          },
        ],
        pdfNotes: const [
          {
            'storageProvider': 's3',
            's3Key': pdfKey,
            'resourceType': 'pdf',
            'contentType': 'application/pdf',
            'title': 'module-notes.pdf',
          },
        ],
      ),
      () => client,
    );

    final videoParts = requestBody['videoParts'] as List;
    final pdfNotes = requestBody['pdfNotes'] as List;
    expect(videoParts.single['storageProvider'], 's3');
    expect(videoParts.single['s3Key'], videoKey);
    expect(videoParts.single.containsKey('url'), isFalse);
    expect(pdfNotes.single['storageProvider'], 's3');
    expect(pdfNotes.single['s3Key'], pdfKey);
    expect(pdfNotes.single.containsKey('url'), isFalse);
    expect(requestBody['mediaUrlOrPath'], '');
  });

  group('CourseDetailsScreen banner icon slot', () {
    Future<void> pumpBannerScreen(
      WidgetTester tester, {
      required CourseModel course,
    }) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      final httpClient = MockClient((request) async {
        if (request.url.host.contains('fonts.gstatic.com')) {
          return http.Response('Not Found', 404);
        }
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      await HttpOverrides.runZoned(
        () => http.runWithClient(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: _NoopCourseProvider(),
                child: CourseDetailsScreen(
                  course: course,
                  onBack: () {},
                  onEditLesson: (_, [_]) {},
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
        }, () => httpClient),
        createHttpClient: (_) => _RoutedMockHttpClient(),
      );
    }

    testWidgets(
      'displays uploaded course banner image in place of graduation-cap icon when image loads',
      (tester) async {
        await pumpBannerScreen(
          tester,
          course: courseWithMedia(),
        );

        final slotFinder = find.byKey(const Key('course_banner_slot_image'));
        expect(slotFinder, findsOneWidget);
        final imageWidget = tester.widget<Image>(slotFinder);
        expect(imageWidget.fit, BoxFit.cover);
        expect(
          find.ancestor(of: slotFinder, matching: find.byType(AspectRatio)),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.school_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'falls back to graduation-cap icon when no course banner image is set',
      (tester) async {
        final courseWithoutBanner = CourseModel(
          id: 'course-no-banner',
          title: 'No Banner Course',
          instructor: 'Admin',
          price: 100,
          duration: '3 months',
          students: 0,
          status: 'Published',
          description: 'No banner',
          image: 'menu_book',
          courseBanner: '',
        );

        await pumpBannerScreen(
          tester,
          course: courseWithoutBanner,
        );

        expect(find.byKey(const Key('course_banner_slot_image')), findsNothing);
        expect(find.byIcon(Icons.school_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'falls back to graduation-cap icon when course banner image fails to load',
      (tester) async {
        final brokenBannerCourse = courseWithMedia().copyWith(
          courseBanner: 'https://media.example.test/missing-banner.png',
        );

        await pumpBannerScreen(
          tester,
          course: brokenBannerCourse,
        );

        expect(find.byIcon(Icons.school_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Courses catalog grid cards fixed 4:3 framing', () {
    testWidgets(
      'AdminCourseManagementScreen renders uniform 4:3 image containers and identical card sizes across mixed images',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();

        final respCourse = courseWithMedia().copyWith(
          id: 'CRS-RESP',
          title: 'RESPIRATORY SYSTEM',
          price: 499,
          status: 'Published',
          courseBanner: 'https://media.example.test/square-banner.png',
        );
        final nhmPosterCourse = courseWithMedia().copyWith(
          id: 'CRS-NHM',
          title: 'NHM',
          price: 999,
          status: 'Published',
          courseBanner: 'https://media.example.test/poster-banner.png',
        );
        final noBannerCourse = CourseModel(
          id: 'CRS-NOBANNER',
          title: 'No Banner Course',
          instructor: 'Admin',
          price: 0,
          duration: '6 months',
          students: 0,
          status: 'Draft',
          description: 'No banner',
          image: 'menu_book',
          courseBanner: '',
        );

        await HttpOverrides.runZoned(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: _NoopCourseProvider(
                  seededCourses: [respCourse, nhmPosterCourse, noBannerCourse],
                ),
                child: const AdminCourseManagementScreen(),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pump();
        }, createHttpClient: (_) => _RoutedMockHttpClient());

        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images, hasLength(2));
        for (final img in images) {
          expect(img.fit, BoxFit.contain);
          expect(img.alignment, Alignment.center);
        }

        // All 3 cards (square, poster, and no-banner fallback) share an identical 4:3 frame
        final aspectRatios = tester
            .widgetList<AspectRatio>(find.byType(AspectRatio))
            .toList();
        expect(aspectRatios, hasLength(3));
        final bannerSizes = <Size>[];
        for (final ar in aspectRatios) {
          expect(ar.aspectRatio, closeTo(4 / 3, 0.001));
          final size = tester.getSize(find.byWidget(ar));
          expect(size.width, greaterThan(300.0));
          expect(size.width / size.height, closeTo(4 / 3, 0.005));
          bannerSizes.add(size);
        }
        expect(bannerSizes[1].width, closeTo(bannerSizes[0].width, 0.5));
        expect(bannerSizes[1].height, closeTo(bannerSizes[0].height, 0.5));
        expect(bannerSizes[2].width, closeTo(bannerSizes[0].width, 0.5));
        expect(bannerSizes[2].height, closeTo(bannerSizes[0].height, 0.5));

        // All 3 cards in the row align cleanly at top and bottom
        final viewButtons = List<double>.generate(
          3,
          (index) => tester.getTopLeft(find.text('View').at(index)).dy,
        );
        expect(viewButtons[1], closeTo(viewButtons[0], 0.5));
        expect(viewButtons[2], closeTo(viewButtons[0], 0.5));

        // Status chips, price badges, and View/Edit buttons remain intact
        expect(find.text('RESPIRATORY SYSTEM'), findsOneWidget);
        expect(find.text('NHM'), findsOneWidget);
        expect(find.text('Published'), findsNWidgets(2));
        expect(find.text('₹499'), findsOneWidget);
        expect(find.text('₹999'), findsOneWidget);
        expect(find.text('Draft'), findsOneWidget);
        expect(find.text('Free'), findsOneWidget);
        expect(find.text('View'), findsNWidgets(3));
        expect(find.text('Edit'), findsNWidgets(3));
        expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminCourseManagementScreen renders fixed 4:3 card without vertical or horizontal overflow on 390px mobile width',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();

        final respCourse = courseWithMedia().copyWith(
          id: 'CRS-RESP-MOB',
          title: 'RESPIRATORY SYSTEM',
          price: 499,
          status: 'Published',
          courseBanner: 'https://media.example.test/square-banner.png',
        );

        await HttpOverrides.runZoned(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: _NoopCourseProvider(seededCourses: [respCourse]),
                child: const AdminCourseManagementScreen(),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pump();
        }, createHttpClient: (_) => _RoutedMockHttpClient());

        final img = tester.widget<Image>(find.byType(Image));
        expect(img.fit, BoxFit.contain);
        expect(img.alignment, Alignment.center);

        final ar = tester.widget<AspectRatio>(find.byType(AspectRatio));
        expect(ar.aspectRatio, closeTo(4 / 3, 0.001));
        final arSize = tester.getSize(find.byType(AspectRatio));
        expect(arSize.width / arSize.height, closeTo(4 / 3, 0.005));

        expect(find.text('RESPIRATORY SYSTEM'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CourseCard widgets and CourseGrid use uniform fixed 4:3 frames across square and landscape images with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();

        final squareCourse = courseWithMedia().copyWith(
          id: 'CRS-NHM',
          title: 'NHM',
          price: 999,
          status: 'Published',
          courseBanner: 'https://media.example.test/square-banner.png',
        );
        final wideCourse = courseWithMedia().copyWith(
          id: 'CRS-WIDE',
          title: 'Wide Course',
          price: 499,
          status: 'Published',
          courseBanner: 'https://media.example.test/wide-banner.png',
        );

        await HttpOverrides.runZoned(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: _NoopCourseProvider(
                  seededCourses: [squareCourse, wideCourse],
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 360,
                              child: admin_course_card.CourseCard(
                                course: squareCourse,
                              ),
                            ),
                            const SizedBox(width: 16),
                            SizedBox(
                              width: 360,
                              child: shared_course_card.CourseCard(
                                course: squareCourse,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 900,
                          child: CourseGrid(
                            courses: [squareCourse, wideCourse],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 120));
          });
          await tester.pump();
        }, createHttpClient: (_) => _RoutedMockHttpClient());

        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images, hasLength(4));
        for (final img in images) {
          expect(img.fit, BoxFit.contain);
          expect(img.alignment, Alignment.center);
        }

        // All 4 image containers (both standalone CourseCards + both CourseGrid cards) use 4:3
        final aspectRatios = tester
            .widgetList<AspectRatio>(find.byType(AspectRatio))
            .toList();
        expect(aspectRatios, hasLength(4));
        for (final ar in aspectRatios) {
          expect(ar.aspectRatio, closeTo(4 / 3, 0.001));
          final size = tester.getSize(find.byWidget(ar));
          expect(size.width / size.height, closeTo(4 / 3, 0.005));
        }

        // Both cards inside CourseGrid have identical overall card dimensions
        final gridCards = find.descendant(
          of: find.byType(CourseGrid),
          matching: find.byType(admin_course_card.CourseCard),
        );
        expect(gridCards, findsNWidgets(2));
        final gridCard0 = tester.getSize(gridCards.at(0));
        final gridCard1 = tester.getSize(gridCards.at(1));
        expect(gridCard1.width, closeTo(gridCard0.width, 0.5));
        expect(gridCard1.height, closeTo(gridCard0.height, 0.5));

        expect(find.text('NHM'), findsNWidgets(3));
        expect(find.text('Wide Course'), findsOneWidget);
        expect(find.text('Published'), findsNWidgets(4));
        expect(find.text('₹999'), findsNWidgets(3));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
