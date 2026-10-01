import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/reviews/widgets/unani_add_edit_review_dialog.dart';
import 'package:homeopathy/models/unani_review_model.dart';

void main() {
  group('Unani Reviews Widget & Dialog Tests', () {
    testWidgets('7. Validation error triggering on empty submit', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1024, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UnaniAddEditReviewDialog(),
          ),
        ),
      );

      // Verify Add Review dialog title exists
      expect(find.text('Add Review'), findsWidgets);

      // Tap Save/Add Review button specifically
      final saveBtn = find.widgetWithText(ElevatedButton, 'Add Review');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      // Check validation error messages
      expect(find.text('Student Name is required'), findsOneWidget);
      expect(find.text('Review text is required'), findsOneWidget);
    });

    testWidgets('7b. Populating existing data in Edit mode', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1024, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const existingReview = UnaniReview(
        id: 'rev100',
        name: 'Dr. Asif Mohammed',
        subtitle: 'AIAPGET Ranker · Kerala',
        review: 'Excellent mock tests!',
        rating: 5.0,
        displayOrder: 4,
        isActive: true,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UnaniAddEditReviewDialog(review: existingReview),
          ),
        ),
      );

      expect(find.text('Edit Review'), findsWidgets);
      expect(find.text('Dr. Asif Mohammed'), findsOneWidget);
      expect(find.text('AIAPGET Ranker · Kerala'), findsOneWidget);
      expect(find.text('Excellent mock tests!'), findsOneWidget);
    });
  });
}
