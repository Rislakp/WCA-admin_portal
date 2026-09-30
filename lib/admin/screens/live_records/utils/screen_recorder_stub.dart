import 'package:universal_html/html.dart' as html;

Future<html.MediaStream?> getDisplayMediaStream() async {
  return null;
}

html.MediaRecorder createMediaRecorderForStream(html.MediaStream stream) =>
    throw UnsupportedError('MediaRecorder is available only on the web.');

String getMediaRecorderMimeType(html.MediaRecorder recorder) => '';
