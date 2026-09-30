import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/provider/unani_subscription_provider.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:provider/provider.dart';
import 'add_unani_subscription_dialog.dart';

class UnaniSubscriptionHeader extends StatelessWidget {
  const UnaniSubscriptionHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UnaniSubscriptionProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        final textBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
           
          ],
        );

        final addButton = ElevatedButton.icon(
          onPressed: () {
            showDialog(
              context: context,
              builder: (ctx) => UnaniAddSubscriptionDialog(
                onSave: (newPlan) {
                  provider.addPlan(newPlan);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Subscription plan "${newPlan.planName}" added successfully!',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                      ),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  );
                },
              ),
            );
          },
          icon: const Icon(Icons.add_rounded, size: 20, color: Colors.white),
          label: Text(
            'Add Plan',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: AppColors.accent, width: 1),
            ),
            shadowColor: AppColors.primary.withValues(alpha: 0.3),
          ),
        );

        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              textBlock,
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: addButton,
              ),
            ],
          );
        } else {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              textBlock,
              addButton,
            ],
          );
        }
      },
    );
  }
}



