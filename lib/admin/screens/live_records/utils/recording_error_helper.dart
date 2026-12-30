import 'package:flutter/material.dart';

/// Exact user-facing error message displayed when microphone access is denied or unavailable.
const String kMicrophonePermissionErrorMessage =
    'Microphone access is blocked or unavailable → Please allow microphone permission in Chrome Site Settings → Select Allow for Microphone → Refresh the page → Click Start Recording again.';

/// Exception thrown when microphone audio cannot be acquired due to permission denial or device unavailability.
class MicrophonePermissionException implements Exception {
  final String message;

  const MicrophonePermissionException([
    this.message = kMicrophonePermissionErrorMessage,
  ]);

  @override
  String toString() => message;
}

/// Determines whether [error] is a microphone permission or microphone availability failure.
bool isMicrophonePermissionError(Object? error) {
  if (error == null) return false;
  if (error is MicrophonePermissionException) return true;

  final str = error.toString().toLowerCase();

  // Explicit microphone permission / block / unavailable indicators
  if (str.contains('microphone access is blocked')) return true;
  if (str.contains('microphone audio is unavailable')) return true;

  // Do not flag generic environment errors like "Screen and microphone capture are unavailable in this browser"
  if (str.contains('screen and microphone capture are unavailable')) {
    return false;
  }

  // General microphone permission denial patterns across browsers (DOMException / NotAllowedError / etc.)
  if (str.contains('microphone') &&
      (str.contains('permission') ||
          str.contains('denied') ||
          str.contains('blocked') ||
          str.contains('not allowed') ||
          str.contains('notallowed') ||
          str.contains('dismissed'))) {
    return true;
  }

  return false;
}

/// Resolves a user-friendly error message from a recording error without exposing raw technical exceptions.
String resolveRecordingErrorMessage(Object? error) {
  if (error == null) {
    return 'Screen recording could not start. Please check your browser permissions and try again.';
  }

  if (isMicrophonePermissionError(error)) {
    return kMicrophonePermissionErrorMessage;
  }

  var raw = error.toString().trim();

  // Strip technical exception prefixes (e.g. "Bad state: ", "StateError: ", "Exception: ")
  raw = raw.replaceFirst(
    RegExp(r'^(bad state|stateerror|exception):\s*', caseSensitive: false),
    '',
  );

  if (raw.isEmpty) {
    return 'Screen recording could not start. Please check your browser permissions and try again.';
  }

  return 'Screen recording could not start: $raw';
}

/// Builds a SnackBar for recording errors.
///
/// For microphone permission errors, displays a persistent SnackBar (`Duration(days: 1)`)
/// with a visible Close (X) action and close icon, multiline text wrapping, and clear styling.
/// For unrelated errors, returns a standard floating error SnackBar.
SnackBar buildRecordingErrorSnackBar(BuildContext context, Object? error) {
  final isMicError = isMicrophonePermissionError(error);
  final errorMessage = resolveRecordingErrorMessage(error);

  if (isMicError) {
    return SnackBar(
      content: Text(
        errorMessage,
        style: const TextStyle(
          fontSize: 13,
          height: 1.45,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        softWrap: true,
      ),
      backgroundColor: Colors.grey[900],
      behavior: SnackBarBehavior.floating,
      duration: const Duration(days: 1),
      showCloseIcon: true,
      closeIconColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      action: SnackBarAction(
        label: 'Close (X)',
        textColor: Colors.white,
        onPressed: () {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
        },
      ),
    );
  }

  return SnackBar(
    content: Text(errorMessage),
    backgroundColor: Colors.grey[900],
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 4),
  );
}

/// Displays a recording error SnackBar, ensuring no duplicate SnackBars queue up.
void showRecordingErrorSnackBar(BuildContext context, Object? error) {
  final messenger = ScaffoldMessenger.of(context);
  // Clear any existing / queued SnackBars to prevent duplicates if clicked repeatedly
  messenger.clearSnackBars();
  messenger.showSnackBar(buildRecordingErrorSnackBar(context, error));
}


