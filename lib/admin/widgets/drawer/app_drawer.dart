import 'package:flutter/material.dart';
import 'package:homeopathy/admin/widgets/drawer/drawer_footer.dart';
import 'package:homeopathy/admin/widgets/responsive/responsive_layout.dart';
import 'package:provider/provider.dart';
import '../../models/admin_menu_item.dart';
import '../../providers/drawer_provider.dart';
import '../../theme/admin_colors.dart';
import 'drawer_header.dart';
import 'drawer_item.dart';
import 'drawer_section.dart';

class AppDrawer extends StatelessWidget {
  final bool isPermanent;

  const AppDrawer({
    super.key,
    this.isPermanent = true,
  });

  @override
  Widget build(BuildContext context) {
    final drawerProvider = context.watch<DrawerProvider>();
    final isMobile = !isPermanent || ResponsiveLayout.isMobile(context);
    final isCollapsed = isMobile ? false : drawerProvider.isCollapsed;
    final width = isMobile ? double.infinity : (isCollapsed ? 80.0 : 280.0);
    final contentWidth = isMobile ? null : (isCollapsed ? 80.0 : 280.0);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final drawerBg = isDark ? theme.colorScheme.surface : AppColors.drawerBackground;
    final drawerBorder = isDark ? (theme.dividerTheme.color ?? const Color(0xFF334155)) : AppColors.border;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.fastOutSlowIn,
      width: width,
      decoration: BoxDecoration(
        color: drawerBg,
        border: Border(right: BorderSide(color: drawerBorder, width: 1)),
      ),
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: contentWidth,
          maxWidth: contentWidth,
          child: SizedBox(
            width: contentWidth,
            child: SafeArea(
              top: isMobile,
              bottom: true,
              left: false,
              right: false,
              child: Column(
          children: [
            // 1. Top Section Header
            AppDrawerHeader(isCollapsed: isCollapsed),

            // 2. Drawer Search (Expanded view only)
            if (!isCollapsed)
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    onChanged: (val) => drawerProvider.setDrawerSearchQuery(val),
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Filter menu...',
                      hintStyle: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 0,
                        horizontal: 10,
                      ),
                      fillColor: isDark ? theme.scaffoldBackgroundColor : AppColors.background,
                    ),
                  ),
                ),
              ),

            // 3. Middle Scrollable Navigation List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: _buildNavSections(context, drawerProvider, isCollapsed),
              ),
            ),

            // 4. Bottom Footer (Anchored at the bottom)
            AppDrawerFooter(
              isCollapsed: isCollapsed,
              isMobile: isMobile,
              onToggleCollapse: () => drawerProvider.toggleCollapse(),
              onSelectMenu: (menu) {
                drawerProvider.selectMenu(menu);
                if (Scaffold.of(context).isDrawerOpen) {
                  Navigator.pop(context);
                }
              },
            ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildNavSections(
    BuildContext context,
    DrawerProvider drawerProvider,
    bool isCollapsed,
  ) {
    final query = drawerProvider.drawerSearchQuery.toLowerCase();
    final List<Widget> widgets = [];

    for (final section in AdminMenuSection.values) {
      final sectionItems = AdminMenuItem.values
          .where((item) => item.section == section)
          .where(
            (item) =>
                query.isEmpty ||
                item.label.toLowerCase().contains(query) ||
                section.title.toLowerCase().contains(query),
          )
          .toList();

      if (sectionItems.isEmpty) continue;

      final isExpanded =
          drawerProvider.isSectionExpanded(section) || query.isNotEmpty;

      widgets.add(
        DrawerSectionHeader(
          section: section,
          isExpanded: isExpanded,
          isCollapsed: isCollapsed,
          onTap: () => drawerProvider.toggleSection(section),
        ),
      );

      if (isExpanded || isCollapsed) {
        for (final item in sectionItems) {
          widgets.add(
            DrawerItemTile(
              item: item,
              isSelected: drawerProvider.selectedMenu == item,
              isCollapsed: isCollapsed,
              onTap: () {
                drawerProvider.selectMenu(item);
                // Close mobile drawer if open
                if (Scaffold.of(context).isDrawerOpen) {
                  Navigator.pop(context);
                }
              },
            ),
          );
        }
      }
    }

    return widgets;
  }
}

