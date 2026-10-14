import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'course_api_service.dart';

/// Centralized service to manage Live Records ingestion, persistence, and state updates.
class LiveRecordsService {
  LiveRecordsService._internal();
  static final LiveRecordsService instance = LiveRecordsService._internal();

  final CourseApiService _apiService = CourseApiService();
  static const String _storageKey = 'homeopathy_live_records_local_cache_v1';

  final List<LiveRecordModel> _cachedRecords = [];

  Future<List<LiveRecordModel>>? _inFlightRequest;

  /// Fetch combined live records from backend API and local persistence with in-flight deduplication.
  Future<List<LiveRecordModel>> getLiveRecords({bool forceRefresh = false}) {
    if (!forceRefresh && _cachedRecords.isNotEmpty) {
      return Future.value(List<LiveRecordModel>.from(_cachedRecords));
    }
    if (_inFlightRequest != null) {
      debugPrint(
        '[LiveRecordsService] Deduplicating in-flight getLiveRecords request',
      );
      return _inFlightRequest!;
    }
    _inFlightRequest = _loadLiveRecordsInternal(forceRefresh: forceRefresh)
        .whenComplete(() {
          _inFlightRequest = null;
        });
    return _inFlightRequest!;
  }

  Future<List<LiveRecordModel>> _loadLiveRecordsInternal({
    bool forceRefresh = false,
  }) async {
    final localRecords = await _loadFromPreferences();

    List<LiveRecordModel> remoteRecords = [];
    try {
      remoteRecords = await _apiService.getLiveRecords();
      debugPrint(
        '[LiveRecordsService] Fetched ${remoteRecords.length} records from backend.',
      );
    } catch (e) {
      debugPrint(
        '[LiveRecordsService] Remote fetch error (using local cache): $e',
      );
    }

    // Merge strategy:
    // 1. Start with remote records.
    // 2. Add local records that don't match any remote record by ID or lessonId.
    // 3. For matching records, if the local one has a recorded file while the remote one doesn't, keep local.
    final Map<String, LiveRecordModel> mergedMap = {};

    for (final remote in remoteRecords) {
      final key = remote.id.isNotEmpty
          ? remote.id
          : '${remote.lessonId}_${remote.liveClassUrl}';
      mergedMap[key] = remote;
    }

    for (final local in localRecords) {
      final key = local.id.isNotEmpty
          ? local.id
          : '${local.lessonId}_${local.liveClassUrl}';
      if (mergedMap.containsKey(key)) {
        // If local has recording data or was updated, prioritize local recording info
        final existing = mergedMap[key]!;
        if (local.hasRecording && !existing.hasRecording) {
          mergedMap[key] = existing.copyWith(
            recordingFileUrl: local.recordingFileUrl,
            duration: local.duration > 0 ? local.duration : existing.duration,
            status: local.status,
          );
        }
      } else {
        // Check if matching by lessonId alone
        final matchByLesson = mergedMap.values.any(
          (r) => r.lessonId.isNotEmpty && r.lessonId == local.lessonId,
        );
        if (!matchByLesson) {
          mergedMap[key] = local;
        }
      }
    }

    _cachedRecords.clear();
    _cachedRecords.addAll(mergedMap.values.toList());

    // Sort newest first
    _cachedRecords.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });

    return List<LiveRecordModel>.from(_cachedRecords);
  }

  /// Trigger POST /api/recordings with the exact required body:
  /// {
  ///   "courseName": "...",
  ///   "moduleName": "...",
  ///   "lessonTitle": "...",
  ///   "streamUrl": "...",
  ///   "status": "pending"
  /// }
  Future<LiveRecordModel> createRecording({
    required String courseName,
    required String moduleName,
    required String lessonTitle,
    required String streamUrl,
    String status = 'pending',
    String? courseId,
    String? moduleId,
    String? lessonId,
  }) async {
    debugPrint(
      '[LiveRecordsService] createRecording triggered for "$lessonTitle"',
    );

    String recordId = 'rec_${DateTime.now().millisecondsSinceEpoch}';
    LiveRecordModel? remoteRecord;

    try {
      final responseData = await _apiService.createRecording(
        courseName: courseName,
        moduleName: moduleName,
        lessonTitle: lessonTitle,
        streamUrl: streamUrl,
        status: status,
        courseId: courseId,
        moduleId: moduleId,
        lessonId: lessonId,
      );

      final recordMap = responseData['data'] is Map<String, dynamic>
          ? responseData['data'] as Map<String, dynamic>
          : (responseData['recording'] is Map<String, dynamic>
                ? responseData['recording'] as Map<String, dynamic>
                : (responseData['record'] is Map<String, dynamic>
                      ? responseData['record'] as Map<String, dynamic>
                      : responseData));

      if (recordMap.isNotEmpty &&
          (recordMap['_id'] != null ||
              recordMap['id'] != null ||
              recordMap['courseName'] != null)) {
        remoteRecord = LiveRecordModel.fromJson(recordMap);
        if (remoteRecord.id.isNotEmpty) {
          recordId = remoteRecord.id;
        }
      }
    } catch (e) {
      debugPrint('[LiveRecordsService] Backend createRecording warning: $e');
    }

    final finalRecord =
        remoteRecord ??
        LiveRecordModel(
          id: recordId,
          courseId: courseId ?? '',
          courseTitle: courseName,
          moduleId: moduleId ?? '',
          moduleName: moduleName,
          lessonId: lessonId ?? 'l-${DateTime.now().millisecondsSinceEpoch}',
          lessonTitle: lessonTitle,
          liveClassUrl: streamUrl,
          status: status,
          createdAt: DateTime.now(),
        );

    // Save to local cache
    await saveLiveRecord(finalRecord, skipBackendPost: true);
    return finalRecord;
  }

  /// Ingest a newly created lesson flagged for recording.
  Future<void> saveLiveRecord(
    LiveRecordModel record, {
    bool skipBackendPost = false,
  }) async {
    debugPrint(
      '[LiveRecordsService] Ingesting new live record: ${record.lessonTitle} (${record.courseTitle})',
    );

    // 1. Add or replace in cached records
    final existingIndex = _cachedRecords.indexWhere(
      (r) =>
          (r.id.isNotEmpty && r.id == record.id) ||
          (r.lessonId.isNotEmpty && r.lessonId == record.lessonId),
    );

    if (existingIndex >= 0) {
      _cachedRecords[existingIndex] = record;
    } else {
      _cachedRecords.insert(0, record);
    }

    // 2. Persist to local storage
    await _saveToPreferences(_cachedRecords);

    // 3. Proactively push to backend /api/recordings if not already posted
    if (!skipBackendPost) {
      try {
        await _apiService.createRecording(
          courseName: record.courseTitle,
          moduleName: record.moduleName,
          lessonTitle: record.lessonTitle,
          streamUrl: record.liveClassUrl,
          status: record.status.isNotEmpty
              ? record.status.toLowerCase()
              : 'pending',
          courseId: record.courseId,
          moduleId: record.moduleId,
          lessonId: record.lessonId,
        );
      } catch (e) {
        debugPrint('[LiveRecordsService] Proactive backend POST warning: $e');
      }
    }
  }

  /// PATCH /api/recordings/:id/status
  Future<void> patchRecordingStatus(String recordingId, String status) async {
    if (recordingId.isNotEmpty && !recordingId.startsWith('rec_')) {
      try {
        await _apiService.patchRecordingStatus(
          recordingId: recordingId,
          status: status,
        );
      } catch (e) {
        debugPrint('[LiveRecordsService] patchRecordingStatus error: $e');
      }
    }
  }

  /// POST /api/recordings/:id/upload
  ///
  /// Returns a map containing:
  ///   - `url` (String): the accessible video URL (signed S3 URL or Cloudinary URL)
  ///   - `s3Key` (String): the S3 object key, non-empty for S3 recordings
  ///   - `storageProvider` (String): "s3" or "cloudinary"
  ///
  /// Returns null on failure and sets [lastUploadError] with the backend error.
  String? lastUploadError;

  Future<Map<String, dynamic>?> uploadRecording({
    required String recordId,
    List<int>? bytes,
    String? directS3Key,
    String? directUrl,
    String filename = 'recording.mp4',
    String? contentType,
    int? duration,
    double? fileSizeMb,
  }) async {
    lastUploadError = null;
    if (recordId.isNotEmpty && !recordId.startsWith('rec_')) {
      try {
        final res = await _apiService.uploadRecordingFile(
          recordingId: recordId,
          bytes: bytes,
          s3Key: directS3Key,
          directUrl: directUrl,
          filename: filename,
          contentType: contentType,
          duration: duration,
          fileSizeMb: fileSizeMb,
        );
        // Extract video URL — prefer secure_url / url / fileUrl (backend returns all)
        final url =
            res['secure_url'] ??
            res['url'] ??
            res['fileUrl'] ??
            res['secureUrl'] ??
            res['recordedVideoUrl'] ??
            res['recordingFileUrl'] ??
            res['videoUrl'] ??
            res['mediaUrl'] ??
            res['data']?['secure_url'] ??
            res['data']?['url'] ??
            res['data']?['fileUrl'] ??
            res['data']?['secureUrl'] ??
            res['data']?['recordedVideoUrl'] ??
            res['data']?['recordingFileUrl'] ??
            res['data']?['videoUrl'] ??
            res['data']?['mediaUrl'];
        final candidate = url?.toString().trim() ?? '';
        final parsed = Uri.tryParse(candidate);
        final isValidUrl =
            parsed != null &&
            (parsed.scheme == 'https' || parsed.scheme == 'http') &&
            parsed.host.isNotEmpty;

        // Extract S3 metadata
        final s3Key =
            (res['s3Key'] ?? res['key'] ?? res['data']?['s3Key'] ?? res['data']?['key'])
                ?.toString()
                .trim() ??
            '';
        final storageProvider =
            (res['storageProvider'] ?? res['data']?['storageProvider'])
                ?.toString()
                .trim() ??
            '';

        // Success criteria: valid URL  OR  s3Key present (S3 private recordings
        // may return only a key without a publicly accessible URL)
        if (isValidUrl || s3Key.isNotEmpty) {
          return {
            'url': candidate,
            's3Key': s3Key,
            'storageProvider': storageProvider.isNotEmpty
                ? storageProvider
                : (s3Key.isNotEmpty ? 's3' : ''),
            // Pass through full response for any extra fields callers may need
            ...res,
          };
        }
        // Received a response but no usable URL or key
        lastUploadError = 'The server returned a success response but no video URL or S3 key was found.';
        debugPrint('[LiveRecordsService] uploadRecording: no usable URL/key. Response: $res');
      } catch (e) {
        lastUploadError = e.toString().replaceFirst('Exception: ', '');
        debugPrint('[LiveRecordsService] uploadRecording error: $e');
      }
    } else if (recordId.startsWith('rec_')) {
      lastUploadError = 'This recording has a temporary local ID and has not been saved to the server yet. Please refresh and try again.';
    }
    return null;
  }


  /// Update an existing record (e.g. after stopping a recording or updating metadata).
  Future<void> updateLiveRecord(LiveRecordModel updatedRecord) async {
    final index = _cachedRecords.indexWhere(
      (r) =>
          (r.id.isNotEmpty && r.id == updatedRecord.id) ||
          (r.lessonId.isNotEmpty && r.lessonId == updatedRecord.lessonId),
    );

    if (index >= 0) {
      _cachedRecords[index] = updatedRecord;
    } else {
      _cachedRecords.insert(0, updatedRecord);
    }

    await _saveToPreferences(_cachedRecords);

    // Sync status/recordingUrl with backend if remote ID exists
    if (updatedRecord.id.isNotEmpty && !updatedRecord.id.startsWith('rec_')) {
      try {
        await _apiService.updateRecordingStatus(
          recordingId: updatedRecord.id,
          status: updatedRecord.status,
          recordingFileUrl: updatedRecord.recordingFileUrl,
          duration: updatedRecord.duration,
        );
      } catch (e) {
        debugPrint('[LiveRecordsService] Backend update status warning: $e');
      }
    }
  }

  /// Delete a record from both local cache and backend.
  ///
  /// For HTTP 200/204: deletes from backend and local cache.
  /// For HTTP 404: the record no longer exists on backend (stale), so it is safely
  /// removed from local in-memory cache and SharedPreferences.
  /// For HTTP 401/403/500 or network errors: throws exception and preserves cache.
  Future<bool> deleteLiveRecord(LiveRecordModel record, {http.Client? client}) async {
    final recordingId = record.id.trim();
    if (recordingId.isNotEmpty) {
      try {
        final success = await _apiService.deleteRecording(recordingId, client: client);
        if (!success) {
          return false;
        }
      } on CourseApiException catch (e) {
        if (e.statusCode == 404) {
          // Stale record: record no longer exists on backend. Safely remove from local cache.
          debugPrint(
            '[LiveRecordsService] Recording $recordingId returned 404 (not found). Cleaning up stale local record.',
          );
        } else {
          rethrow;
        }
      }
    }

    _cachedRecords.removeWhere(
      (r) =>
          (r.id.isNotEmpty && r.id == record.id) ||
          (r.lessonId.isNotEmpty && r.lessonId == record.lessonId),
    );

    await _saveToPreferences(_cachedRecords);
    return true;
  }

  // --- Private SharedPreferences Helpers ---

  Future<List<LiveRecordModel>> _loadFromPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawJson = prefs.getString(_storageKey);
      if (rawJson == null || rawJson.isEmpty) return [];

      final decoded = json.decode(rawJson);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (item) =>
                  LiveRecordModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList();
      }
    } catch (e) {
      debugPrint('[LiveRecordsService] Error loading local cache: $e');
    }
    return [];
  }

  Future<void> _saveToPreferences(List<LiveRecordModel> records) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = json.encode(records.map((r) => r.toJson()).toList());
      await prefs.setString(_storageKey, serialized);
    } catch (e) {
      debugPrint('[LiveRecordsService] Error saving local cache: $e');
    }
  }
}
