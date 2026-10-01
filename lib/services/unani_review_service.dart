import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/unani_review_model.dart';
import 'package:homeopathy/services/auth_service.dart';

class UnaniReviewResponse {
  final List<UnaniReview> reviews;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final int activeCount;
  final int inactiveCount;

  UnaniReviewResponse({
    required this.reviews,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.activeCount,
    required this.inactiveCount,
  });
}

class UnaniReviewService {
  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 30);
  static String? _authTokenOverride;

  static void setAuthToken(String? token) {
    _authTokenOverride = token;
  }

  UnaniReviewService({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, String>> _getHeaders() async {
    String? token = _authTokenOverride;
    if (token != null && token.trim().isNotEmpty) {
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer ${token.trim()}',
      };
    }

    try {
      token = await AuthService().getAdminToken();
    } on Object catch (e) {
      debugPrint('[UnaniReviewService] Admin token lookup note: $e');
    }

    if (token == null || token.trim().isEmpty) {
      try {
        token = await AuthService().getToken();
      } on Object catch (e) {
        debugPrint('[UnaniReviewService] Auth token lookup note: $e');
      }
    }

    if (token == null || token.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } on Object catch (e) {
        debugPrint('[UnaniReviewService] Fallback prefs token error: $e');
      }
    }


    final cleanToken = (token != null && token.trim().isNotEmpty) ? token.trim() : null;

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cleanToken != null) 'Authorization': 'Bearer $cleanToken',
    };
  }

  /// GET /api/admin/unani/reviews
  Future<UnaniReviewResponse> getReviews({
    int page = 1,
    int limit = 20,
    String? search,
    String? status,
    bool? isActive,
  }) async {
    String? isActiveParam;
    if (isActive != null) {
      isActiveParam = isActive.toString();
    } else if (status != null && status.trim().isNotEmpty && status != 'All') {
      final s = status.trim().toLowerCase();
      if (s == 'active' || s == 'true') {
        isActiveParam = 'true';
      } else if (s == 'inactive' || s == 'false') {
        isActiveParam = 'false';
      }
    }

    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (isActiveParam != null) 'isActive': isActiveParam,
    };


    final uri = Uri.parse(ApiConstants.adminUnaniReviews).replace(queryParameters: queryParams);
    debugPrint('[UnaniReviewService] GET: $uri');

    try {
      final headers = await _getHeaders();
      final response = await _client.get(uri, headers: headers).timeout(_timeout);

      debugPrint('[UnaniReviewService] GET Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        return _parseReviewsResponse(decoded, page, limit);
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } on SocketException {
      throw Exception('Network error: Unable to connect to server.');
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } catch (e) {
      debugPrint('[UnaniReviewService] Error in getReviews: $e');
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Failed to load reviews: $e');
    }
  }

  /// GET /api/admin/unani/reviews/:id
  Future<UnaniReview> getReview(String id) async {
    final uri = Uri.parse(ApiConstants.adminUnaniReviewById(id));
    debugPrint('[UnaniReviewService] GET: $uri');

    try {
      final headers = await _getHeaders();
      final response = await _client.get(uri, headers: headers).timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        final itemData = decoded['data'] ?? decoded['review'] ?? decoded;
        return UnaniReview.fromJson(Map<String, dynamic>.from(itemData));
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } catch (e) {
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Failed to get review: $e');
    }
  }

  /// POST /api/admin/unani/reviews
  Future<UnaniReview> createReview(UnaniReview review) async {
    final uri = Uri.parse(ApiConstants.adminUnaniReviews);
    final body = json.encode(review.toJson());
    debugPrint('[UnaniReviewService] POST: $uri Body: $body');

    try {
      final headers = await _getHeaders();
      final response = await _client.post(uri, headers: headers, body: body).timeout(_timeout);

      debugPrint('[UnaniReviewService] POST Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        final itemData = decoded['data'] ?? decoded['review'] ?? decoded;
        return UnaniReview.fromJson(Map<String, dynamic>.from(itemData));
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } catch (e) {
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Failed to create review: $e');
    }
  }

  /// PUT /api/admin/unani/reviews/:id
  Future<UnaniReview> updateReview(String id, UnaniReview review) async {
    final uri = Uri.parse(ApiConstants.adminUnaniReviewById(id));
    final body = json.encode(review.toJson());
    debugPrint('[UnaniReviewService] PUT: $uri Body: $body');

    try {
      final headers = await _getHeaders();
      final response = await _client.put(uri, headers: headers, body: body).timeout(_timeout);

      debugPrint('[UnaniReviewService] PUT Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        final itemData = decoded['data'] ?? decoded['review'] ?? decoded;
        return UnaniReview.fromJson(Map<String, dynamic>.from(itemData));
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } catch (e) {
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Failed to update review: $e');
    }
  }

  /// PATCH /api/admin/unani/reviews/:id/status
  Future<bool> updateReviewStatus(String id, bool isActive) async {
    final uri = Uri.parse(ApiConstants.adminUnaniReviewStatus(id));
    final body = json.encode({'isActive': isActive});
    debugPrint('[UnaniReviewService] PATCH: $uri Body: $body');

    try {
      final headers = await _getHeaders();
      final response = await _client.patch(uri, headers: headers, body: body).timeout(_timeout);

      debugPrint('[UnaniReviewService] PATCH Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } catch (e) {
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Failed to update status: $e');
    }
  }

  /// DELETE /api/admin/unani/reviews/:id
  Future<bool> deleteReview(String id) async {
    final uri = Uri.parse(ApiConstants.adminUnaniReviewById(id));
    debugPrint('[UnaniReviewService] DELETE: $uri');

    try {
      final headers = await _getHeaders();
      final response = await _client.delete(uri, headers: headers).timeout(_timeout);

      debugPrint('[UnaniReviewService] DELETE Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } catch (e) {
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Failed to delete review: $e');
    }
  }

  /// S3-backed Profile Image Upload using project S3 upload endpoint
  Future<String> uploadProfileImage(PlatformFile pickedFile) async {
    final uri = Uri.parse(ApiConstants.uploadGenericImage);
    debugPrint('[UnaniReviewService] S3 Image Upload POST: $uri');

    try {
      final headers = await _getHeaders();
      // Remove content-type for multipart
      headers.remove('Content-Type');

      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(headers);
      request.fields['folder'] = 'reviews';

      if (kIsWeb) {
        if (pickedFile.bytes == null) {
          throw Exception('File bytes are missing on Web platform.');
        }
        request.files.add(http.MultipartFile.fromBytes(
          'file',
          pickedFile.bytes!,
          filename: pickedFile.name,
        ));
      } else if (pickedFile.path != null && pickedFile.path!.isNotEmpty) {
        request.files.add(await http.MultipartFile.fromPath(
          'file',
          pickedFile.path!,
          filename: pickedFile.name,
        ));
      } else if (pickedFile.bytes != null) {
        request.files.add(http.MultipartFile.fromBytes(
          'file',
          pickedFile.bytes!,
          filename: pickedFile.name,
        ));
      } else {
        throw Exception('No file path or file bytes provided for upload.');
      }

      final streamedResponse = await _client.send(request).timeout(const Duration(seconds: 45));
      final response = await http.Response.fromStream(streamedResponse);

      debugPrint('[UnaniReviewService] Image Upload Status: ${response.statusCode}');
      debugPrint('[UnaniReviewService] Image Upload Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        final url = decoded['url'] ??
            decoded['location'] ??
            decoded['secureUrl'] ??
            decoded['data']?['url'] ??
            decoded['data']?['location'] ??
            decoded['file']?['url'];

        if (url != null && url.toString().isNotEmpty) {
          return url.toString();
        }
        throw Exception('Server did not return a valid image URL.');
      } else {
        throw Exception(_extractErrorMsg(response));
      }
    } catch (e) {
      if (e.toString().startsWith('Exception:')) rethrow;
      throw Exception('Image upload failed: $e');
    }
  }

  UnaniReviewResponse _parseReviewsResponse(dynamic decoded, int fallbackPage, int fallbackLimit) {
    List<dynamic> listData = [];
    int total = 0;
    int page = fallbackPage;
    int limit = fallbackLimit;
    int pages = 1;
    int activeCount = 0;
    int inactiveCount = 0;

    if (decoded is List) {
      listData = decoded;
      total = listData.length;
    } else if (decoded is Map<String, dynamic>) {
      if (decoded['reviews'] is List) {
        listData = decoded['reviews'];
      } else if (decoded['data'] is List) {
        listData = decoded['data'];
      } else if (decoded['data'] is Map) {
        final dataMap = decoded['data'] as Map;
        if (dataMap['reviews'] is List) {
          listData = dataMap['reviews'];
        } else if (dataMap['items'] is List) {
          listData = dataMap['items'];
        }
      }

      // Pagination meta
      final meta = decoded['pagination'] ?? decoded['meta'] ?? (decoded['data'] is Map ? decoded['data']['pagination'] : null);
      if (meta is Map) {
        total = (meta['total'] ?? meta['totalItems'] ?? meta['totalCount'] ?? listData.length) as int;
        page = (meta['page'] ?? meta['currentPage'] ?? fallbackPage) as int;
        limit = (meta['limit'] ?? meta['perPage'] ?? fallbackLimit) as int;
        pages = (meta['pages'] ?? meta['totalPages'] ?? 1) as int;
      } else {
        total = (decoded['total'] ?? listData.length) as int;
      }

      // Counts
      if (decoded['activeCount'] != null) {
        activeCount = (decoded['activeCount'] as num).toInt();
      }
      if (decoded['inactiveCount'] != null) {
        inactiveCount = (decoded['inactiveCount'] as num).toInt();
      }
    }

    final reviews = listData
        .whereType<Map<String, dynamic>>()
        .map((item) => UnaniReview.fromJson(item))
        .toList();

    if (activeCount == 0 && inactiveCount == 0) {
      activeCount = reviews.where((r) => r.isActive).length;
      inactiveCount = reviews.where((r) => !r.isActive).length;
    }

    if (pages == 1 && total > 0 && limit > 0) {
      pages = (total / limit).ceil();
    }

    return UnaniReviewResponse(
      reviews: reviews,
      total: total,
      page: page,
      limit: limit,
      totalPages: pages < 1 ? 1 : pages,
      activeCount: activeCount,
      inactiveCount: inactiveCount,
    );
  }

  String _extractErrorMsg(http.Response response) {
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map) {
        final msg = decoded['message'] ?? decoded['error'] ?? decoded['msg'];
        if (msg != null && msg.toString().isNotEmpty) {
          return msg.toString();
        }
      }
    } catch (_) {}
    return 'Server error (${response.statusCode})';
  }
}
