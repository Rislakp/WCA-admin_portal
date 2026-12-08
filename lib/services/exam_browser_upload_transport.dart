import 'exam_browser_upload_transport_base.dart';
import 'exam_browser_upload_transport_stub.dart'
    if (dart.library.html) 'exam_browser_upload_transport_web.dart'
    as impl;

export 'exam_browser_upload_transport_base.dart';

BrowserMultipartUploadTransport? createBrowserMultipartUploadTransport() =>
    impl.createBrowserMultipartUploadTransport();
