import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';

/// Structured Cloudinary asset representation containing complete reference fields
class CloudinaryAsset {
  final String title;
  final String url;
  final String publicId;
  final String secureUrl;
  final String resourceType; // 'video', 'image', or 'raw'
  final int sizeInBytes;
  final String format;
  final String? localPath;
  final Uint8List? bytes;

  const CloudinaryAsset({
    required this.title,
    required this.url,
    required this.publicId,
    required this.secureUrl,
    required this.resourceType,
    this.sizeInBytes = 0,
    this.format = '',
    this.localPath,
    this.bytes,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'url': secureUrl.isNotEmpty ? secureUrl : url,
      'public_id': publicId,
      'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
      'resource_type': resourceType,
      'size': sizeInBytes,
      'format': format,
    };
  }

  factory CloudinaryAsset.fromMap(Map<String, dynamic> map) {
    final rawUrl = (map['secure_url'] ?? map['secureUrl'] ?? map['url'] ?? map['path'] ?? '').toString();
    final rawPublicId = (map['public_id'] ?? map['publicId'] ?? '').toString();
    final rawResourceType = (map['resource_type'] ?? map['resourceType'] ?? '').toString();
    final title = (map['title'] ?? map['name'] ?? map['originalname'] ?? map['filename'] ?? 'Asset').toString();

    // If public_id or resource_type are missing, attempt parsing from Cloudinary URL
    final parsed = CloudinaryUploadService.parseCloudinaryUrl(rawUrl);

    return CloudinaryAsset(
      title: title,
      url: rawUrl,
      publicId: rawPublicId.isNotEmpty ? rawPublicId : (parsed?['public_id'] ?? ''),
      secureUrl: rawUrl.startsWith('http://res.cloudinary.com')
          ? rawUrl.replaceFirst('http://', 'https://')
          : rawUrl,
      resourceType: rawResourceType.isNotEmpty
          ? rawResourceType
          : (parsed?['resource_type'] ?? (rawUrl.endsWith('.mp4') ? 'video' : 'raw')),
      sizeInBytes: (map['size'] ?? map['bytes'] ?? 0) is num
          ? (map['size'] ?? map['bytes'] ?? 0).toInt()
          : 0,
      format: (map['format'] ?? '').toString(),
    );
  }

  CloudinaryAsset copyWith({
    String? title,
    String? url,
    String? publicId,
    String? secureUrl,
    String? resourceType,
    int? sizeInBytes,
    String? format,
    String? localPath,
    Uint8List? bytes,
  }) {
    return CloudinaryAsset(
      title: title ?? this.title,
      url: url ?? this.url,
      publicId: publicId ?? this.publicId,
      secureUrl: secureUrl ?? this.secureUrl,
      resourceType: resourceType ?? this.resourceType,
      sizeInBytes: sizeInBytes ?? this.sizeInBytes,
      format: format ?? this.format,
      localPath: localPath ?? this.localPath,
      bytes: bytes ?? this.bytes,
    );
  }
}

/// Service to handle file uploads to Cloudinary with full asset reference generation
class CloudinaryUploadService {
  /// Default Cloudinary cloud name for direct unsigned uploads (can be configured)
  static String cloudName = 'vadgpisw'; // White Coat Academy or demo fallback
  static String uploadPreset = 'homeopathy_unsigned';

  /// Extracts the Cloudinary URL from a backend/Cloudinary response object.
  /// Checks in order:
  /// 1. response["secure_url"]
  /// 2. response["secureUrl"]
  /// 3. response["url"]
  /// and if nested under response["data"], response["result"], response["asset"], or response["file"]:
  /// response["data"]["secure_url"], etc.
  /// Returns the first valid non-empty URL, or null if no valid URL is found.
  static String? extractCloudinaryUrl(dynamic response) {
    if (response == null) return null;

    Map<String, dynamic>? map;
    if (response is Map<String, dynamic>) {
      map = response;
    } else if (response is Map) {
      map = Map<String, dynamic>.from(response);
    } else if (response is String) {
      try {
        final decoded = json.decode(response);
        if (decoded is Map<String, dynamic>) {
          map = decoded;
        } else if (decoded is Map) {
          map = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        return null;
      }
    }

    if (map == null) return null;

    final keys = ['secure_url', 'secureUrl', 'url'];

    // 1. Root level checks
    for (final key in keys) {
      final val = map[key]?.toString().trim();
      if (val != null &&
          val.isNotEmpty &&
          (val.startsWith('http://') || val.startsWith('https://'))) {
        return val.startsWith('http://res.cloudinary.com')
            ? val.replaceFirst('http://', 'https://')
            : val;
      }
    }

    // 2. Nested checks under 'data', 'result', 'asset', 'file'
    final containers = [map['data'], map['result'], map['asset'], map['file']];
    for (final container in containers) {
      if (container is Map) {
        final containerMap = Map<String, dynamic>.from(container);
        for (final key in keys) {
          final val = containerMap[key]?.toString().trim();
          if (val != null &&
              val.isNotEmpty &&
              (val.startsWith('http://') || val.startsWith('https://'))) {
            return val.startsWith('http://res.cloudinary.com')
                ? val.replaceFirst('http://', 'https://')
                : val;
          }
        }
      }
    }

    // 3. Array checks under 'files' or 'urls'
    final filesList = map['files'];
    if (filesList is List && filesList.isNotEmpty) {
      for (final item in filesList) {
        if (item is Map) {
          for (final key in keys) {
            final val = item[key]?.toString().trim();
            if (val != null &&
                val.isNotEmpty &&
                (val.startsWith('http://') || val.startsWith('https://'))) {
              return val.startsWith('http://res.cloudinary.com')
                  ? val.replaceFirst('http://', 'https://')
                  : val;
            }
          }
        }
      }
    }

    final urlsList = map['urls'];
    if (urlsList is List && urlsList.isNotEmpty) {
      for (final item in urlsList) {
        final val = item?.toString().trim();
        if (val != null &&
            val.isNotEmpty &&
            (val.startsWith('http://') || val.startsWith('https://'))) {
          return val.startsWith('http://res.cloudinary.com')
              ? val.replaceFirst('http://', 'https://')
              : val;
        }
      }
    }

    return null;
  }

  /// Reusable helper to upload question image bytes and return a real non-empty HTTPS URL.
  static Future<String> uploadQuestionImage({
    required Uint8List bytes,
    required String fileName,
    required String folder,
  }) async {
    final asset = await uploadFile(
      file: PlatformFile(
        name: fileName,
        size: bytes.length,
        bytes: bytes,
      ),
      folder: folder,
      resourceTypeOverride: 'image',
    );

    final url = extractCloudinaryUrl(asset.toMap()) ??
        (asset.secureUrl.isNotEmpty ? asset.secureUrl : asset.url);

    if (url == null || url.trim().isEmpty || (!url.startsWith('http://') && !url.startsWith('https://'))) {
      throw Exception(
        'Image upload succeeded at HTTP level but backend returned no Cloudinary URL',
      );
    }

    return url.trim();
  }

  static Future<String?> _getToken() async {
    String? token;
    try {
      token = await AuthService().getToken();
    } catch (_) {}
    if (token == null || token.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('[CloudinaryUploadService] Error retrieving token: $e');
      }
    }
    return (token != null && token.trim().isNotEmpty) ? token.trim() : null;
  }

  /// Parse Cloudinary public_id and resource_type from a given URL
  static Map<String, String>? parseCloudinaryUrl(String? url) {
    if (url == null || url.trim().isEmpty || !url.contains('cloudinary.com')) {
      return null;
    }

    try {
      final uri = Uri.parse(url.trim());
      final segments = uri.pathSegments;
      final uploadIndex = segments.indexOf('upload');

      if (uploadIndex == -1 || segments.length <= uploadIndex + 1) {
        return null;
      }

      final resourceType = uploadIndex > 0 ? segments[uploadIndex - 1] : 'image';
      final subPath = segments.sublist(uploadIndex + 1);

      // Skip version tag (e.g. v1612345678)
      final contentParts = subPath.isNotEmpty && RegExp(r'^v\d+$').hasMatch(subPath[0])
          ? subPath.sublist(1)
          : subPath;

      if (contentParts.isEmpty) return null;

      final last = contentParts.last;
      final publicId = contentParts.length > 1
          ? '${contentParts.sublist(0, contentParts.length - 1).join('/')}/${last.replaceAll(RegExp(r'\.[^/.]+$'), '')}'
          : last.replaceAll(RegExp(r'\.[^/.]+$'), '');

      return {
        'public_id': publicId,
        'resource_type': resourceType,
        'secure_url': url.startsWith('http://res.cloudinary.com')
            ? url.replaceFirst('http://', 'https://')
            : url,
      };
    } catch (_) {
      return null;
    }
  }

  /// Uploads a selected file to Cloudinary with automatic fallback to backend streaming
  static Future<CloudinaryAsset> uploadFile({
    required PlatformFile file,
    required String folder,
    String? resourceTypeOverride,
    Function(double progress)? onProgress,
  }) async {
    final fileName = file.name;
    final ext = (fileName.contains('.') ? fileName.split('.').last : '').toLowerCase();

    // Cloudinary accepts any bytes for a raw upload. Reject an incorrectly
    // labelled PDF before it is persisted, otherwise the URL looks valid but
    // every browser reports "Failed to load PDF document".
    if (ext == 'pdf' && file.bytes != null && !_hasPdfSignature(file.bytes!)) {
      throw Exception(
        '"$fileName" is not a valid PDF file. Please select the original PDF again.',
      );
    }

    // Determine Cloudinary resource_type
    String resourceType = resourceTypeOverride ?? 'auto';
    if (resourceType == 'auto') {
      if (['mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv', 'webm'].contains(ext)) {
        resourceType = 'video';
      } else if (ext == 'pdf') {
        // Cloudinary processes PDFs as image assets, which allows normal PDF
        // delivery and inline viewing. Password-protected PDFs are the one
        // exception and must be handled as raw files by a server-side flow.
        resourceType = 'image';
      } else if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'svg'].contains(ext)) {
        resourceType = 'image';
      } else {
        // DOC, DOCX, ZIP, etc.
        resourceType = 'raw';
      }
    }

    debugPrint('CloudinaryUploadService: Uploading $fileName (type: $resourceType, size: ${file.size} bytes) to folder $folder');

    // 1. Try Direct Unsigned Upload to Cloudinary REST API if preset works
    try {
      final uploadUrl = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/$resourceType/upload');
      final request = http.MultipartRequest('POST', uploadUrl);
      request.fields['upload_preset'] = uploadPreset;
      request.fields['folder'] = folder;

      if (kIsWeb || file.bytes != null) {
        if (file.bytes != null) {
          request.files.add(http.MultipartFile.fromBytes(
            'file',
            file.bytes!,
            filename: fileName,
          ));
        }
      } else if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
        request.files.add(await http.MultipartFile.fromPath(
          'file',
          file.path!,
          filename: fileName,
        ));
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final extractedUrl = extractCloudinaryUrl(response.body);
        if (extractedUrl != null && extractedUrl.isNotEmpty) {
          final Map<String, dynamic> data = json.decode(response.body);
          final publicId = (data['public_id'] ?? '').toString();
          final resType = (data['resource_type'] ?? resourceType).toString();

          debugPrint('[CloudinaryUploadService] HTTP ${response.statusCode}');
          debugPrint('[CloudinaryUploadService] secure_url=$extractedUrl');

          return CloudinaryAsset(
            title: fileName,
            url: extractedUrl,
            publicId: publicId,
            secureUrl: extractedUrl,
            resourceType: resType,
            sizeInBytes: file.size,
            format: (data['format'] ?? ext).toString(),
            localPath: kIsWeb ? null : file.path,
            bytes: file.bytes,
          );
        }
      }
      debugPrint('Direct Cloudinary upload returned ${response.statusCode}: ${response.body}');
    } catch (e) {
      debugPrint('Direct Cloudinary upload failed: $e');
    }

    // 2. Fallback to Backend Multipart upload
    debugPrint('CloudinaryUploadService: Direct unsigned upload unavailable; routing $fileName to backend multipart streaming');

    final candidateEndpoints = [
      '${ApiConstants.baseUrl}/upload',
      '${ApiConstants.baseUrl}/exams/upload-image',
      '${ApiConstants.baseUrl}/cloudinary/upload',
      '${ApiConstants.baseUrl}/upload-image',
    ];

    String? lastErrorResponseBody;
    int lastStatusCode = 0;

    for (final endpointUrl in candidateEndpoints) {
      try {
        final uri = Uri.parse(endpointUrl);
        final request = http.MultipartRequest('POST', uri);

        request.headers['Accept'] = 'application/json';
        final token = await _getToken();
        if (token != null && token.isNotEmpty) {
          request.headers['Authorization'] = 'Bearer $token';
        }

        request.fields['folder'] = folder;
        request.fields['resourceType'] = resourceType;
        request.fields['resource_type'] = resourceType;

        if (kIsWeb || file.bytes != null) {
          if (file.bytes == null) {
            throw Exception('File bytes are missing for upload on web.');
          }
          request.files.add(http.MultipartFile.fromBytes(
            'file',
            file.bytes!,
            filename: fileName,
          ));
        } else if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
          request.files.add(await http.MultipartFile.fromPath(
            'file',
            file.path!,
            filename: fileName,
          ));
        } else {
          throw Exception('Neither file path nor bytes are available for $fileName.');
        }

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        lastStatusCode = response.statusCode;
        lastErrorResponseBody = response.body;

        debugPrint('[CloudinaryUploadService] HTTP ${response.statusCode}');
        debugPrint('[CloudinaryUploadService] RAW RESPONSE: ${response.body}');

        if (response.statusCode == 200 || response.statusCode == 201) {
          final extractedUrl = extractCloudinaryUrl(response.body);
          if (extractedUrl != null && extractedUrl.isNotEmpty) {
            debugPrint('[CloudinaryUploadService] secure_url=$extractedUrl');

            Map<String, dynamic> data = {};
            try {
              data = json.decode(response.body);
            } catch (_) {}

            final publicId = (data['public_id'] ?? data['publicId'] ?? '').toString();
            final resType = (data['resource_type'] ?? data['resourceType'] ?? resourceType).toString();

            return CloudinaryAsset(
              title: fileName,
              url: extractedUrl,
              publicId: publicId,
              secureUrl: extractedUrl,
              resourceType: resType,
              sizeInBytes: file.size,
              format: (data['format'] ?? ext).toString(),
              localPath: kIsWeb ? null : file.path,
              bytes: file.bytes,
            );
          } else {
            throw Exception('Image upload succeeded at HTTP level but backend returned no Cloudinary URL');
          }
        } else if (response.statusCode == 404) {
          // Endpoint candidate not found, try next candidate
          continue;
        } else {
          throw Exception('Backend image upload failed with status ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        if (e.toString().contains('404')) {
          continue;
        }
        debugPrint('Backend upload attempt to $endpointUrl failed: $e');
        rethrow;
      }
    }

    throw Exception(
      'Image upload failed (HTTP $lastStatusCode): ${lastErrorResponseBody ?? "No valid upload endpoint responded"}',
    );
  }
}

bool _hasPdfSignature(Uint8List bytes) {
  if (bytes.length < 5) return false;

  // A PDF header may be preceded by a small byte-order marker or whitespace.
  final limit = bytes.length < 1024 ? bytes.length - 4 : 1020;
  for (var index = 0; index <= limit; index++) {
    if (bytes[index] == 0x25 &&
        bytes[index + 1] == 0x50 &&
        bytes[index + 2] == 0x44 &&
        bytes[index + 3] == 0x46 &&
        bytes[index + 4] == 0x2D) {
      return true;
    }
  }
  return false;
}
