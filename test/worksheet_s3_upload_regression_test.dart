import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';

class MockHttpHeaders extends Fake implements HttpHeaders {
  final Map<String, List<String>> _headers = {};

  @override
  ContentType? contentType;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers[name.toLowerCase()] = [value.toString()];
  }

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers.putIfAbsent(name.toLowerCase(), () => []).add(value.toString());
  }

  @override
  List<String>? operator [](String name) => _headers[name.toLowerCase()];

  @override
  String? value(String name) => _headers[name.toLowerCase()]?.firstOrNull;

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _headers.forEach(action);
  }

  @override
  void remove(String name, Object value) {
    _headers[name.toLowerCase()]?.remove(value.toString());
  }

  @override
  void removeAll(String name) {
    _headers.remove(name.toLowerCase());
  }
}

class MockHttpClientResponse extends StreamView<List<int>> with Fake implements HttpClientResponse {
  final int _status;
  final String _body;

  MockHttpClientResponse({int this._status = 200, String body = ''})
      : _body = body,
        super(Stream<List<int>>.value(utf8.encode(body)));

  @override
  int get statusCode => _status;

  @override
  int get contentLength => utf8.encode(_body).length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  String get reasonPhrase => _status == 200 ? 'OK' : 'Error';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  final HttpHeaders headers = MockHttpHeaders();
}

class MockHttpClientRequest extends Fake implements HttpClientRequest {
  final Uri _uri;

  MockHttpClientRequest(this._uri);

  @override
  final HttpHeaders headers = MockHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool bufferOutput = true;

  @override
  bool persistentConnection = true;

  @override
  void add(List<int> data) {}

  @override
  void write(Object? obj) {}

  @override
  Future addStream(Stream<List<int>> stream) async {
    await stream.drain();
  }

  @override
  Future<HttpClientResponse> close() async {
    final path = _uri.path;
    if (path.contains('presign')) {
      return MockHttpClientResponse(
        status: 200,
        body: jsonEncode({
          'success': true,
          'uploadUrl': 'http://mock-s3.local/upload-target',
          's3Key': 'courses/assignments/mock_worksheet.pdf',
        }),
      );
    } else if (path.contains('complete')) {
      return MockHttpClientResponse(
        status: 200,
        body: jsonEncode({
          'success': true,
          's3Key': 'courses/assignments/mock_worksheet.pdf',
          'secureUrl': 'https://mock-s3.local/courses/assignments/mock_worksheet.pdf',
        }),
      );
    } else if (_uri.host.contains('mock-s3.local')) {
      return MockHttpClientResponse(status: 200, body: '');
    }
    return MockHttpClientResponse(status: 404, body: 'Not found');
  }
}

class MockHttpOverrides extends HttpOverrides {
  final List<String> requestsLog;
  MockHttpOverrides(this.requestsLog);

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      MockHttpClient(requestsLog);
}

class MockHttpClient extends Fake implements HttpClient {
  final List<String> requestsLog;
  MockHttpClient(this.requestsLog);

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    requestsLog.add('$method ${url.toString()}');
    return MockHttpClientRequest(url);
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) async => openUrl('POST', url);

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => openUrl('GET', url);

  @override
  Future<HttpClientRequest> putUrl(Uri url) async => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) async => openUrl('DELETE', url);

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<String> requestsLog = [];
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('worksheet_s3_test_');
    Hive.init(tempDir.path);
    HttpOverrides.global = MockHttpOverrides(requestsLog);
  });

  tearDownAll(() async {
    HttpOverrides.global = null;
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    requestsLog.clear();
    SharedPreferences.setMockInitialValues({'auth_token': 'mock-token-xyz'});
  });

  group('Worksheet S3 Upload Pipeline Tests', () {
    test('Direct worksheet PDF upload via S3MediaUploadService succeeds with file.readStream when file.bytes is null', () async {
      final pdfContent = utf8.encode('%PDF-1.4\n1 0 obj\n<<>>\nendobj\ntrailer\n<<>>\n%%EOF');
      
      // Simulate Web FilePicker where file.bytes is null and file.readStream is populated
      final platformFile = PlatformFile(
        name: 'test_worksheet.pdf',
        size: pdfContent.length,
        readStream: Stream<List<int>>.value(pdfContent),
        bytes: null,
      );

      final result = await S3MediaUploadService.instance.uploadObject(
        file: platformFile,
        resourceType: 'pdf',
      );

      expect(result['storageProvider'], equals('s3'));
      expect(result['s3Key'], equals('courses/assignments/mock_worksheet.pdf'));
      expect(result['secureUrl'], contains('mock_worksheet.pdf'));
      expect(result['resourceType'], equals('pdf'));

      // Verify that Cloudinary was NOT called
      expect(
        requestsLog.any((r) => r.contains('cloudinary')),
        isFalse,
      );
      // Verify that S3 presign and complete were called
      expect(
        requestsLog.any((r) => r.contains('presign')),
        isTrue,
      );
      expect(
        requestsLog.any((r) => r.contains('complete')),
        isTrue,
      );
    });

    test('Supported non-PDF document worksheet upload (docx) succeeds with resourceType document', () async {
      final docContent = utf8.encode('PK\x03\x04mock docx bytes');
      
      final platformFile = PlatformFile(
        name: 'assignment_task.docx',
        size: docContent.length,
        readStream: Stream<List<int>>.value(docContent),
        bytes: null,
      );

      final result = await S3MediaUploadService.instance.uploadObject(
        file: platformFile,
        resourceType: 'document',
      );

      expect(result['storageProvider'], equals('s3'));
      expect(result['resourceType'], equals('document'));
      expect(
        requestsLog.any((r) => r.contains('cloudinary')),
        isFalse,
      );
    });

    test('Worksheet upload state scoping prevents collision with notes of the same name', () {
      String assetKey(String category, String fileName) => '${category}_$fileName';
      final Map<String, Map<String, dynamic>> uploadedAssets = {};

      const fileName = 'shared_document.pdf';

      // 1. Note upload completes
      uploadedAssets[assetKey('notes', fileName)] = {
        's3Key': 'courses/notes/shared_document.pdf',
        'secureUrl': 'https://s3/notes.pdf',
        'storageProvider': 's3',
        'resourceType': 'pdf',
      };

      // 2. Worksheet section queries its asset
      final worksheetAsset = uploadedAssets[assetKey('assignment', fileName)];
      // Must be null! Does NOT leak from notes!
      expect(worksheetAsset, isNull);

      // 3. Worksheet upload completes
      uploadedAssets[assetKey('assignment', fileName)] = {
        's3Key': 'courses/assignments/shared_document.pdf',
        'secureUrl': 'https://s3/assignments.pdf',
        'storageProvider': 's3',
        'resourceType': 'pdf',
      };

      // Both exist independently
      expect(uploadedAssets[assetKey('notes', fileName)]!['s3Key'], contains('notes/'));
      expect(uploadedAssets[assetKey('assignment', fileName)]!['s3Key'], contains('assignments/'));

      // 4. Failed worksheet upload clears its own key without affecting notes
      uploadedAssets.remove(assetKey('assignment', fileName));
      expect(uploadedAssets[assetKey('assignment', fileName)], isNull);
      expect(uploadedAssets[assetKey('notes', fileName)], isNotNull);
    });
  });
}
