import 'dart:async';

import 'package:universal_html/html.dart' as html;

import 'exam_browser_upload_transport_base.dart';

BrowserMultipartUploadTransport createBrowserMultipartUploadTransport() =>
    _XmlHttpRequestMultipartUploadTransport();

class _XmlHttpRequestMultipartUploadTransport
    implements BrowserMultipartUploadTransport {
  @override
  Future<BrowserMultipartUploadResponse> send(
    BrowserMultipartUploadRequest request, {
    required void Function(BrowserUploadProgress progress) onProgress,
  }) async {
    final xhr = html.HttpRequest();
    final response = Completer<BrowserMultipartUploadResponse>();
    int lastTotal = 0;

    void fail(Object error, [StackTrace? stackTrace]) {
      if (!response.isCompleted) {
        response.completeError(error, stackTrace);
      }
    }

    xhr.upload.onProgress.listen((event) {
      final loaded = event.loaded ?? 0;
      final total = event.total ?? 0;
      if (event.lengthComputable == true && total > 0) {
        lastTotal = total;
        onProgress(BrowserUploadProgress(loaded: loaded, total: total));
      }
    });
    xhr.upload.onLoad.listen((_) {
      if (lastTotal > 0) {
        onProgress(
          BrowserUploadProgress(
            loaded: lastTotal,
            total: lastTotal,
            isComplete: true,
          ),
        );
      }
    });
    xhr.onError.listen((_) => fail(Exception('Browser upload failed.')));
    xhr.onAbort.listen(
      (_) => fail(Exception('Browser upload was interrupted.')),
    );
    xhr.onTimeout.listen((_) => fail(Exception('Browser upload timed out.')));
    xhr.onLoadEnd.listen((_) {
      if (!response.isCompleted) {
        final statusCode = xhr.status ?? 0;
        if (statusCode == 0) {
          fail(Exception('Browser upload failed before receiving a response.'));
          return;
        }
        response.complete(
          BrowserMultipartUploadResponse(
            statusCode: statusCode,
            body: xhr.responseText ?? '',
          ),
        );
      }
    });

    xhr.open('POST', request.url.toString());
    request.headers.forEach(xhr.setRequestHeader);
    final formData = html.FormData()
      ..appendBlob(
        request.fieldName,
        html.Blob([request.bytes], request.contentType),
        request.fileName,
      );
    xhr.send(formData);
    return response.future;
  }
}
