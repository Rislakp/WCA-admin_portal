# Live Records Seek Bar, Duration Display, and Seeking Fix Report (Frontend Only)

**Project:** White Coat Academy Admin Portal (`c:\Users\admin\StudioProjects\WCA-admin_portal`)  
**Target Environment:** `admin.whitecoat.academy`  
**Date:** 2026-10-12  

---

## 1. Executive Summary

On the deployed Live Records page (`admin.whitecoat.academy`), the recorded video player exhibited critical playback and seek bar failures:
1. **Invalid Duration String:** Displayed strings like `-59:-0.0 / -59:-0.0` or `00:00 / 00:00`.
2. **Seek Bar Non-Functional / Clamped to 1 ms:** The slider was enabled with `max: 1.0`, attempting to seek to `0 ms` or `1 ms`, which froze playback and prevented users from scrubbing through recordings.
3. **Severe Slider Drag Jitter:** The slider lacked dragging state management (`onChangeStart`/`onChangeEnd`), causing the continuous video controller position listener to fight and overwrite user thumb drag actions.
4. **Chromium WebM MediaRecorder Duration Anomaly:** Live screen recordings captured via `MediaRecorder` in Chrome/Edge are encoded in WebM format without a duration header, causing the browser HTML5 video element's `duration` to report as `Infinity` and `video_player_web` to overflow into negative numbers in 32-bit JavaScript integer operations.
5. **Missing Seekable Range Validation:** Attempting to seek outside valid media buffered ranges threw errors or stalled the HTML video pipeline.

We resolved these issues entirely on the frontend without modifying backend files, APIs, or database records.

---

## 2. Root Cause Analysis

### 2.1 The `-59:-0.0 / -59:-0.0` Display Glitch
In [lib/admin/screens/live_records/widgets/live_record_inline_player.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/admin/screens/live_records/widgets/live_record_inline_player.dart), the previous duration formatting function was:
```dart
String _formatDuration(Duration d) {
  final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$mins:$secs';
}
```
When a browser video element has `duration = Infinity` (standard for `MediaRecorder` WebM output) or an uninitialized negative duration:
- In compiled JavaScript (Dart2JS web release), numbers are IEEE-754 double precision floats.
- Overflowing integer conversions or negative values wrap around to negative microseconds (e.g. $-3,540,000$ milliseconds $\approx -59$ minutes).
- `d.inMinutes.remainder(60)` evaluates to `-59`.
- In JavaScript, `-0` is a distinct signed value from `+0`. `d.inSeconds.remainder(60)` formats as `-0.0` or `-0`.
- Together, `$mins:$secs` produced `-59:-0.0`! Because both `_position` and `_duration` defaulted to the same unvalidated negative state, the UI displayed `-59:-0.0 / -59:-0.0`.
- Furthermore, for videos longer than 1 hour, `d.inMinutes.remainder(60)` dropped the hour component entirely (e.g. 1h 15m displayed as `15:00`).

### 2.2 Seek Bar Locked at 1ms (`max: 1.0`)
Previously in `live_record_inline_player.dart`:
```dart
final double maxDur = _duration.inMilliseconds.toDouble() > 0
    ? _duration.inMilliseconds.toDouble()
    : 1.0;
final double currentVal = _position.inMilliseconds.toDouble().clamp(0.0, maxDur);
return Slider(
  value: currentVal,
  max: maxDur,
  onChanged: (val) {
    _controller?.seekTo(Duration(milliseconds: val.toInt()));
  },
);
```
When duration was unknown, zero, or negative:
- `maxDur` became `1.0`.
- The slider remained enabled and active, but the maximum value was only **1 millisecond**.
- Dragging the thumb immediately sought to 0ms or 1ms, freezing playback.

### 2.3 Absence of Drag State Management
Without `onChangeStart` and `onChangeEnd`:
- Every time the controller listener fired during playback (every ~100ms), `_position` updated and triggered a `setState`.
- If the user was actively dragging the slider, the incoming controller update snapped the thumb back to the playback position, creating a jittering loop.

---

## 3. Architecture & Implementation

### 3.1 Pure Dart Formatter: `MediaDurationFormatter`
Created [lib/utils/media_duration_formatter.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/utils/media_duration_formatter.dart):
- **Guarantees:**
  - `isValidDuration(Duration? d)`: Returns `true` only if duration is non-null, positive, and finite.
  - `isValidSeconds(num? seconds)`: Rejects `null`, `NaN`, `double.infinity`, `double.negativeInfinity`, and non-positive numbers.
  - `formatDuration`: Returns a clean placeholder (`'--:--'`) when duration is unknown, negative, or invalid.
  - `formatPosition`: Clamps negative positions to `00:00`. Dynamically aligns hours (`00:05:20 / 01:12:34`) when total duration exceeds 1 hour.
  - `formatTimestampPair`: Generates safe pairs such as `"00:00 / --:--"` or `"01:25 / 05:40"`.

### 3.2 Browser HTML5 Media Lifecycle Tracker: `WebMediaEventTracker`
Created [lib/admin/screens/live_records/utils/web_media_event_tracker.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/admin/screens/live_records/utils/web_media_event_tracker.dart):
- Connects directly to the underlying browser `html.VideoElement` on Flutter Web.
- Listens to all standard HTML5 media events:
  - `loadedmetadata`: Inspects `duration`, `seekable`, `readyState`.
  - `durationchange`: Discovers updated duration dynamically.
  - `timeupdate`: Updates playback position only when the user is not actively dragging.
  - `canplay`: Confirms player readiness (`readyState >= 3`).
  - `seeking` / `seeked`: Updates seek progress spinners.
  - `error`: Catches `video.error` codes and generates user-friendly diagnostics.
- **WebM MediaRecorder Infinity Duration Fix:**
  - For browser-recorded WebM files where `video.duration === Infinity`, checks `video.seekable.end(0)` or applies the standard seek calibration (`currentTime = 1e101` then restore `0`) to force the browser to compute the exact duration.
- **Seekable Range Clamping:**
  - Inspects `video.seekable` and clamps user seek requests to valid buffered/seekable time boundaries.
- **Clean Lifecycle:**
  - Cancels all DOM subscriptions and polling timers upon `dispose()`.

### 3.3 Enhanced `LiveRecordInlinePlayer`
Updated [lib/admin/screens/live_records/widgets/live_record_inline_player.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/admin/screens/live_records/widgets/live_record_inline_player.dart):
- Accepts `initialDurationSeconds` hint from `LiveRecordModel` (when duration was stored during recording).
- **Disabled Seek Bar State:**
  - When duration is unknown or unverified (`_duration == null`), the seek bar is disabled (`onChanged: null`), showing the `--:--` placeholder and preventing invalid seeks.
- **Smooth Drag-to-Seek:**
  - Uses `_isDragging` and `_dragPositionMs`.
  - `onChangeStart`: Sets `_isDragging = true`.
  - `onChanged`: Updates live drag timestamp without seeking on every mouse move.
  - `onChangeEnd`: Executes single, clamped seek via `_controller.seekTo()` and `_webTracker.seekToMilliseconds()`.
- **Badge & Fullscreen Sync:**
  - Badge displays verified duration and file size.
  - Synchronized `VideoPlayerModal` with `MediaDurationFormatter` for consistent fullscreen playback.

---

## 4. Verification & Testing

### 4.1 Unit & Regression Tests
Added comprehensive test suite in [test/live_records_seekbar_test.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/test/live_records_seekbar_test.dart):
1. **Valid duration & current-time formatting:** Verified `mm:ss`, `hh:mm:ss`, and hour alignment.
2. **Unknown duration:** Verified `--:--` placeholder for `null`, `0`, and uninitialized values.
3. **Invalid values rejection:** Verified `NaN`, `Infinity`, `-Infinity`, and negative values (`-3540`) reject cleanly without generating `-59:-0.0`.
4. **Seek progress & drag calculation:** Verified overshoot and negative clamping.
5. **Seekable range clamping:** Verified target seek times clamp within `[seekable.start, seekable.end]`.
6. **Metadata loading failure handling:** Verified error state preservation and safe UI fallback.
7. **WebMediaEventTracker lifecycle:** Verified non-web safety, stream disposal, and multiple dispose idempotency.

**Test Run:**
```powershell
flutter test test/live_records_seekbar_test.dart test/video_metadata_display_test.dart test/live_records_recording_format_test.dart
```
**Result:**
```
00:00 +19: All tests passed!
Exit Code: 0
```

### 4.2 Static Analysis
```powershell
flutter analyze lib/utils/media_duration_formatter.dart lib/admin/screens/live_records/utils/web_media_event_tracker.dart lib/admin/screens/live_records/widgets/live_record_inline_player.dart lib/utils/video_player_modal.dart lib/admin/screens/live_records/live_records_screen.dart
```
**Result:**
```
Analyzing 5 items...
No issues found! (ran in 2.3s)
Exit Code: 0
```

### 4.3 Production Web Build
```powershell
flutter build web --release
```
**Result:**
```
Compiling lib\main.dart for the Web...                             90.5s
√ Built build\web
Exit Code: 0
```

---

## 5. Backend Recommendations

1. **Persist Recording Duration in Database:**
   - Ensure screen recordings uploaded via `ScreenRecorderHelper` submit the recorded duration (in seconds) to the backend API (`PUT /api/admin/live-records/:id` or `recording.duration`).
2. **Transcode WebM to MP4 with FastStart:**
   - WebM files recorded via `MediaRecorder` lack container duration headers. Transcoding with `ffmpeg -i input.webm -c:v libx264 -movflags +faststart output.mp4` embeds duration into the MP4 `moov` atom at the start of the file for instant seeking and HTTP 206 streaming.
