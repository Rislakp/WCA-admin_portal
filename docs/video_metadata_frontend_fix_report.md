# Video Metadata & File Size Display Fix Report (Frontend Only)

**Project:** White Coat Academy Admin Portal (`c:\Users\admin\StudioProjects\WCA-admin_portal`)  
**Target Environment:** `admin.whitecoat.academy`  
**Date:** 2026-10-12  

---

## 1. Executive Summary

In the deployed Admin Portal, course lesson details showed uploaded video information (such as `video1.mp4`), but:
1. **File size was displayed as `0`** instead of the actual uploaded size or readable units (e.g. `"0 • MP4 Video"` or subtitle `"0"`).
2. **Video duration was missing** across course details, course content lessons, and modal views.
3. In `LiveRecordModel`, fallback logic previously computed fake file sizes based on duration (`duration * 0.45`) or displayed `"0.00 MB"`.

We resolved this entirely on the frontend through:
- A standardized, robust video metadata parsing model (`VideoPartModel`) that maps all backend variants, handles numbers, numeric strings, nulls, and explicitly rejects falsy zero sizes.
- Fallback to `"Size unavailable"` when file size is unknown or zero (never displaying `0` or `0 MB`).
- Duration formatting to `mm:ss` or `hh:mm:ss` without inventing fake duration or estimating from size.
- A non-blocking, browser-safe metadata fallback service (`VideoMetadataResolver`) using HTML5 `<video>` element `loadedmetadata` (`preload = 'metadata'`) with CORS support and URL-level duration caching.
- Direct normalization across API services (`CourseApiService`), views (`CourseDetailsScreen`, `CourseContentScreen`), and lesson modals (`UnifiedLessonActionModal`).

---

## 2. Root Cause Analysis

### 2.1 Pass-through Map without Sanitization
In [lib/services/course_api_service.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/services/course_api_service.dart), while `pdfNotes` were parsed through `PdfNoteModel`, `videoParts` were passed through as un-sanitized raw maps:
```dart
// Previously:
sanitized['videoParts'] = (raw['videoParts'] is List)
    ? (raw['videoParts'] as List).map((vp) => (vp is Map) ? Map<String, dynamic>.from(vp) : <String, dynamic>{}).toList()
    : <Map<String, dynamic>>[];
```
Any raw fields stored in the database—such as `"subtitle": 0` or `"fileSize": 0`—were preserved unchanged.

### 2.2 Subtitle Evaluation Masking Duration with `"0"`
In both [lib/screens/course_details_screen.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/screens/course_details_screen.dart) (Section 2 Recorded Video Parts) and [lib/screens/course_content_screen.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/screens/course_content_screen.dart):
```dart
// Previously:
final subStr = (vp['subtitle'] ?? vp['duration'] ?? vp['category'] ?? vp['fileSize'] ?? vp['size'] ?? '').toString();
```
Because MongoDB/legacy backend records stored `subtitle: 0` (or `fileSize: 0`), the null-coalescing operator `vp['subtitle'] ?? ...` evaluated `0`, which when stringified became `"0"`. This completely hid duration, category, and actual sizes.

### 2.3 Hardcoded Template in Lesson Modal
In [lib/screens/courses/widgets/unified_lesson_action_modal.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/screens/courses/widgets/unified_lesson_action_modal.dart):
```dart
// Previously:
Text(
  "${video['size'] ?? '24.5 MB'} • MP4 Video",
  style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
)
```
When `video['size']` was `0` or `"0"`, the UI rendered `"0 • MP4 Video"`.

### 2.4 LiveRecordModel Fake Size Calculation
In [lib/models/live_record_model.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/models/live_record_model.dart):
```dart
// Previously:
String get formattedFileSize {
  if (fileSizeMb > 0) return '${fileSizeMb.toStringAsFixed(2)} MB';
  if (duration > 0) {
    final estMb = duration * 0.45; // FAKE ESTIMATE
    return '${estMb.toStringAsFixed(2)} MB';
  }
  return '0.00 MB'; // Displayed 0.00 MB
}
```
This violated the requirement to never estimate duration from file size and never display `0.00 MB`.

---

## 3. Field Mappings & Schema Normalization

Backend responses vary across endpoints (legacy course curriculum, uploads, live records). `VideoPartModel` normalizes all variations:

| Canonical Field | Detected Backend Field Names | Parsing & Transformation Rules |
|---|---|---|
| **Title / Filename** | `name`, `title`, `fileName`, `originalName`, `filename` | Fallback to URL basename (e.g., `video1.mp4`) or `'Untitled Video'` |
| **Video URL** | `videoUrl`, `url`, `playbackUrl`, `path` | Trimmed string or empty string |
| **Duration (seconds)** | `duration`, `videoDuration`, `durationSeconds`, `length`, `time` | Parsed via `num.tryParse`. Non-positive / 0 values discarded. |
| **Formatted Duration** | Derived | `mm:ss` (e.g. `05:32`) or `hh:mm:ss` (e.g. `01:14:20`). `null` if missing. |
| **File Size (bytes)** | `size`, `fileSize`, `bytes`, `videoBytes`, `fileSizeBytes`, `fileSizeMb` | Parsed via `num.tryParse`. If `fileSizeMb` is provided, multiplied by $1024^2$. Non-positive / 0 discarded. |
| **Formatted File Size** | Derived | Format to `Bytes`, `KB`, `MB`, `GB`. Fallback: `'Size unavailable'` (never `'0 MB'`). |
| **Display Subtitle** | Combined | e.g. `"05:32 • 15.40 MB"`, `"15.40 MB • MP4 Video"`, `"05:32"`, or `'Size unavailable'`. |

---

## 4. Frontend Architecture & Implementation

### 4.1 `VideoPartModel`
Created [lib/models/video_part_model.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/models/video_part_model.dart):
- `formatResourceSize(dynamic size, {String fallback = 'Size unavailable'})`:
  - Recognizes existing formatted strings like `"24.5 MB"`, but rejects `"0"`, `"0 MB"`, `"0.00 MB"`.
  - Calculates proper unit bounds (`1024` for KB, `1024^2` for MB, `1024^3` for GB).
- `formatDurationSeconds(dynamic duration)`:
  - Formats cleanly as `mm:ss` or `hh:mm:ss`.
- `displaySubtitle`:
  - Intelligently combines available duration, file size, and category into a clean metadata line.

### 4.2 Browser Metadata Fallback (`VideoMetadataResolver`)
Created [lib/services/video_metadata_resolver.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/services/video_metadata_resolver.dart):
- Reads duration on-demand for browser-accessible video URLs using the HTML5 video element's `loadedmetadata` event.
- **Performance & Security Guarantees:**
  - `preload = 'metadata'`: Ensures only initial metadata/moov atom is fetched over HTTP Range requests (206 Partial Content); does **not** download the full video into memory.
  - `crossOrigin = 'anonymous'`: Enforces clean CORS access without credentials.
  - 4-second timeout guard: Unloads and disposes video element if the server fails to return metadata promptly.
  - URL cache (`_durationCache`): Prevents repeated DOM instantiation or redundant range requests for identical video URLs.
  - Never uses `HEAD` requests unless explicitly supported.

### 4.3 `CourseApiService` Integration
Updated [lib/services/course_api_service.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/services/course_api_service.dart):
- Added `sanitizeLessonMap`: Maps each item in `videoParts` through `VideoPartModel.fromJson(vpMap).toJson()`.
- Guaranteed that normalized fields `formattedSize`, `formattedDuration`, and `displaySubtitle` are populated in the sanitized lesson map.
- Updated `_formatRemoteItems` to preserve `size`, `fileSize`, `videoBytes`, `duration`, `videoDuration`.

### 4.4 Screen & Widget Updates
- [lib/screens/course_details_screen.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/screens/course_details_screen.dart):
  - Section 2 Recorded Video Parts renders `vModel.title` and `vModel.displaySubtitle` instead of `subStr` containing `0`.
  - Modal arguments populate normalized `formattedSize` and `displaySubtitle`.
- [lib/screens/course_content_screen.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/screens/course_content_screen.dart):
  - Normalized video parts rendering with `VideoPartModel`.
- [lib/screens/courses/widgets/unified_lesson_action_modal.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/screens/courses/widgets/unified_lesson_action_modal.dart):
  - Displays `videoModel.displaySubtitle` (or `vModel.formattedSize • MP4 Video`), removing hardcoded `"0 • MP4 Video"`.
- [lib/models/live_record_model.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/lib/models/live_record_model.dart):
  - Removed fake duration estimation (`duration * 0.45`).
  - Added `Size unavailable` fallback when `fileSizeMb <= 0`.
  - Added `formattedDurationClock` and `formattedDurationMMSS`.

---

## 5. Verification & Test Results

### 5.1 Unit & Regression Suite
Added comprehensive unit tests in [test/video_metadata_display_test.dart](file:///c:/Users/admin/StudioProjects/WCA-admin_portal/test/video_metadata_display_test.dart):
1. `VideoPartModel parses valid size in bytes and duration in seconds`: **Passed** (displays `02:05`, `15.00 MB`, `02:05 • 15.00 MB`).
2. `VideoPartModel handles null or missing metadata safely`: **Passed** (falls back to `'Size unavailable'`, duration `null`).
3. `VideoPartModel rejects zero and '0 MB' values`: **Passed** (zeroes correctly rejected; displays `'Size unavailable'`).
4. `VideoPartModel correctly formats various byte scales`: **Passed** (500 B -> `500 B`, 500 KB -> `500.00 KB`, 1.5 GB -> `1.50 GB`).
5. `VideoPartModel formats hours duration as hh:mm:ss`: **Passed** (3725s -> `01:02:05`).
6. `CourseApiService sanitizeLessonMap normalizes videoParts without zero subtitle`: **Passed**.
7. `LiveRecordModel formattedFileSize avoids fake estimates and displays Size unavailable`: **Passed**.
8. `VideoPartModel handles string numeric fields`: **Passed**.
9. `VideoMetadataResolver duration cache operates correctly`: **Passed**.

**Test Command:**
```powershell
flutter test test/video_metadata_display_test.dart
```
**Exit Code:** `0`  
**Output:** `00:01 +9: All tests passed!`

**Full Workspace Suite:**
```powershell
flutter test
```
**Exit Code:** `0`  
**Output:** `00:01 +33: All tests passed!`

### 5.3 Production Web Build
```powershell
flutter build web --release
```
**Exit Code:** `0`  
**Output:** `√ Built build\web (81.3s)`  
**Result:** Verified clean production web compilation without errors.

---

## 6. Backend Recommendations (For Future Implementation)

While the frontend now safely parses all metadata and extracts duration in the browser, persisting metadata server-side upon upload is highly recommended:
1. **Extract Metadata at Ingestion / Transcoding:**
   - Use `ffprobe` (or AWS MediaConvert/Cloudflare Stream webhooks) to extract `duration`, `bitrate`, and `format.size` immediately after video upload.
2. **Store Canonical Fields in Database:**
   - Store `duration` (integer seconds or float) and `fileSize` (integer bytes) directly in MongoDB lesson documents (`curriculum.lessons.videoParts`).
3. **Avoid Defaulting `subtitle: 0`:**
   - Legacy backend scripts or schema defaults should not populate `subtitle` with `0` when unset.
