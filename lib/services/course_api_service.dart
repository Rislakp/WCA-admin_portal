import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/api_constants.dart';
import '../models/batch_clone_models.dart';
import '../models/course_model.dart';
import '../models/course_enrollment_count.dart';
import '../models/demo_video_model.dart';
import '../models/live_record_model.dart';
import '../models/pagination_meta.dart';
import '../models/pdf_note_model.dart';
import '../models/resource_model.dart';
import '../models/video_part_model.dart';

import '../utils/document_viewer_utils.dart';
import 'auth_service.dart';

/// Custom exception for Course API errors with HTTP status code.
class CourseApiException implements Exception {
  final String message;
  final int statusCode;

  const CourseApiException(this.message, {this.statusCode = 500});

  @override
  String toString() => message;
}

/// Paginated result for [CourseApiService.getCoursesPaginated].
class CoursePaginatedResult {
  final List<CourseModel> courses;
  final PaginationMeta pagination;
  final int? publishedCount;

  const CoursePaginatedResult({
    required this.courses,
    required this.pagination,
    this.publishedCount,
  });
}

/// Centralized API Service for Course, Module, Lesson, Demo Video, and Live Recording management.
class CourseApiService {
  static const Duration _timeout = Duration(seconds: 20);
  final http.Client? _injectedClient;

  CourseApiService({http.Client? client}) : _injectedClient = client;

  static String get _baseUrl => ApiConstants.courses;

  /// Retrieves authorization headers with Bearer token, with SharedPreferences fallback.
  Future<Map<String, String>> _getAuthHeaders() async {
    String? token;
    try {
      token = await AuthService().getToken();
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token =
            prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('[CourseApiService] Error retrieving fallback token: $e');
      }
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// Public accessor for auth headers.
  Future<Map<String, String>> getAuthHeaders() => _getAuthHeaders();

  Future<http.Response> _clientGet(Uri url, Map<String, String> headers) =>
      (_injectedClient != null
              ? _injectedClient.get(url, headers: headers)
              : http.get(url, headers: headers))
          .timeout(_timeout);

  Future<http.Response> _clientPatch(
    Uri url,
    Map<String, String> headers,
    String body,
  ) =>
      (_injectedClient != null
              ? _injectedClient.patch(url, headers: headers, body: body)
              : http.patch(url, headers: headers, body: body))
          .timeout(_timeout);

  // ═══════════════════════════════════════════════════════════════════════════
  // STRUCTURED LOGGING & ERROR EXTRACTION HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  static void _logRequest(
    String method,
    String url, {
    Map<String, String>? headers,
    dynamic body,
  }) {
    debugPrint('─────────────────────────────────────────────────────────────');
    debugPrint('[CourseApiService] >>> $method $url');
    if (headers != null) {
      final sanitizedHeaders = Map<String, String>.from(headers);
      if (sanitizedHeaders.containsKey('Authorization')) {
        sanitizedHeaders['Authorization'] = 'Bearer [HIDDEN]';
      }
      debugPrint('[CourseApiService] Headers: $sanitizedHeaders');
    }
    if (body != null) {
      debugPrint(
        '[CourseApiService] Body/Fields: ${body is String ? body : json.encode(body)}',
      );
    }
    debugPrint('─────────────────────────────────────────────────────────────');
  }

  static void _logFiles(String context, List<http.MultipartFile> files) {
    debugPrint(
      '[CourseApiService] Files attached ($context) [${files.length}]:',
    );
    for (final f in files) {
      debugPrint(
        '   • field: "${f.field}" | filename: "${f.filename}" | length: ${f.length} bytes',
      );
    }
  }

  static void _logResponse(
    String method,
    String url,
    int statusCode,
    String responseBody,
  ) {
    debugPrint('─────────────────────────────────────────────────────────────');
    debugPrint('[CourseApiService] <<< $method $url Status: $statusCode');
    if (responseBody.length > 1000) {
      debugPrint(
        '[CourseApiService] Response (truncated): ${responseBody.substring(0, 1000)}...',
      );
    } else {
      debugPrint('[CourseApiService] Response: $responseBody');
    }
    debugPrint('─────────────────────────────────────────────────────────────');
  }

  /// Extracts human-readable backend error messages from 400/500/etc. responses.
  static String _extractErrorMessage(
    http.Response response, {
    String defaultMsg = 'Request failed',
  }) {
    final status = response.statusCode;

    // HTTP Status Code shortcuts
    if (status == 413) {
      return 'File size exceeds server upload limit. Please use direct storage upload or select a smaller file.';
    }
    if (status == 401) {
      return 'Session expired or unauthorized (401). Please log in again.';
    }
    if (status == 403) {
      return 'Access forbidden (403). Admin permissions required.';
    }
    if (status == 502) {
      return 'Backend service is temporarily unavailable (502 Bad Gateway). The server may be restarting. Please retry in a moment.';
    }
    if (status == 503) {
      return 'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.';
    }
    if (status == 504) {
      return 'Gateway timeout (504). The backend server took too long to respond. Please retry.';
    }
    if (status == 429) {
      return 'Too many requests (429). Please slow down and retry in a moment.';
    }
    if (status == 422) {
      return 'Validation error (422). Please verify the submitted data.';
    }

    try {
      final dynamic decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded['errors'] is List &&
            (decoded['errors'] as List).isNotEmpty) {
          final list = (decoded['errors'] as List).map((e) {
            if (e is Map) return e['msg'] ?? e['message'] ?? e.toString();
            return e.toString();
          }).toList();
          return list.join('; ');
        }
        if (decoded['errors'] is Map) {
          final errMap = decoded['errors'] as Map;
          return errMap.values.join('; ');
        }
        if (decoded['message'] != null &&
            decoded['message'].toString().trim().isNotEmpty) {
          return decoded['message'].toString().trim();
        }
        if (decoded['error'] != null &&
            decoded['error'].toString().trim().isNotEmpty) {
          final err = decoded['error'];
          if (err is Map) {
            return (err['message'] ?? err.toString()).toString();
          }
          return err.toString();
        }
        if (decoded['msg'] != null &&
            decoded['msg'].toString().trim().isNotEmpty) {
          return decoded['msg'].toString().trim();
        }
      }
    } catch (_) {
      // Body was not JSON (e.g. plain text / HTML)
      if (response.body.isNotEmpty && response.body.length < 200) {
        return '${response.body.trim()} (Status $status)';
      }
    }

    return '$defaultMsg (Status $status)';
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ASSET SANITIZATION & MULTIPART HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Checks if an array of asset items contains any local, unuploaded files.
  static bool _hasLocalFile(List<dynamic>? items) {
    return items?.any((item) {
          if (item is! Map) return false;
          final s3Key = (item['s3Key'] ?? item['key'])?.toString().trim();
          if (s3Key != null && s3Key.isNotEmpty) return false;
          final path = (item['localPath'] ?? item['path'])?.toString().trim();
          final bytes = item['bytes'];
          final secureUrl =
              (item['secure_url'] ?? item['secureUrl'] ?? item['url'])
                  ?.toString()
                  .trim();
          final isRemote =
              secureUrl != null &&
              (secureUrl.startsWith('http') ||
                  secureUrl.startsWith('/uploads')) &&
              !secureUrl.contains('doxb5l5vf');
          return (!isRemote && bytes != null) ||
              (!isRemote &&
                  path != null &&
                  path.isNotEmpty &&
                  !path.startsWith('http'));
        }) ??
        false;
  }

  /// Filters out pure local un-uploaded files, returning only valid remote asset maps for JSON body fields.
  /// Prevents local file paths (e.g., 'C:\...') from being stored in the database.
  static List<Map<String, dynamic>> _formatRemoteItems(List<dynamic>? items) {
    if (items == null) return [];
    final List<Map<String, dynamic>> result = [];

    for (final item in items) {
      if (item is Map) {
        final unnested = (item['_doc'] is Map)
            ? (Map<String, dynamic>.from(item['_doc'] as Map)
                ..addAll(Map<String, dynamic>.from(item)))
            : item;
        final s3Key =
            (unnested['s3Key'] ?? unnested['key'])?.toString().trim() ?? '';
        final storageProvider =
            (unnested['storageProvider'] ?? unnested['storage_provider'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
        if (s3Key.isNotEmpty &&
            (storageProvider == 's3' ||
                unnested['s3Key'] != null ||
                unnested['key'] != null)) {
          final title =
              (unnested['title'] ??
                      unnested['name'] ??
                      unnested['fileName'] ??
                      'Resource')
                  .toString()
                  .trim();
          result.add({
            'title': title.isNotEmpty ? title : 'Resource',
            'name': title.isNotEmpty ? title : 'Resource',
            'storageProvider': 's3',
            's3Key': s3Key,
            'key': s3Key,
            'resourceType':
                (unnested['resourceType'] ??
                        unnested['resource_type'] ??
                        unnested['type'] ??
                        'auto')
                    .toString(),
            if (unnested['contentType'] != null)
              'contentType': unnested['contentType'].toString(),
            if (unnested['mimetype'] != null)
              'mimetype': unnested['mimetype'].toString(),
            'fileName':
                (unnested['fileName'] ?? unnested['originalFileName'] ?? title)
                    .toString(),
            'originalFileName':
                (unnested['originalFileName'] ?? unnested['fileName'] ?? title)
                    .toString(),
            if (unnested['fileSize'] != null) 'fileSize': unnested['fileSize'],
            if (unnested['size'] != null) 'size': unnested['size'],
            if (unnested['videoBytes'] != null)
              'videoBytes': unnested['videoBytes'],
            if (unnested['duration'] != null) 'duration': unnested['duration'],
            if (unnested['videoDuration'] != null)
              'videoDuration': unnested['videoDuration'],
            if (unnested['videoFormat'] != null)
              'videoFormat': unnested['videoFormat'].toString(),
            if (unnested['uploadStatus'] != null)
              'uploadStatus': unnested['uploadStatus'].toString(),
          });
          continue;
        }

        final localPath = (item['localPath'] ?? item['path'])
            ?.toString()
            .trim();
        final bytes = item['bytes'];
        final rawUrl =
            (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? '')
                .toString()
                .trim();

        final bool isPureLocal =
            (bytes != null ||
                (localPath != null &&
                    localPath.isNotEmpty &&
                    !localPath.startsWith('http') &&
                    !localPath.startsWith('/uploads'))) &&
            !rawUrl.startsWith('http') &&
            !rawUrl.startsWith('/uploads');

        if (isPureLocal) {
          // Will be streamed in request.files -> skip from JSON body array
          continue;
        }

        final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? rawUrl)
            .toString()
            .trim();
        final effectiveUrl = secureUrl.isNotEmpty ? secureUrl : rawUrl;
        final title = (item['title'] ?? item['name'] ?? 'Resource')
            .toString()
            .trim();
        final publicId = (item['public_id'] ?? item['publicId'] ?? '')
            .toString()
            .trim();
        final resourceType =
            (item['resource_type'] ?? item['resourceType'] ?? 'auto')
                .toString()
                .trim();
        final category = (item['category'] ?? '').toString().trim();

        if (effectiveUrl.isNotEmpty) {
          result.add({
            'url': DocumentViewerUtils.resolveUrl(effectiveUrl),
            'title': title.isNotEmpty ? title : 'Resource',
            'public_id': publicId,
            'secure_url': DocumentViewerUtils.resolveUrl(
              secureUrl.isNotEmpty ? secureUrl : effectiveUrl,
            ),
            'resource_type': resourceType,
            if (category.isNotEmpty) 'category': category,
            if (item['size'] != null) 'size': item['size'].toString(),
            if (item['fileSize'] != null)
              'fileSize': item['fileSize'].toString(),
            if (item['videoBytes'] != null)
              'videoBytes': item['videoBytes'].toString(),
            if (item['duration'] != null)
              'duration': item['duration'].toString(),
            if (item['videoDuration'] != null)
              'videoDuration': item['videoDuration'].toString(),
            if (item['videoFormat'] != null)
              'videoFormat': item['videoFormat'].toString(),
          });
        }
      } else if (item is String && item.trim().isNotEmpty) {
        final str = item.trim();
        if (str.startsWith('http') || str.startsWith('/uploads')) {
          result.add({
            'url': DocumentViewerUtils.resolveUrl(str),
            'title': str.split('/').last,
            'public_id': '',
            'secure_url': DocumentViewerUtils.resolveUrl(str),
            'resource_type': str.endsWith('.mp4') ? 'video' : 'raw',
          });
        }
      }
    }
    return result;
  }

  /// Public accessor to filter and format remote items for JSON serialization.
  static List<Map<String, dynamic>> formatRemoteItems(List<dynamic>? items) =>
      _formatRemoteItems(items);

  /// Sanitizes raw lesson data from API response or database subdocuments,
  /// unwrapping Mongoose `_doc` metadata and ensuring S3 video resources are synthesized.
  static Map<String, dynamic> sanitizeLessonData(
    Map<String, dynamic> rawLesson,
  ) => _sanitizeLessonMap(rawLesson);

  /// Appends local files from an items list to an [http.MultipartRequest].
  static Future<void> _addLocalFiles(
    http.MultipartRequest request,
    String fieldName,
    List<dynamic>? items,
  ) async {
    if (items == null) return;

    for (final item in items) {
      if (item is! Map) continue;
      final s3Key = (item['s3Key'] ?? item['key'])?.toString().trim() ?? '';
      if (s3Key.isNotEmpty) continue;
      final path = (item['localPath'] ?? item['path'])?.toString().trim();
      final bytes = item['bytes'];
      final rawUrl =
          (item['secure_url'] ?? item['secureUrl'] ?? item['url'])
              ?.toString()
              .trim() ??
          '';
      final filename =
          (item['name'] ?? item['title'])?.toString().trim() ?? 'file';

      // Skip already-hosted remote files (do not skip if placeholder or if local content exists)
      if ((rawUrl.startsWith('http') || rawUrl.startsWith('/uploads')) &&
          !rawUrl.contains('doxb5l5vf') &&
          bytes == null &&
          (path == null || path.isEmpty || path.startsWith('http'))) {
        continue;
      }

      if (bytes != null && bytes is List<int>) {
        request.files.add(
          http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
        );
      } else if (!kIsWeb &&
          path != null &&
          path.isNotEmpty &&
          !path.startsWith('http')) {
        request.files.add(
          await http.MultipartFile.fromPath(
            fieldName,
            path,
            filename: filename,
          ),
        );
      }
    }
  }

  /// Normalizes a single lesson map from backend response to ensure null-safe and robust properties.
  static Map<String, dynamic> sanitizeLessonMap(Map<String, dynamic> raw) =>
      _sanitizeLessonMap(raw);
  @visibleForTesting
  static Map<String, dynamic> sanitizeLessonMapForTesting(Map<String, dynamic> raw) =>
      _sanitizeLessonMap(raw);

  static Map<String, dynamic> _sanitizeLessonMap(Map<String, dynamic> raw) {
    final unnestedRaw = (raw['_doc'] is Map)
        ? (Map<String, dynamic>.from(raw['_doc'] as Map)..addAll(raw))
        : raw;
    final sanitized = Map<String, dynamic>.from(unnestedRaw);

    // 1. Normalized ID
    final id =
        (unnestedRaw['_id'] ??
                unnestedRaw['id'] ??
                unnestedRaw['lessonId'] ??
                '')
            .toString();
    sanitized['_id'] = id;
    sanitized['id'] = id;

    // 2. Normalized Title & Type
    final title =
        (unnestedRaw['lessonTitle'] ??
                unnestedRaw['title'] ??
                unnestedRaw['name'] ??
                'Untitled Lesson')
            .toString();
    sanitized['lessonTitle'] = title;
    sanitized['title'] = title;

    final type =
        (unnestedRaw['lessonType'] ?? unnestedRaw['type'] ?? 'Recorded Video')
            .toString();
    sanitized['lessonType'] = type;
    sanitized['type'] = type;

    sanitized['durationOrPages'] =
        (unnestedRaw['durationOrPages'] ??
                unnestedRaw['duration'] ??
                unnestedRaw['pages'] ??
                '')
            .toString();
    sanitized['description'] = (unnestedRaw['description'] ?? '').toString();
    String meetingUrl =
        (unnestedRaw['meetingUrl'] ??
                unnestedRaw['liveLink'] ??
                unnestedRaw['meetingLink'] ??
                '')
            .toString()
            .trim();
    if (DocumentViewerUtils.isMediaOrRecordingUrl(meetingUrl)) {
      meetingUrl = '';
    }
    if (meetingUrl.isEmpty) {
      final cand = (unnestedRaw['mediaUrlOrPath'] ??
              unnestedRaw['fileOrLink'] ??
              unnestedRaw['url'])
          ?.toString()
          .trim() ??
          '';
      if (DocumentViewerUtils.isMeetingUrl(cand) &&
          !DocumentViewerUtils.isMediaOrRecordingUrl(cand)) {
        meetingUrl = cand;
      }
    }
    sanitized['meetingUrl'] = meetingUrl;
    sanitized['status'] = (unnestedRaw['status'] ?? 'Published').toString();

    final rawAccessState =
        (unnestedRaw['accessState'] ?? unnestedRaw['defaultAccessState'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final bool resolvedLocked =
        unnestedRaw['isLocked'] == true || rawAccessState == 'locked';
    final String normalizedAccessState =
        (rawAccessState == 'locked' || rawAccessState == 'scheduled')
            ? rawAccessState
            : (resolvedLocked ? 'locked' : 'unlocked');
    final rawUnlockAt =
        (unnestedRaw['unlockAt'] ?? unnestedRaw['defaultUnlockAt'])
            ?.toString()
            .trim();
    sanitized['accessState'] = normalizedAccessState;
    sanitized['unlockAt'] =
        (rawUnlockAt != null && rawUnlockAt.isNotEmpty) ? rawUnlockAt : null;
    sanitized['isLocked'] = resolvedLocked;

    // 3. Normalized Video Parts Array
    final rawVideoParts = unnestedRaw['videoParts'];
    final List<Map<String, dynamic>> cleanVideoParts = [];
    if (rawVideoParts is List) {
      for (final vp in rawVideoParts) {
        if (vp is Map) {
          final unnestedVp = (vp['_doc'] is Map)
              ? (Map<String, dynamic>.from(vp['_doc'] as Map)
                  ..addAll(Map<String, dynamic>.from(vp)))
              : Map<String, dynamic>.from(vp);
          final vpMap = unnestedVp;
          final s3Key = (vpMap['s3Key'] ?? vpMap['key'])?.toString().trim();
          final rawUrl =
              (vpMap['fileUrl'] ??
                      vpMap['url'] ??
                      vpMap['secure_url'] ??
                      vpMap['secureUrl'] ??
                      vpMap['documentUrl'] ??
                      vpMap['document_url'] ??
                      vpMap['videoUrl'] ??
                      vpMap['path'] ??
                      '')
                  .toString()
                  .trim();
          final isMeeting = DocumentViewerUtils.isMeetingUrl(rawUrl) ||
              (meetingUrl.isNotEmpty && rawUrl == meetingUrl);
          final hasValidS3 = (s3Key != null &&
              s3Key.isNotEmpty &&
              DocumentViewerUtils.isValidVideoS3Key(s3Key) &&
              (meetingUrl.isEmpty || (!meetingUrl.contains(s3Key) && s3Key != meetingUrl)));
          final hasValidUrl = rawUrl.isNotEmpty &&
              !isMeeting &&
              !DocumentViewerUtils.isMeetingUrl(rawUrl);
          if (!hasValidS3 && !hasValidUrl) continue;

          final resolvedUrl = DocumentViewerUtils.resolveUrl(rawUrl);
          final url = resolvedUrl.isNotEmpty ? resolvedUrl : (s3Key ?? '');
          final partTitle =
              (vpMap['title'] ??
                      vpMap['name'] ??
                      vpMap['fileName'] ??
                      'Video Part')
                  .toString();
          final videoModel = VideoPartModel.fromJson(vpMap);
          cleanVideoParts.add({
            ...vpMap,
            'title': partTitle,
            'url': url,
            'fileUrl': url,
            'secure_url': url,
            if (s3Key != null && s3Key.isNotEmpty) 's3Key': s3Key,
            if (s3Key != null && s3Key.isNotEmpty) 'storageProvider': 's3',
            'public_id': (vpMap['public_id'] ?? vpMap['publicId'] ?? '')
                .toString(),
            'resource_type':
                (vpMap['resource_type'] ?? vpMap['resourceType'] ?? 'video')
                    .toString(),
            ...videoModel.toJson(),
            'formattedSize': videoModel.formattedSize,
            'formattedDuration': videoModel.formattedDuration,
            'subtitle': videoModel.displaySubtitle,
            'sizeStr': videoModel.formattedSize,
          });
        } else if (vp is String && vp.trim().isNotEmpty) {
          final str = vp.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          final url = DocumentViewerUtils.resolveUrl(str);
          final videoModel = VideoPartModel.fromJson({
            'url': url,
            'title': url.split('/').last,
          });
          cleanVideoParts.add({
            ...videoModel.toJson(),
            'formattedSize': videoModel.formattedSize,
            'formattedDuration': videoModel.formattedDuration,
            'subtitle': videoModel.displaySubtitle,
            'sizeStr': videoModel.formattedSize,
            'title': url.split('/').last,
            'url': url,
            'fileUrl': url,
            'secure_url': url,
            'public_id': '',
            'resource_type': 'video',
          });
        }
      }
    }

    if (cleanVideoParts.isEmpty) {
      final s3Key = (unnestedRaw['s3Key'] ?? unnestedRaw['videoS3Key'])
          ?.toString()
          .trim();
      if (s3Key != null &&
          s3Key.isNotEmpty &&
          DocumentViewerUtils.isValidVideoS3Key(s3Key) &&
          (meetingUrl.isEmpty || !meetingUrl.contains(s3Key))) {
        final videoModel = VideoPartModel.fromJson({
          'title': title.isNotEmpty ? title : 'Video Part',
          's3Key': s3Key,
          'storageProvider': 's3',
          'resourceType': 'video',
          'url': s3Key,
        });
        cleanVideoParts.add(videoModel.toJson());
      }
    }

    sanitized['videoParts'] = cleanVideoParts;

    final lessonS3Key =
        (unnestedRaw['s3Key'] ??
                unnestedRaw['videoS3Key'] ??
                (cleanVideoParts.isNotEmpty
                    ? cleanVideoParts.first['s3Key']
                    : null))
            ?.toString()
            .trim();
    if (lessonS3Key != null && lessonS3Key.isNotEmpty) {
      sanitized['s3Key'] = lessonS3Key;
      sanitized['videoS3Key'] = lessonS3Key;
      sanitized['storageProvider'] = 's3';
    }

    // 4. Normalized PDF Notes Array
    final rawPdfNotes =
        unnestedRaw['pdfNotes'] ??
        unnestedRaw['pdfFiles'] ??
        unnestedRaw['pdfAttachments'];
    final List<Map<String, dynamic>> cleanPdfNotes = [];
    if (rawPdfNotes is List) {
      for (final p in rawPdfNotes) {
        if (p is Map) {
          final pMap = (p['_doc'] is Map)
              ? (Map<String, dynamic>.from(p['_doc'] as Map)
                  ..addAll(Map<String, dynamic>.from(p)))
              : Map<String, dynamic>.from(p);
          final s3Key = (pMap['s3Key'] ?? pMap['key'])?.toString().trim();
          final pubId = (pMap['public_id'] ?? pMap['publicId'] ?? '')
              .toString()
              .trim();
          final rawUrl = (pMap['fileUrl'] ??
                  pMap['url'] ??
                  pMap['secure_url'] ??
                  pMap['secureUrl'] ??
                  pMap['documentUrl'] ??
                  pMap['document_url'] ??
                  pMap['pdfUrl'] ??
                  pMap['path'] ??
                  '')
              .toString()
              .trim();
          final isMeeting = DocumentViewerUtils.isMeetingUrl(rawUrl) ||
              (meetingUrl.isNotEmpty && rawUrl == meetingUrl);
          final hasValid = (s3Key != null && s3Key.isNotEmpty) ||
              pubId.isNotEmpty ||
              (rawUrl.isNotEmpty && !isMeeting);
          if (!hasValid) continue;

          final model = PdfNoteModel.fromJson(pMap);
          cleanPdfNotes.add({
            ...pMap,
            ...model.toJson(),
            'formattedSize': model.formattedSize,
            'sizeStr': model.formattedSize,
          });
        } else if (p is String && p.trim().isNotEmpty) {
          final str = p.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          final url = DocumentViewerUtils.resolveUrl(str);
          final model = PdfNoteModel.fromJson({
            'title': url.split('/').last,
            'url': url,
          });
          cleanPdfNotes.add({
            ...model.toJson(),
            'formattedSize': model.formattedSize,
            'sizeStr': model.formattedSize,
          });
        }
      }
    }
    sanitized['pdfNotes'] = cleanPdfNotes;
    sanitized['pdfFiles'] = cleanPdfNotes;

    // 5. Normalized Attachments Array
    final rawAttachments = unnestedRaw['attachments'];
    final List<Map<String, dynamic>> cleanAttachments = [];
    if (rawAttachments is List) {
      for (final a in rawAttachments) {
        if (a is Map) {
          final aMap = (a['_doc'] is Map)
              ? (Map<String, dynamic>.from(a['_doc'] as Map)
                  ..addAll(Map<String, dynamic>.from(a)))
              : Map<String, dynamic>.from(a);
          final s3Key = (aMap['s3Key'] ?? aMap['key'])?.toString().trim();
          final pubId = (aMap['public_id'] ?? aMap['publicId'] ?? '')
              .toString()
              .trim();
          final rawUrl = (aMap['fileUrl'] ??
                  aMap['url'] ??
                  aMap['secure_url'] ??
                  aMap['secureUrl'] ??
                  aMap['documentUrl'] ??
                  aMap['document_url'] ??
                  aMap['path'] ??
                  '')
              .toString()
              .trim();
          final isMeeting = DocumentViewerUtils.isMeetingUrl(rawUrl) ||
              (meetingUrl.isNotEmpty && rawUrl == meetingUrl);
          final hasValid = (s3Key != null && s3Key.isNotEmpty) ||
              pubId.isNotEmpty ||
              (rawUrl.isNotEmpty && !isMeeting);
          if (!hasValid) continue;

          final model = ResourceModel.fromJson(aMap);
          cleanAttachments.add({
            ...aMap,
            ...model.toJson(),
            'formattedSize': model.formattedSize,
            'sizeStr': model.formattedSize,
          });
        } else if (a is String && a.trim().isNotEmpty) {
          final str = a.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          final url = DocumentViewerUtils.resolveUrl(str);
          final model = ResourceModel.fromJson({
            'title': url.split('/').last,
            'url': url,
          });
          cleanAttachments.add({
            ...model.toJson(),
            'formattedSize': model.formattedSize,
            'sizeStr': model.formattedSize,
          });
        }
      }
    }
    sanitized['attachments'] = cleanAttachments;

    // 6. Preserve assignment resources independently from generic attachments.
    final rawAssignments =
        unnestedRaw['assignmentFiles'] ??
        unnestedRaw['assignments'] ??
        unnestedRaw['taskFiles'];
    final List<Map<String, dynamic>> cleanAssignments = [];
    if (rawAssignments is List) {
      for (final assignment in rawAssignments) {
        if (assignment is Map) {
          final assignmentMap = (assignment['_doc'] is Map)
              ? (Map<String, dynamic>.from(assignment['_doc'] as Map)
                  ..addAll(Map<String, dynamic>.from(assignment)))
              : Map<String, dynamic>.from(assignment);
          final s3Key = (assignmentMap['s3Key'] ?? assignmentMap['key'])
              ?.toString()
              .trim();
          final pubId = (assignmentMap['public_id'] ??
                  assignmentMap['publicId'] ??
                  '')
              .toString()
              .trim();
          final rawUrl =
              (assignmentMap['fileUrl'] ??
                      assignmentMap['url'] ??
                      assignmentMap['secure_url'] ??
                      assignmentMap['secureUrl'] ??
                      assignmentMap['documentUrl'] ??
                      assignmentMap['document_url'] ??
                      assignmentMap['path'] ??
                      '')
                  .toString()
                  .trim();
          final isMeeting = DocumentViewerUtils.isMeetingUrl(rawUrl) ||
              (meetingUrl.isNotEmpty && rawUrl == meetingUrl);
          final hasValid = (s3Key != null && s3Key.isNotEmpty) ||
              pubId.isNotEmpty ||
              (rawUrl.isNotEmpty && !isMeeting);
          if (!hasValid) continue;

          final url = DocumentViewerUtils.resolveUrl(rawUrl);
          final title =
              (assignmentMap['title'] ?? assignmentMap['name'] ?? 'Assignment')
                  .toString();
          cleanAssignments.add({
            ...assignmentMap,
            'title': title,
            'name': title,
            'url': url.isNotEmpty ? url : (s3Key ?? ''),
            'fileUrl': url.isNotEmpty ? url : (s3Key ?? ''),
            'documentUrl': url.isNotEmpty ? url : (s3Key ?? ''),
            'secure_url': url.isNotEmpty ? url : (s3Key ?? ''),
            'public_id': pubId,
            'resource_type': (assignmentMap['resource_type'] ??
                    assignmentMap['resourceType'] ??
                    'raw')
                .toString(),
            'category': 'assignment',
          });
        } else if (assignment is String && assignment.trim().isNotEmpty) {
          final str = assignment.trim();
          if (DocumentViewerUtils.isMeetingUrl(str) ||
              (meetingUrl.isNotEmpty && str == meetingUrl)) {
            continue;
          }
          final url = DocumentViewerUtils.resolveUrl(str);
          cleanAssignments.add({
            'title': url.split('/').last,
            'name': url.split('/').last,
            'url': url,
            'fileUrl': url,
            'documentUrl': url,
            'secure_url': url,
            'public_id': '',
            'resource_type': 'raw',
            'category': 'assignment',
          });
        }
      }
    }
    sanitized['assignmentFiles'] = cleanAssignments;
    sanitized['assignments'] = cleanAssignments;

    // 7. Canonical Lesson File / Media URLs
    final rawFileUrl =
        (raw['fileUrl'] ??
                raw['url'] ??
                raw['secure_url'] ??
                raw['secureUrl'] ??
                raw['documentUrl'] ??
                raw['document_url'] ??
                raw['pdfUrl'] ??
                raw['videoUrl'] ??
                raw['mediaUrlOrPath'] ??
                raw['mediaUrl'] ??
                raw['fileOrLink'] ??
                raw['path'] ??
                '')
            .toString();
    final resolvedMedia = rawFileUrl.isNotEmpty
        ? DocumentViewerUtils.resolveUrl(rawFileUrl)
        : '';

    sanitized['fileUrl'] =
        raw['fileUrl'] != null && raw['fileUrl'].toString().trim().isNotEmpty
        ? DocumentViewerUtils.resolveUrl(raw['fileUrl'].toString().trim())
        : resolvedMedia;
    sanitized['documentUrl'] =
        raw['documentUrl'] != null &&
            raw['documentUrl'].toString().trim().isNotEmpty
        ? DocumentViewerUtils.resolveUrl(raw['documentUrl'].toString().trim())
        : resolvedMedia;
    sanitized['url'] =
        raw['url'] != null && raw['url'].toString().trim().isNotEmpty
        ? DocumentViewerUtils.resolveUrl(raw['url'].toString().trim())
        : resolvedMedia;
    final String explicitVideoUrl = (raw['videoUrl'] != null &&
            raw['videoUrl'].toString().trim().isNotEmpty &&
            !DocumentViewerUtils.isMeetingUrl(raw['videoUrl'].toString().trim()))
        ? DocumentViewerUtils.resolveUrl(raw['videoUrl'].toString().trim())
        : '';

    sanitized['videoUrl'] = explicitVideoUrl.isNotEmpty
        ? explicitVideoUrl
        : (cleanVideoParts.isNotEmpty
            ? cleanVideoParts.first['url']
            : '');
    sanitized['mediaUrlOrPath'] = cleanVideoParts.isNotEmpty
        ? cleanVideoParts.first['url']
        : (cleanPdfNotes.isNotEmpty
            ? cleanPdfNotes.first['url']
            : (cleanAssignments.isNotEmpty
                ? cleanAssignments.first['url']
                : ''));
    sanitized['fileOrLink'] = sanitized['mediaUrlOrPath'];

    return sanitized;
  }

  /// Whitelisted backend lesson types: Live Class, Recorded Video, PDF Notes, Assignment
  static const List<String> allowedLessonTypes = [
    'Live Class',
    'Recorded Video',
    'PDF Notes',
    'Assignment',
  ];

  static String normalizeLessonType(String? type) {
    if (type == null || type.trim().isEmpty) return 'Recorded Video';
    final raw = type.trim();
    final lower = raw.toLowerCase();

    for (final allowed in allowedLessonTypes) {
      if (allowed.toLowerCase() == lower) {
        return allowed;
      }
    }

    if (lower.contains('live') ||
        lower.contains('stream') ||
        lower.contains('zoom'))
      return 'Live Class';
    if (lower.contains('note') ||
        lower.contains('pdf') ||
        lower.contains('doc') ||
        lower.contains('sheet'))
      return 'PDF Notes';
    if (lower.contains('assign') ||
        lower.contains('task') ||
        lower.contains('homework') ||
        lower.contains('quiz'))
      return 'Assignment';
    if (lower.contains('record') ||
        lower.contains('video') ||
        lower.contains('mp4'))
      return 'Recorded Video';

    return 'Recorded Video';
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. COURSES CRUD
  // ═══════════════════════════════════════════════════════════════════════════

  static Future<List<CourseModel>>? _inFlightCourses;

  /// Fetches a temporary playback URL for a private S3 video. This is not
  /// cached so retries and later playback requests receive a fresh signature.
  Future<String> getS3MediaAccessUrl(String s3Key, {String? courseId}) async {
    final key = s3Key.trim();
    final isAllowedPrefix =
        key.startsWith('videos/') ||
        key.startsWith('live_records/') ||
        key.startsWith('pdfs/') ||
        key.startsWith('images/') ||
        (!key.startsWith('http://') &&
            !key.startsWith('https://') &&
            key.contains('/'));
    if (!isAllowedPrefix ||
        key.contains('..') ||
        key.contains('//') ||
        key.contains('\\') ||
        key.contains('\n') ||
        key.contains('\r')) {
      throw ArgumentError.value(s3Key, 's3Key', 'Invalid S3 video key.');
    }

    final queryParams = <String, String>{'s3Key': key};
    if (courseId != null && courseId.trim().isNotEmpty) {
      queryParams['courseId'] = courseId.trim();
    }

    final url = Uri.parse(
      ApiConstants.s3MediaAccessUrl,
    ).replace(queryParameters: queryParams);
    final headers = await _getAuthHeaders();
    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      if (response.statusCode != 200) {
        throw Exception(
          _extractErrorMessage(
            response,
            defaultMsg: 'Failed to authorize S3 video playback',
          ),
        );
      }

      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('The S3 media API returned an invalid response.');
      }
      final signedUrl = (decoded['url'] ?? '').toString().trim();
      final signedUri = Uri.tryParse(signedUrl);
      if (signedUri == null || !signedUri.hasScheme || signedUrl.isEmpty) {
        throw Exception(
          'The S3 media API did not return a valid playback URL.',
        );
      }
      return signedUrl;
    } catch (error) {
      debugPrint('[CourseApiService] S3 video access URL failed: $error');
      rethrow;
    }
  }

  // GET: Fetch courses GET /api/courses (defaults to all=true for legacy list callers)
  Future<List<CourseModel>> getCourses({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? category,
    bool? all,
  }) async {
    final useAll = all ?? (page == null && limit == null);
    final isDefaultCall =
        _injectedClient == null &&
        useAll &&
        search == null &&
        status == null &&
        category == null;

    if (isDefaultCall && _inFlightCourses != null) {
      debugPrint(
        '[CourseApiService] Deduplicating in-flight getCourses request',
      );
      return _inFlightCourses!;
    }

    final future = getCoursesPaginated(
      page: page ?? 1,
      limit: limit ?? 20,
      search: search,
      status: status,
      category: category,
      all: useAll,
    ).then((res) => res.courses);

    if (!isDefaultCall) {
      return future;
    }

    _inFlightCourses = future;
    try {
      final result = await future;
      return result;
    } finally {
      _inFlightCourses = null;
    }
  }

  // GET: Fetch paginated courses with metadata GET /api/courses
  Future<CoursePaginatedResult> getCoursesPaginated({
    int page = 1,
    int limit = 20,
    String? search,
    String? status,
    String? category,
    bool all = false,
  }) async {
    final queryParameters = <String, String>{};
    if (all) {
      queryParameters['all'] = 'true';
    } else {
      queryParameters['page'] = '$page';
      queryParameters['limit'] = '$limit';
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParameters['search'] = search.trim();
    }
    if (status != null &&
        status.trim().isNotEmpty &&
        status.toLowerCase() != 'all') {
      queryParameters['status'] = status.trim();
    }
    if (category != null &&
        category.trim().isNotEmpty &&
        category != 'All Categories' &&
        category.toLowerCase() != 'all') {
      queryParameters['category'] = category.trim();
    }

    final url = Uri.parse(_baseUrl).replace(queryParameters: queryParameters);
    final headers = await _getAuthHeaders();
    _logRequest('GET', url.toString(), headers: headers);

    try {
      final client = _injectedClient;
      final response = client != null
          ? await client.get(url, headers: headers).timeout(_timeout)
          : await http.get(url, headers: headers).timeout(_timeout);
      _logResponse('GET', url.toString(), response.statusCode, response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];
        dynamic paginationJson;
        int? fallbackTotal;
        int? publishedCount;

        if (decoded is List) {
          rawList = decoded;
          fallbackTotal = decoded.length;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            rawList = decoded['data'];
          } else if (decoded['courses'] is List) {
            rawList = decoded['courses'];
          } else if (decoded['success'] == true && decoded['data'] != null) {
            rawList = decoded['data'] is List
                ? decoded['data']
                : [decoded['data']];
          }

          paginationJson = decoded['pagination'] ?? decoded;
          if (decoded['total'] is int) {
            fallbackTotal = decoded['total'] as int;
          } else if (decoded['total'] != null) {
            fallbackTotal = int.tryParse(decoded['total'].toString());
          }

          final rawPublished =
              decoded['publishedCount'] ??
              (decoded['summary'] is Map
                  ? decoded['summary']['publishedCount']
                  : null);
          if (rawPublished is int) {
            publishedCount = rawPublished;
          } else if (rawPublished != null) {
            publishedCount = int.tryParse(rawPublished.toString());
          }
        }

        final parsedCourses = rawList
            .whereType<Map<String, dynamic>>()
            .map((item) => CourseModel.fromJson(item))
            .toList();

        final effectiveFallbackTotal = fallbackTotal ?? parsedCourses.length;
        final pagination = PaginationMeta.fromJson(
          paginationJson,
          defaultLimit: all
              ? (effectiveFallbackTotal > 0 ? effectiveFallbackTotal : 1)
              : limit,
          fallbackTotal: effectiveFallbackTotal,
        );

        return CoursePaginatedResult(
          courses: parsedCourses,
          pagination: pagination,
          publishedCount: publishedCount,
        );
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to load courses',
        );
        throw Exception(errorMessage);
      }
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. The backend may be starting up — please wait a moment and retry.',
      );
    } catch (e) {
      debugPrint('[CourseApiService] Error in getCoursesPaginated: $e');
      rethrow;
    }
  }

  // GET enrollment counts: GET /api/admin/courses/enrollment-counts
  Future<List<CourseEnrollmentCount>> getCourseEnrollmentCounts() async {
    // The enrollment-counts API is at /api/admin/courses/enrollment-counts
    // _baseUrl is usually /api/courses. Let's build the correct URL.
    final uriStr = _baseUrl.contains('/admin/')
        ? '$_baseUrl/enrollment-counts'
        : _baseUrl.replaceFirst(
            '/api/courses',
            '/api/admin/courses/enrollment-counts',
          );
    final url = Uri.parse(uriStr);

    final headers = await _getAuthHeaders();
    _logRequest('GET Enrollment Counts', url.toString(), headers: headers);

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logResponse(
        'GET Enrollment Counts',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        if (decoded['success'] == true && decoded['data'] is List) {
          return (decoded['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map((item) => CourseEnrollmentCount.fromJson(item))
              .toList();
        }
        return [];
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to load enrollment counts',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in getCourseEnrollmentCounts: $e');
      rethrow;
    }
  }

  // GET single course by ID: GET /api/courses/:id
  Future<CourseModel> getCourseById(String id) async {
    final cleanId = id.trim();
    final url = Uri.parse('$_baseUrl/$cleanId');
    final headers = await _getAuthHeaders();
    _logRequest('GET Single', url.toString(), headers: headers);

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logResponse(
        'GET Single',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final Map<String, dynamic> data =
            responseData['data'] ?? responseData['course'] ?? responseData;
        return CourseModel.fromJson(data);
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Course not found',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in getCourseById: $e');
      rethrow;
    }
  }

  // POST: Create a new course
  Future<CourseModel> createCourse({
    CourseModel? course,
    String? courseTitle,
    String? instructor,
    String? category,
    double? price,
    String duration = '~10 Months',
    String status = 'Published',
    String description = '',
    String? courseBanner,
  }) async {
    final title = (course?.title ?? courseTitle ?? '').trim();
    final instr = (course?.instructor ?? instructor ?? '').trim();
    final cat = (course?.category ?? category ?? '').trim();
    final p = course?.price ?? price ?? 0.0;
    final dur =
        (course != null && course.duration.isNotEmpty
                ? course.duration
                : duration)
            .trim();
    final stat =
        (course != null && course.status.isNotEmpty ? course.status : status)
            .trim();
    final desc = (course?.description ?? description).trim();
    final banner = course?.courseBanner ?? courseBanner;

    final url = Uri.parse(_baseUrl);
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {
      'courseTitle': title,
      if (instr.isNotEmpty) 'instructor': instr,
      'price': p,
      'duration': dur,
      'category': cat,
      'status': stat,
      'description': desc,
    };
    final thumbnailMedia = course?.thumbnailMedia;
    final hasS3Banner =
        thumbnailMedia?['storageProvider']?.toString().toLowerCase() == 's3';
    if (!hasS3Banner && banner != null && banner.trim().isNotEmpty) {
      bodyData['courseBanner'] = banner.trim();
    }
    if (thumbnailMedia != null) {
      bodyData['thumbnailMedia'] = Map<String, dynamic>.from(thumbnailMedia);
    }

    _logRequest('POST', url.toString(), headers: headers, body: bodyData);

    try {
      final response = await http
          .post(url, headers: headers, body: json.encode(bodyData))
          .timeout(_timeout);
      _logResponse('POST', url.toString(), response.statusCode, response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic data =
            responseData['data'] ?? responseData['course'] ?? responseData;
        if (data is Map<String, dynamic>) {
          return CourseModel.fromJson(data);
        }
        return CourseModel(
          id: responseData['courseId'] ?? responseData['_id'] ?? '',
          title: title,
          instructor: instr,
          category: cat,
          price: p,
          duration: dur,
          students: 0,
          status: stat,
          description: desc,
          image: '',
          courseBanner: banner,
          bannerMedia: course?.bannerMedia,
        );
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to create course',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in createCourse: $e');
      rethrow;
    }
  }

  // PUT: Update an existing course
  Future<CourseModel> updateCourse({
    CourseModel? course,
    String? id,
    String? courseTitle,
    String? instructor,
    String? category,
    double? price,
    String? duration,
    String? status,
    String? description,
    String? courseBanner,
  }) async {
    final cleanId = (course?.id ?? id ?? '').trim();
    final title = course?.title ?? courseTitle;
    final instr = course?.instructor ?? instructor;
    final cat = course?.category ?? category;
    final p = course?.price ?? price;
    final dur = course?.duration ?? duration;
    final stat = course?.status ?? status;
    final desc = course?.description ?? description;
    final banner = course?.courseBanner ?? courseBanner;

    final url = Uri.parse('$_baseUrl/$cleanId');
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {};

    if (title != null) bodyData['courseTitle'] = title.trim();
    if (instr != null) bodyData['instructor'] = instr.trim();
    if (cat != null) bodyData['category'] = cat.trim();
    if (p != null) bodyData['price'] = p;
    if (dur != null) bodyData['duration'] = dur.trim();
    if (stat != null) bodyData['status'] = stat.trim();
    if (desc != null) bodyData['description'] = desc.trim();
    final thumbnailMedia = course?.thumbnailMedia;
    final hasS3Banner =
        thumbnailMedia?['storageProvider']?.toString().toLowerCase() == 's3';
    if (!hasS3Banner && banner != null && banner.trim().isNotEmpty) {
      final cleanBanner = banner.trim();
      bodyData['courseBanner'] = cleanBanner;
    }
    if (course != null) {
      bodyData['thumbnailMedia'] = thumbnailMedia == null
          ? null
          : Map<String, dynamic>.from(thumbnailMedia);
    }

    _logRequest('PUT', url.toString(), headers: headers, body: bodyData);

    try {
      final response = await http
          .put(url, headers: headers, body: json.encode(bodyData))
          .timeout(_timeout);
      _logResponse('PUT', url.toString(), response.statusCode, response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic data =
            responseData['data'] ?? responseData['course'] ?? responseData;
        if (data is Map<String, dynamic>) {
          return CourseModel.fromJson(data);
        }
        return await getCourseById(cleanId);
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update course',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateCourse: $e');
      rethrow;
    }
  }

  /// Toggle Publish / Draft status via `PATCH /api/admin/courses/:courseId/publish`.
  Future<CourseModel> togglePublishStatus(CourseModel course) {
    final bool targetPublish = course.status.trim().toLowerCase() != 'published';
    return setPublishStatus(course, publish: targetPublish);
  }

  /// Explicitly sets Publish / Draft status via `PATCH /api/admin/courses/:courseId/publish`.
  Future<CourseModel> setPublishStatus(
    CourseModel course, {
    required bool publish,
  }) async {
    final cleanId = course.id.trim();
    final bool targetPublish = publish;
    final nextStatus = targetPublish ? 'Published' : 'Draft';

    final url = Uri.parse(ApiConstants.adminCoursePublish(cleanId));
    final headers = await _getAuthHeaders();
    final body = json.encode({
      'publish': targetPublish,
      'isDraft': !targetPublish,
      'status': nextStatus,
    });
    _logRequest('PATCH Publish', url.toString(), headers: headers, body: body);

    try {
      final response = await _clientPatch(url, headers, body);
      _logResponse(
        'PATCH Publish',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 404 || response.statusCode == 405) {
        return updateCourse(id: cleanId, status: nextStatus);
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final dynamic data =
              decoded['data'] ?? decoded['course'] ?? decoded;
          if (data is Map<String, dynamic>) {
            final bool serverIsDraft = data['isDraft'] == true ||
                (data['status'] ?? '').toString().trim().toLowerCase() ==
                    'draft';
            final resolvedStatus = (data['status'] ?? '').toString().trim().isNotEmpty
                ? data['status'].toString().trim()
                : (serverIsDraft ? 'Draft' : 'Published');
            if (data.containsKey('title') || data.containsKey('courseTitle')) {
              return CourseModel.fromJson({
                ...data,
                'status': resolvedStatus,
              });
            }
            return course.copyWith(status: resolvedStatus);
          }
        }
        return course.copyWith(status: nextStatus);
      }

      throw Exception(
        _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update publish status (${response.statusCode})',
        ),
      );
    } catch (e) {
      debugPrint('[CourseApiService] Error in togglePublishStatus: $e');
      rethrow;
    }
  }

  /// PATCH `/api/admin/courses/:courseId/modules/:moduleId/access`
  /// Updates per-module access (`unlocked`, `locked`, `scheduled`) and naive IST `unlockAt`.
  Future<ModuleAccessUpdateResponse> updateModuleAccess({
    required String courseId,
    required String moduleId,
    required String accessState,
    DateTime? unlockAt,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final cleanState = accessState.trim().toLowerCase();
    final url = Uri.parse(
      ApiConstants.adminModuleAccess(cleanCourseId, cleanModuleId),
    );
    final headers = await _getAuthHeaders();
    final body = json.encode({
      'accessState': cleanState,
      'unlockAt': (cleanState == 'scheduled' && unlockAt != null)
          ? formatNaiveIstDateTime(unlockAt)
          : null,
    });
    _logRequest('PATCH Module Access', url.toString(), headers: headers, body: body);

    try {
      final response = await _clientPatch(url, headers, body);
      _logResponse(
        'PATCH Module Access',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return ModuleAccessUpdateResponse.fromJson(
            decoded,
            fallbackCourseId: cleanCourseId,
            fallbackModuleId: cleanModuleId,
          );
        }
      }

      throw Exception(
        _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update module access (${response.statusCode})',
        ),
      );
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateModuleAccess: $e');
      rethrow;
    }
  }

  /// PATCH `/api/admin/courses/:courseId/modules/:moduleId/lessons/:lessonId/access`
  /// Updates per-lesson access (`unlocked`, `locked`, `scheduled`) and naive IST `unlockAt`.
  Future<LessonAccessUpdateResponse> updateLessonAccess({
    required String courseId,
    required String moduleId,
    required String lessonId,
    required String accessState,
    DateTime? unlockAt,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final cleanLessonId = lessonId.trim();
    final cleanState = accessState.trim().toLowerCase();
    final primaryUrl = Uri.parse(
      ApiConstants.adminLessonAccess(
        cleanCourseId,
        cleanModuleId,
        cleanLessonId,
      ),
    );
    final headers = await _getAuthHeaders();
    final body = json.encode({
      'accessState': cleanState,
      'isLocked': cleanState == 'locked',
      'unlockAt': (cleanState == 'scheduled' && unlockAt != null)
          ? formatNaiveIstDateTime(unlockAt)
          : null,
    });
    _logRequest(
      'PATCH Lesson Access',
      primaryUrl.toString(),
      headers: headers,
      body: body,
    );

    try {
      var response = await _clientPatch(primaryUrl, headers, body);
      _logResponse(
        'PATCH Lesson Access',
        primaryUrl.toString(),
        response.statusCode,
        response.body,
      );

      if ((response.statusCode == 404 || response.statusCode == 405) &&
          !primaryUrl.path.startsWith('/api/v1/')) {
        final v1Path = primaryUrl.path.replaceFirst('/api/', '/api/v1/');
        final v1Url = primaryUrl.replace(path: v1Path);
        _logRequest(
          'PATCH Lesson Access (v1 fallback)',
          v1Url.toString(),
          headers: headers,
          body: body,
        );
        response = await _clientPatch(v1Url, headers, body);
        _logResponse(
          'PATCH Lesson Access (v1 fallback)',
          v1Url.toString(),
          response.statusCode,
          response.body,
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return LessonAccessUpdateResponse.fromJson(
            decoded,
            fallbackCourseId: cleanCourseId,
            fallbackModuleId: cleanModuleId,
            fallbackLessonId: cleanLessonId,
          );
        }
      }

      throw Exception(
        _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update lesson access (${response.statusCode})',
        ),
      );
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateLessonAccess: $e');
      rethrow;
    }
  }

  // DELETE: Delete a course
  Future<bool> deleteCourse(String id) async {
    final cleanId = id.trim();
    final url = Uri.parse('$_baseUrl/$cleanId');
    final headers = await _getAuthHeaders();
    _logRequest('DELETE', url.toString(), headers: headers);

    try {
      final response = await http
          .delete(url, headers: headers)
          .timeout(_timeout);
      _logResponse(
        'DELETE',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to delete course',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in deleteCourse: $e');
      rethrow;
    }
  }

  /// Clone a course into a new draft batch using the admin clone API.
  /// Returns the ID supplied by the backend's documented batchId/courseId fields.
  Future<String> cloneAdminCourse({
    required String sourceCourseId,
    required String courseTitle,
    required String batchTag,
    DateTime? batchStartDate,
    DateTime? batchEndDate,
  }) async {
    final url = Uri.parse(ApiConstants.cloneAdminCourse(sourceCourseId));
    final headers = await _getAuthHeaders();
    String dateValue(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    final body = <String, dynamic>{
      'courseTitle': courseTitle.trim(),
      'batchTag': batchTag.trim(),
      if (batchStartDate != null) 'batchStartDate': dateValue(batchStartDate),
      if (batchEndDate != null) 'batchEndDate': dateValue(batchEndDate),
    };
    _logRequest('POST', url.toString(), headers: headers, body: body);
    final response = await http
        .post(url, headers: headers, body: json.encode(body))
        .timeout(_timeout);
    _logResponse('POST', url.toString(), response.statusCode, response.body);
    if (response.statusCode == 201) {
      try {
        final decoded = json.decode(response.body);
        final data = decoded is Map ? decoded['data'] : null;
        final id = data is Map ? (data['batchId'] ?? data['courseId']) : null;
        if (decoded is Map && decoded['success'] == true && id is String && id.trim().isNotEmpty) {
          return id.trim();
        }
      } catch (_) {}
      throw Exception('Course was cloned, but the response did not include a valid batchId or courseId.');
    }
    throw Exception(_extractErrorMessage(response, defaultMsg: 'Failed to duplicate course'));
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. MODULES CRUD
  // ═══════════════════════════════════════════════════════════════════════════

  // GET: Fetch modules for a course GET /api/courses/:courseId/modules
  Future<List<CourseModuleItem>> getModules(String courseId) async {
    final cleanCourseId = courseId.trim();
    final url = Uri.parse(ApiConstants.modules(cleanCourseId));
    final headers = await _getAuthHeaders();
    _logRequest('GET Modules', url.toString(), headers: headers);

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logResponse(
        'GET Modules',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return _parseCourseModules(json.decode(response.body));
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to load modules',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in getModules: $e');
      rethrow;
    }
  }

  /// Fetch modules associated with several courses in one request.
  /// The backend accepts comma-separated IDs in the `courseIds` query field.
  Future<List<CourseModuleItem>> getModulesForCourses(
    List<String> courseIds,
  ) async {
    final cleanCourseIds = courseIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (cleanCourseIds.isEmpty) return [];
    if (cleanCourseIds.length == 1) return getModules(cleanCourseIds.first);

    final url = Uri.parse(ApiConstants.modulesForCourses(cleanCourseIds));
    final headers = await _getAuthHeaders();
    _logRequest('GET Modules for Courses', url.toString(), headers: headers);

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logResponse(
        'GET Modules for Courses',
        url.toString(),
        response.statusCode,
        response.body,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return _parseCourseModules(json.decode(response.body));
      }
      throw Exception(
        _extractErrorMessage(response, defaultMsg: 'Failed to load modules'),
      );
    } catch (e) {
      debugPrint('[CourseApiService] Error in getModulesForCourses: $e');
      rethrow;
    }
  }

  List<CourseModuleItem> _parseCourseModules(dynamic decoded) {
    dynamic payload = decoded;
    if (payload is Map) {
      payload = payload['data'] ?? payload;
      if (payload is Map) {
        payload =
            payload['modules'] ??
            (payload['course'] is Map ? payload['course']['modules'] : null) ??
            (payload['courses'] is List ? payload['courses'] : payload);
      }
    }

    final List<dynamic> rawList = payload is List ? payload : [];
    final flattenedModules = <dynamic>[];
    for (final item in rawList) {
      if (item is Map && item['modules'] is List) {
        flattenedModules.addAll(item['modules'] as List);
      } else {
        flattenedModules.add(item);
      }
    }
    return flattenedModules
        .whereType<Map>()
        .map(
          (item) => CourseModuleItem.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  // POST: Create a new module POST /api/courses/:courseId/modules
  Future<CourseModuleItem> addModule({
    required String courseId,
    required String moduleName,
  }) async {
    final cleanCourseId = courseId.trim();
    final url = Uri.parse(ApiConstants.modules(cleanCourseId));
    final headers = await _getAuthHeaders();
    final body = json.encode({
      'moduleName': moduleName.trim(),
      'title': moduleName.trim(),
    });

    _logRequest('POST Module', url.toString(), headers: headers, body: body);

    try {
      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(_timeout);
      _logResponse(
        'POST Module',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final rawModule =
            responseData['module'] ?? responseData['data'] ?? responseData;
        if (rawModule is Map<String, dynamic>) {
          return CourseModuleItem.fromJson(rawModule);
        }
        return CourseModuleItem(
          id:
              responseData['moduleId']?.toString() ??
              responseData['_id']?.toString() ??
              DateTime.now().millisecondsSinceEpoch.toString(),
          title: moduleName,
          lessons: [],
        );
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to create module',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in addModule: $e');
      rethrow;
    }
  }

  // PUT: Update module name PUT /api/courses/:courseId/modules/:moduleId
  Future<Map<String, dynamic>> updateModule({
    required String courseId,
    required String moduleId,
    required String moduleName,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final url = Uri.parse(
      ApiConstants.moduleById(cleanCourseId, cleanModuleId),
    );
    final headers = await _getAuthHeaders();
    final body = json.encode({'moduleName': moduleName.trim()});

    _logRequest('PUT Module', url.toString(), headers: headers, body: body);

    try {
      final response = await http
          .put(url, headers: headers, body: body)
          .timeout(_timeout);
      _logResponse(
        'PUT Module',
        url.toString(),
        response.statusCode,
        response.body,
      );

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update module',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateModule: $e');
      rethrow;
    }
  }

  // DELETE: Delete module DELETE /api/courses/:courseId/modules/:moduleId
  Future<bool> deleteModule({
    required String courseId,
    required String moduleId,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final url = Uri.parse(
      ApiConstants.moduleById(cleanCourseId, cleanModuleId),
    );
    final headers = await _getAuthHeaders();

    _logRequest('DELETE Module', url.toString(), headers: headers);

    try {
      final response = await http
          .delete(url, headers: headers)
          .timeout(_timeout);
      _logResponse(
        'DELETE Module',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to delete module',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in deleteModule: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. LESSONS CRUD (AUDITED & ENHANCED)
  // ═══════════════════════════════════════════════════════════════════════════

  // GET: Fetch all lessons in a module GET /api/courses/:courseId/modules/:moduleId/lessons
  Future<List<Map<String, dynamic>>> getLessons({
    required String courseId,
    required String moduleId,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final url = Uri.parse(ApiConstants.lessons(cleanCourseId, cleanModuleId));
    final headers = await _getAuthHeaders();

    _logRequest('GET Lessons', url.toString(), headers: headers);

    try {
      final response = await _clientGet(url, headers);
      _logResponse(
        'GET Lessons',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];

        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          if (map['data'] is List) {
            rawList = map['data'];
          } else if (map['lessons'] is List) {
            rawList = map['lessons'];
          } else if (map['data'] is Map && map['data']['lessons'] is List) {
            rawList = map['data']['lessons'];
          }
        }

        return rawList
            .whereType<Map>()
            .map((item) => _sanitizeLessonMap(Map<String, dynamic>.from(item)))
            .toList();
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to fetch lessons (${response.statusCode})',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in getLessons: $e');
      rethrow;
    }
  }

  // POST: Add lesson to module POST /api/courses/:courseId/modules/:moduleId/lessons
  Future<Map<String, dynamic>> addLesson({
    required String courseId,
    required String moduleId,
    required String lessonTitle,
    required String lessonType,
    String durationOrPages = '45 mins',
    String status = 'Published',
    String? mediaUrlOrPath,
    List<dynamic> videoParts = const [],
    String? fileOrLink,
    String? meetingUrl,
    bool? hasVideo,
    bool? hasPdfNotes,
    bool? hasAssignment,
    List<dynamic>? pdfNotes,
    List<dynamic>? assignmentFiles,
    List<dynamic>? attachments,
    String? description,
    bool? recordSession,
    String? videoUrl,
    String? videoPublicId,
    String? videoResourceType,
    int? videoDuration,
    int? videoWidth,
    int? videoHeight,
    String? videoFormat,
    int? videoBytes,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final url = Uri.parse(ApiConstants.lessons(cleanCourseId, cleanModuleId));
    final headers = await _getAuthHeaders();

    // 1. Filter out local files from JSON body arrays so only remote URLs are sent
    final List<Map<String, dynamic>> remoteVideoParts = _formatRemoteItems(
      videoParts,
    );
    final List<Map<String, dynamic>> remotePdfNotes = _formatRemoteItems(
      pdfNotes,
    );
    final List<Map<String, dynamic>> remoteAssignmentFiles = _formatRemoteItems(
      assignmentFiles,
    );
    final List<Map<String, dynamic>> remoteAttachments = _formatRemoteItems(
      attachments,
    );

    final String normalizedType = normalizeLessonType(lessonType);
    final String cleanDuration = durationOrPages.trim().isNotEmpty
        ? durationOrPages.trim()
        : '45 mins';
    final String cleanTitle = lessonTitle.trim();

    final Map<String, dynamic> bodyData = {
      'lessonTitle': cleanTitle,
      'lessonType': normalizedType,
      'durationOrPages': cleanDuration,
      'status': status.trim().isNotEmpty ? status.trim() : 'Published',
      'mediaUrlOrPath': (mediaUrlOrPath ?? fileOrLink ?? '').trim(),
      'videoParts': remoteVideoParts,
      if (remoteVideoParts.any((vp) => (vp['s3Key'] ?? vp['key']) != null)) ...{
        's3Key':
            remoteVideoParts.firstWhere(
              (vp) => (vp['s3Key'] ?? vp['key']) != null,
            )['s3Key'] ??
            remoteVideoParts.firstWhere(
              (vp) => (vp['s3Key'] ?? vp['key']) != null,
            )['key'],
        'videoS3Key':
            remoteVideoParts.firstWhere(
              (vp) => (vp['s3Key'] ?? vp['key']) != null,
            )['s3Key'] ??
            remoteVideoParts.firstWhere(
              (vp) => (vp['s3Key'] ?? vp['key']) != null,
            )['key'],
        'storageProvider':
            remoteVideoParts.firstWhere(
              (vp) => (vp['s3Key'] ?? vp['key']) != null,
            )['storageProvider'] ??
            's3',
      },
      if (videoUrl != null && videoUrl.trim().isNotEmpty)
        'videoUrl': videoUrl.trim(),
      if (videoPublicId != null && videoPublicId.trim().isNotEmpty)
        'videoPublicId': videoPublicId.trim(),
      if (videoResourceType != null && videoResourceType.trim().isNotEmpty)
        'videoResourceType': videoResourceType.trim(),
      if (videoDuration != null && videoDuration > 0)
        'videoDuration': videoDuration,
      if (videoWidth != null && videoWidth > 0) 'videoWidth': videoWidth,
      if (videoHeight != null && videoHeight > 0) 'videoHeight': videoHeight,
      if (videoFormat != null && videoFormat.trim().isNotEmpty)
        'videoFormat': videoFormat.trim(),
      if (videoBytes != null && videoBytes > 0) 'videoBytes': videoBytes,
      if (fileOrLink != null && fileOrLink.trim().isNotEmpty)
        'fileOrLink': fileOrLink.trim(),
      if (meetingUrl != null && meetingUrl.trim().isNotEmpty)
        'meetingUrl': meetingUrl.trim(),
      'hasVideo': ?hasVideo,
      'hasPdfNotes': ?hasPdfNotes,
      'hasAssignment': ?hasAssignment,
      'pdfNotes': remotePdfNotes,
      'pdfFiles': remotePdfNotes,
      'assignmentFiles': remoteAssignmentFiles,
      'assignments': remoteAssignmentFiles,
      'attachments': remoteAttachments,
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      if (recordSession != null) ...{
        'recordSession': recordSession,
        'record': recordSession,
        'isRecording': recordSession,
      },
    };

    final hasLocalFiles =
        _hasLocalFile(videoParts) ||
        _hasLocalFile(pdfNotes) ||
        _hasLocalFile(assignmentFiles) ||
        _hasLocalFile(attachments);

    _logRequest(
      hasLocalFiles ? 'POST Lesson (Multipart)' : 'POST Lesson',
      url.toString(),
      headers: headers,
      body: bodyData,
    );

    try {
      final http.Response response;
      if (hasLocalFiles) {
        final request = http.MultipartRequest('POST', url);
        final multiHeaders = Map<String, String>.from(headers)
          ..remove('Content-Type');
        request.headers.addAll(multiHeaders);

        request.fields.addAll({
          for (final entry in bodyData.entries)
            entry.key: entry.value is String
                ? entry.value.toString()
                : json.encode(entry.value),
        });

        await _addLocalFiles(request, 'videoParts', videoParts);
        await _addLocalFiles(request, 'pdfNotes', pdfNotes);
        await _addLocalFiles(request, 'assignmentFiles', assignmentFiles);
        await _addLocalFiles(request, 'attachments', attachments);

        _logFiles('POST Lesson', request.files);

        final streamedResponse = await request.send().timeout(_timeout);
        response = await http.Response.fromStream(streamedResponse);
      } else {
        response = await http
            .post(url, headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);
      }

      _logResponse(
        'POST Lesson',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final lesson =
            responseData['data'] ?? responseData['lesson'] ?? responseData;
        if (lesson is Map<String, dynamic>) {
          return _sanitizeLessonMap(lesson);
        }
        return responseData;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to add lesson (${response.statusCode})',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in addLesson: $e');
      rethrow;
    }
  }

  // PUT: Update lesson PUT /api/courses/:courseId/modules/:moduleId/lessons/:lessonId
  Future<Map<String, dynamic>> updateLesson({
    required String courseId,
    required String moduleId,
    required String lessonId,
    String? lessonTitle,
    String? lessonType,
    String? durationOrPages,
    String? status,
    String? mediaUrlOrPath,
    List<dynamic>? videoParts,
    bool? isLocked,
    String? instructor,
    String? description,
    String? visibility,
    String? meetingUrl,
    bool? hasVideo,
    bool? hasPdfNotes,
    bool? hasAssignment,
    List<dynamic>? pdfNotes,
    List<dynamic>? assignmentFiles,
    List<dynamic>? attachments,
    bool? recordSession,
    String? videoUrl,
    String? videoPublicId,
    String? videoResourceType,
    int? videoDuration,
    int? videoWidth,
    int? videoHeight,
    String? videoFormat,
    int? videoBytes,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final cleanLessonId = lessonId.trim();
    final url = Uri.parse(
      ApiConstants.lessonById(cleanCourseId, cleanModuleId, cleanLessonId),
    );
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {};

    if (lessonTitle != null && lessonTitle.trim().isNotEmpty) {
      bodyData['lessonTitle'] = lessonTitle.trim();
    }
    if (lessonType != null && lessonType.trim().isNotEmpty) {
      bodyData['lessonType'] = normalizeLessonType(lessonType);
    }
    if (durationOrPages != null && durationOrPages.trim().isNotEmpty) {
      bodyData['durationOrPages'] = durationOrPages.trim();
    }
    if (description != null) bodyData['description'] = description.trim();
    if (status != null && status.trim().isNotEmpty)
      bodyData['status'] = status.trim();
    if (mediaUrlOrPath != null && mediaUrlOrPath.trim().isNotEmpty) {
      bodyData['mediaUrlOrPath'] = mediaUrlOrPath.trim();
    }
    if (videoUrl != null && videoUrl.trim().isNotEmpty) {
      bodyData['videoUrl'] = videoUrl.trim();
    }
    if (videoPublicId != null && videoPublicId.trim().isNotEmpty) {
      bodyData['videoPublicId'] = videoPublicId.trim();
    }
    if (videoResourceType != null && videoResourceType.trim().isNotEmpty) {
      bodyData['videoResourceType'] = videoResourceType.trim();
    }
    if (videoDuration != null && videoDuration > 0) {
      bodyData['videoDuration'] = videoDuration;
    }
    if (videoWidth != null && videoWidth > 0) {
      bodyData['videoWidth'] = videoWidth;
    }
    if (videoHeight != null && videoHeight > 0) {
      bodyData['videoHeight'] = videoHeight;
    }
    if (videoFormat != null && videoFormat.trim().isNotEmpty) {
      bodyData['videoFormat'] = videoFormat.trim();
    }
    if (videoBytes != null && videoBytes > 0) {
      bodyData['videoBytes'] = videoBytes;
    }
    if (instructor != null && instructor.trim().isNotEmpty) {
      bodyData['instructor'] = instructor.trim();
    }
    if (visibility != null && visibility.trim().isNotEmpty) {
      bodyData['visibility'] = visibility.trim();
    }
    if (meetingUrl != null) bodyData['meetingUrl'] = meetingUrl.trim();
    if (isLocked != null) bodyData['isLocked'] = isLocked;
    if (hasVideo != null) bodyData['hasVideo'] = hasVideo;
    if (hasPdfNotes != null) bodyData['hasPdfNotes'] = hasPdfNotes;
    if (hasAssignment != null) bodyData['hasAssignment'] = hasAssignment;
    if (recordSession != null) {
      bodyData['recordSession'] = recordSession;
      bodyData['record'] = recordSession;
      bodyData['isRecording'] = recordSession;
    }

    // Pass only remote items in JSON body arrays so un-uploaded local paths don't corrupt records
    if (videoParts != null) {
      final formattedVideoParts = _formatRemoteItems(videoParts);
      bodyData['videoParts'] = formattedVideoParts;
      for (final vp in formattedVideoParts) {
        final k = (vp['s3Key'] ?? vp['key'])?.toString().trim();
        if (k != null && k.isNotEmpty) {
          bodyData['s3Key'] = k;
          bodyData['videoS3Key'] = k;
          bodyData['storageProvider'] =
              vp['storageProvider']?.toString().trim() ?? 's3';
          break;
        }
      }
    }
    if (pdfNotes != null) {
      bodyData['pdfNotes'] = _formatRemoteItems(pdfNotes);
      bodyData['pdfFiles'] = _formatRemoteItems(pdfNotes);
    }
    if (assignmentFiles != null) {
      bodyData['assignmentFiles'] = _formatRemoteItems(assignmentFiles);
      bodyData['assignments'] = _formatRemoteItems(assignmentFiles);
    }
    if (attachments != null) {
      bodyData['attachments'] = _formatRemoteItems(attachments);
    }

    final hasLocalFiles =
        _hasLocalFile(videoParts) ||
        _hasLocalFile(pdfNotes) ||
        _hasLocalFile(assignmentFiles) ||
        _hasLocalFile(attachments);

    _logRequest(
      hasLocalFiles ? 'PUT Lesson (Multipart)' : 'PUT Lesson',
      url.toString(),
      headers: headers,
      body: bodyData,
    );

    try {
      final http.Response response;
      if (hasLocalFiles) {
        final request = http.MultipartRequest('PUT', url);
        final multiHeaders = Map<String, String>.from(headers)
          ..remove('Content-Type');
        request.headers.addAll(multiHeaders);

        request.fields.addAll({
          for (final entry in bodyData.entries)
            entry.key: entry.value is String
                ? entry.value.toString()
                : json.encode(entry.value),
        });

        await _addLocalFiles(request, 'videoParts', videoParts);
        await _addLocalFiles(request, 'pdfNotes', pdfNotes);
        await _addLocalFiles(request, 'assignmentFiles', assignmentFiles);
        await _addLocalFiles(request, 'attachments', attachments);

        _logFiles('PUT Lesson', request.files);

        final streamedResponse = await request.send().timeout(_timeout);
        response = await http.Response.fromStream(streamedResponse);
      } else {
        response = await http
            .put(url, headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);
      }

      _logResponse(
        'PUT Lesson',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        if (response.body.trim().isEmpty) {
          return {'success': true, ...bodyData};
        }
        final Map<String, dynamic> responseData = json.decode(response.body);
        final lesson =
            responseData['data'] ?? responseData['lesson'] ?? responseData;
        if (lesson is Map<String, dynamic>) {
          return _sanitizeLessonMap(lesson);
        }
        return responseData;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update lesson (${response.statusCode})',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateLesson: $e');
      rethrow;
    }
  }

  // DELETE: Delete lesson DELETE /api/courses/:courseId/modules/:moduleId/lessons/:lessonId
  Future<bool> deleteLesson({
    required String courseId,
    required String moduleId,
    required String lessonId,
  }) async {
    final cleanCourseId = courseId.trim();
    final cleanModuleId = moduleId.trim();
    final cleanLessonId = lessonId.trim();
    final url = Uri.parse(
      ApiConstants.lessonById(cleanCourseId, cleanModuleId, cleanLessonId),
    );
    final headers = await _getAuthHeaders();

    _logRequest('DELETE Lesson', url.toString(), headers: headers);

    try {
      final response = await http
          .delete(url, headers: headers)
          .timeout(_timeout);
      _logResponse(
        'DELETE Lesson',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to delete lesson (${response.statusCode})',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in deleteLesson: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. LIVE RECORDINGS ENDPOINTS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Trigger POST /api/recordings
  Future<Map<String, dynamic>> createRecording({
    required String courseName,
    required String moduleName,
    required String lessonTitle,
    required String streamUrl,
    String status = 'pending',
    String? courseId,
    String? moduleId,
    String? lessonId,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.liveRecordings;
      final body = <String, dynamic>{
        'courseName': courseName,
        'moduleName': moduleName,
        'lessonTitle': lessonTitle,
        'streamUrl': streamUrl,
        'status': status,
        if (courseId != null && courseId.isNotEmpty) 'courseId': courseId,
        if (moduleId != null && moduleId.isNotEmpty) 'moduleId': moduleId,
        if (lessonId != null && lessonId.isNotEmpty) 'lessonId': lessonId,
      };

      _logRequest('POST Recording', url, headers: headers, body: body);

      final response = await http
          .post(Uri.parse(url), headers: headers, body: json.encode(body))
          .timeout(_timeout);

      _logResponse('POST Recording', url, response.statusCode, response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {'data': decoded, 'success': true};
      } else {
        return {'statusCode': response.statusCode, 'error': response.body};
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in createRecording: $e');
      rethrow;
    }
  }

  static Future<List<LiveRecordModel>>? _inFlightLiveRecords;

  /// Fetches live records from canonical endpoint GET /api/recordings with in-flight deduplication
  Future<List<LiveRecordModel>> getLiveRecords() {
    if (_inFlightLiveRecords != null) {
      debugPrint(
        '[CourseApiService] Deduplicating in-flight getLiveRecords request',
      );
      return _inFlightLiveRecords!;
    }
    _inFlightLiveRecords = _loadLiveRecordsInternal().whenComplete(() {
      _inFlightLiveRecords = null;
    });
    return _inFlightLiveRecords!;
  }

  Future<List<LiveRecordModel>> _loadLiveRecordsInternal() async {
    final headers = await _getAuthHeaders();
    final url = Uri.parse(
      ApiConstants.liveRecordings,
    ).replace(queryParameters: {'page': '1', 'limit': '20'}).toString();
    _logRequest('GET LiveRecords', url, headers: headers);

    try {
      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 15));
      _logResponse('GET LiveRecords', url, response.statusCode, response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            rawList = decoded['data'];
          } else if (decoded['recordings'] is List) {
            rawList = decoded['recordings'];
          } else if (decoded['records'] is List) {
            rawList = decoded['records'];
          } else if (decoded['success'] == true && decoded['data'] != null) {
            rawList = decoded['data'] is List
                ? decoded['data']
                : [decoded['data']];
          }
        }
        if (rawList.isNotEmpty) {
          final records = rawList
              .whereType<Map>()
              .map(
                (item) =>
                    LiveRecordModel.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList();
          return records;
        }
        return [];
      } else if (response.statusCode == 404) {
        // Fast fallback ONLY on 404
        final fallbackUrl = ApiConstants.liveRecords;
        final fbResponse = await http
            .get(Uri.parse(fallbackUrl), headers: headers)
            .timeout(const Duration(seconds: 15));
        if (fbResponse.statusCode == 200 || fbResponse.statusCode == 201) {
          final dynamic decoded = json.decode(fbResponse.body);
          List<dynamic> rawList = [];
          if (decoded is List) {
            rawList = decoded;
          } else if (decoded is Map<String, dynamic>) {
            if (decoded['data'] is List) {
              rawList = decoded['data'];
            } else if (decoded['records'] is List) {
              rawList = decoded['records'];
            }
          }
          return rawList
              .whereType<Map>()
              .map(
                (item) =>
                    LiveRecordModel.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList();
        }
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in getLiveRecords: $e');
    }
    return [];
  }

  /// PATCH /api/recordings/:id/status
  Future<Map<String, dynamic>> patchRecordingStatus({
    required String recordingId,
    required String status,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.recordingStatus(recordingId);
      final body = {'status': status};

      _logRequest('PATCH Recording Status', url, headers: headers, body: body);

      final response = await http
          .patch(Uri.parse(url), headers: headers, body: json.encode(body))
          .timeout(_timeout);

      _logResponse(
        'PATCH Recording Status',
        url,
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {'success': true, 'data': decoded};
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update recording status',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in patchRecordingStatus: $e');
      rethrow;
    }
  }

  /// Update recording status and file url: PUT/PATCH /api/recordings/:id/status
  Future<Map<String, dynamic>> updateRecordingStatus({
    required String recordingId,
    required String status,
    String? recordingFileUrl,
    int? duration,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.recordingStatus(recordingId);
      final body = <String, dynamic>{
        'status': status,
        if (recordingFileUrl != null && recordingFileUrl.isNotEmpty)
          'recordingFileUrl': recordingFileUrl,
        if (recordingFileUrl != null && recordingFileUrl.isNotEmpty)
          'recordedVideoUrl': recordingFileUrl,
        if (duration != null && duration > 0) 'duration': duration,
      };

      _logRequest(
        'PUT/PATCH Recording Status',
        url,
        headers: headers,
        body: body,
      );

      http.Response response = await http
          .patch(Uri.parse(url), headers: headers, body: json.encode(body))
          .timeout(_timeout);

      if (response.statusCode == 404 || response.statusCode == 405) {
        final fallbackUrl = ApiConstants.recordingById(recordingId);
        response = await http
            .put(
              Uri.parse(fallbackUrl),
              headers: headers,
              body: json.encode(body),
            )
            .timeout(_timeout);
      }

      _logResponse(
        'Update Recording Status',
        url,
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {'success': true, 'data': decoded};
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update recording status',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateRecordingStatus: $e');
      rethrow;
    }
  }

  /// POST /api/recordings/:id/upload
  Future<Map<String, dynamic>> uploadRecordingFile({
    required String recordingId,
    List<int>? bytes,
    String? s3Key,
    String? directUrl,
    String filename = 'recording.mp4',
    String? contentType,
    int? duration,
    double? fileSizeMb,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.recordingUpload(recordingId);

      final request = http.MultipartRequest('POST', Uri.parse(url));
      request.headers.addAll(
        Map<String, String>.from(headers)..remove('Content-Type'),
      );

      if (duration != null && duration > 0) {
        request.fields['duration'] = duration.toString();
      }
      if (fileSizeMb != null && fileSizeMb > 0) {
        request.fields['fileSizeMb'] = fileSizeMb.toString();
      }
      if (s3Key != null && s3Key.isNotEmpty) {
        request.fields['s3Key'] = s3Key;
      }
      if (directUrl != null && directUrl.isNotEmpty) {
        request.fields['secure_url'] = directUrl;
        request.fields['videoUrl'] = directUrl;
      }

      if (bytes != null && bytes.isNotEmpty) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'recordingFile',
            bytes,
            filename: filename,
            contentType: contentType == null
                ? null
                : MediaType.parse(contentType),
          ),
        );
      }

      _logRequest(
        'POST Recording Upload',
        url,
        headers: headers,
        body: request.fields,
      );
      _logFiles('POST Recording Upload', request.files);

      final streamedResponse = await request.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamedResponse);

      _logResponse(
        'POST Recording Upload',
        url,
        response.statusCode,
        response.body,
      );

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData['data'] is Map<String, dynamic>
            ? responseData['data'] as Map<String, dynamic>
            : (responseData['recording'] is Map<String, dynamic>
                  ? responseData['recording'] as Map<String, dynamic>
                  : responseData);
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg:
              'Failed to upload recording file (${response.statusCode})',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in uploadRecordingFile: $e');
      rethrow;
    }
  }

  /// DELETE /api/recordings/:id
  Future<bool> deleteRecording(String recordingId, {http.Client? client}) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.recordingById(recordingId);

      _logRequest('DELETE Recording', url, headers: headers);

      final response = client != null
          ? await client.delete(Uri.parse(url), headers: headers)
          : await http
              .delete(Uri.parse(url), headers: headers)
              .timeout(_timeout);
      _logResponse('DELETE Recording', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to delete recording (${response.statusCode})',
        );
        throw CourseApiException(errorMessage, statusCode: response.statusCode);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in deleteRecording: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // 5. DEMO VIDEOS CRUD
  // ═══════════════════════════════════════════════════════════════════════════

  /// POST Create Demo Video POST /api/v1/demo-videos (Supports Multipart file upload)
  Future<Map<String, dynamic>> createDemoVideo({
    required String title,
    String? description,
    String? videoUrl,
    String? duration,
    String? courseId,
    PlatformFile? videoFile,
  }) async {
    final url = Uri.parse(ApiConstants.demoVideos);
    final headers = await _getAuthHeaders();

    try {
      if (videoFile != null) {
        final request = http.MultipartRequest('POST', url);
        final multiHeaders = Map<String, String>.from(headers)
          ..remove('Content-Type');
        request.headers.addAll(multiHeaders);

        request.fields['title'] = title.trim();
        if (description != null && description.trim().isNotEmpty) {
          request.fields['description'] = description.trim();
        }
        if (duration != null && duration.trim().isNotEmpty) {
          request.fields['duration'] = duration.trim();
        }
        if (courseId != null && courseId.trim().isNotEmpty) {
          request.fields['courseId'] = courseId.trim();
        }

        if (videoFile.bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'video',
              videoFile.bytes!,
              filename: videoFile.name,
            ),
          );
        } else if (!kIsWeb &&
            videoFile.path != null &&
            videoFile.path!.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'video',
              videoFile.path!,
              filename: videoFile.name,
            ),
          );
        }

        _logRequest(
          'POST Demo Video Multipart',
          url.toString(),
          headers: headers,
          body: request.fields,
        );
        _logFiles('POST Demo Video', request.files);

        final streamedResponse = await request.send().timeout(_timeout);
        final response = await http.Response.fromStream(streamedResponse);

        _logResponse(
          'POST Demo Video Multipart',
          url.toString(),
          response.statusCode,
          response.body,
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ??
              responseData['demoVideo'] ??
              responseData;
        } else {
          final errorMessage = _extractErrorMessage(
            response,
            defaultMsg: 'Failed to create demo video',
          );
          throw Exception(errorMessage);
        }
      } else {
        final Map<String, dynamic> bodyData = {
          'title': title.trim(),
          'description': description?.trim() ?? '',
          'videoUrl': videoUrl?.trim() ?? '',
          if (duration != null && duration.trim().isNotEmpty)
            'duration': duration.trim(),
          if (courseId != null && courseId.trim().isNotEmpty)
            'courseId': courseId.trim(),
        };

        _logRequest(
          'POST Demo Video JSON',
          url.toString(),
          headers: headers,
          body: bodyData,
        );

        final response = await http
            .post(url, headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);

        _logResponse(
          'POST Demo Video JSON',
          url.toString(),
          response.statusCode,
          response.body,
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ??
              responseData['demoVideo'] ??
              responseData;
        } else {
          final errorMessage = _extractErrorMessage(
            response,
            defaultMsg: 'Failed to create demo video',
          );
          throw Exception(errorMessage);
        }
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in createDemoVideo: $e');
      rethrow;
    }
  }

  /// PUT Update Demo Video PUT /api/v1/demo-videos/:id
  Future<Map<String, dynamic>> updateDemoVideo({
    required String demoVideoId,
    String? title,
    String? description,
    String? videoUrl,
    String? duration,
    String? courseId,
  }) async {
    final cleanId = demoVideoId.trim();
    final url = Uri.parse(ApiConstants.demoVideoById(cleanId));
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {};

    if (title != null && title.trim().isNotEmpty)
      bodyData['title'] = title.trim();
    if (description != null && description.trim().isNotEmpty)
      bodyData['description'] = description.trim();
    if (videoUrl != null && videoUrl.trim().isNotEmpty)
      bodyData['videoUrl'] = videoUrl.trim();
    if (duration != null && duration.trim().isNotEmpty)
      bodyData['duration'] = duration.trim();
    if (courseId != null && courseId.trim().isNotEmpty)
      bodyData['courseId'] = courseId.trim();

    _logRequest(
      'PUT Demo Video',
      url.toString(),
      headers: headers,
      body: bodyData,
    );

    try {
      final response = await http
          .put(url, headers: headers, body: json.encode(bodyData))
          .timeout(_timeout);

      _logResponse(
        'PUT Demo Video',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        if (response.body.trim().isEmpty) {
          return {'id': cleanId, ...bodyData};
        }
        final Map<String, dynamic> responseData = json.decode(response.body);
        return responseData['data'] ??
            responseData['demoVideo'] ??
            responseData;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to update demo video',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in updateDemoVideo: $e');
      rethrow;
    }
  }

  /// DELETE Demo Video DELETE /api/v1/demo-videos/:id
  Future<bool> deleteDemoVideo({required String demoVideoId}) async {
    final cleanId = demoVideoId.trim();
    final url = Uri.parse(ApiConstants.demoVideoById(cleanId));
    final headers = await _getAuthHeaders();

    _logRequest('DELETE Demo Video', url.toString(), headers: headers);

    try {
      final response = await http
          .delete(url, headers: headers)
          .timeout(_timeout);
      _logResponse(
        'DELETE Demo Video',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to delete demo video',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in deleteDemoVideo: $e');
      rethrow;
    }
  }

  /// GET Demo Videos GET /api/v1/demo-videos (or ?courseId=CRS-XXXX)
  Future<List<Map<String, dynamic>>> getDemoVideos({String? courseId}) async {
    final cleanCourseId = courseId?.trim();
    final Uri url;
    if (cleanCourseId != null && cleanCourseId.isNotEmpty) {
      url = Uri.parse(
        ApiConstants.demoVideos,
      ).replace(queryParameters: {'courseId': cleanCourseId});
    } else {
      url = Uri.parse(ApiConstants.demoVideos);
    }

    final headers = await _getAuthHeaders();
    _logRequest('GET Demo Videos', url.toString(), headers: headers);

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logResponse(
        'GET Demo Videos',
        url.toString(),
        response.statusCode,
        response.body,
      );

      if (response.statusCode == 200) {
        final dynamic responseData = json.decode(response.body);
        final List<dynamic> list = responseData is List
            ? responseData
            : (responseData['data'] ?? responseData['demoVideos'] ?? []);
        return list
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      } else {
        final errorMessage = _extractErrorMessage(
          response,
          defaultMsg: 'Failed to fetch demo videos',
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('[CourseApiService] Error in getDemoVideos: $e');
      rethrow;
    }
  }

  /// GET Course Specific Demo Videos as strongly typed `List<DemoVideo>`
  Future<List<DemoVideo>> getCourseDemoVideos(String courseId) async {
    final cleanCourseId = courseId.trim();
    final rawList = await getDemoVideos(courseId: cleanCourseId);
    final List<DemoVideo> parsedList = [];

    for (var item in rawList) {
      final demo = DemoVideo.fromJson(item);
      // Strictly verify that the demo video belongs to this course
      if (cleanCourseId.isEmpty ||
          demo.courseId.isEmpty ||
          demo.courseId == cleanCourseId) {
        parsedList.add(demo);
      }
    }

    return parsedList;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// MODEL CLASSES FOR MODULES & LESSONS
// ═══════════════════════════════════════════════════════════════════════════

/// Strongly-typed Course Lesson Model safely mapped from backend API responses.
class CourseLessonItem {
  final String id;
  final String lessonTitle;
  final String lessonType;
  final String durationOrPages;
  final String description;
  final String meetingUrl;
  final String videoUrl;
  final String status;
  final String accessState;
  final String? unlockAt;
  final bool isLocked;
  final List<Map<String, dynamic>> videoParts;
  final List<Map<String, dynamic>> pdfNotes;
  final List<Map<String, dynamic>> attachments;

  const CourseLessonItem({
    required this.id,
    required this.lessonTitle,
    this.lessonType = 'Recorded Video',
    this.durationOrPages = '',
    this.description = '',
    this.meetingUrl = '',
    this.videoUrl = '',
    this.status = 'Published',
    this.accessState = 'unlocked',
    this.unlockAt,
    this.isLocked = false,
    this.videoParts = const [],
    this.pdfNotes = const [],
    this.attachments = const [],
  });

  bool get hasVideo => videoParts.isNotEmpty || videoUrl.isNotEmpty;
  bool get hasPdfNotes => pdfNotes.isNotEmpty;
  bool get hasAttachments => attachments.isNotEmpty;
  bool get hasMeetingUrl => meetingUrl.trim().isNotEmpty;

  factory CourseLessonItem.fromJson(Map<String, dynamic> json) {
    final sanitized = CourseApiService._sanitizeLessonMap(json);

    return CourseLessonItem(
      id: sanitized['id']?.toString() ?? '',
      lessonTitle: sanitized['lessonTitle']?.toString() ?? 'Untitled Lesson',
      lessonType: sanitized['lessonType']?.toString() ?? 'Recorded Video',
      durationOrPages: sanitized['durationOrPages']?.toString() ?? '',
      description: sanitized['description']?.toString() ?? '',
      meetingUrl: sanitized['meetingUrl']?.toString() ?? '',
      videoUrl: sanitized['videoUrl']?.toString() ?? '',
      status: sanitized['status']?.toString() ?? 'Published',
      accessState: sanitized['accessState']?.toString() ?? 'unlocked',
      unlockAt: sanitized['unlockAt']?.toString(),
      isLocked: sanitized['isLocked'] == true,
      videoParts: sanitized['videoParts'] is List
          ? List<Map<String, dynamic>>.from(sanitized['videoParts'])
          : const [],
      pdfNotes: sanitized['pdfNotes'] is List
          ? List<Map<String, dynamic>>.from(sanitized['pdfNotes'])
          : const [],
      attachments: sanitized['attachments'] is List
          ? List<Map<String, dynamic>>.from(sanitized['attachments'])
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    '_id': id,
    'lessonTitle': lessonTitle,
    'lessonType': lessonType,
    'durationOrPages': durationOrPages,
    'description': description,
    'meetingUrl': meetingUrl,
    'videoUrl': videoUrl,
    'status': status,
    'accessState': accessState,
    if (unlockAt != null) 'unlockAt': unlockAt,
    'isLocked': isLocked,
    'videoParts': videoParts,
    'pdfNotes': pdfNotes,
    'attachments': attachments,
  };
}

/// Course Module Item containing subdocument lessons list & access/drip metadata.
class CourseModuleItem {
  final String id;
  final String title;
  final String duration;
  final String description;
  final String accessState;
  final String? unlockAt;
  final bool isLocked;
  final List<dynamic> lessons;

  CourseModuleItem({
    required this.id,
    required this.title,
    this.duration = '',
    this.description = '',
    this.accessState = 'unlocked',
    this.unlockAt,
    this.isLocked = false,
    this.lessons = const [],
  });

  String get moduleName => title;

  dynamic operator [](String key) {
    switch (key) {
      case '_id':
      case 'id':
      case 'moduleId':
        return id;
      case 'moduleName':
      case 'moduleTitle':
      case 'title':
      case 'name':
        return title;
      case 'duration':
        return duration;
      case 'description':
        return description;
      case 'accessState':
      case 'defaultAccessState':
        return accessState;
      case 'unlockAt':
      case 'defaultUnlockAt':
        return unlockAt;
      case 'isLocked':
        return isLocked;
      case 'lessons':
      case 'lessonList':
        return lessons;
      default:
        return null;
    }
  }

  /// Provides typed [CourseLessonItem]s safely without throwing casting errors.
  List<CourseLessonItem> get typedLessons {
    return lessons
        .whereType<Map>()
        .map((m) => CourseLessonItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  factory CourseModuleItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['_id'] ?? json['id'] ?? json['moduleId'] ?? '';
    final rawTitle =
        json['moduleName'] ??
        json['moduleTitle'] ??
        json['title'] ??
        json['name'] ??
        '';
    final rawDuration = json['duration'] ?? '';
    final rawDescription = json['description'] ?? '';
    final rawAccess =
        (json['accessState'] ?? json['defaultAccessState'] ?? 'unlocked')
            .toString()
            .trim()
            .toLowerCase();
    final rawUnlockAt = (json['unlockAt'] ?? json['defaultUnlockAt'])
        ?.toString()
        .trim();
    final rawLessons = json['lessons'] ?? json['lessonList'];

    List<dynamic> parsedLessons = [];
    if (rawLessons is List) {
      parsedLessons = rawLessons.map((l) {
        if (l is Map<String, dynamic>) {
          return CourseApiService.sanitizeLessonData(l);
        } else if (l is Map) {
          return CourseApiService.sanitizeLessonData(
            Map<String, dynamic>.from(l),
          );
        }
        return l;
      }).toList();
    }

    return CourseModuleItem(
      id: rawId.toString(),
      title: rawTitle.toString(),
      duration: rawDuration.toString(),
      description: rawDescription.toString(),
      accessState: (rawAccess == 'locked' || rawAccess == 'scheduled')
          ? rawAccess
          : 'unlocked',
      unlockAt: (rawUnlockAt != null && rawUnlockAt.isNotEmpty)
          ? rawUnlockAt
          : null,
      isLocked: json['isLocked'] == true || rawAccess == 'locked',
      lessons: parsedLessons,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    '_id': id,
    'moduleName': title,
    'title': title,
    'duration': duration,
    'description': description,
    'accessState': accessState,
    if (unlockAt != null) 'unlockAt': unlockAt,
    'isLocked': isLocked,
    'lessons': lessons,
  };
}
