import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  group('Course document storage resolution', () {
    test('signs the stored S3 key and preserves its filename', () async {
      String? signedKey;
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'PDF Note',
          'name': 'PDF Note',
          'fileName': 'module-notes-v3.pdf',
          'storageProvider': 's3',
          's3Key': 'pdfs/module-notes-v3.pdf',
          'url': '',
        },
        signS3Key: (key) async {
          signedKey = key;
          return 'https://signed.example/module-notes-v3.pdf?signature=valid';
        },
      );

      expect(signedKey, 'pdfs/module-notes-v3.pdf');
      expect(
        result.url,
        'https://signed.example/module-notes-v3.pdf?signature=valid',
      );
      expect(result.fileName, 'module-notes-v3.pdf');
    });

    test('extracts and signs an S3 object URL for document attachments', () async {
      String? signedKey;
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'Worksheet',
          'url':
              'https://media.s3.us-east-1.amazonaws.com/documents/worksheet-final.docx',
        },
        signS3Key: (key) async {
          signedKey = key;
          return 'https://signed.example/worksheet-final.docx';
        },
      );

      expect(signedKey, 'documents/worksheet-final.docx');
      expect(result.url, 'https://signed.example/worksheet-final.docx');
      expect(result.fileName, 'worksheet-final.docx');
    });

    test('signs an attachments-prefix S3 key', () async {
      String? signedKey;
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'Course Resource',
          'storageProvider': 's3',
          's3Key': 'attachments/reference-guide.pdf',
          'fileName': 'reference-guide.pdf',
        },
        signS3Key: (key) async {
          signedKey = key;
          return 'https://signed.example/reference-guide.pdf?sig=valid';
        },
      );

      expect(signedKey, 'attachments/reference-guide.pdf');
      expect(
        result.url,
        'https://signed.example/reference-guide.pdf?sig=valid',
      );
      expect(result.fileName, 'reference-guide.pdf');
    });

    test('preserves a valid absolute legacy file URL', () async {
      var signerCalled = false;
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'PDF Note',
          'fileName': 'module-handout.pdf',
          'storageProvider': 's3',
          's3Key': 'pdfs/stale-copy.pdf',
          'url':
              'https://res.cloudinary.com/demo/raw/upload/module-handout.pdf',
        },
        signS3Key: (_) async {
          signerCalled = true;
          return 'https://signed.example/stale-copy.pdf';
        },
      );

      expect(signerCalled, isFalse);
      expect(
        result.url,
        'https://res.cloudinary.com/demo/raw/upload/module-handout.pdf',
      );
      expect(result.fileName, 'module-handout.pdf');
    });

    test('preserves a legacy local upload URL and filename', () async {
      var signerCalled = false;
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'PDF Note',
          'fileName': 'stored-notes.pdf',
          'url': '/uploads/stored-notes.pdf',
        },
        signS3Key: (_) async {
          signerCalled = true;
          return '';
        },
      );

      expect(signerCalled, isFalse);
      expect(
        result.url,
        'https://api.whitecoat.academy/uploads/stored-notes.pdf',
      );
      expect(result.fileName, 'stored-notes.pdf');
    });

    test('rejects a title-derived upload URL', () async {
      var signerCalled = false;
      await expectLater(
        DocumentViewerUtils.resolveStoredDocument(
          reference: {
            'title': 'PDF Note',
            'name': 'PDF Note',
            'url': 'https://api.whitecoat.academy/uploads/PDF%20Note',
          },
          signS3Key: (_) async {
            signerCalled = true;
            return '';
          },
        ),
        throwsA(isA<FormatException>()),
      );
      expect(signerCalled, isFalse);
    });

    test('rejects a title-only PDF reference without a storage location', () async {
      var signerCalled = false;
      await expectLater(
        DocumentViewerUtils.resolveStoredDocument(
          reference: {'title': 'PDF Note', 'name': 'PDF Note'},
          signS3Key: (_) async {
            signerCalled = true;
            return '';
          },
        ),
        throwsA(isA<FormatException>()),
      );
      expect(signerCalled, isFalse);
    });

    test('rejects an extensionless uploads URL in lesson media fields', () async {
      await expectLater(
        DocumentViewerUtils.resolveStoredDocument(
          reference: {
            'title': 'testing',
            'mediaUrlOrPath':
                'https://api.whitecoat.academy/uploads/PDF%20Note',
          },
          signS3Key: (_) async => '',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects an extensionless upload even when filename repeats title', () async {
      await expectLater(
        DocumentViewerUtils.resolveStoredDocument(
          reference: {
            'title': 'PDF Note',
            'filename': 'PDF Note',
            'url': '/uploads/PDF%20Note',
          },
          signS3Key: (_) async => '',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('surfaces an S3 signing failure', () async {
      await expectLater(
        DocumentViewerUtils.resolveStoredDocument(
          reference: {
            'storageProvider': 's3',
            's3Key': 'documents/private.pdf',
          },
          signS3Key: (_) async => throw Exception('Forbidden'),
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
