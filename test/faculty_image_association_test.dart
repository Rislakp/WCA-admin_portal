import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/faculty/model/faculty_model.dart';
import 'package:homeopathy/admin/screens/faculty/provider/faculty_provider.dart';
import 'package:homeopathy/admin/screens/faculty/services/faculty_image_update_flow.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/faculty_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _imageAUrl = 'https://res.cloudinary.test/faculty-A-image-test.jpg';
const _imageBUrl = 'https://res.cloudinary.test/faculty-B-image-test.jpg';
const _imageAPublicId = 'homeopathy/faculty/avatars/faculty-A-image-test';
const _imageBPublicId = 'homeopathy/faculty/avatars/faculty-B-image-test';

FacultyModel _faculty(String id, String name, [String? avatarUrl]) => FacultyModel(
      id: id,
      name: name,
      email: '$id@example.test',
      phone: '000',
      department: 'Test',
      role: 'Lecturer',
      status: 'Active',
      profileImage: avatarUrl,
      joinedDate: DateTime.utc(2026),
    );

CloudinaryAsset _asset(String title, String publicId, String url) => CloudinaryAsset(
      title: title,
      url: url,
      publicId: publicId,
      secureUrl: url,
      resourceType: 'image',
    );

PlatformFile _file(String name, int byte) => PlatformFile(
      name: name,
      size: 1,
      bytes: Uint8List.fromList([byte]),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Faculty image association flow', () {
    test('two faculty IDs stay paired with their selected files and upload URLs', () async {
      final updates = <String, String?>{};
      final uploads = <String, ({String fileName, String publicId})>{};

      Future<FacultyModel> runSave({
        required String id,
        required String name,
        required PlatformFile file,
      }) => uploadAndUpdateFacultyImage(
        facultyId: id,
        selectedFile: file,
        existingAvatarUrl: null,
        createUploadId: (facultyId) => '$facultyId-image-test',
        upload: ({required file, required folder, required filenameOverride, required publicIdOverride}) async {
          uploads[file.name] = (fileName: filenameOverride, publicId: publicIdOverride);
          return file.name == 'image-a.png'
              ? _asset(file.name, _imageAPublicId, _imageAUrl)
              : _asset(file.name, _imageBPublicId, _imageBUrl);
        },
        update: ({required facultyId, required avatarUrl}) async {
          updates[facultyId] = avatarUrl;
          return _faculty(facultyId, name, avatarUrl);
        },
      );

      await runSave(id: 'faculty-A', name: 'Faculty A', file: _file('image-a.png', 1));
      await runSave(id: 'faculty-B', name: 'Faculty B', file: _file('image-b.png', 2));

      expect(updates, {'faculty-A': _imageAUrl, 'faculty-B': _imageBUrl});
      expect(uploads['image-a.png']!.publicId, 'faculty-A-image-test');
      expect(uploads['image-b.png']!.publicId, 'faculty-B-image-test');
      expect(uploads['image-a.png']!.fileName, 'faculty-A-image-test.png');
      expect(uploads['image-b.png']!.fileName, 'faculty-B-image-test.png');
      expect(updates['faculty-A'], isNot(_imageBUrl));
      expect(updates['faculty-B'], isNot(_imageAUrl));
    });

    test('cancel then reopen does not pass the prior dialog file to the next faculty', () async {
      var uploadCount = 0;
      final updates = <String, String?>{};

      // Selecting in dialog A then cancelling performs no upload or update.
      final dialogA = FacultyImageEditDraft()..select(_file('image-a.png', 1));
      expect(dialogA.selectedFile!.name, 'image-a.png');
      dialogA.clear();
      expect(dialogA.selectedFile, isNull);
      expect(uploadCount, 0);

      // A newly created dialog draft cannot see A's file or URL.
      final dialogB = FacultyImageEditDraft(
        avatarUrl: 'https://example.test/b-old.jpg',
      );
      expect(dialogB.selectedFile, isNull);
      expect(dialogB.previewBytes, isNull);

      await uploadAndUpdateFacultyImage(
        facultyId: 'faculty-B',
        selectedFile: dialogB.selectedFile,
        existingAvatarUrl: dialogB.avatarUrl,
        upload: ({required file, required folder, required filenameOverride, required publicIdOverride}) async {
          uploadCount++;
          return _asset(file.name, _imageAPublicId, _imageAUrl);
        },
        update: ({required facultyId, required avatarUrl}) async {
          updates[facultyId] = avatarUrl;
          return _faculty(facultyId, 'Faculty B', avatarUrl);
        },
      );

      expect(uploadCount, 0);
      expect(updates, {'faculty-B': 'https://example.test/b-old.jpg'});
      expect(updates['faculty-B'], isNot(_imageAUrl));
    });

    test('saving without a new file preserves the current avatar URL', () async {
      String? sentUrl;
      var uploadCount = 0;
      await uploadAndUpdateFacultyImage(
        facultyId: 'faculty-A',
        selectedFile: null,
        existingAvatarUrl: 'https://example.com/a-old.jpg',
        upload: ({required file, required folder, required filenameOverride, required publicIdOverride}) async {
          uploadCount++;
          return _asset(file.name, _imageAPublicId, _imageAUrl);
        },
        update: ({required facultyId, required avatarUrl}) async {
          sentUrl = avatarUrl;
          return _faculty(facultyId, 'Faculty A', avatarUrl);
        },
      );
      expect(uploadCount, 0);
      expect(sentUrl, 'https://example.com/a-old.jpg');
    });

    test('removing a selected avatar skips upload and sends the removal value', () async {
      final draft = FacultyImageEditDraft(
        avatarUrl: 'https://example.com/a-old.jpg',
      )..select(_file('image-a.png', 1));
      draft.clear();
      var uploadCount = 0;
      String? sentUrl;

      await uploadAndUpdateFacultyImage(
        facultyId: 'faculty-A',
        selectedFile: draft.selectedFile,
        existingAvatarUrl: draft.avatarUrl,
        upload: ({required file, required folder, required filenameOverride, required publicIdOverride}) async {
          uploadCount++;
          return _asset(file.name, _imageAPublicId, _imageAUrl);
        },
        update: ({required facultyId, required avatarUrl}) async {
          sentUrl = avatarUrl;
          return _faculty(facultyId, 'Faculty A', avatarUrl);
        },
      );

      expect(uploadCount, 0);
      expect(sentUrl, '');
    });

    test('upload failure prevents update and propagates an error for the dialog to show', () async {
      var updateCalled = false;
      await expectLater(
        uploadAndUpdateFacultyImage(
          facultyId: 'faculty-A',
          selectedFile: _file('image-a.png', 1),
          existingAvatarUrl: 'https://example.com/a-old.jpg',
          createUploadId: (_) => 'faculty-A-image-test',
          upload: ({required file, required folder, required filenameOverride, required publicIdOverride}) async =>
              throw StateError('upload failed'),
          update: ({required facultyId, required avatarUrl}) async {
            updateCalled = true;
            return _faculty(facultyId, 'Faculty A', avatarUrl);
          },
        ),
        throwsA(isA<StateError>()),
      );
      expect(updateCalled, isFalse);
    });

    test('simultaneous uploads retain their own Faculty/file/URL pairs', () async {
      final gates = <String, Completer<CloudinaryAsset>>{
        'image-a.png': Completer<CloudinaryAsset>(),
        'image-b.png': Completer<CloudinaryAsset>(),
      };
      final updates = <String, String?>{};

      Future<FacultyModel> save(String id, PlatformFile file) => uploadAndUpdateFacultyImage(
        facultyId: id,
        selectedFile: file,
        existingAvatarUrl: null,
        createUploadId: (facultyId) => '$facultyId-image-test',
        upload: ({required file, required folder, required filenameOverride, required publicIdOverride}) => gates[file.name]!.future,
        update: ({required facultyId, required avatarUrl}) async {
          updates[facultyId] = avatarUrl;
          return _faculty(facultyId, facultyId, avatarUrl);
        },
      );

      final saveA = save('faculty-A', _file('image-a.png', 1));
      final saveB = save('faculty-B', _file('image-b.png', 2));
      gates['image-b.png']!.complete(_asset('image-b.png', _imageBPublicId, _imageBUrl));
      gates['image-a.png']!.complete(_asset('image-a.png', _imageAPublicId, _imageAUrl));
      await Future.wait([saveA, saveB]);

      expect(updates, {'faculty-A': _imageAUrl, 'faculty-B': _imageBUrl});
    });
  });

  group('Faculty API and provider mapping', () {
    late String previousBaseUrl;

    setUp(() {
      previousBaseUrl = ApiConstants.baseUrl;
      ApiConstants.setBaseUrl('https://api.example.test/api');
      FacultyApiService.invalidateCache();
    });

    tearDown(() {
      ApiConstants.setBaseUrl(previousBaseUrl);
      FacultyApiService.invalidateCache();
    });

    test('FacultyModel retains the canonical avatarUrl from the GET payload', () {
      final model = FacultyModel.fromJson({
        'id': '6ab235367673467c98bb3829',
        'name': 'Dr. LIZA K.B',
        'avatarUrl': 'https://res.cloudinary.com/vadgpisw/image/upload/v1790668588/homeopathy/faculty/avatars/shonima-1790668588274-196349.jpg',
      });

      expect(model.id, '6ab235367673467c98bb3829');
      expect(
        model.profileImage,
        'https://res.cloudinary.com/vadgpisw/image/upload/v1790668588/homeopathy/faculty/avatars/shonima-1790668588274-196349.jpg',
      );
    });

    test('upload identity generator uses safe bounded random calls and Faculty scope', () {
      final first = createFacultyImageUploadId('faculty-A');
      final second = createFacultyImageUploadId('faculty-B');

      expect(first, startsWith('faculty_faculty-A_'));
      expect(second, startsWith('faculty_faculty-B_'));
      expect(first, isNot(second));
      expect(first.split('_').last, matches(RegExp(r'^[0-9a-f]{8}$')));
    });

    test('generates the expected PUT path and avatarUrl body for each Faculty ID', () async {
      final requests = <http.Request>[];
      final client = MockClient((baseRequest) async {
        final request = baseRequest as http.Request;
        requests.add(request);
        final id = request.url.path.split('/').last;
        final url = id == 'faculty-A' ? _imageAUrl : _imageBUrl;
        return http.Response(jsonEncode({'data': {'id': id, 'name': id, 'avatarUrl': url}}), 200);
      });
      addTearDown(client.close);
      final service = FacultyApiService(client: client, tokenProvider: () async => null);

      await service.updateFacultyById(
        id: 'faculty-A', fullName: 'Faculty A', email: 'a@example.test',
        phoneNumber: '000', department: 'Test', role: 'Lecturer', status: 'Active',
        qualification: 'Test', profileImage: _imageAUrl,
      );
      await service.updateFacultyById(
        id: 'faculty-B', fullName: 'Faculty B', email: 'b@example.test',
        phoneNumber: '000', department: 'Test', role: 'Lecturer', status: 'Active',
        qualification: 'Test', profileImage: _imageBUrl,
      );

      expect(requests.map((request) => request.method), ['PUT', 'PUT']);
      expect(requests[0].url.toString(), 'https://api.example.test/api/admin/faculty/faculty-A');
      expect(requests[1].url.toString(), 'https://api.example.test/api/admin/faculty/faculty-B');
      expect(jsonDecode(requests[0].body)['avatarUrl'], _imageAUrl);
      expect(jsonDecode(requests[1].body)['avatarUrl'], _imageBUrl);
    });

    test('serializes explicit empty avatarUrl so remove is not mistaken for no change', () async {
      http.Request? captured;
      final client = MockClient((baseRequest) async {
        final request = baseRequest as http.Request;
        captured = request;
        return http.Response(jsonEncode({'data': {'id': 'faculty-A', 'name': 'Faculty A'}}), 200);
      });
      addTearDown(client.close);
      final service = FacultyApiService(client: client, tokenProvider: () async => null);

      await service.updateFacultyById(
        id: 'faculty-A', fullName: 'Faculty A', email: 'a@example.test',
        phoneNumber: '000', department: 'Test', role: 'Lecturer', status: 'Active',
        qualification: 'Test', profileImage: '',
      );

      expect(captured, isNotNull);
      expect((jsonDecode(captured!.body) as Map<String, dynamic>)['avatarUrl'], '');
    });

    test('provider refresh retains API records under their own Faculty IDs', () async {
      final client = MockClient((baseRequest) async {
        final request = baseRequest as http.Request;
        if (request.method == 'PUT') {
          final id = request.url.path.split('/').last;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({
            'data': {'id': id, 'name': id, 'avatarUrl': body['avatarUrl']},
          }), 200);
        }
        return http.Response(jsonEncode({
          'data': {
            'faculty': [
              {'id': 'faculty-A', 'name': 'Faculty A', 'avatarUrl': _imageAUrl},
              {'id': 'faculty-B', 'name': 'Faculty B', 'avatarUrl': _imageBUrl},
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 2, 'totalPages': 1},
          },
        }), 200);
      });
      addTearDown(client.close);
      final api = FacultyApiService(client: client, tokenProvider: () async => null);
      final provider = FacultyProvider(apiService: api, fetchOnCreate: false);
      addTearDown(provider.dispose);

      await provider.updateFaculty(
        id: 'faculty-A', fullName: 'Faculty A', email: 'a@example.test',
        phoneNumber: '000', department: 'Test', role: 'Lecturer', status: 'Active',
        qualification: 'Test', profileImage: _imageAUrl,
      );

      expect(provider.facultyList.map((faculty) => faculty.id), ['faculty-A', 'faculty-B']);
      expect(provider.facultyList[0].profileImage, _imageAUrl);
      expect(provider.facultyList[1].profileImage, _imageBUrl);
    });

    test('forced refresh wins over an older in-flight list response and cache write', () async {
      final olderGet = Completer<http.Response>();
      final firstGetStarted = Completer<void>();
      var getCount = 0;
      final client = MockClient((baseRequest) async {
        final request = baseRequest as http.Request;
        if (request.method == 'PUT') {
          return http.Response(jsonEncode({'data': {'id': 'faculty-A', 'name': 'Faculty A', 'avatarUrl': _imageAUrl}}), 200);
        }
        getCount++;
        if (getCount == 1) {
          firstGetStarted.complete();
          return olderGet.future;
        }
        return http.Response(jsonEncode({
          'data': {
            'faculty': [
              {'id': 'faculty-A', 'name': 'Faculty A', 'avatarUrl': _imageAUrl},
              {'id': 'faculty-B', 'name': 'Faculty B', 'avatarUrl': _imageBUrl},
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 2, 'totalPages': 1},
          },
        }), 200);
      });
      addTearDown(client.close);
      final api = FacultyApiService(client: client, tokenProvider: () async => null);
      final provider = FacultyProvider(apiService: api, fetchOnCreate: false);
      addTearDown(provider.dispose);

      final staleRequest = provider.fetchFaculty(showLoading: false);
      await firstGetStarted.future;
      await provider.updateFaculty(
        id: 'faculty-A', fullName: 'Faculty A', email: 'a@example.test',
        phoneNumber: '000', department: 'Test', role: 'Lecturer', status: 'Active',
        qualification: 'Test', profileImage: _imageAUrl,
      );
      olderGet.complete(http.Response(jsonEncode({
        'data': {
          'faculty': [
            {'id': 'faculty-A', 'name': 'Faculty A', 'avatarUrl': 'https://old.example.test/a.jpg'},
          ],
          'pagination': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
        },
      }), 200));
      await staleRequest;

      expect(getCount, 2);
      expect(provider.facultyList.map((faculty) => faculty.id), ['faculty-A', 'faculty-B']);
      expect(provider.facultyList[0].profileImage, _imageAUrl);
      final cached = await api.fetchFaculty();
      expect(cached.data.map((faculty) => faculty.id), ['faculty-A', 'faculty-B']);
      expect(cached.data.first.profileImage, _imageAUrl);
    });
  });
}
