import 'dart:typed_data';

class BrowserMultipartUploadRequest {
  const BrowserMultipartUploadRequest({
    required this.url,
    required this.headers,
    required this.fieldName,
    required this.bytes,
    required this.fileName,
    required this.contentType,
  });

  final Uri url;
  final Map<String, String> headers;
  final String fieldName;
  final Uint8List bytes;
  final String fileName;
  final String contentType;
}

class BrowserUploadProgress {
  const BrowserUploadProgress({
    required this.loaded,
    required this.total,
    this.isComplete = false,
  });

  final int loaded;
  final int total;
  final bool isComplete;
}

class BrowserMultipartUploadResponse {
  const BrowserMultipartUploadResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;
}

abstract class BrowserMultipartUploadTransport {
  Future<BrowserMultipartUploadResponse> send(
    BrowserMultipartUploadRequest request, {
    required void Function(BrowserUploadProgress progress) onProgress,
  });
}
