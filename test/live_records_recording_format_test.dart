import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/live_records/utils/recording_file_format.dart';

void main() {
  group('Live recording MIME format', () {
    test('WebM/Opus MIME maps to a WebM upload and extension', () {
      const mimeType = 'video/webm;codecs=vp8,opus';

      expect(recordingFileExtensionForMimeType(mimeType), 'webm');
      expect(recordingUploadContentTypeForMimeType(mimeType), 'video/webm');
    });

    test('MP4 MIME retains the MP4 upload format', () {
      expect(recordingFileExtensionForMimeType('video/mp4'), 'mp4');
      expect(recordingUploadContentTypeForMimeType('video/mp4'), 'video/mp4');
    });

    test('unsupported MIME types are not relabeled as a known container', () {
      expect(recordingFileExtensionForMimeType('video/x-unknown'), isNull);
      expect(recordingUploadContentTypeForMimeType('video/x-unknown'), isNull);
    });
  });
}
