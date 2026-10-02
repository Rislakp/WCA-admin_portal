import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/providers/subscription_plan_provider.dart';
import 'package:homeopathy/admin/screens/subscriptions/widgets/add_subscription_dialog.dart';
import 'package:homeopathy/admin/screens/subscriptions/widgets/empty_subscription_widget.dart';
import 'package:homeopathy/admin/screens/subscriptions/widgets/subscription_card.dart';
import 'package:homeopathy/admin/screens/subscriptions/widgets/subscription_header.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:provider/provider.dart';

class SubscriptionPlansScreen extends StatefulWidget {
  const SubscriptionPlansScreen({super.key});

  @override
  State<SubscriptionPlansScreen> createState() =>
      _SubscriptionPlansScreenState();
}

class _SubscriptionPlansScreenState extends State<SubscriptionPlansScreen> {
  @override
  void initState() {
    super.initState();
    // Lifecycle Fetch: Query GET /api/subscriptions upon screen initialization
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchSubscriptionPlans();
    });
  }

  /// Triggers fetching of live subscription plans from GET /api/subscriptions
  Future<void> _fetchSubscriptionPlans() async {
    if (mounted) {
      await context.read<SubscriptionPlanProvider>().loadPlans();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubscriptionPlanProvider>();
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
              const SubscriptionHeader(),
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
    SubscriptionPlanProvider provider,
    ScaffoldMessengerState messenger,
  ) {
    if (provider.isLoading && provider.plans.isEmpty) {
      return LayoutBuilder(
        key: const ValueKey('loading'),
        builder: (context, constraints) {
          final columns = constraints.maxWidth < 650
              ? 1
              : constraints.maxWidth < 1050
              ? 2
              : 3;
          return AdminPlanGridShimmer(
            crossAxisCount: columns,
            itemCount: columns,
          );
        },
      );
    }

    if (provider.plans.isEmpty) {
      return EmptySubscriptionWidget(
        key: const ValueKey('empty'),
        onAddPressed: () {
          showDialog(
            context: context,
            builder: (ctx) => AddSubscriptionDialog(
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
            return SubscriptionCard(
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
