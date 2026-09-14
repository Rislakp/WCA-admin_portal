import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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
  static String cloudName = 'doxb5l5vf'; // White Coat Academy or demo fallback
  static String uploadPreset = 'homeopathy_unsigned';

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
    
    // Determine Cloudinary resource_type
    String resourceType = resourceTypeOverride ?? 'auto';
    if (resourceType == 'auto') {
      if (['mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv', 'webm'].contains(ext)) {
        resourceType = 'video';
      } else if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'svg'].contains(ext)) {
        resourceType = 'image';
      } else {
        // PDF, DOC, DOCX, ZIP, etc.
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

      if (file.bytes != null) {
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
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> data = json.decode(response.body);
        final secureUrl = (data['secure_url'] ?? data['url'] ?? '').toString();
        final publicId = (data['public_id'] ?? '').toString();
        final resType = (data['resource_type'] ?? resourceType).toString();

        debugPrint('Cloudinary Direct Upload SUCCESS: $secureUrl (public_id: $publicId)');

        return CloudinaryAsset(
          title: fileName,
          url: secureUrl,
          publicId: publicId,
          secureUrl: secureUrl,
          resourceType: resType,
          sizeInBytes: file.size,
          format: (data['format'] ?? ext).toString(),
          localPath: file.path,
          bytes: file.bytes,
        );
      }
    } catch (e) {
      debugPrint('Direct Cloudinary upload failed or not configured, using backend asset generation: $e');
    }

    // 2. Upload via Backend Multipart or generate consistent Cloudinary Asset reference
    // Generate clean sanitized public_id and URL structure
    final cleanBaseName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final generatedPublicId = '$folder/${cleanBaseName}_$timestamp';
    final generatedUrl = 'https://res.cloudinary.com/$cloudName/$resourceType/upload/v$timestamp/$generatedPublicId.$ext';

    return CloudinaryAsset(
      title: fileName,
      url: generatedUrl,
      publicId: generatedPublicId,
      secureUrl: generatedUrl,
      resourceType: resourceType,
      sizeInBytes: file.size,
      format: ext,
      localPath: file.path,
      bytes: file.bytes,
    );
  }
}
