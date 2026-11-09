import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/live_records/utils/recording_error_helper.dart';

void main() {
  group('Admin Live Recording - Microphone Permission Error Handling', () {
    const expectedUserFriendlyMessage =
        'Microphone access is blocked or unavailable → Please allow microphone permission in Chrome Site Settings → Select Allow for Microphone → Refresh the page → Click Start Recording again.';

    test('1. Constant message matches the exact required user-facing instruction', () {
      expect(kMicrophonePermissionErrorMessage, equals(expectedUserFriendlyMessage));
    });

    test('2. MicrophonePermissionException provides user-friendly message', () {
      const exception = MicrophonePermissionException();
      expect(exception.message, equals(expectedUserFriendlyMessage));
      expect(exception.toString(), equals(expectedUserFriendlyMessage));
    });

    test('3. isMicrophonePermissionError identifies typed MicrophonePermissionException', () {
      expect(isMicrophonePermissionError(const MicrophonePermissionException()), isTrue);
    });

    test('4. isMicrophonePermissionError identifies legacy & browser microphone errors', () {
      final legacyStateError = StateError(
        'Microphone audio is unavailable. Allow microphone access and try again.',
      );
      expect(isMicrophonePermissionError(legacyStateError), isTrue);

      final noTracksError = StateError(
        'Microphone audio is unavailable. Check the selected microphone and try again.',
      );
      expect(isMicrophonePermissionError(noTracksError), isTrue);

      expect(
        isMicrophonePermissionError(Exception('NotAllowedError: Permission denied for microphone')),
        isTrue,
      );
      expect(
        isMicrophonePermissionError(Exception('Microphone permission blocked by user')),
        isTrue,
      );
      expect(
        isMicrophonePermissionError('DOMException: Microphone access was not allowed'),
        isTrue,
      );
    });

    test('5. isMicrophonePermissionError returns false for unrelated screen recording failures', () {
      expect(
        isMicrophonePermissionError(Exception('NotAllowedError: Permission denied')),
        isFalse,
      );
      expect(
        isMicrophonePermissionError(StateError('Screen sharing did not provide a video track.')),
        isFalse,
      );
      expect(
        isMicrophonePermissionError(StateError('The browser did not report the recording format.')),
        isFalse,
      );
      expect(
        isMicrophonePermissionError(StateError('Screen and microphone capture are unavailable in this browser.')),
        isFalse,
      );
      expect(
        isMicrophonePermissionError(null),
        isFalse,
      );
    });

    test('6. resolveRecordingErrorMessage replaces microphone error with clear instructions without "Bad state"', () {
      final legacyError = StateError(
        'Microphone audio is unavailable. Allow microphone access and try again.',
      );
      final resolved = resolveRecordingErrorMessage(legacyError);

      expect(resolved, equals(expectedUserFriendlyMessage));
      expect(resolved.contains('Bad state'), isFalse);
      expect(resolved.contains('StateError'), isFalse);
    });

    test('7. resolveRecordingErrorMessage with MicrophonePermissionException outputs exact UI message', () {
      final resolved = resolveRecordingErrorMessage(const MicrophonePermissionException());
      expect(resolved, equals(expectedUserFriendlyMessage));
      expect(resolved.startsWith('Screen recording could not start:'), isFalse);
    });

    test('8. resolveRecordingErrorMessage strips "Bad state:" for unrelated failures', () {
      final unrelatedError = StateError('Screen sharing did not provide a video track.');
      final resolved = resolveRecordingErrorMessage(unrelatedError);

      expect(resolved, equals('Screen recording could not start: Screen sharing did not provide a video track.'));
      expect(resolved.contains('Bad state'), isFalse);
      expect(resolved.contains('StateError'), isFalse);
    });

    test('9. resolveRecordingErrorMessage strips "Exception:" for unrelated failures', () {
      final unrelatedException = Exception('User cancelled screen share');
      final resolved = resolveRecordingErrorMessage(unrelatedException);

      expect(resolved, equals('Screen recording could not start: User cancelled screen share'));
      expect(resolved.contains('Exception:'), isFalse);
    });
  });

  group('Microphone Permission SnackBar - Persistence, Actions & Responsiveness', () {
    testWidgets('10. Microphone permission SnackBar is persistent with duration of 1 day and has Close (X) action', (tester) async {
      late BuildContext capturedContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      final snackBar = buildRecordingErrorSnackBar(capturedContext, const MicrophonePermissionException());

      // Must be persistent (1 day duration so it doesn't disappear automatically)
      expect(snackBar.duration, equals(const Duration(days: 1)));
      expect(snackBar.showCloseIcon, isTrue);
      expect(snackBar.closeIconColor, equals(Colors.white));
      expect(snackBar.action, isNotNull);
      expect(snackBar.action!.label, equals('Close (X)'));
      expect(snackBar.behavior, equals(SnackBarBehavior.floating));
      expect(snackBar.padding, equals(const EdgeInsets.symmetric(horizontal: 16, vertical: 12)));
    });

    testWidgets('11. Unrelated recording error SnackBar retains standard non-persistent duration', (tester) async {
      late BuildContext capturedContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      final snackBar = buildRecordingErrorSnackBar(capturedContext, StateError('Screen sharing failed'));

      expect(snackBar.duration, equals(const Duration(seconds: 4)));
      expect(snackBar.showCloseIcon, isNull);
      expect(snackBar.action, isNull);
    });

    testWidgets('12. showRecordingErrorSnackBar clears previous SnackBars to prevent duplicates on repeated errors', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    showRecordingErrorSnackBar(context, const MicrophonePermissionException());
                  },
                  child: const Text('Trigger Error'),
                );
              },
            ),
          ),
        ),
      );

      // Click once
      await tester.tap(find.text('Trigger Error'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Microphone access is blocked or unavailable'), findsOneWidget);

      // Click second time (repeated error)
      await tester.tap(find.text('Trigger Error'));
      await tester.pumpAndSettle();

      // Only ONE SnackBar is shown (no queued duplicates)
      expect(find.textContaining('Microphone access is blocked or unavailable'), findsOneWidget);
    });

    testWidgets('13. Tapping Close (X) action manually dismisses the persistent SnackBar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    showRecordingErrorSnackBar(context, const MicrophonePermissionException());
                  },
                  child: const Text('Trigger Error'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Error'));
      await tester.pumpAndSettle();

      expect(find.text('Close (X)'), findsOneWidget);

      // Dismiss via Close (X) action
      await tester.tap(find.text('Close (X)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Microphone access is blocked or unavailable'), findsNothing);
    });

    testWidgets('14. Tapping Close icon (X) manually dismisses the persistent SnackBar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    showRecordingErrorSnackBar(context, const MicrophonePermissionException());
                  },
                  child: const Text('Trigger Error'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Error'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.close), findsOneWidget);

      // Dismiss via Close icon (X)
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.textContaining('Microphone access is blocked or unavailable'), findsNothing);
    });

    testWidgets('15. SnackBar does not overflow on a small mobile screen (360x640)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    showRecordingErrorSnackBar(context, const MicrophonePermissionException());
                  },
                  child: const Text('Trigger Error'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Error'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Microphone access is blocked or unavailable'), findsOneWidget);
      expect(find.text('Close (X)'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
