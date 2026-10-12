import 'dart:math' as math;

/// Utility for safely validating and formatting media playback durations and positions.
///
/// Guaranteed to never output negative values, `-59:-0.0`, `NaN`, `Infinity`, or malformed strings.
class MediaDurationFormatter {
  static const String defaultPlaceholder = '--:--';

  /// Returns true if [seconds] is a finite, positive number.
  static bool isValidSeconds(num? seconds) {
    if (seconds == null) return false;
    if (seconds.isNaN || !seconds.isFinite) return false;
    return seconds > 0;
  }

  /// Returns true if [duration] represents a positive, finite duration.
  static bool isValidDuration(Duration? duration) {
    if (duration == null) return false;
    if (duration.inMilliseconds <= 0) return false;
    return true;
  }

  /// Converts a [num] of seconds into a [Duration], returning `null` if invalid, non-finite, or <= 0.
  static Duration? secondsToDuration(num? seconds) {
    if (!isValidSeconds(seconds)) return null;
    try {
      final ms = (seconds! * 1000).round();
      if (ms <= 0) return null;
      return Duration(milliseconds: ms);
    } catch (_) {
      return null;
    }
  }

  /// Formats total media duration as `mm:ss` or `hh:mm:ss`.
  ///
  /// Returns [placeholder] (default `'--:--'`) if duration is null, zero, negative, NaN, or infinite.
  static String formatDuration(
    Duration? duration, {
    String placeholder = defaultPlaceholder,
  }) {
    if (!isValidDuration(duration)) return placeholder;
    return _formatPositiveMilliseconds(duration!.inMilliseconds);
  }

  /// Formats current playback position as `mm:ss` or `hh:mm:ss`.
  ///
  /// Safe against negative or invalid positions: clamps negative to `'00:00'`.
  /// If [totalDuration] is provided and has hours, [position] will also format with hours for visual alignment.
  static String formatPosition(
    Duration? position, {
    Duration? totalDuration,
  }) {
    if (position == null || position.inMilliseconds <= 0) {
      final totalHasHours =
          totalDuration != null && totalDuration.inHours > 0;
      return totalHasHours ? '00:00:00' : '00:00';
    }

    final posMs = position.inMilliseconds;
    final totalHasHours =
        totalDuration != null && totalDuration.inHours > 0;
    return _formatPositiveMilliseconds(posMs, forceHours: totalHasHours);
  }

  /// Formats raw numeric seconds (e.g. from HTML video.duration or API response).
  static String formatSeconds(
    num? seconds, {
    String placeholder = defaultPlaceholder,
  }) {
    if (!isValidSeconds(seconds)) return placeholder;
    final totalSec = seconds!.floor();
    return _formatSecondsInternal(totalSec);
  }

  /// Formats a timestamp display pair such as `"00:15 / 02:30"` or `"00:00 / --:--"`.
  static String formatTimestampPair({
    required Duration? position,
    required Duration? duration,
    String placeholder = defaultPlaceholder,
  }) {
    final posStr = formatPosition(position, totalDuration: duration);
    final durStr = formatDuration(duration, placeholder: placeholder);
    return '$posStr / $durStr';
  }

  static String _formatPositiveMilliseconds(
    int millis, {
    bool forceHours = false,
  }) {
    final safeMs = math.max(0, millis);
    final totalSec = safeMs ~/ 1000;
    return _formatSecondsInternal(totalSec, forceHours: forceHours);
  }

  static String _formatSecondsInternal(
    int totalSec, {
    bool forceHours = false,
  }) {
    final safeTotal = math.max(0, totalSec);
    final hours = safeTotal ~/ 3600;
    final mins = (safeTotal % 3600) ~/ 60;
    final secs = safeTotal % 60;

    final minsStr = mins.toString().padLeft(2, '0');
    final secsStr = secs.toString().padLeft(2, '0');

    if (hours > 0 || forceHours) {
      final hoursStr = hours.toString().padLeft(2, '0');
      return '$hoursStr:$minsStr:$secsStr';
    }
    return '$minsStr:$secsStr';
  }
}
