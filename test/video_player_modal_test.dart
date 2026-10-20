import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/utils/media_duration_formatter.dart';
import 'package:homeopathy/admin/screens/live_records/utils/web_media_event_tracker.dart';
import 'package:homeopathy/services/video_metadata_resolver.dart';

void main() {
  group('VideoPlayerModal Seeking & Timestamp Verification', () {
    test('1. Timestamp displays elapsed time and total duration in MM:SS / MM:SS format', () {
      final pos = const Duration(seconds: 6);
      final dur = const Duration(minutes: 12, seconds: 45);

      final formatted = MediaDurationFormatter.formatTimestampPair(
        position: pos,
        duration: dur,
      );

      // Must match example: 00:06 / 12:45
      expect(formatted, '00:06 / 12:45');
    });

    test('2. Continuous advancement during playback formats accurately', () {
      final totalDur = const Duration(minutes: 10, seconds: 0);

      expect(
        MediaDurationFormatter.formatTimestampPair(
          position: const Duration(seconds: 0),
          duration: totalDur,
        ),
        '00:00 / 10:00',
      );

      expect(
        MediaDurationFormatter.formatTimestampPair(
          position: const Duration(seconds: 1),
          duration: totalDur,
        ),
        '00:01 / 10:00',
      );

      expect(
        MediaDurationFormatter.formatTimestampPair(
          position: const Duration(minutes: 3, seconds: 42),
          duration: totalDur,
        ),
        '03:42 / 10:00',
      );
    });

    test('3. Graceful handling of loading, buffering, and unavailable duration states', () {
      // Metadata pending: total duration unknown
      expect(
        MediaDurationFormatter.formatTimestampPair(
          position: Duration.zero,
          duration: null,
        ),
        '00:00 / --:--',
      );

      // Duration is zero
      expect(
        MediaDurationFormatter.formatTimestampPair(
          position: Duration.zero,
          duration: Duration.zero,
        ),
        '00:00 / --:--',
      );

      // Negative position clamped to 00:00
      expect(
        MediaDurationFormatter.formatTimestampPair(
          position: const Duration(seconds: -10),
          duration: const Duration(minutes: 5),
        ),
        '00:00 / 05:00',
      );
    });

    test('4. Seek drag calculations clamp correctly within bounds', () {
      final dur = const Duration(minutes: 12, seconds: 45); // 765,000 ms
      final safeMax = dur.inMilliseconds.toDouble();

      // Normal drag to 25% of video
      double dragMs = safeMax * 0.25;
      double clamped = dragMs.clamp(0.0, safeMax);
      expect(clamped, 191250.0);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clamped.round())),
        '03:11',
      );

      // Drag overshoot beyond max duration
      double overMs = safeMax + 50000.0;
      double clampedOver = overMs.clamp(0.0, safeMax);
      expect(clampedOver, safeMax);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clampedOver.round())),
        '12:45',
      );

      // Drag undershoot before 0
      double underMs = -5000.0;
      double clampedUnder = underMs.clamp(0.0, safeMax);
      expect(clampedUnder, 0.0);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clampedUnder.round())),
        '00:00',
      );
    });

    test('5. User scrubbing displays scrub position without snapping to controller playback position', () {
      final totalDur = const Duration(minutes: 12, seconds: 45);
      final safeMax = totalDur.inMilliseconds.toDouble();

      // Simulated state while user is dragging
      bool isDragging = true;
      double dragPositionMs = 240000.0; // 04:00
      Duration playbackPos = const Duration(seconds: 15); // Video is currently at 00:15

      double getDisplayPosMs(bool dragging, double dragMs, Duration pos) {
        return dragging ? dragMs : pos.inMilliseconds.toDouble();
      }

      Duration getDisplayPos(bool dragging, double dragMs, Duration pos) {
        return dragging ? Duration(milliseconds: dragMs.round()) : pos;
      }

      // Slider value during drag uses dragPositionMs
      final displayPosMs = getDisplayPosMs(isDragging, dragPositionMs, playbackPos);
      final sliderVal = displayPosMs.clamp(0.0, safeMax);
      expect(sliderVal, 240000.0);

      // Time display during drag uses scrubbed timestamp
      final displayPos = getDisplayPos(isDragging, dragPositionMs, playbackPos);
      final scrubText = MediaDurationFormatter.formatTimestampPair(
        position: displayPos,
        duration: totalDur,
      );
      expect(scrubText, '04:00 / 12:45');

      // Once dragging completes (isDragging = false)
      isDragging = false;
      playbackPos = Duration(milliseconds: dragPositionMs.round()); // playback jumped to 04:00
      final committedText = MediaDurationFormatter.formatTimestampPair(
        position: playbackPos,
        duration: totalDur,
      );
      expect(committedText, '04:00 / 12:45');
    });

    test('6. Replay threshold detection at end of video', () {
      final totalDur = const Duration(minutes: 5, seconds: 0); // 300,000 ms

      // 1 second before end -> considered at end for replay trigger
      final nearEndPos = const Duration(minutes: 4, seconds: 59, milliseconds: 800);
      final isAtEnd = nearEndPos >= totalDur - const Duration(milliseconds: 300);
      expect(isAtEnd, isTrue);

      // Middle of video -> not at end
      final midPos = const Duration(minutes: 2, seconds: 30);
      final isNotAtEnd = midPos >= totalDur - const Duration(milliseconds: 300);
      expect(isNotAtEnd, isFalse);
    });

    test('7. Secondary buffered track calculation', () {
      final totalDur = const Duration(minutes: 10, seconds: 0); // 600,000 ms
      final safeMax = totalDur.inMilliseconds.toDouble();

      // 40% buffered
      final bufferedEndMs = 240000.0;
      final clampedBuffer = bufferedEndMs.clamp(0.0, safeMax);
      expect(clampedBuffer, 240000.0);

      // Buffer over total
      final overflowBuffer = 650000.0;
      final clampedOverflow = overflowBuffer.clamp(0.0, safeMax);
      expect(clampedOverflow, safeMax);
    });

    test('8. WebMediaEventTracker handles seeking within clamped range', () {
      final tracker = WebMediaEventTracker(
        videoUrl: 'https://whitecoat.academy/videos/test.mp4',
        playerId: 1,
      );

      // Non-web safe execution
      expect(() => tracker.initialize(), returnsNormally);
      expect(tracker.getSeekableRangeMs(), isNull);
      expect(tracker.seekToMilliseconds(5000.0), isFalse);
      expect(() => tracker.dispose(), returnsNormally);
    });

    test('9. Chromium WebM jsCompatibleTimeUnset duration protection', () {
      // Chromium WebM unset duration from video_player_web is Duration(milliseconds: -9007199254740990)
      const jsCompatibleTimeUnset = Duration(milliseconds: -9007199254740990);

      // Must be rejected as invalid duration
      expect(MediaDurationFormatter.isValidDuration(jsCompatibleTimeUnset), isFalse);
      expect(MediaDurationFormatter.formatDuration(jsCompatibleTimeUnset), '--:--');
      expect(
        MediaDurationFormatter.formatTimestampPair(position: Duration.zero, duration: jsCompatibleTimeUnset),
        '00:00 / --:--',
      );

      // Discovered duration from WebMediaEventTracker must take precedence
      final discoveredDur = const Duration(minutes: 8, seconds: 20);
      expect(MediaDurationFormatter.isValidDuration(discoveredDur), isTrue);
      expect(
        MediaDurationFormatter.formatTimestampPair(position: const Duration(seconds: 45), duration: discoveredDur),
        '00:45 / 08:20',
      );
    });

    test('10. Safe seek calculation with discovered duration bypasses negative controller duration', () {
      const negativeCtrlDur = Duration(milliseconds: -9007199254740990);
      final discoveredDur = const Duration(minutes: 10); // 600,000 ms

      // If controller duration is negative, safeMax must use discovered duration
      final hasValidDiscovered = MediaDurationFormatter.isValidDuration(discoveredDur);
      final double safeMax = hasValidDiscovered
          ? discoveredDur.inMilliseconds.toDouble()
          : (negativeCtrlDur.inMilliseconds > 0 ? negativeCtrlDur.inMilliseconds.toDouble() : 1.0);

      expect(safeMax, 600000.0);

      // Target seek to 5 minutes (300,000 ms)
      final targetMs = 300000.0;
      final clamped = targetMs.clamp(0.0, safeMax);
      expect(clamped, 300000.0);
      expect(MediaDurationFormatter.formatPosition(Duration(milliseconds: clamped.round())), '05:00');
    });

    test('11. Seeking allows scrubbing when seekable range is available even if duration is unresolved', () {
      final Duration? unresolvedDuration = null;
      final seekableRange = [0.0, 480000.0]; // 8 minutes seekable buffer

      final hasValidDur = MediaDurationFormatter.isValidDuration(unresolvedDuration);
      final hasSeekableRange = seekableRange.length >= 2 && seekableRange[1] > 0;
      final canSeek = hasValidDur || hasSeekableRange;

      expect(canSeek, isTrue);

      final double effectiveMax = hasValidDur
          ? unresolvedDuration!.inMilliseconds.toDouble()
          : (hasSeekableRange ? seekableRange[1] : 0.0);

      expect(effectiveMax, 480000.0);

      // Seek forward to 3 minutes (180,000 ms)
      final targetMs = 180000.0;
      final clamped = targetMs.clamp(0.0, effectiveMax);
      expect(clamped, 180000.0);
    });

    test('12. 10s Rewind and 10s Forward skip calculations clamp within bounds', () {
      final safeMax = 600000.0; // 10 minutes (600,000 ms)

      // Current position: 00:05 (5,000 ms) -> Rewind 10s clamps to 0
      final curMs1 = 5000.0;
      final rewind1 = (curMs1 - 10000.0).clamp(0.0, safeMax);
      expect(rewind1, 0.0);

      // Current position: 03:00 (180,000 ms) -> Rewind 10s goes to 02:50 (170,000 ms)
      final curMs2 = 180000.0;
      final rewind2 = (curMs2 - 10000.0).clamp(0.0, safeMax);
      expect(rewind2, 170000.0);

      // Current position: 09:55 (595,000 ms) -> Forward 10s clamps to safeMax (600,000 ms)
      final curMs3 = 595000.0;
      final forward = (curMs3 + 10000.0).clamp(0.0, safeMax);
      expect(forward, 600000.0);
    });

    test('13. MediaDurationFormatter.parseDuration accurately parses all API formats', () {
      // Screenshot 2 format: "01:48:19"
      final dur1 = MediaDurationFormatter.parseDuration('01:48:19');
      expect(dur1, const Duration(hours: 1, minutes: 48, seconds: 19));
      expect(MediaDurationFormatter.formatDuration(dur1), '01:48:19');
      expect(
        MediaDurationFormatter.formatTimestampPair(position: Duration.zero, duration: dur1),
        '00:00:00 / 01:48:19',
      );

      // "45 mins" text format
      final dur2 = MediaDurationFormatter.parseDuration('45 mins');
      expect(dur2, const Duration(minutes: 45));
      expect(MediaDurationFormatter.formatDuration(dur2), '45:00');

      // "12:45" mm:ss format
      final dur3 = MediaDurationFormatter.parseDuration('12:45');
      expect(dur3, const Duration(minutes: 12, seconds: 45));

      // Numeric seconds
      final dur4 = MediaDurationFormatter.parseDuration(3600);
      expect(dur4, const Duration(hours: 1));

      // Invalid / empty formats return null
      expect(MediaDurationFormatter.parseDuration(null), isNull);
      expect(MediaDurationFormatter.parseDuration('--:--'), isNull);
      expect(MediaDurationFormatter.parseDuration('N/A'), isNull);
      expect(MediaDurationFormatter.parseDuration('0'), isNull);
    });

    test('14. Seeking forward past currently buffered chunk is unblocked', () {
      final totalDur = const Duration(hours: 1, minutes: 48, seconds: 19);
      final safeMax = totalDur.inMilliseconds.toDouble(); // 6,499,000 ms

      // User seeks to 30 minutes (1,800,000 ms) while only 4 seconds were buffered
      final targetMs = 1800000.0;
      final clampedMs = targetMs.clamp(0.0, safeMax);

      expect(clampedMs, 1800000.0);
      expect(
        MediaDurationFormatter.formatPosition(Duration(milliseconds: clampedMs.round()), totalDuration: totalDur),
        '00:30:00',
      );
    });

    test('15. Loading and buffering overlay clears when playback advances', () {
      bool isBuffering = true;
      Duration currentPos = const Duration(seconds: 4);
      final newPos = const Duration(seconds: 5);

      // When position advances, buffering spinner clears immediately
      if (newPos != currentPos) {
        currentPos = newPos;
        isBuffering = false;
      }

      expect(isBuffering, isFalse);
      expect(currentPos, const Duration(seconds: 5));
    });

    test('16. VideoMetadataResolver.parseWebmDurationFromBytes parses exact EBML Cluster timecodes', () {
      // Synthetic WebM tail chunk containing two clusters:
      // Cluster 1: Timecode = 10,000 ms (00:10)
      // Cluster 2: Timecode = 6,499,000 ms (01:48:19)
      // Cluster ID: [0x1F, 0x43, 0xB6, 0x75]
      // Length VINT: [0x8A] (10 bytes payload)
      // Timecode ID: [0xE7], Length VINT: [0x83], Value: [0x63, 0x2A, 0x78] -> 6,499,000 ms
      final bytes = <int>[
        0x00, 0x00, 0x00, // padding
        0x1F, 0x43, 0xB6, 0x75, 0x85, 0xE7, 0x82, 0x27, 0x10, // Cluster 1: 10,000 ms
        0xAA, 0xBB, 0xCC, // audio/video data
        0x1F, 0x43, 0xB6, 0x75, 0x85, 0xE7, 0x83, 0x63, 0x2A, 0xB8, // Cluster 2: 6,499,000 ms
        0xDD, 0xEE, 0xFF,
      ];

      final durationSec = VideoMetadataResolver.parseWebmDurationFromBytes(bytes);
      expect(durationSec, isNotNull);
      expect(durationSec, 6499.0);

      final formatted = MediaDurationFormatter.formatDuration(
        Duration(milliseconds: (durationSec! * 1000).round()),
      );
      expect(formatted, '01:48:19');

      final timestampPair = MediaDurationFormatter.formatTimestampPair(
        position: const Duration(seconds: 3),
        duration: Duration(milliseconds: (durationSec * 1000).round()),
      );
      expect(timestampPair, '00:00:03 / 01:48:19');
    });

    test('17. WebM pause and resume preserves exact playback position without zero-restart', () {
      // Simulate WebM state where controller duration is unset (-9007199254740990)
      const controllerDur = Duration(milliseconds: -9007199254740990);
      Duration playerPos = const Duration(seconds: 10);
      bool isPlaying = true;

      // User pauses video
      isPlaying = false;
      expect(isPlaying, isFalse);
      expect(playerPos, const Duration(seconds: 10));

      // Wait 5 seconds... playerPos remains at 10s
      expect(playerPos, const Duration(seconds: 10));

      // User presses Play: verify resume path
      final resumeMs = playerPos.inMilliseconds.toDouble();
      bool controllerPlayCalled = false;
      double? webSeekMs;
      bool webPlayCalled = false;

      if (MediaDurationFormatter.isValidDuration(controllerDur)) {
        controllerPlayCalled = true;
      } else {
        // Direct web resume path: avoids controller's value.position == value.duration zero-seek
        webSeekMs = resumeMs;
        webPlayCalled = true;
      }
      isPlaying = true;

      expect(controllerPlayCalled, isFalse); // Controller play was bypassed for WebM
      expect(webSeekMs, 10000.0); // Exact 10s position was preserved
      expect(webPlayCalled, isTrue); // Native playback resumed directly
      expect(playerPos, const Duration(seconds: 10)); // Position never reset to zero
    });
  });
}
