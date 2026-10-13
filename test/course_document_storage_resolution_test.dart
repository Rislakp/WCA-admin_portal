import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  group('Course document storage resolution', () {
    test('signs the stored S3 key and uses the stored filename, not its title', () async {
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
      expect(result.url, startsWith('https://signed.example/'));
      expect(result.fileName, 'module-notes-v3.pdf');
    });

    test('extracts and signs an S3 object URL for document attachments', () async {
      String? signedKey;
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'Worksheet',
          'url': 'https://media.s3.us-east-1.amazonaws.com/documents/worksheet-final.docx',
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
      expect(result.url, 'https://api.whitecoat.academy/uploads/stored-notes.pdf');
      expect(result.fileName, 'stored-notes.pdf');
    });

    test('rejects a display title when no persisted storage location exists', () async {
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

    test('does not resolve a title-only PDF reference as a local upload', () async {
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

    test('rejects an extensionless uploads URL from a lesson display field', () async {
      await expectLater(
        DocumentViewerUtils.resolveStoredDocument(
          reference: {
            'title': 'testing',
            'mediaUrlOrPath': 'https://api.whitecoat.academy/uploads/PDF%20Note',
          },
          signS3Key: (_) async => '',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
