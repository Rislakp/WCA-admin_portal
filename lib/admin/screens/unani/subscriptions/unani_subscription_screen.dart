import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/provider/unani_subscription_provider.dart';
import 'package:homeopathy/admin/screens/live_classes/widgets/loading_widget.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/widgets/add_unani_subscription_dialog.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/widgets/empty_unani_subscription_widget.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/widgets/unani_subscription_card.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/widgets/unani_subscription_header.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:provider/provider.dart';

class UnaniSubscriptionPlansScreen extends StatefulWidget {
  const UnaniSubscriptionPlansScreen({super.key});

  @override
  State<UnaniSubscriptionPlansScreen> createState() =>
      _UnaniSubscriptionPlansScreenState();
}

class _UnaniSubscriptionPlansScreenState
    extends State<UnaniSubscriptionPlansScreen> {
  @override
  void initState() {
    super.initState();
    // Lifecycle Fetch: Query GET /api/admin/unani/subscriptions upon screen initialization
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchSubscriptionPlans();
    });
  }

  /// Triggers fetching of live subscription plans from GET /api/admin/unani/subscriptions
  Future<void> _fetchSubscriptionPlans() async {
    if (mounted) {
      await context.read<UnaniSubscriptionProvider>().loadPlans();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UnaniSubscriptionProvider>();
    final messenger = ScaffoldMessenger.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F6F3), // warm cream section bg
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header Section
              const UnaniSubscriptionHeader(),
              const SizedBox(height: 24),

              // 2. Grid / Empty / Loading Body Switcher
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) {
                    return FadeTransition(opacity: animation, child: child);
                  },
                  child: _buildBody(provider, messenger),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    UnaniSubscriptionProvider provider,
    ScaffoldMessengerState messenger,
  ) {
    if (provider.isLoading) {
      return const LoadingWidget(
        key: ValueKey('loading'),
        message: 'Fetching subscription pricing tiers...',
      );
    }

    if (provider.plans.isEmpty) {
      return UnaniEmptySubscriptionWidget(
        key: const ValueKey('empty'),
        onAddPressed: () {
          showDialog(
            context: context,
            builder: (ctx) => UnaniAddSubscriptionDialog(
              onSave: (newPlan) {
                _fetchSubscriptionPlans();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Subscription plan "${newPlan.planName}" added successfully!',
                      style: GoogleFonts.inter(),
                    ),
                    backgroundColor: AppColors.primary,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          );
        },
      );
    }

    return LayoutBuilder(
      key: const ValueKey('grid'),
      builder: (context, constraints) {
        int crossAxisCount;
        if (constraints.maxWidth < 650) {
          crossAxisCount = 1; // Mobile
        } else if (constraints.maxWidth < 1050) {
          crossAxisCount = 2; // Tablet
        } else {
          crossAxisCount = 3; // Desktop — 3 equal columns like landing screen
        }

        return GridView.builder(
          itemCount: provider.plans.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 24,
            mainAxisSpacing: 24,
            mainAxisExtent:
                530, // ample fixed height ensuring bottom action bar is fully visible
          ),
          itemBuilder: (gridCtx, index) {
            final plan = provider.plans[index];
            return UnaniSubscriptionCard(
              plan: plan,
              onUpdate: (updated) {
                provider.updatePlan(updated);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Plan "${updated.planName}" updated successfully!',
                      style: GoogleFonts.inter(),
                    ),
                    backgroundColor: AppColors.primary,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              onDelete: (deleted) async {
                try {
                  await provider.deletePlanApi(deleted.id);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Plan "${deleted.planName}" deleted successfully!',
                        style: GoogleFonts.inter(),
                      ),
                      backgroundColor: const Color(0xFFEF4444),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                } catch (e) {
                  final errorMsg = e.toString().replaceAll('Exception: ', '');
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Failed to delete plan: $errorMsg',
                        style: GoogleFonts.inter(),
                      ),
                      backgroundColor: const Color(0xFFEF4444),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            );
          },
        );
      },
    );
  }
}
