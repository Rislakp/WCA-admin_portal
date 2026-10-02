import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';
import '../models/unani_rank_holder_model.dart';

class UnaniRankServiceException implements Exception {
  final String message;
  final int? statusCode;

  const UnaniRankServiceException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class UnaniRankService {
  static String get _adminRanksUrl => ApiConstants.adminUnaniRanks;

  Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService().getToken();

    if (token == null || token.trim().isEmpty) {
      debugPrint('[UnaniRankService] Admin token missing or empty.');
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer $token',
    };
  }

  void _handleStatusCode(http.Response response, String actionDescription) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    String? serverMsg;
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded['message'] != null) {
          serverMsg = decoded['message'].toString();
        } else if (decoded['error'] != null) {
          serverMsg = decoded['error'].toString();
        } else if (decoded['errors'] is List &&
            (decoded['errors'] as List).isNotEmpty) {
          serverMsg = (decoded['errors'] as List)
              .map((e) => e.toString())
              .join('\n');
        }
      }
    } catch (_) {}

    switch (response.statusCode) {
      case 401:
        throw UnaniRankServiceException(
          serverMsg ??
              'Session expired or unauthorized (401). Please log in again.',
          401,
        );
      case 403:
        throw UnaniRankServiceException(
          serverMsg ??
              'Permission denied (403). You do not have permission to perform this action.',
          403,
        );
      case 400:
        throw UnaniRankServiceException(
          serverMsg ??
              'Invalid data submitted (400). Please check your inputs.',
          400,
        );
      case 404:
        throw UnaniRankServiceException(
          serverMsg ??
              'Route not found (404): The requested Unani rank endpoint was not found on the server.',
          404,
        );
      case 500:
      default:
        throw UnaniRankServiceException(
          serverMsg ??
              'Server error (${response.statusCode}) while attempting to $actionDescription.',
          response.statusCode,
        );
    }
  }

  /// GET /api/admin/unani/ranks
  /// Supports page, limit, search, isActive query parameters.
  Future<UnaniRankFetchResponse> fetchRanks({
    int page = 1,
    int limit = 50,
    String? search,
    bool? isActive,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (isActive != null) {
      queryParams['isActive'] = isActive.toString();
    }

    final baseUri = Uri.parse(_adminRanksUrl);
    final url = baseUri.replace(queryParameters: queryParams);

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);

      debugPrint(
        '[UNANI RANK API]\nMETHOD: GET\nURL: $url\nSTATUS: ${response.statusCode}',
      );

      if (response.statusCode == 200) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> listRaw = [];
        int resPage = page;
        int resLimit = limit;
        int resTotal = 0;
        int resTotalPages = 1;

        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            listRaw = decoded['data'] as List<dynamic>;
          } else if (decoded['ranks'] is List) {
            listRaw = decoded['ranks'] as List<dynamic>;
          } else if (decoded['results'] is List) {
            listRaw = decoded['results'] as List<dynamic>;
          }

          if (decoded['pagination'] is Map<String, dynamic>) {
            final pag = decoded['pagination'] as Map<String, dynamic>;
            resPage = (pag['page'] as num?)?.toInt() ?? page;
            resLimit = (pag['limit'] as num?)?.toInt() ?? limit;
            resTotal =
                (pag['total'] as num?)?.toInt() ??
                (pag['count'] as num?)?.toInt() ??
                listRaw.length;
            resTotalPages =
                (pag['totalPages'] as num?)?.toInt() ??
                (resTotal > 0 && resLimit > 0
                    ? (resTotal / resLimit).ceil()
                    : 1);
          } else {
            resTotal =
                (decoded['count'] as num?)?.toInt() ??
                (decoded['total'] as num?)?.toInt() ??
                listRaw.length;
            resTotalPages = (decoded['totalPages'] as num?)?.toInt() ?? 1;
          }
        } else if (decoded is List) {
          listRaw = decoded;
          resTotal = listRaw.length;
        }

        final ranks = listRaw
            .map(
              (item) =>
                  UnaniRankHolderModel.fromJson(item as Map<String, dynamic>),
            )
            .toList();

        return UnaniRankFetchResponse(
          ranks: ranks,
          page: resPage,
          limit: resLimit,
          total: resTotal,
          totalPages: resTotalPages < 1 ? 1 : resTotalPages,
        );
      } else {
        _handleStatusCode(response, 'fetch rank holders');
        return UnaniRankFetchResponse(
          ranks: [],
          page: page,
          limit: limit,
          total: 0,
          totalPages: 1,
        );
      }
    } on UnaniRankServiceException {
      rethrow;
    } catch (e) {
      debugPrint('[UnaniRankService] fetchRanks error: $e');
      throw UnaniRankServiceException(
        'Network error: Unable to connect to server ($e)',
      );
    }
  }

  /// GET /api/admin/unani/ranks/:id
  Future<UnaniRankHolderModel?> fetchRankById(String id) async {
    if (id.trim().isEmpty) return null;

    final url = Uri.parse('$_adminRanksUrl/${id.trim()}');

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);

      debugPrint(
        '[UNANI RANK API]\nMETHOD: GET\nURL: $url\nSTATUS: ${response.statusCode}',
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        final itemJson = decoded['data'] ?? decoded['rank'] ?? decoded;
        if (itemJson is Map<String, dynamic>) {
          return UnaniRankHolderModel.fromJson(itemJson);
        }
      } else {
        _handleStatusCode(response, 'fetch rank holder profile');
      }
    } on UnaniRankServiceException {
      rethrow;
    } catch (e) {
      debugPrint('[UnaniRankService] fetchRankById error: $e');
      throw UnaniRankServiceException(
        'Network error: Unable to fetch rank holder details ($e)',
      );
    }
    return null;
  }

  /// POST /api/admin/unani/ranks
  Future<UnaniRankHolderModel> createRank(Map<String, dynamic> data) async {
    final url = Uri.parse(_adminRanksUrl);
    final headers = await _getHeaders();

    final payload = Map<String, dynamic>.from(data);
    payload.remove('examId');
    payload.remove('unaniExamId');
    payload.remove('examResultId');
    payload['courseId'] = 'unani';

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: json.encode(payload),
      );

      debugPrint(
        '[UNANI RANK API]\nMETHOD: POST\nURL: $url\nSTATUS: ${response.statusCode}',
      );

      _handleStatusCode(response, 'create rank holder');

      final decoded = json.decode(response.body);
      final itemJson = decoded['data'] ?? decoded['rank'] ?? decoded;

      if (itemJson is Map<String, dynamic>) {
        return UnaniRankHolderModel.fromJson(itemJson);
      }

      throw const UnaniRankServiceException('Invalid server response format.');
    } on UnaniRankServiceException {
      rethrow;
    } catch (e) {
      debugPrint('[UnaniRankService] createRank error: $e');
      throw UnaniRankServiceException('Failed to create rank holder: $e');
    }
  }

  /// PUT /api/admin/unani/ranks/:id
  Future<UnaniRankHolderModel> updateRank(
    String id,
    Map<String, dynamic> data,
  ) async {
    final url = Uri.parse('$_adminRanksUrl/${id.trim()}');
    final headers = await _getHeaders();

    final payload = Map<String, dynamic>.from(data);
    payload.remove('examId');
    payload.remove('unaniExamId');
    payload.remove('examResultId');
    payload['courseId'] = 'unani';

    try {
      final response = await http.put(
        url,
        headers: headers,
        body: json.encode(payload),
      );

      debugPrint(
        '[UNANI RANK API]\nMETHOD: PUT\nURL: $url\nSTATUS: ${response.statusCode}',
      );

      _handleStatusCode(response, 'update rank holder');

      final decoded = json.decode(response.body);
      final itemJson = decoded['data'] ?? decoded['rank'] ?? decoded;

      if (itemJson is Map<String, dynamic>) {
        return UnaniRankHolderModel.fromJson(itemJson);
      }

      throw const UnaniRankServiceException('Invalid server response format.');
    } on UnaniRankServiceException {
      rethrow;
    } catch (e) {
      debugPrint('[UnaniRankService] updateRank error: $e');
      throw UnaniRankServiceException('Failed to update rank holder: $e');
    }
  }

  /// PATCH /api/admin/unani/ranks/:id/status
  Future<bool> updateRankStatus(String id, bool isActive) async {
    final url = Uri.parse('$_adminRanksUrl/${id.trim()}/status');
    final headers = await _getHeaders();
    final body = json.encode({'isActive': isActive});

    try {
      final response = await http.patch(url, headers: headers, body: body);

      debugPrint(
        '[UNANI RANK API]\nMETHOD: PATCH\nURL: $url\nSTATUS: ${response.statusCode}',
      );

      _handleStatusCode(response, 'update status');
      return true;
    } on UnaniRankServiceException {
      rethrow;
    } catch (e) {
      debugPrint('[UnaniRankService] updateRankStatus error: $e');
      throw UnaniRankServiceException('Failed to update rank status: $e');
    }
  }

  /// DELETE /api/admin/unani/ranks/:id
  Future<bool> deleteRank(String id) async {
    final url = Uri.parse('$_adminRanksUrl/${id.trim()}');
    final headers = await _getHeaders();

    try {
      final response = await http.delete(url, headers: headers);

      debugPrint(
        '[UNANI RANK API]\nMETHOD: DELETE\nURL: $url\nSTATUS: ${response.statusCode}',
      );

      _handleStatusCode(response, 'delete rank holder');
      return true;
    } on UnaniRankServiceException {
      rethrow;
    } catch (e) {
      debugPrint('[UnaniRankService] deleteRank error: $e');
      throw UnaniRankServiceException('Failed to delete rank holder: $e');
    }
  }
}
