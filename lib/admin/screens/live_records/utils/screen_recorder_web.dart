// ignore_for_file: avoid_web_libraries_in_flutter, uri_does_not_exist, undefined_function
import 'dart:js_interop' as js_interop;
import 'dart:js_util' as js_util;
import 'package:universal_html/html.dart' as html;

@js_interop.JS('navigator.mediaDevices.getDisplayMedia')
external js_interop.JSPromise<js_interop.JSAny?> _getDisplayMedia(
  js_interop.JSAny? options,
);

Future<html.MediaStream?> getDisplayMediaStream() async {
  final mediaDevices = html.window.navigator.mediaDevices;
  if (mediaDevices == null) return null;
  final stream = await js_util.promiseToFuture<html.MediaStream>(
    js_util.callMethod(mediaDevices, 'getDisplayMedia', [
      js_util.jsify({
        'video': {'mediaSource': 'screen'},
        'audio': true,
      })
    ]),
  );
  return stream;
}
