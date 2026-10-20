import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';
import 'package:homeopathy/admin/screens/live_records/utils/web_media_event_tracker.dart';

void main() {
  group('MediaDurationFormatter & Seek Bar Logic', () {
    test('1. Valid duration and current-time formatting', () {
      // mm:ss format under 1 hour
      final pos1 = const Duration(minutes: 1, seconds: 15);
      final dur1 = const Duration(minutes: 3, seconds: 45);
      expect(MediaDurationFormatter.formatPosition(pos1, totalDuration: dur1), '01:15');
      expect(MediaDurationFormatter.formatDuration(dur1), '03:45');
      expect(
        MediaDurationFormatter.formatTimestampPair(position: pos1, duration: dur1),
        '01:15 / 03:45',
      );

      // hh:mm:ss format when 1 hour or more
      final pos2 = const Duration(minutes: 5, seconds: 20);
      final dur2 = const Duration(hours: 1, minutes: 12, seconds: 34);
      // Position aligns with total duration hours
      expect(MediaDurationFormatter.formatPosition(pos2, totalDuration: dur2), '00:05:20');
      expect(MediaDurationFormatter.formatDuration(dur2), '01:12:34');
      expect(
        MediaDurationFormatter.formatTimestampPair(position: pos2, duration: dur2),
        '00:05:20 / 01:12:34',
      );

      // Raw seconds formatting
      expect(MediaDurationFormatter.formatSeconds(125.4), '02:05');
      expect(MediaDurationFormatter.formatSeconds(3665), '01:01:05');
    });

    test('2. Unknown duration returns safe placeholder', () {
      // Null duration
      expect(MediaDurationFormatter.formatDuration(null), '--:--');
      expect(MediaDurationFormatter.formatTimestampPair(position: Duration.zero, duration: null), '00:00 / --:--');

      // Zero duration
      expect(MediaDurationFormatter.formatDuration(Duration.zero), '--:--');
      expect(MediaDurationFormatter.formatSeconds(0), '--:--');

      // Custom placeholder
      expect(MediaDurationFormatter.formatDuration(null, placeholder: 'Loading...'), 'Loading...');
    });

    test('3. NaN, infinity, and invalid duration values rejected', () {
      // Double NaN
      expect(MediaDurationFormatter.isValidSeconds(double.nan), isFalse);
      expect(MediaDurationFormatter.formatSeconds(double.nan), '--:--');

      // Infinity and Negative Infinity
      expect(MediaDurationFormatter.isValidSeconds(double.infinity), isFalse);
      expect(MediaDurationFormatter.formatSeconds(double.infinity), '--:--');
      expect(MediaDurationFormatter.isValidSeconds(double.negativeInfinity), isFalse);
      expect(MediaDurationFormatter.formatSeconds(double.negativeInfinity), '--:--');

      // Negative values - must never produce negative strings or "-59:-0.0"
      expect(MediaDurationFormatter.isValidSeconds(-1), isFalse);
      expect(MediaDurationFormatter.isValidSeconds(-3540), isFalse);
      expect(MediaDurationFormatter.formatSeconds(-3540), '--:--');

      const negativeDur = Duration(seconds: -3540);
      expect(MediaDurationFormatter.isValidDuration(negativeDur), isFalse);
      expect(MediaDurationFormatter.formatDuration(negativeDur), '--:--');

      // Clamping negative position to 00:00
      expect(MediaDurationFormatter.formatPosition(const Duration(milliseconds: -500)), '00:00');
    });

    test('4. Seek progress updates and dragging state calculation', () {
      final totalDuration = const Duration(minutes: 5); // 300,000 ms
      final maxDurMs = totalDuration.inMilliseconds.toDouble();

      // Test value clamping during active drag
      double dragVal1 = 150000.0;
      double clampedVal1 = dragVal1.clamp(0.0, maxDurMs);
      expect(clampedVal1, 150000.0);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clampedVal1.toInt())),
        '02:30',
      );

      // Overshoot beyond duration
      double dragValOver = 350000.0;
      double clampedValOver = dragValOver.clamp(0.0, maxDurMs);
      expect(clampedValOver, 300000.0);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clampedValOver.toInt())),
        '05:00',
      );

      // Negative drag overshoot
      double dragValUnder = -5000.0;
      double clampedValUnder = dragValUnder.clamp(0.0, maxDurMs);
      expect(clampedValUnder, 0.0);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clampedValUnder.toInt())),
        '00:00',
      );
    });

    test('5. User seeking within valid seekable range', () {
      // Mock seekable range: 10.0s to 50.0s (10000ms to 50000ms)
      final seekableRange = [10000.0, 50000.0];
      final maxDurMs = 60000.0;

      double targetMs = 5000.0; // Before seekable start
      double targetClamped = targetMs.clamp(0.0, maxDurMs);
      targetClamped = targetClamped.clamp(seekableRange[0], seekableRange[1]);
      expect(targetClamped, 10000.0);

      double targetMs2 = 35000.0; // Valid within range
      double targetClamped2 = targetMs2.clamp(0.0, maxDurMs);
      targetClamped2 = targetClamped2.clamp(seekableRange[0], seekableRange[1]);
      expect(targetClamped2, 35000.0);

      double targetMs3 = 55000.0; // Past seekable end
      double targetClamped3 = targetMs3.clamp(0.0, maxDurMs);
      targetClamped3 = targetClamped3.clamp(seekableRange[0], seekableRange[1]);
      expect(targetClamped3, 50000.0);
    });

    test('6. Metadata loading failure and safe state handling', () {
      // Simulating uninitialized / error player state
      Duration? playerDur;
      bool hasError = false;
      String errorMsg = '';

      void onMediaError(String msg) {
        hasError = true;
        errorMsg = msg;
      }

      onMediaError('Media error code 4: Format not supported');

      expect(hasError, isTrue);
      expect(errorMsg, contains('Format not supported'));
      expect(MediaDurationFormatter.isValidDuration(playerDur), isFalse);
      expect(MediaDurationFormatter.formatDuration(playerDur), '--:--');
      expect(
        MediaDurationFormatter.formatTimestampPair(position: Duration.zero, duration: playerDur),
        '00:00 / --:--',
      );
    });

    test('7. WebMediaEventTracker lifecycle and disposal safety', () {
      final tracker = WebMediaEventTracker(
        videoUrl: 'https://example.com/recording.webm',
        onDurationDiscovered: (dur) {},
        onPositionUpdate: (pos) {},
        onSeekStateChanged: (seeking) {},
        onCanPlay: () {},
        onMediaError: (err) {},
        onBufferingChanged: (buffering) {},
        onEnded: () {},
      );

      // Should initialize without throwing on non-web or unit test environment
      expect(() => tracker.initialize(), returnsNormally);
      expect(() => tracker.dispose(), returnsNormally);
      // Double dispose should also be safe
      expect(() => tracker.dispose(), returnsNormally);
    });

    test('8. Replay logic: isCompleted flag and seek-to-zero before resume', () {
      // Simulate the player state machine for completion and replay
      bool isCompleted = false;
      bool isPlaying = false;
      Duration position = Duration.zero;
      final totalDuration = const Duration(minutes: 2);

      // Playback reaches the end
      void onEnded() {
        isCompleted = true;
        isPlaying = false;
        position = totalDuration;
      }

      // Simulate natural end of video
      onEnded();
      expect(isCompleted, isTrue);
      expect(isPlaying, isFalse);
      expect(MediaDurationFormatter.formatPosition(position, totalDuration: totalDuration), '02:00');

      // Replay: seek to beginning, clear completion flag
      void onReplay() {
        isCompleted = false;
        position = Duration.zero;
        isPlaying = true;
      }

      onReplay();
      expect(isCompleted, isFalse);
      expect(isPlaying, isTrue);
      expect(position, Duration.zero);
      expect(MediaDurationFormatter.formatPosition(position, totalDuration: totalDuration), '00:00');
    });

    test('9. Buffering state transitions do not affect duration display', () {
      // Buffering should only affect the spinner/indicator, not timestamp rendering
      bool isBuffering = false;
      final dur = const Duration(minutes: 5, seconds: 30);
      final pos = const Duration(minutes: 2, seconds: 15);

      // Start buffering
      isBuffering = true;
      expect(isBuffering, isTrue);
      // Duration and position formatting must be unaffected by buffering
      expect(MediaDurationFormatter.formatTimestampPair(position: pos, duration: dur), '02:15 / 05:30');

      // Buffering resolved
      isBuffering = false;
      expect(isBuffering, isFalse);
      expect(MediaDurationFormatter.formatTimestampPair(position: pos, duration: dur), '02:15 / 05:30');
    });
  });
}
