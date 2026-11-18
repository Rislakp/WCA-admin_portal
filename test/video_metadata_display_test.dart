import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/models/live_record_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/services/video_metadata_resolver.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('VideoPartModel & Video Metadata Handling', () {
    test('1. Video with valid size and duration formats accurately', () {
      final json = {
        'id': 'vp-101',
        'title': 'video1.mp4',
        'url': 'https://s3.amazonaws.com/whitecoat-media/videos/video1.mp4',
        'bytes': 15728640, // 15 MB
        'duration': 125, // 02:05
      };

      final model = VideoPartModel.fromJson(json);

      expect(model.title, 'video1.mp4');
      expect(model.size, 15728640);
      expect(model.formattedSize, '15.00 MB');
      expect(model.durationInSeconds, 125.0);
      expect(model.formattedDuration, '02:05');
      expect(model.displaySubtitle, '02:05 • 15.00 MB');
      expect(model.hasValidMetadata, isTrue);
    });

    test('2. Missing or null metadata falls back cleanly without fake values or 0 MB', () {
      final json = {
        'id': 'vp-102',
        'title': 'video_unprocessed.mp4',
        'url': 'https://s3.amazonaws.com/whitecoat-media/videos/video_unprocessed.mp4',
        'bytes': null,
        'duration': null,
        'subtitle': null,
      };

      final model = VideoPartModel.fromJson(json);

      expect(model.size, isNull);
      expect(model.formattedSize, 'Size unavailable');
      expect(model.durationInSeconds, isNull);
      expect(model.formattedDuration, isNull);
      expect(model.displaySubtitle, 'HD Video Content');
      expect(model.hasValidMetadata, isFalse);
    });

    test('3. Zero or invalid values do not display 0 or 0 MB', () {
      final json = {
        'title': 'video1.mp4',
        'url': 'https://example.com/video1.mp4',
        'size': 0,
        'fileSize': '0',
        'bytes': '0 MB',
        'duration': 0,
        'videoDuration': '0',
        'subtitle': 0, // Legacy bug source
      };

      final model = VideoPartModel.fromJson(json);

      // Raw zero / '0' / '0 MB' values must be discarded as non-viable metadata
      expect(model.size, isNull);
      expect(model.formattedSize, 'Size unavailable');
      expect(model.durationInSeconds, isNull);
      expect(model.formattedDuration, isNull);
      // Under no circumstances should subtitle evaluate to "0"
      expect(model.displaySubtitle, isNot(equals('0')));
      expect(model.displaySubtitle, isNot(contains('0 MB')));
      expect(model.displaySubtitle, 'HD Video Content');
    });

    test('4. Byte-to-readable conversion handles KB, MB, GB, and fileSizeMb accurately', () {
      // Bytes -> B
      expect(VideoPartModel.parseBytes(500), 500);
      final modelB = VideoPartModel(title: 'b.mp4', url: '', size: 500);
      expect(modelB.formattedSize, '500 B');

      // Bytes -> KB
      expect(VideoPartModel.parseBytes(512000), 512000);
      final modelKB = VideoPartModel(title: 'kb.mp4', url: '', size: 512000);
      expect(modelKB.formattedSize, '500.0 KB');

      // Bytes -> MB
      final tenMb = 10 * 1024 * 1024;
      final modelMB = VideoPartModel(title: 'mb.mp4', url: '', size: tenMb);
      expect(modelMB.formattedSize, '10.00 MB');

      // Bytes -> GB
      final onePointFiveGb = (1.5 * 1024 * 1024 * 1024).round();
      final modelGB = VideoPartModel(title: 'gb.mp4', url: '', size: onePointFiveGb);
      expect(modelGB.formattedSize, '1.50 GB');

      // From fileSizeMb property
      final parsedFromMb = VideoPartModel.parseBytes(null, rawSizeMb: 24.5);
      expect(parsedFromMb, (24.5 * 1024 * 1024).round());
      final modelFromMb = VideoPartModel(title: 'from_mb.mp4', url: '', size: parsedFromMb);
      expect(modelFromMb.formattedSize, '24.50 MB');
    });

    test('5. Duration formatting accurately handles seconds and hours (mm:ss and hh:mm:ss)', () {
      // Under 1 hour
      expect(VideoPartModel.formatSeconds(45), '00:45');
      expect(VideoPartModel.formatSeconds(125), '02:05');
      expect(VideoPartModel.formatSeconds(860), '14:20');

      // 1 hour or more
      expect(VideoPartModel.formatSeconds(3600), '01:00:00');
      expect(VideoPartModel.formatSeconds(3665), '01:01:05');
      expect(VideoPartModel.formatSeconds(7322), '02:02:02');

      // Parsing formatted duration strings
      expect(VideoPartModel.parseDuration('14:20'), 860.0);
      expect(VideoPartModel.parseDuration('01:01:05'), 3665.0);
      expect(VideoPartModel.parseDuration('invalid'), isNull);
      expect(VideoPartModel.parseDuration('00:00'), isNull);
    });

    test('6. Existing video records with no stored duration retain size without fabricating duration', () {
      final json = {
        'name': 'lecture_part2.mp4',
        'url': 'https://s3.amazonaws.com/whitecoat/lecture_part2.mp4',
        'size': 20971520, // 20 MB
        // No duration provided
      };

      final model = VideoPartModel.fromJson(json);

      expect(model.formattedSize, '20.00 MB');
      expect(model.formattedDuration, isNull);
      // Formatted subtitle shows size without inventing a duration
      expect(model.displaySubtitle, '20.00 MB • MP4 Video');
      expect(model.displaySubtitle, isNot(contains('00:00')));
    });

    test('7. CourseApiService._sanitizeLessonMap normalizes videoParts and strips legacy subtitle: 0', () {
      final rawLesson = {
        'id': 'les-201',
        'lessonTitle': 'Advanced Pathology',
        'lessonType': 'Recorded Video',
        'videoParts': [
          {
            'title': 'video1.mp4',
            'url': 'https://res.cloudinary.com/wca/video/upload/video1.mp4',
            'bytes': 52428800, // 50 MB
            'duration': 1845, // 30:45
            'subtitle': 0, // Legacy buggy field from DB
          },
          {
            'name': 'video2.mp4',
            'url': 'https://res.cloudinary.com/wca/video/upload/video2.mp4',
            'size': 0, // Unknown size
            'duration': 0, // Unknown duration
            'subtitle': '0 MB',
          }
        ],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(rawLesson);
      final videoParts = sanitized['videoParts'] as List;

      expect(videoParts.length, 2);

      // First part: valid metadata
      final part1 = videoParts[0];
      expect(part1['title'], 'video1.mp4');
      expect(part1['formattedSize'], '50.00 MB');
      expect(part1['formattedDuration'], '30:45');
      expect(part1['subtitle'], '30:45 • 50.00 MB');
      expect(part1['subtitle'], isNot(equals('0')));

      // Second part: unknown metadata
      final part2 = videoParts[1];
      expect(part2['title'], 'video2.mp4');
      expect(part2['formattedSize'], 'Size unavailable');
      expect(part2['subtitle'], isNot(equals('0')));
      expect(part2['subtitle'], isNot(contains('0 MB')));
      expect(part2['subtitle'], 'HD Video Content');
    });

    test('8. LiveRecordModel avoids 0.00 MB and fake duration estimation', () {
      final recordWithNoSize = LiveRecordModel.fromJson({
        'id': 'rec-1',
        'course': {'title': 'KPSC Course'},
        'moduleId': 'mod-1',
        'moduleName': 'Module 1',
        'lessonId': 'les-1',
        'lessonTitle': 'Live Class 1',
        'fileSizeMb': 0.0,
        'duration': 120, // 2 mins
      });

      // Must not fabricate size from duration or return '0.00 MB'
      expect(recordWithNoSize.formattedFileSize, 'Size unavailable');
      expect(recordWithNoSize.formattedFileSize, isNot(contains('0.00 MB')));
      expect(recordWithNoSize.formattedDurationClock, '02:00');

      final recordWithValidSize = LiveRecordModel.fromJson({
        'id': 'rec-2',
        'course': {'title': 'KPSC Course'},
        'moduleId': 'mod-1',
        'moduleName': 'Module 1',
        'lessonId': 'les-2',
        'lessonTitle': 'Live Class 2',
        'fileSizeMb': 42.5,
        'duration': 3665,
      });

      expect(recordWithValidSize.formattedFileSize, '42.50 MB');
      expect(recordWithValidSize.formattedDurationClock, '01:01:05');
    });

    test('9. VideoMetadataResolver manages cache safely without memory buffering', () async {
      final resolver = VideoMetadataResolver.instance;
      resolver.clearCache();

      const testUrl = 'https://example.com/videos/lecture.mp4';
      expect(resolver.getCachedDuration(testUrl), isNull);

      resolver.cacheDuration(testUrl, 185.0);
      expect(resolver.getCachedDuration(testUrl), 185.0);

      // On non-web/test platforms, resolveDuration returns null cleanly without throw
      final resolved = await resolver.resolveDuration('https://example.com/videos/non_cached.mp4');
      expect(resolved, isNull);
    });

    test('10. VideoMetadataResolver.isMp4Url handles signed URLs with query parameters correctly', () {
      // CloudFront signed URL with Expires, Signature, Key-Pair-Id
      expect(
        VideoMetadataResolver.isMp4Url(
          'https://media.whitecoat.academy/videos/demo.mp4?Expires=1731900000&Signature=abc123xyz&Key-Pair-Id=K2ABCD1234',
        ),
        isTrue,
      );

      // S3 presigned URL with SigV4 query parameters
      expect(
        VideoMetadataResolver.isMp4Url(
          'https://s3.amazonaws.com/wca-bucket/videos/sample.MP4?X-Amz-Signature=xyz&X-Amz-Expires=900',
        ),
        isTrue,
      );

      // Standard MP4 and M4V URLs
      expect(VideoMetadataResolver.isMp4Url('https://example.com/videos/video.mp4'), isTrue);
      expect(VideoMetadataResolver.isMp4Url('https://example.com/videos/video.m4v?auth=token'), isTrue);
      expect(VideoMetadataResolver.isMp4Url('videos/intro.mp4'), isTrue);

      // WebM and MKV containers must return false
      expect(
        VideoMetadataResolver.isMp4Url(
          'https://media.whitecoat.academy/live_records/rec1.webm?Expires=1731900000&Signature=abc',
        ),
        isFalse,
      );
      expect(VideoMetadataResolver.isMp4Url('https://example.com/recording.webm'), isFalse);
      expect(VideoMetadataResolver.isMp4Url('https://example.com/video.mkv'), isFalse);
      expect(VideoMetadataResolver.isMp4Url(''), isFalse);
      expect(VideoMetadataResolver.isMp4Url('   '), isFalse);
    });

    test('11. resolveDuration skips HTTP suffix range requests for MP4 URLs', () async {
      final resolver = VideoMetadataResolver.instance;
      resolver.clearCache();

      final requestedUrls = <Uri>[];
      final requestedHeaders = <Map<String, String>>[];

      final mockClient = MockClient((request) async {
        requestedUrls.add(request.url);
        requestedHeaders.add(request.headers);
        return http.Response('', 403);
      });

      await http.runWithClient(() async {
        // MP4 URL with CloudFront signature query params
        const mp4Url =
            'https://media.whitecoat.academy/videos/course_demo.mp4?Expires=1731900000&Signature=abc&Key-Pair-Id=K1';
        final dur = await resolver.resolveDuration(mp4Url);

        expect(dur, isNull);
        // Proves that ZERO HTTP Range requests were dispatched for MP4
        expect(requestedUrls, isEmpty);
        expect(requestedHeaders, isEmpty);
      }, () => mockClient);
    });

    test('12. resolveDuration preserves HTTP Range requests for WebM URLs', () async {
      final resolver = VideoMetadataResolver.instance;
      resolver.clearCache();

      final requestedHeaders = <Map<String, String>>[];

      final mockClient = MockClient((request) async {
        requestedHeaders.add(request.headers);
        if (request.headers['Range'] == 'bytes=0-131071') {
          // Return non-EBML 200 to trigger tail range request
          return http.Response.bytes(Uint8List(100), 200);
        }
        return http.Response('', 404);
      });

      await http.runWithClient(() async {
        const webmUrl =
            'https://media.whitecoat.academy/live_records/recording.webm?Expires=1731900000&Signature=abc';
        final dur = await resolver.resolveDuration(webmUrl);

        expect(dur, isNull);
        // Proves that WebM still triggers Range requests
        expect(requestedHeaders, isNotEmpty);
        expect(
          requestedHeaders.any((h) => h['Range'] == 'bytes=0-131071'),
          isTrue,
        );
        expect(
          requestedHeaders.any((h) => h['Range'] == 'bytes=-1572864'),
          isTrue,
        );
      }, () => mockClient);
    });
  });
}
