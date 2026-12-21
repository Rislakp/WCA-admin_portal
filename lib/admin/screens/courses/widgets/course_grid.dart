import 'package:flutter/material.dart';
import '../model/course_model.dart';
import 'course_card.dart';

class CourseGrid extends StatelessWidget {
  final List<CourseModel> courses;

  const CourseGrid({super.key, required this.courses});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;

        // Define columns based on width
        int cols = 3;
        double spacing = 20.0;

        if (width < 640) {
          cols = 1;
          spacing = 16.0;
        } else if (width < 1100) {
          cols = 2;
          spacing = 18.0;
        } else if (width < 1600) {
          cols = 3;
          spacing = 20.0;
        } else {
          cols = 4;
          spacing = 24.0;
        }

        // Fixed 4:3 (1.33:1) image height plus card body height so all cards
        // share identical width and height and align cleanly in every row.
        final double spacingTotal = (cols - 1) * spacing;
        final double cardWidth = (width - spacingTotal) / cols;
        final double targetHeight = (cardWidth * 0.75) + 236.0;
        final double childAspectRatio = cardWidth / targetHeight;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: courses.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: childAspectRatio,
          ),
          itemBuilder: (context, index) {
            return CourseCard(course: courses[index]);
          },
        );
      },
    );
  }
}
