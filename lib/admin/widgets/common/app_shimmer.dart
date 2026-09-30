import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Theme-aware shimmer wrapper for loading placeholders.
class AppShimmer extends StatelessWidget {
  final Widget child;

  const AppShimmer({super.key, required this.child});

  static Widget box({
    double? width,
    double height = 16,
    double radius = 6,
  }) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
    ),
  );

  static Widget circle({double size = 40}) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
  );

  static Widget text({double? width, double height = 12}) => box(
    width: width,
    height: height,
    radius: height / 2,
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Shimmer.fromColors(
      baseColor: dark ? const Color(0xFF30343B) : const Color(0xFFE5E7EB),
      highlightColor: dark ? const Color(0xFF484D56) : const Color(0xFFF8FAFC),
      child: child,
    );
  }
}

/// Responsive table-shaped skeleton with an optional avatar and action column.
class AdminTableShimmer extends StatelessWidget {
  final List<String> columns;
  final int rowCount;
  final bool avatarColumn;
  final bool actionsColumn;

  const AdminTableShimmer({
    super.key,
    required this.columns,
    this.rowCount = 7,
    this.avatarColumn = true,
    this.actionsColumn = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = theme.dividerColor.withValues(alpha: 0.55);
    final minTableWidth = columns.length >= 9
        ? 1400.0
        : columns.length >= 8
        ? 1360.0
        : 760.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: constraints.maxWidth < minTableWidth
                ? minTableWidth
                : constraints.maxWidth,
            child: AppShimmer(
              child: Column(
                children: [
                  _row(context, header: true, borderColor: borderColor),
                  Expanded(
                    child: ListView.separated(
                      itemCount: rowCount,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: borderColor,
                      ),
                      itemBuilder: (context, index) => _row(
                        context,
                        borderColor: borderColor,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AppShimmer.box(width: 76, height: 14),
                        const SizedBox(width: 20),
                        AppShimmer.box(width: 110, height: 30, radius: 6),
                        const SizedBox(width: 12),
                        AppShimmer.box(width: 72, height: 30, radius: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context, {
    required Color borderColor,
    bool header = false,
  }) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    final content = <Widget>[];
    if (avatarColumn) {
      content.add(
        SizedBox(
          width: 56,
          child: Center(
            child: header
                ? Text(
                    columns.first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: textColor.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : AppShimmer.circle(size: 34),
          ),
        ),
      );
    }
    for (var i = avatarColumn ? 1 : 0; i < columns.length; i++) {
      final isActions = actionsColumn && i == columns.length - 1;
      content.add(
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: header
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      columns[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: textColor.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : isActions
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      AppShimmer.box(width: 22, height: 22, radius: 6),
                      const SizedBox(width: 8),
                      AppShimmer.box(width: 22, height: 22, radius: 6),
                      const SizedBox(width: 8),
                      AppShimmer.box(width: 22, height: 22, radius: 6),
                    ],
                  )
                : AppShimmer.text(
                    width: i % 2 == 0 ? 110 : 76,
                    height: 12,
                  ),
          ),
        ),
      );
    }
    return Container(
      height: header ? 46 : 58,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: content),
    );
  }
}

/// Generic card skeleton used by paged list screens.
class AdminCardListShimmer extends StatelessWidget {
  final int itemCount;

  const AdminCardListShimmer({super.key, this.itemCount = 5});

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).dividerColor;
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) => AppShimmer(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppShimmer.box(width: 190, height: 16),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: AppShimmer.text(height: 12)),
                  const SizedBox(width: 14),
                  Expanded(child: AppShimmer.text(height: 12)),
                  const SizedBox(width: 14),
                  Expanded(child: AppShimmer.text(height: 12)),
                ],
              ),
              const SizedBox(height: 14),
              AppShimmer.text(width: 260, height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plan-card grid placeholder that follows the subscription responsive layout.
class AdminPlanGridShimmer extends StatelessWidget {
  final int crossAxisCount;
  final int itemCount;

  const AdminPlanGridShimmer({
    super.key,
    required this.crossAxisCount,
    this.itemCount = 3,
  });

  @override
  Widget build(BuildContext context) {
    final columns = crossAxisCount;
    return GridView.builder(
          itemCount: itemCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 24,
            mainAxisSpacing: 24,
            mainAxisExtent: 530,
          ),
          itemBuilder: (context, index) => AppShimmer(
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppShimmer.box(width: 150, height: 16),
                  const SizedBox(height: 24),
                  AppShimmer.box(width: 130, height: 30),
                  const SizedBox(height: 24),
                  AppShimmer.text(height: 12),
                  const SizedBox(height: 16),
                  for (var line = 0; line < 5; line++) ...[
                    Row(
                      children: [
                        AppShimmer.circle(size: 16),
                        const SizedBox(width: 10),
                        Expanded(child: AppShimmer.text(height: 12)),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  const Spacer(),
                  AppShimmer.box(height: 42, radius: 8),
                ],
              ),
            ),
          ),
        );
  }
}

/// Skeleton for the header and content panels on a course details page.
class AdminDetailsShimmer extends StatelessWidget {
  const AdminDetailsShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: AppShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppShimmer.box(height: 190, radius: 16),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: AppShimmer.box(height: 104, radius: 12)),
                const SizedBox(width: 16),
                Expanded(child: AppShimmer.box(height: 104, radius: 12)),
              ],
            ),
            const SizedBox(height: 20),
            AppShimmer.box(height: 180, radius: 12),
            const SizedBox(height: 20),
            AppShimmer.box(height: 140, radius: 12),
          ],
        ),
      ),
    );
  }
}
