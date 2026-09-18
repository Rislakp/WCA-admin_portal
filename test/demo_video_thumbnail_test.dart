import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/demo_video_model.dart';

void main() {
  group('Cloudinary Thumbnail Generator', () {
    test('generates expected thumbnail URL from Cloudinary video URL', () {
      const input =
          'https://res.cloudinary.com/vadgpisw/video/upload/v1789644455/homeopathy-media/videos/video1-1789644453280-766590.mp4';
      const expected =
          'https://res.cloudinary.com/vadgpisw/video/upload/so_0/homeopathy-media/videos/video1-1789644453280-766590.jpg';

      final result = generateCloudinaryThumbnail(input);
      expect(result, equals(expected));
    });

    test('handles Cloudinary URL without version prefix', () {
      const input =
          'https://res.cloudinary.com/mycloud/video/upload/demo/intro.mp4';
      const expected =
          'https://res.cloudinary.com/mycloud/video/upload/so_0/demo/intro.jpg';

      final result = generateCloudinaryThumbnail(input);
      expect(result, equals(expected));
    });

    test('returns null for non-Cloudinary video URL', () {
      const input = 'https://example.com/video.mp4';
      expect(generateCloudinaryThumbnail(input), isNull);
    });

    test('returns null for empty video URL', () {
      expect(generateCloudinaryThumbnail(''), isNull);
    });
  });

  group('DemoVideo effectiveThumbnailUrl Priority', () {
    test('1. Prefers thumbnailUrl when present', () {
      final demo = DemoVideo.fromJson({
        'id': '1',
        'title': 'Test',
        'videoUrl':
            'https://res.cloudinary.com/vadgpisw/video/upload/v1789644455/homeopathy-media/videos/video1.mp4',
        'thumbnailUrl': 'https://res.cloudinary.com/custom/thumb.jpg',
        'thumbnail': 'https://res.cloudinary.com/fallback/thumb.jpg',
      });

      expect(
        demo.effectiveThumbnailUrl,
        equals('https://res.cloudinary.com/custom/thumb.jpg'),
      );
    });

    test('2. Uses thumbnail when thumbnailUrl is absent', () {
      final demo = DemoVideo.fromJson({
        'id': '1',
        'title': 'Test',
        'videoUrl':
            'https://res.cloudinary.com/vadgpisw/video/upload/v1789644455/homeopathy-media/videos/video1.mp4',
        'thumbnail': 'https://res.cloudinary.com/fallback/thumb.jpg',
      });

      expect(
        demo.effectiveThumbnailUrl,
        equals('https://res.cloudinary.com/fallback/thumb.jpg'),
      );
    });

    test('3. Falls back to generated Cloudinary thumbnail when both thumbnail fields are absent', () {
      final demo = DemoVideo.fromJson({
        'id': '1',
        'title': 'Test',
        'videoUrl':
            'https://res.cloudinary.com/vadgpisw/video/upload/v1789644455/homeopathy-media/videos/video1-1789644453280-766590.mp4',
      });

      expect(
        demo.effectiveThumbnailUrl,
        equals(
          'https://res.cloudinary.com/vadgpisw/video/upload/so_0/homeopathy-media/videos/video1-1789644453280-766590.jpg',
        ),
      );
    });

    test('4. Returns null when thumbnail fields are absent and videoUrl is not Cloudinary', () {
      final demo = DemoVideo.fromJson({
        'id': '1',
        'title': 'Test',
        'videoUrl': 'https://example.com/video.mp4',
      });

      expect(demo.effectiveThumbnailUrl, isNull);
    });
  });
}
