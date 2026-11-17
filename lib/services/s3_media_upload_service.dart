import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, FileMode, RandomAccessFile;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Direct-to-S3 media uploads. The API only handles short-lived upload grants;
/// file bytes are sent from Flutter to S3, never through the application API.
class S3MediaUploadService {
  S3MediaUploadService._();
  static final S3MediaUploadService instance = S3MediaUploadService._();

  final Dio _dio = Dio();
  static const int _partSize = 8 * 1024 * 1024;
  static const int _parallelParts = 4;

  Future<Map<String, String>> _headers() async {
    String? token;
    try { token = await AuthService().getToken(); } catch (_) {}
    if (token == null || token.trim().isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString('admin_token') ?? prefs.getString('auth_token') ?? prefs.getString('token');
    }
    if (token == null || token.trim().isEmpty) throw Exception('Please sign in again before uploading media.');
    return {'Authorization': 'Bearer ${token.trim()}', 'Accept': 'application/json'};
  }

  dynamic _decode(dynamic value) {
    if (value is String) { try { return jsonDecode(value); } catch (_) {} }
    return value;
  }

  Map<String, dynamic> _map(dynamic value) {
    final decoded = _decode(value);
    if (decoded is Map) {
      final m = Map<String, dynamic>.from(decoded);
      for (final k in ['data', 'result', 'upload', 'media', 'object']) {
        if (m[k] is Map) return {...m, ...Map<String, dynamic>.from(m[k] as Map)};
      }
      return m;
    }
    throw Exception('The media API returned an invalid response.');
  }

  String _first(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) { final v = m[k]?.toString().trim(); if (v != null && v.isNotEmpty) return v; }
    return '';
  }

  Future<Map<String, dynamic>> uploadObject({required PlatformFile file, required String resourceType, CancelToken? cancelToken, void Function(double)? onProgress}) async {
    final effectiveType = (resourceType == 'doc' || resourceType == 'document' || resourceType == 'attachment') ? 'document' : resourceType;
    if (effectiveType != 'image' && effectiveType != 'pdf' && effectiveType != 'document') {
      throw ArgumentError.value(resourceType, 'resourceType', 'Object uploads support only image, pdf, or document media.');
    }
    if (file.size <= 0) throw Exception('The selected file is empty.');
    final name = file.name;
    final extension = name.split('.').last.toLowerCase();
    final contentType = switch (effectiveType) {
      'image' => switch (extension) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          'gif' => 'image/gif',
          'svg' => throw ArgumentError.value(name, 'file', 'SVG uploads are not supported by the S3 backend.'),
          _ => throw ArgumentError.value(name, 'file', 'Only JPEG, PNG, WebP, and GIF images are supported for S3 uploads.'),
        },
      'pdf' => extension == 'pdf'
          ? 'application/pdf'
          : throw ArgumentError.value(name, 'file', 'Only PDF files are supported for S3 uploads.'),
      'document' => switch (extension) {
          'doc' => 'application/msword',
          'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          'ppt' => 'application/vnd.ms-powerpoint',
          'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
          'xls' => 'application/vnd.ms-excel',
          'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          'txt' => 'text/plain',
          'csv' => 'text/csv',
          'zip' => 'application/zip',
          'rar' => 'application/vnd.rar',
          _ => 'application/octet-stream',
        },
      _ => throw ArgumentError.value(resourceType, 'resourceType', 'Object uploads support only image, pdf, or document media.'),
    };
    final headers = await _headers();
    final mediaType = effectiveType == 'image' ? 'image' : (effectiveType == 'pdf' ? 'pdf' : 'document');
    final presign = _map((await _dio.post(ApiConstants.s3Presign, data: {'mediaType': mediaType, 'fileName': name, 'contentType': contentType, 'fileSize': file.size}, options: Options(headers: headers))).data);
    final putUrl = _first(presign, ['uploadUrl', 'presignedUrl', 'presigned_url', 'url']);
    final key = _first(presign, ['s3Key', 'key', 'objectKey']);
    if (putUrl.isEmpty || key.isEmpty) throw Exception('The S3 presign response did not include an upload URL and object key.');
    try {
      final source = await _objectPayload(file);
      await _dio.put(putUrl, data: source.data, options: Options(headers: {'Content-Type': contentType, 'Content-Length': source.length}, responseType: ResponseType.plain), onSendProgress: (sent, total) { if (total > 0) onProgress?.call(sent / total); }, cancelToken: cancelToken);
      final complete = _map((await _dio.post(ApiConstants.s3Complete, data: {'mediaType': mediaType, 'key': key, 'fileName': name, 'contentType': contentType, 'fileSize': file.size}, options: Options(headers: headers), cancelToken: cancelToken)).data);
      return _mediaResult(complete, key, name, effectiveType, contentType, file.size);
    } catch (error) { throw Exception('S3 object upload or completion failed: $error'); }
  }

  /// Upload progress kept per picked file, so a retry continues where the failed
  /// attempt stopped. On web the picker gives a stream that can be read only once:
  /// starting over would fail with "Stream has already been listened to".
  static final Expando<_S3VideoUploadSession> _videoSessions = Expando('s3VideoUpload');
  static final Expando<Uint8List> _objectBytes = Expando('s3ObjectBytes');

  Future<Map<String, dynamic>> uploadVideo({
    required PlatformFile file,
    CancelToken? cancelToken,
    void Function(double)? onProgress,
  }) async {
    if (file.size <= 0) throw Exception('The selected video is empty.');
    final name = file.name;
    final extension = (file.extension != null && file.extension!.trim().isNotEmpty)
        ? file.extension!.trim().toLowerCase()
        : (name.contains('.') ? name.split('.').last.trim().toLowerCase() : '');
    final contentType = extension == 'mp4'
        ? 'video/mp4'
        : extension == 'mov'
            ? 'video/quicktime'
            : extension == 'avi'
                ? 'video/x-msvideo'
                : extension == 'webm'
                    ? 'video/webm'
                    : extension.isNotEmpty
                        ? 'video/$extension'
                        : 'video/mp4';
    final headers = await _headers();
    final session = _videoSessions[file] ??= _S3VideoUploadSession(_S3PartReader(file));
    try {
      if (session.uploadId == null || session.key == null) {
        final init = _map((await _dio.post(
          ApiConstants.s3MultipartInitiate,
          data: {'fileName': name, 'contentType': contentType, 'fileSize': file.size},
          options: Options(headers: headers),
          cancelToken: cancelToken,
        )).data);
        final uploadId = _first(init, ['uploadId', 'upload_id', 'multipartUploadId']);
        final key = _first(init, ['s3Key', 'key', 'objectKey']);
        if (uploadId.isEmpty || key.isEmpty) {
          throw Exception('The multipart API did not return an upload ID and S3 key.');
        }
        session.uploadId = uploadId;
        session.key = key;
      }
      final uploadId = session.uploadId!;
      final key = session.key!;
      final totalParts = (file.size / _partSize).ceil();
      // Bytes of parts still in flight, for a smooth progress bar.
      final inFlight = <int, int>{};
      void report() {
        final sent = session.sentTotal + inFlight.values.fold<int>(0, (a, b) => a + b);
        onProgress?.call((sent / file.size).clamp(0.0, 1.0));
      }

      Future<void> uploadPart(int partNo, Uint8List bytes) async {
        final grant = _map((await _dio.post(
          ApiConstants.s3MultipartPartUrl,
          data: {'uploadId': uploadId, 'key': key, 'partNumber': partNo},
          options: Options(headers: headers),
          cancelToken: cancelToken,
        )).data);
        final partUrl = _first(grant, ['uploadUrl', 'presignedUrl', 'presigned_url', 'url']);
        if (partUrl.isEmpty) {
          throw Exception('No presigned URL was returned for video part $partNo.');
        }
        Response? response;
        for (var attempt = 1; attempt <= 3; attempt++) {
          try {
            response = await _dio.put(
              partUrl,
              data: bytes,
              options: Options(
                headers: {
                  'Content-Length': bytes.length,
                  'Content-Type': 'application/octet-stream',
                },
                responseType: ResponseType.plain,
              ),
              onSendProgress: (sent, _) {
                inFlight[partNo] = sent;
                report();
              },
              cancelToken: cancelToken,
            );
            break;
          } on DioException {
            inFlight.remove(partNo);
            if (cancelToken?.isCancelled == true) rethrow;
            if (attempt == 3) rethrow;
            await Future.delayed(Duration(milliseconds: 500 * attempt));
          }
        }
        inFlight.remove(partNo);
        final etag = response?.headers.value('etag') ?? response?.headers.value('ETag');
        if (etag == null || etag.isEmpty) {
          throw Exception('S3 did not return an ETag for video part $partNo.');
        }
        session.etags[partNo] = etag;
        session.pending.remove(partNo);
        session.sentTotal += bytes.length;
        report();
      }

      if (session.etags.isNotEmpty) report();
      // Send several parts at once: one at a time is slow over a long distance
      // (each part waits for its own round trips to the API and to S3).
      while (session.etags.length < totalParts) {
        if (cancelToken?.isCancelled == true) {
          throw DioException.requestCancelled(
            requestOptions: RequestOptions(path: ''),
            reason: 'Upload cancelled by user',
          );
        }
        final batch = <int, Uint8List>{};
        // Parts already read but not accepted by S3 (a retry) go first.
        for (final entry in session.pending.entries) {
          if (batch.length >= _parallelParts) break;
          batch[entry.key] = entry.value;
        }
        // The picked file can only be read in order, one part after another.
        while (batch.length < _parallelParts && session.nextPartToRead <= totalParts) {
          final partNo = session.nextPartToRead;
          final start = (partNo - 1) * _partSize;
          final end = (start + _partSize < file.size) ? start + _partSize : file.size;
          Uint8List bytes;
          try {
            bytes = await session.reader.read(end - start);
          } catch (e) {
            session.broken = true;
            throw Exception('Could not read the selected video ($e). Please select the file again and retry.');
          }
          session.pending[partNo] = bytes;
          session.nextPartToRead++;
          batch[partNo] = bytes;
        }
        if (batch.isEmpty) {
          throw Exception('Video upload lost track of its parts. Please select the file again and retry.');
        }
        await Future.wait(batch.entries.map((e) => uploadPart(e.key, e.value)));
      }
      final parts = (session.etags.keys.toList()..sort())
          .map((n) => {'partNumber': n, 'etag': session.etags[n]})
          .toList();
      final done = _map((await _dio.post(
        ApiConstants.s3MultipartComplete,
        data: {'uploadId': uploadId, 'key': key, 'parts': parts},
        options: Options(headers: headers),
        cancelToken: cancelToken,
      )).data);
      _videoSessions[file] = null;
      session.reader.close();
      return _mediaResult(done, key, name, 'video', contentType, file.size);
    } catch (_) {
      // The upload stays open so "Retry" resumes it. Only a file that can no longer
      // be read is given up; the admin then selects the file again.
      if (session.broken) {
        _videoSessions[file] = null;
        session.reader.close();
        final uploadId = session.uploadId;
        final key = session.key;
        if (uploadId != null && key != null) {
          try {
            await _dio.post(
              ApiConstants.s3MultipartAbort,
              data: {'uploadId': uploadId, 'key': key},
              options: Options(headers: headers),
            );
          } catch (_) {}
        }
      }
      rethrow;
    }
  }

  Map<String, dynamic> _mediaResult(Map<String, dynamic> response, String key, String name, String type, String contentType, int size) {
    final resultKey = _first(response, ['s3Key', 'key', 'objectKey']);
    if (resultKey.isNotEmpty && resultKey != key) throw Exception('S3 completion returned an unexpected object key.');
    final signedOrDeliveredUrl = _first(response, ['url', 'secureUrl', 'secure_url']);
    // Callers pick a link with `secureUrl ?? url`; an empty string would win and
    // be saved as "no video", so every link field falls back to the S3 key.
    final link = signedOrDeliveredUrl.isEmpty ? key : signedOrDeliveredUrl;
    return {...response, 'title': name, 'name': name, 'fileName': name, 'storageProvider': 's3', 's3Key': key, 'resourceType': type, 'contentType': contentType, 'size': size, 'url': link, 'secureUrl': link, 'secure_url': link};
  }

  Future<({dynamic data, int length})> _objectPayload(PlatformFile file) async {
    if (kIsWeb) {
      Uint8List bytes;
      if (file.bytes != null && file.bytes!.isNotEmpty) {
        bytes = file.bytes!;
      } else if (_objectBytes[file] != null) {
        bytes = _objectBytes[file]!;
      } else if (file.readStream != null) {
        final builder = BytesBuilder(copy: false);
        try {
          await for (final chunk in file.readStream!) {
            builder.add(chunk);
          }
        } on StateError {
          throw Exception('The selected file can no longer be read. Please select the file again and retry.');
        }
        bytes = builder.takeBytes();
        _objectBytes[file] = bytes;
      } else {
        throw Exception('The selected file has no readable data on Web. Reselect the file and try again.');
      }
      return (data: bytes, length: bytes.length);
    }
    if (file.bytes != null) return (data: Stream<List<int>>.value(file.bytes!), length: file.bytes!.length);
    if (file.readStream != null) return (data: file.readStream!, length: file.size);
    if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
      final ioFile = File(file.path!);
      return (data: ioFile.openRead(), length: await ioFile.length());
    }
    throw Exception('The selected file has no readable path, byte stream, or in-memory data. Reselect the file and try again.');
  }
}

/// Reads one bounded part at a time from the picker stream or disk. This keeps
/// large video uploads from buffering the entire file in Dart memory.
class _S3VideoUploadSession {
  _S3VideoUploadSession(this.reader);

  final _S3PartReader reader;
  String? uploadId;
  String? key;
  final Map<int, String> etags = {};
  final Map<int, Uint8List> pending = {};
  int nextPartToRead = 1;
  int sentTotal = 0;
  bool broken = false;
}

class _S3PartReader {
  _S3PartReader(PlatformFile file)
      : _bytes = file.bytes,
        _iterator = file.bytes == null && file.readStream != null
            ? StreamIterator<List<int>>(file.readStream!)
            : null,
        _raf = (file.bytes == null && file.readStream == null && !kIsWeb && file.path != null && file.path!.isNotEmpty)
            ? File(file.path!).openSync(mode: FileMode.read)
            : null;

  final Uint8List? _bytes;
  final StreamIterator<List<int>>? _iterator;
  final RandomAccessFile? _raf;
  final BytesBuilder _pending = BytesBuilder(copy: false);
  int _byteOffset = 0;

  Future<Uint8List> read(int count) async {
    if (_bytes != null) {
      final end = _byteOffset + count;
      if (end > _bytes.length) throw Exception('Unexpected end of selected file.');
      final chunk = Uint8List.fromList(_bytes.sublist(_byteOffset, end));
      _byteOffset = end;
      return chunk;
    }
    if (_raf != null) {
      final chunk = await _raf.read(count);
      if (chunk.isEmpty && count > 0) throw Exception('Unexpected end of selected file on disk.');
      return chunk;
    }
    final iterator = _iterator;
    if (iterator == null) throw Exception('This platform did not provide a readable file stream. Please reselect the file.');
    while (_pending.length < count && await iterator.moveNext()) {
      _pending.add(iterator.current);
    }
    final buffered = _pending.takeBytes();
    if (buffered.length < count) throw Exception('Could not read the next video part from the selected file.');
    final chunk = Uint8List.fromList(buffered.sublist(0, count));
    if (buffered.length > count) _pending.add(buffered.sublist(count));
    return chunk;
  }

  void close() {
    try {
      _raf?.closeSync();
    } catch (_) {}
  }
}
