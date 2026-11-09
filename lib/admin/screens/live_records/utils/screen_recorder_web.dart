// ignore_for_file: avoid_web_libraries_in_flutter, uri_does_not_exist, undefined_function
import 'dart:async';
import 'dart:js_util' as js_util;
import 'package:universal_html/html.dart' as html;
import 'package:flutter/foundation.dart';

Future<html.MediaStream?> getDisplayMediaStream() async {
  final mediaDevices = html.window.navigator.mediaDevices;
  if (mediaDevices == null) return null;

  // Construct and resume synchronously from the recording button action,
  // before either browser permission prompt can suspend user activation.
  final audioContextConstructor =
      js_util.getProperty<Object?>(html.window, 'AudioContext') ??
      js_util.getProperty<Object?>(html.window, 'webkitAudioContext');
  if (audioContextConstructor == null) {
    throw StateError('This browser does not support Web Audio capture.');
  }
  final audioContext = js_util.callConstructor<Object>(
    audioContextConstructor,
    [],
  );
  debugPrint(
    'AUDIO CONTEXT STATE BEFORE RESUME: ${_audioContextState(audioContext)}',
  );
  Object? initialResumeError;
  final initialResume = js_util
      .promiseToFuture<void>(
        js_util.callMethod<Object>(audioContext, 'resume', []),
      )
      .catchError((Object error) {
        initialResumeError = error;
      })
      .timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          initialResumeError ??= TimeoutException(
            'AudioContext resume timed out',
          );
        },
      );

  // 1. Get Screen / System Audio
  late final html.MediaStream displayStream;
  try {
    displayStream = await js_util.promiseToFuture<html.MediaStream>(
      js_util.callMethod(mediaDevices, 'getDisplayMedia', [
        js_util.jsify({
          'video': {'mediaSource': 'screen'},
          'audio': true,
        }),
      ]),
    );
  } catch (_) {
    await _closeAudioContext(audioContext);
    rethrow;
  }

  // 2. Get Microphone Audio
  late final html.MediaStream micStream;
  try {
    micStream = await js_util.promiseToFuture<html.MediaStream>(
      js_util.callMethod(mediaDevices, 'getUserMedia', [
        js_util.jsify({'audio': true, 'video': false}),
      ]),
    );
  } catch (e) {
    debugPrint(
      'MICROPHONE AUDIO UNAVAILABLE: permission denied or capture failed: $e',
    );
    for (final track in displayStream.getTracks()) {
      track.stop();
    }
    await _closeAudioContext(audioContext);
    throw StateError(
      'Microphone audio is unavailable. Allow microphone access and try again.',
    );
  }

  final displayVideoTracks = displayStream.getVideoTracks();
  final displayAudioTracks = displayStream.getAudioTracks();
  final microphoneAudioTracks = micStream.getAudioTracks();
  debugPrint('DISPLAY VIDEO TRACKS: ${displayVideoTracks.length}');
  debugPrint('DISPLAY AUDIO TRACKS: ${displayAudioTracks.length}');
  debugPrint('MICROPHONE AUDIO TRACKS: ${microphoneAudioTracks.length}');
  if (displayVideoTracks.isEmpty) {
    for (final track in displayStream.getTracks()) {
      track.stop();
    }
    for (final track in micStream.getTracks()) {
      track.stop();
    }
    await _closeAudioContext(audioContext);
    throw StateError('Screen sharing did not provide a video track.');
  }
  if (microphoneAudioTracks.isEmpty) {
    debugPrint(
      'MICROPHONE AUDIO UNAVAILABLE: no microphone audio tracks were returned',
    );
    for (final track in displayStream.getTracks()) {
      track.stop();
    }
    for (final track in micStream.getTracks()) {
      track.stop();
    }
    await _closeAudioContext(audioContext);
    throw StateError(
      'Microphone audio is unavailable. Check the selected microphone and try again.',
    );
  }

  // Await the activation-bound resume request and retry after the prompts if
  // the browser returned to a suspended state.
  await initialResume;
  if (_audioContextState(audioContext) != 'running') {
    debugPrint(
      'AUDIO CONTEXT STATE BEFORE RESUME: ${_audioContextState(audioContext)}',
    );
    try {
      await js_util
          .promiseToFuture<void>(
            js_util.callMethod<Object>(audioContext, 'resume', []),
          )
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      initialResumeError ??= e;
    }
  }
  final finalAudioContextState = _audioContextState(audioContext);
  debugPrint('AUDIO CONTEXT STATE AFTER RESUME: $finalAudioContextState');
  if (finalAudioContextState != 'running') {
    for (final track in displayStream.getTracks()) {
      track.stop();
    }
    for (final track in micStream.getTracks()) {
      track.stop();
    }
    await _closeAudioContext(audioContext);
    throw StateError(
      'Audio capture could not start (AudioContext $finalAudioContextState${initialResumeError == null ? '' : ': $initialResumeError'}).',
    );
  }

  // 3. Combine Tracks
  final combinedStream = html.MediaStream();

  // Add screen video tracks
  for (final track in displayVideoTracks) {
    combinedStream.addTrack(track);
  }

  // Mix optional display/system audio and microphone audio separately.
  final destination = js_util.callMethod<Object>(
    audioContext,
    'createMediaStreamDestination',
    [],
  );
  if (displayAudioTracks.isNotEmpty) {
    final displayAudioStream = html.MediaStream();
    for (final track in displayAudioTracks) {
      displayAudioStream.addTrack(track);
    }
    final displayAudioSource = js_util.callMethod<Object>(
      audioContext,
      'createMediaStreamSource',
      [displayAudioStream],
    );
    js_util.callMethod<Object>(displayAudioSource, 'connect', [destination]);
  }

  final microphoneAudioStream = html.MediaStream();
  for (final track in microphoneAudioTracks) {
    microphoneAudioStream.addTrack(track);
  }
  final microphoneAudioSource = js_util.callMethod<Object>(
    audioContext,
    'createMediaStreamSource',
    [microphoneAudioStream],
  );
  js_util.callMethod<Object>(microphoneAudioSource, 'connect', [destination]);

  final mixedStream = js_util.getProperty<html.MediaStream?>(
    destination,
    'stream',
  );
  final mixedAudioTracks =
      mixedStream?.getAudioTracks() ?? <html.MediaStreamTrack>[];
  for (final track in mixedAudioTracks) {
    combinedStream.addTrack(track);
  }
  debugPrint(
    'COMBINED VIDEO TRACKS: ${combinedStream.getVideoTracks().length}',
  );
  debugPrint(
    'COMBINED AUDIO TRACKS: ${combinedStream.getAudioTracks().length}',
  );
  if (combinedStream.getAudioTracks().isEmpty) {
    for (final track in displayStream.getTracks()) {
      track.stop();
    }
    for (final track in micStream.getTracks()) {
      track.stop();
    }
    await _closeAudioContext(audioContext);
    throw StateError('The combined recording stream has no audio track.');
  }

  displayVideoTracks.first.onEnded.listen((_) {
    for (final track in displayStream.getTracks()) {
      track.stop();
    }
    for (final track in micStream.getTracks()) {
      track.stop();
    }
    _closeAudioContext(audioContext);
  });

  return combinedStream;
}

String _audioContextState(Object context) =>
    js_util.getProperty<Object?>(context, 'state')?.toString() ?? 'unknown';

Future<void> _closeAudioContext(Object context) => js_util
    .promiseToFuture<void>(js_util.callMethod<Object>(context, 'close', []));

html.MediaRecorder createMediaRecorderForStream(html.MediaStream stream) {
  final mediaRecorderConstructor = js_util.getProperty<Object?>(
    html.window,
    'MediaRecorder',
  );
  if (mediaRecorderConstructor == null) {
    throw StateError('This browser does not support MediaRecorder.');
  }

  // Prefer genuine MP4/H.264/AAC output (Chrome 126+, Safari, Edge 126+).
  // Browsers that cannot produce native MP4 fall back to WEBM, which the
  // backend videoConversionService automatically converts to H.264/AAC MP4.
  const preferredMimeTypes = [
    'video/mp4;codecs=avc1.42E01E,mp4a.40.2',
    'video/mp4;codecs=h264,aac',
    'video/mp4',
    'video/webm;codecs=vp8,opus',
    'video/webm;codecs=vp9,opus',
    'video/webm',
  ];
  String? selectedMimeType;
  for (final mimeType in preferredMimeTypes) {
    if (js_util.callMethod<bool>(mediaRecorderConstructor, 'isTypeSupported', [
      mimeType,
    ])) {
      selectedMimeType = mimeType;
      break;
    }
  }

  if (selectedMimeType == null) {
    return html.MediaRecorder(stream);
  }

  return js_util.callConstructor<html.MediaRecorder>(mediaRecorderConstructor, [
    stream,
    js_util.jsify({'mimeType': selectedMimeType}),
  ]);
}

String getMediaRecorderMimeType(html.MediaRecorder recorder) =>
    js_util.getProperty<String>(recorder, 'mimeType');
