import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:universal_html/html.dart' as html;

/// Representation of signed upload parameters returned by backend /api/upload/video/signature
class CloudinaryVideoSignature {
  final int timestamp;
  final String signature;
  final String apiKey;
  final String cloudName;
  final String folder;
  final String resourceType;
  final String uploadUrl;

  CloudinaryVideoSignature({
    required this.timestamp,
    required this.signature,
    required this.apiKey,
    required this.cloudName,
    required this.folder,
    required this.resourceType,
    required this.uploadUrl,
  });

  factory CloudinaryVideoSignature.fromJson(Map<String, dynamic> json) {
    dynamic data = json['data'] ?? json;
    if (data is Map && data['data'] != null) {
      data = data['data'];
    }
    final map = data is Map<String, dynamic>
        ? data
        : (data is Map ? Map<String, dynamic>.from(data) : json);

    return CloudinaryVideoSignature(
      timestamp: (map['timestamp'] ?? 0) is num ? (map['timestamp'] ?? 0).toInt() : 0,
      signature: (map['signature'] ?? '').toString(),
      apiKey: (map['apiKey'] ?? map['api_key'] ?? map['key'] ?? '').toString(),
      cloudName: (map['cloudName'] ?? map['cloud_name'] ?? '').toString(),
      folder: (map['folder'] ?? 'homeopathy-media/videos').toString(),
      resourceType: (map['resourceType'] ?? map['resource_type'] ?? 'video').toString(),
      uploadUrl: (map['uploadUrl'] ?? map['upload_url'] ?? '').toString(),
    );
  }
}

/// Metadata extracted from Cloudinary direct upload response
class CloudinaryVideoMetadata {
  final String videoUrl;
  final String videoPublicId;
  final String videoResourceType;
  final int videoDuration;
  final int videoWidth;
  final int videoHeight;
  final String videoFormat;
  final int videoBytes;

  CloudinaryVideoMetadata({
    required this.videoUrl,
    required this.videoPublicId,
    this.videoResourceType = 'video',
    this.videoDuration = 0,
    this.videoWidth = 0,
    this.videoHeight = 0,
    this.videoFormat = 'mp4',
    this.videoBytes = 0,
  });

  Map<String, dynamic> toJson() => {
        'videoUrl': videoUrl,
        'videoPublicId': videoPublicId,
        'videoResourceType': videoResourceType,
        'videoDuration': videoDuration,
        'videoWidth': videoWidth,
        'videoHeight': videoHeight,
        'videoFormat': videoFormat,
        'videoBytes': videoBytes,
      };
}

/// Token to allow cancelling an ongoing video upload
class CloudinaryCancelToken {
  bool _isCancelled = false;
  http.Client? activeClient;
  VoidCallback? onCancel;

  bool get isCancelled => _isCancelled;

  void cancel() {
    _isCancelled = true;
    try {
      activeClient?.close();
    } catch (_) {}
    try {
      onCancel?.call();
    } catch (_) {}
  }
}

/// Detailed real-time progress update for video upload
class CloudinaryUploadProgress {
  final double percent; // 0.0 to 100.0
  final int bytesUploaded;
  final int totalBytes;
  final double speedBytesPerSec; // bytes per sec
  final double etaSeconds;

  CloudinaryUploadProgress({
    required this.percent,
    required this.bytesUploaded,
    required this.totalBytes,
    required this.speedBytesPerSec,
    required this.etaSeconds,
  });
}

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

  /// Request signed upload parameters from backend endpoint POST /api/upload/video/signature
  static Future<CloudinaryVideoSignature> getVideoUploadSignature({
    String folder = 'homeopathy-media/videos',
  }) async {
    final url = Uri.parse(ApiConstants.uploadVideoSignature);
    final token = await _getToken();
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    debugPrint('[CloudinaryUploadService] Requesting video signature from $url with folder "$folder"');

    final response = await http.post(
      url,
      headers: headers,
      body: json.encode({'folder': folder}),
    );

    debugPrint('[CloudinaryUploadService] Signature HTTP ${response.statusCode}: ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      final Map<String, dynamic> data = json.decode(response.body);
      return CloudinaryVideoSignature.fromJson(data);
    }

    throw Exception(
      'Failed to request upload signature (${response.statusCode}): ${response.body}',
    );
  }

  static String _generateUploadId() {
    final rand = Random();
    final timeHex = DateTime.now().millisecondsSinceEpoch.toRadixString(16);
    final randomHex = List.generate(8, (_) => rand.nextInt(16).toRadixString(16)).join();
    return 'cld_${timeHex}_$randomHex';
  }

  /// Web implementation of chunk upload using HttpRequest and FormData
  static Future<Map<String, dynamic>> _uploadChunkWeb({
    required Uri uploadUri,
    required Uint8List chunkBytes,
    required String fileName,
    required int start,
    required int end,
    required int totalBytes,
    required String uniqueId,
    required CloudinaryVideoSignature signature,
    required void Function(int bytesInChunk) onChunkProgress,
    CloudinaryCancelToken? cancelToken,
  }) async {
    final completer = Completer<Map<String, dynamic>>();
    final xhr = html.HttpRequest();

    if (cancelToken != null) {
      cancelToken.onCancel = () {
        try {
          xhr.abort();
        } catch (_) {}
      };
    }

    xhr.open('POST', uploadUri.toString(), async: true);
    xhr.setRequestHeader('X-Unique-Upload-Id', uniqueId);
    xhr.setRequestHeader('Content-Range', 'bytes $start-${end - 1}/$totalBytes');

    xhr.upload.onProgress.listen((html.ProgressEvent event) {
      if (event.loaded != null) {
        onChunkProgress(event.loaded!);
      }
    });

    xhr.onLoad.listen((_) {
      if (cancelToken?.isCancelled == true) {
        if (!completer.isCompleted) {
          completer.completeError(Exception('Upload cancelled by user.'));
        }
        return;
      }

      final status = xhr.status ?? 0;
      debugPrint('[CloudinaryUploadService] CLOUDINARY RESPONSE STATUS: $status');
      if (status == 200 || status == 201) {
        try {
          final resText = xhr.responseText ?? '{}';
          final Map<String, dynamic> data = json.decode(resText);
          if (!completer.isCompleted) {
            completer.complete(data);
          }
        } catch (e) {
          if (!completer.isCompleted) {
            completer.complete({});
          }
        }
      } else {
        if (!completer.isCompleted) {
          completer.completeError(
            Exception('Cloudinary chunk upload failed (HTTP $status): ${xhr.responseText}'),
          );
        }
      }
    });

    xhr.onError.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Network error during Cloudinary chunk upload.'));
      }
    });

    xhr.onAbort.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Upload cancelled by user.'));
      }
    });

    final formData = html.FormData();
    formData.append('api_key', signature.apiKey);
    formData.append('timestamp', signature.timestamp.toString());
    formData.append('signature', signature.signature);
    formData.append('folder', signature.folder);
    formData.append('resource_type', signature.resourceType);

    final blob = html.Blob([chunkBytes]);
    formData.appendBlob('file', blob, fileName);

    xhr.send(formData);

    return completer.future;
  }

  /// IO implementation of chunk upload using http.MultipartRequest
  static Future<Map<String, dynamic>> _uploadChunkIO({
    required Uri uploadUri,
    required Uint8List chunkBytes,
    required String fileName,
    required int start,
    required int end,
    required int totalBytes,
    required String uniqueId,
    required CloudinaryVideoSignature signature,
    CloudinaryCancelToken? cancelToken,
  }) async {
    final client = http.Client();
    cancelToken?.activeClient = client;

    try {
      final request = http.MultipartRequest('POST', uploadUri);
      request.headers['Content-Range'] = 'bytes $start-${end - 1}/$totalBytes';
      request.headers['X-Unique-Upload-Id'] = uniqueId;

      request.fields['api_key'] = signature.apiKey;
      request.fields['timestamp'] = signature.timestamp.toString();
      request.fields['signature'] = signature.signature;
      request.fields['folder'] = signature.folder;
      request.fields['resource_type'] = signature.resourceType;

      request.files.add(http.MultipartFile.fromBytes(
        'file',
        chunkBytes,
        filename: fileName,
      ));

      final streamedResponse = await client.send(request);
      final response = await http.Response.fromStream(streamedResponse);

      if (cancelToken?.isCancelled == true) {
        throw Exception('Upload cancelled by user.');
      }

      debugPrint('[CloudinaryUploadService] CLOUDINARY RESPONSE STATUS: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          return json.decode(response.body);
        } catch (_) {
          return {};
        }
      } else {
        throw Exception('Cloudinary chunk upload failed (HTTP ${response.statusCode}): ${response.body}');
      }
    } finally {
      client.close();
    }
  }

  /// Web implementation of single file upload with granular progress
  static Future<Map<String, dynamic>> _uploadSingleWeb({
    required Uri uploadUri,
    required Uint8List fileBytes,
    required String fileName,
    required CloudinaryVideoSignature signature,
    required void Function(int loaded, int total) onProgress,
    CloudinaryCancelToken? cancelToken,
  }) async {
    final completer = Completer<Map<String, dynamic>>();
    final xhr = html.HttpRequest();

    if (cancelToken != null) {
      cancelToken.onCancel = () {
        try {
          xhr.abort();
        } catch (_) {}
      };
    }

    xhr.open('POST', uploadUri.toString(), async: true);

    xhr.upload.onProgress.listen((html.ProgressEvent event) {
      if (event.loaded != null && event.total != null) {
        onProgress(event.loaded!, event.total!);
      }
    });

    xhr.onLoad.listen((_) {
      if (cancelToken?.isCancelled == true) {
        if (!completer.isCompleted) {
          completer.completeError(Exception('Upload cancelled by user.'));
        }
        return;
      }

      final status = xhr.status ?? 0;
      debugPrint('[CloudinaryUploadService] CLOUDINARY RESPONSE STATUS: $status');
      if (status == 200 || status == 201) {
        try {
          final resText = xhr.responseText ?? '{}';
          final Map<String, dynamic> data = json.decode(resText);
          if (!completer.isCompleted) {
            completer.complete(data);
          }
        } catch (e) {
          if (!completer.isCompleted) {
            completer.complete({});
          }
        }
      } else {
        if (!completer.isCompleted) {
          completer.completeError(
            Exception('Cloudinary direct video upload failed (HTTP $status): ${xhr.responseText}'),
          );
        }
      }
    });

    xhr.onError.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Network error during video upload.'));
      }
    });

    xhr.onAbort.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Upload cancelled by user.'));
      }
    });

    final formData = html.FormData();
    formData.append('api_key', signature.apiKey);
    formData.append('timestamp', signature.timestamp.toString());
    formData.append('signature', signature.signature);
    formData.append('folder', signature.folder);
    formData.append('resource_type', signature.resourceType);

    final blob = html.Blob([fileBytes]);
    formData.appendBlob('file', blob, fileName);

    xhr.send(formData);

    return completer.future;
  }

  /// IO implementation of single file upload
  static Future<Map<String, dynamic>> _uploadSingleIO({
    required Uri uploadUri,
    required Uint8List fileBytes,
    required String fileName,
    required CloudinaryVideoSignature signature,
    CloudinaryCancelToken? cancelToken,
  }) async {
    final client = http.Client();
    cancelToken?.activeClient = client;

    try {
      final request = http.MultipartRequest('POST', uploadUri);
      request.fields['api_key'] = signature.apiKey;
      request.fields['timestamp'] = signature.timestamp.toString();
      request.fields['signature'] = signature.signature;
      request.fields['folder'] = signature.folder;
      request.fields['resource_type'] = signature.resourceType;

      request.files.add(http.MultipartFile.fromBytes(
        'file',
        fileBytes,
        filename: fileName,
      ));

      final streamedResponse = await client.send(request);
      final response = await http.Response.fromStream(streamedResponse);

      if (cancelToken?.isCancelled == true) {
        throw Exception('Upload cancelled by user.');
      }

      debugPrint('[CloudinaryUploadService] CLOUDINARY RESPONSE STATUS: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return json.decode(response.body);
      } else {
        throw Exception('Cloudinary direct video upload failed (HTTP ${response.statusCode}): ${response.body}');
      }
    } finally {
      client.close();
    }
  }

  /// Uploads a course video file DIRECTLY to Cloudinary using signed parameters returned by backend.
  /// NO video bytes pass through the Node backend.
  /// Supports chunked upload for large files up to 500 MB, continuous progress callbacks, and cancellation.
  static Future<CloudinaryVideoMetadata> uploadVideoDirectSigned({
    required PlatformFile file,
    String folder = 'homeopathy-media/videos',
    void Function(CloudinaryUploadProgress progress)? onProgress,
    CloudinaryCancelToken? cancelToken,
  }) async {
    final totalBytes = file.size;
    final fileName = file.name;
    final ext = (fileName.contains('.') ? fileName.split('.').last : 'mp4').toLowerCase();

    // 1. File size validation: Reject files larger than 500 MB before uploading
    if (totalBytes > 500 * 1024 * 1024) {
      throw Exception('Video is too large. Maximum allowed size is 500 MB.');
    }

    if (totalBytes <= 0) {
      throw Exception('Selected video file is empty (0 bytes).');
    }

    // 2. Obtain signature parameters from backend (POST /api/upload/video/signature)
    final signature = await getVideoUploadSignature(folder: folder);

    if (cancelToken?.isCancelled == true) {
      throw Exception('Upload cancelled before Cloudinary upload started.');
    }

    // Determine target upload URL from signature response or fallback
    Uri uploadUri;
    if (signature.uploadUrl.isNotEmpty) {
      uploadUri = Uri.parse(signature.uploadUrl);
    } else {
      uploadUri = Uri.parse('https://api.cloudinary.com/v1_1/${signature.cloudName}/video/upload');
    }

    Uint8List? fileBytes = file.bytes;
    if (fileBytes == null && !kIsWeb && file.path != null && file.path!.isNotEmpty) {
      try {
        fileBytes = await File(file.path!).readAsBytes();
      } catch (e) {
        debugPrint('[CloudinaryUploadService] Error reading file bytes: $e');
      }
    }

    if (fileBytes == null || fileBytes.isEmpty) {
      throw Exception('Unable to access file content for video upload.');
    }

    // 3. Perform Direct Signed Upload:
    // Files <= 20 MB use single request; files > 20 MB (up to 500 MB) use Cloudinary chunked upload.
    const int normalUploadThreshold = 20 * 1024 * 1024; // 20 MB
    const int chunkSize = 10 * 1024 * 1024; // 10 MB per chunk (well above Cloudinary's 5MB minimum)
    final startTime = DateTime.now();

    Map<String, dynamic>? finalResponseMap;

    if (totalBytes > normalUploadThreshold) {
      // Large video: Cloudinary Chunked / Resumable Signed Upload
      final uniqueId = _generateUploadId();
      final totalChunks = (totalBytes / chunkSize).ceil();
      debugPrint('[CloudinaryUploadService] UPLOAD MODE: CHUNKED');
      debugPrint('[CloudinaryUploadService] FILE SIZE: $totalBytes');
      debugPrint('[CloudinaryUploadService] CHUNK SIZE: $chunkSize');
      debugPrint('[CloudinaryUploadService] TOTAL CHUNKS: $totalChunks');
      debugPrint('[CloudinaryUploadService] UNIQUE UPLOAD ID: $uniqueId');

      int currentChunkProgressBytes = 0;
      int completedChunksBytes = 0;

      for (int i = 0; i < totalChunks; i++) {
        if (cancelToken?.isCancelled == true) {
          throw Exception('Upload cancelled by user.');
        }

        final start = i * chunkSize;
        final end = (start + chunkSize < totalBytes) ? start + chunkSize : totalBytes;
        final chunkBytes = fileBytes.sublist(start, end);
        final rangeHeader = 'bytes $start-${end - 1}/$totalBytes';
        currentChunkProgressBytes = 0;

        debugPrint('[CloudinaryUploadService] CURRENT CHUNK: ${i + 1}/$totalChunks');
        debugPrint('[CloudinaryUploadService] CONTENT RANGE: $rangeHeader');

        void updateProgress(int bytesInChunk) {
          currentChunkProgressBytes = bytesInChunk;
          final uploadedTotal = (completedChunksBytes + currentChunkProgressBytes).clamp(0, totalBytes);
          final elapsedSeconds = DateTime.now().difference(startTime).inMilliseconds / 1000.0;
          final speed = elapsedSeconds > 0 ? (uploadedTotal / elapsedSeconds) : 0.0;
          final remainingBytes = totalBytes - uploadedTotal;
          final eta = speed > 0 ? (remainingBytes / speed) : 0.0;
          final percent = (uploadedTotal / totalBytes) * 100.0;

          onProgress?.call(CloudinaryUploadProgress(
            percent: percent.clamp(0.0, 100.0),
            bytesUploaded: uploadedTotal,
            totalBytes: totalBytes,
            speedBytesPerSec: speed,
            etaSeconds: eta,
          ));
        }

        // Retry loop for transient failures on individual chunk (up to 3 attempts)
        Map<String, dynamic>? chunkResponse;
        int chunkAttempts = 0;
        const int maxChunkAttempts = 3;

        while (chunkAttempts < maxChunkAttempts) {
          chunkAttempts++;
          try {
            if (kIsWeb) {
              chunkResponse = await _uploadChunkWeb(
                uploadUri: uploadUri,
                chunkBytes: chunkBytes,
                fileName: fileName,
                start: start,
                end: end,
                totalBytes: totalBytes,
                uniqueId: uniqueId,
                signature: signature,
                onChunkProgress: updateProgress,
                cancelToken: cancelToken,
              );
            } else {
              chunkResponse = await _uploadChunkIO(
                uploadUri: uploadUri,
                chunkBytes: chunkBytes,
                fileName: fileName,
                start: start,
                end: end,
                totalBytes: totalBytes,
                uniqueId: uniqueId,
                signature: signature,
                cancelToken: cancelToken,
              );
            }
            break; // Success, proceed to next chunk
          } catch (e) {
            if (cancelToken?.isCancelled == true) {
              rethrow;
            }
            debugPrint('[CloudinaryUploadService] Chunk ${i + 1}/$totalChunks attempt $chunkAttempts failed: $e');
            if (chunkAttempts >= maxChunkAttempts) {
              rethrow;
            }
            final backoffMs = 500 * (1 << (chunkAttempts - 1));
            debugPrint('[CloudinaryUploadService] Retrying chunk ${i + 1}/$totalChunks in ${backoffMs}ms...');
            await Future.delayed(Duration(milliseconds: backoffMs));
          }
        }

        completedChunksBytes += (end - start);

        // Notify complete progress for this chunk
        final elapsedSeconds = DateTime.now().difference(startTime).inMilliseconds / 1000.0;
        final speed = elapsedSeconds > 0 ? (completedChunksBytes / elapsedSeconds) : 0.0;
        final remainingBytes = totalBytes - completedChunksBytes;
        final eta = speed > 0 ? (remainingBytes / speed) : 0.0;
        final percent = (completedChunksBytes / totalBytes) * 100.0;

        onProgress?.call(CloudinaryUploadProgress(
          percent: percent.clamp(0.0, 100.0),
          bytesUploaded: completedChunksBytes,
          totalBytes: totalBytes,
          speedBytesPerSec: speed,
          etaSeconds: eta,
        ));

        if (i == totalChunks - 1) {
          finalResponseMap = chunkResponse;
        }
      }
    } else {
      // Normal single upload (<= 20 MB)
      debugPrint('[CloudinaryUploadService] UPLOAD MODE: SINGLE');
      debugPrint('[CloudinaryUploadService] FILE SIZE: $totalBytes');
      debugPrint('[CloudinaryUploadService] CHUNK SIZE: $totalBytes');
      debugPrint('[CloudinaryUploadService] TOTAL CHUNKS: 1');
      debugPrint('[CloudinaryUploadService] CURRENT CHUNK: 1/1');
      debugPrint('[CloudinaryUploadService] Starting single request upload for $fileName ($totalBytes bytes)');
      if (kIsWeb) {
        finalResponseMap = await _uploadSingleWeb(
          uploadUri: uploadUri,
          fileBytes: fileBytes,
          fileName: fileName,
          signature: signature,
          onProgress: (loaded, total) {
            final elapsedSeconds = DateTime.now().difference(startTime).inMilliseconds / 1000.0;
            final speed = elapsedSeconds > 0 ? (loaded / elapsedSeconds) : 0.0;
            final remainingBytes = total - loaded;
            final eta = speed > 0 ? (remainingBytes / speed) : 0.0;
            final percent = (loaded / total) * 100.0;

            onProgress?.call(CloudinaryUploadProgress(
              percent: percent.clamp(0.0, 100.0),
              bytesUploaded: loaded,
              totalBytes: total,
              speedBytesPerSec: speed,
              etaSeconds: eta,
            ));
          },
          cancelToken: cancelToken,
        );
      } else {
        finalResponseMap = await _uploadSingleIO(
          uploadUri: uploadUri,
          fileBytes: fileBytes,
          fileName: fileName,
          signature: signature,
          cancelToken: cancelToken,
        );
        onProgress?.call(CloudinaryUploadProgress(
          percent: 100.0,
          bytesUploaded: totalBytes,
          totalBytes: totalBytes,
          speedBytesPerSec: 0.0,
          etaSeconds: 0.0,
        ));
      }
    }

    if (finalResponseMap == null) {
      throw Exception('Cloudinary upload completed but returned invalid response format.');
    }

    final rawSecureUrl = (finalResponseMap['secure_url'] ?? finalResponseMap['url'] ?? '').toString();
    final secureUrl = rawSecureUrl.startsWith('http://res.cloudinary.com')
        ? rawSecureUrl.replaceFirst('http://', 'https://')
        : rawSecureUrl;

    final publicId = (finalResponseMap['public_id'] ?? '').toString();
    final resType = (finalResponseMap['resource_type'] ?? 'video').toString();
    final durationNum = finalResponseMap['duration'];
    final durationSec = durationNum is num ? durationNum.toDouble().round() : 0;
    final width = (finalResponseMap['width'] is num) ? (finalResponseMap['width'] as num).toInt() : 0;
    final height = (finalResponseMap['height'] is num) ? (finalResponseMap['height'] as num).toInt() : 0;
    final format = (finalResponseMap['format'] ?? ext).toString();
    final bytes = (finalResponseMap['bytes'] is num) ? (finalResponseMap['bytes'] as num).toInt() : totalBytes;

    return CloudinaryVideoMetadata(
      videoUrl: secureUrl,
      videoPublicId: publicId,
      videoResourceType: resType,
      videoDuration: durationSec,
      videoWidth: width,
      videoHeight: height,
      videoFormat: format,
      videoBytes: bytes,
    );
  }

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

    if (url.trim().isEmpty || (!url.startsWith('http://') && !url.startsWith('https://'))) {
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
    String? filenameOverride,
    String? publicIdOverride,
    Function(double progress)? onProgress,
  }) async {
    final fileName = filenameOverride ?? file.name;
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
      if (publicIdOverride != null && publicIdOverride.trim().isNotEmpty) {
        request.fields['public_id'] = publicIdOverride.trim();
      }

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
        if (publicIdOverride != null && publicIdOverride.trim().isNotEmpty) {
          request.fields['public_id'] = publicIdOverride.trim();
          request.fields['publicId'] = publicIdOverride.trim();
        }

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
