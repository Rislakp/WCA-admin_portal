import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  group('S3 Signed URL Preservation & Sanitization', () {
    const rawS3SignedUrl =
        'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/videos/lecture.mp4'
        '?X-Amz-Algorithm=AWS4-HMAC-SHA256'
        '&X-Amz-Credential=AKIAIOSFODNN7EXAMPLE%2F20261014%2Fus-east-1%2Fs3%2Faws4_request'
        '&X-Amz-Date=20261014T120000Z'
        '&X-Amz-Expires=900'
        '&X-Amz-Security-Token=IQoJb3JpZ2luX2VjEOr%2F%2F%2F%2F%2F%2F%2F%2F%2F%2FwEaCXVzLWVhc3QtMSJGMEQCIG%2BV%2Fabc%2Bdef%3D%3D'
        '&X-Amz-SignedHeaders=host'
        '&X-Amz-Signature=a1b2c3d4e5f67890abcdef1234567890abcdef1234567890abcdef1234567890';

    const pdfS3SignedUrl =
        'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/pdfs/handout.pdf'
        '?X-Amz-Algorithm=AWS4-HMAC-SHA256'
        '&X-Amz-Credential=AKIAIOSFODNN7EXAMPLE%2F20261014%2Fus-east-1%2Fs3%2Faws4_request'
        '&X-Amz-Date=20261014T120000Z'
        '&X-Amz-Expires=900'
        '&X-Amz-Security-Token=AQoDYXdzEIv%2F%2F%2F%2F%2F%2F%2F%2F%2F%2FwE%2Btoken%2Fsample%3D%3D'
        '&X-Amz-SignedHeaders=host'
        '&X-Amz-Signature=fedcba0987654321fedcba0987654321fedcba0987654321fedcba0987654321';

    test('1. isPresignedS3Url correctly detects S3 presigned URLs', () {
      expect(DocumentViewerUtils.isPresignedS3Url(rawS3SignedUrl), isTrue);
      expect(DocumentViewerUtils.isPresignedS3Url(pdfS3SignedUrl), isTrue);
      expect(
        DocumentViewerUtils.isPresignedS3Url(
          'https://res.cloudinary.com/cloud/raw/upload/file.pdf',
        ),
        isFalse,
      );
      expect(
        DocumentViewerUtils.isPresignedS3Url('/uploads/sample.pdf'),
        isFalse,
      );
    });

    test('2. normalizeAndResolveUrl preserves exact presigned S3 query parameters without decoding %2B, %2F, or %3D', () {
      final normalizedVideo =
          DocumentViewerUtils.normalizeAndResolveUrl(rawS3SignedUrl);
      expect(normalizedVideo, equals(rawS3SignedUrl));
      expect(normalizedVideo.contains('%2B'), isTrue);
      expect(normalizedVideo.contains('%2F'), isTrue);
      expect(normalizedVideo.contains('%3D'), isTrue);
      // Ensure %2B was NOT decoded to literal +
      expect(normalizedVideo.contains('abc+def'), isFalse);

      final normalizedPdf =
          DocumentViewerUtils.normalizeAndResolveUrl(pdfS3SignedUrl);
      expect(normalizedPdf, equals(pdfS3SignedUrl));
      expect(normalizedPdf.contains('%2Btoken'), isTrue);
    });

    test('3. sanitizeDocumentUrl preserves exact presigned S3 URL', () {
      final sanitized = DocumentViewerUtils.sanitizeDocumentUrl(rawS3SignedUrl);
      expect(sanitized, equals(rawS3SignedUrl));

      final sanitizedPdf =
          DocumentViewerUtils.sanitizeDocumentUrl(pdfS3SignedUrl);
      expect(sanitizedPdf, equals(pdfS3SignedUrl));
    });

    test('4. maskUrlForLogging hides sensitive query parameters and signatures', () {
      final masked = DocumentViewerUtils.maskUrlForLogging(rawS3SignedUrl);
      expect(masked, isNot(contains('X-Amz-Security-Token')));
      expect(masked, isNot(contains('X-Amz-Signature')));
      expect(
        masked,
        equals(
          'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/videos/lecture.mp4?[QUERY_PARAMS_HIDDEN]',
        ),
      );
    });

    test('5. extractS3VideoKey extracts keys for all media prefixes and formats', () {
      expect(
        DocumentViewerUtils.extractS3VideoKey('videos/test.mp4'),
        'videos/test.mp4',
      );
      expect(
        DocumentViewerUtils.extractS3VideoKey('pdfs/module-1.pdf'),
        'pdfs/module-1.pdf',
      );
      expect(
        DocumentViewerUtils.extractS3VideoKey('documents/sheet.docx'),
        'documents/sheet.docx',
      );
      expect(
        DocumentViewerUtils.extractS3VideoKey('attachments/guide.pdf'),
        'attachments/guide.pdf',
      );
      expect(
        DocumentViewerUtils.extractS3VideoKey('live_records/rec-123.webm'),
        'live_records/rec-123.webm',
      );
      expect(
        DocumentViewerUtils.extractS3VideoKey(
          'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/live_records/session_456.mp4?sig=abc',
        ),
        'live_records/session_456.mp4',
      );
      expect(
        DocumentViewerUtils.extractS3VideoKey(
          'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/documents/syllabus.pdf',
        ),
        'documents/syllabus.pdf',
      );
    });

    test('6. resolveStoredDocument returns fresh presigned S3 URL without mutation', () async {
      final result = await DocumentViewerUtils.resolveStoredDocument(
        reference: {
          'title': 'Test Handout',
          'storageProvider': 's3',
          's3Key': 'pdfs/handout.pdf',
          'fileName': 'handout.pdf',
        },
        signS3Key: (key) async => pdfS3SignedUrl,
      );

      expect(result.url, equals(pdfS3SignedUrl));
      expect(result.fileName, 'handout.pdf');
      // Verify no mutation of token
      expect(result.url.contains('%2Btoken'), isTrue);
    });
  });
}
