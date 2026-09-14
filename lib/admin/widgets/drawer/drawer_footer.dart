import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/admin/screens/auth/login/screen/admin_login_screen.dart';
import 'package:homeopathy/admin/screens/auth/provider/auth_provider.dart';
import '../../models/admin_menu_item.dart';
import '../../theme/admin_colors.dart';

class AppDrawerFooter extends StatelessWidget {
  final bool isCollapsed;
  final bool isMobile;
  final VoidCallback onToggleCollapse;
  final ValueChanged<AdminMenuItem> onSelectMenu;

  const AppDrawerFooter({
    super.key,
    required this.isCollapsed,
    this.isMobile = false,
    required this.onToggleCollapse,
    required this.onSelectMenu,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final footerBg = isDark ? theme.colorScheme.surface : AppColors.surface;
    final footerBorder = isDark ? (theme.dividerTheme.color ?? const Color(0xFF334155)) : AppColors.border;
    final btnBg = isDark ? theme.scaffoldBackgroundColor : AppColors.background;

    final btnTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCollapsed ? 8 : 12,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: footerBg,
        border: Border(
          top: BorderSide(color: footerBorder, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Collapse / Expand Toggle Button (Hidden on Mobile)
          if (!isMobile) ...[
            Tooltip(
              message: isCollapsed ? 'Expand Sidebar' : 'Collapse Sidebar',
              child: InkWell(
                onTap: onToggleCollapse,
                borderRadius: BorderRadius.circular(AppColors.borderRadius),
                child: Container(
                  height: 40,
                  padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 0 : 12),
                  decoration: BoxDecoration(
                    color: btnBg,
                    borderRadius: BorderRadius.circular(AppColors.borderRadius),
                    border: Border.all(color: footerBorder, width: 1),
                  ),
                  child: isCollapsed
                      ? Center(
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: btnTextColor,
                            size: 20,
                          ),
                        )
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const NeverScrollableScrollPhysics(),
                          child: SizedBox(
                            width: 232,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.chevron_left_rounded,
                                  color: btnTextColor,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Collapse Sidebar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: btnTextColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Action Buttons: Logout
          if (isCollapsed && !isMobile)
            Tooltip(
              message: 'Logout',
              child: IconButton(
                icon: const Icon(
                  Icons.logout_rounded,
                  size: 20,
                  color: AppColors.danger,
                ),
                onPressed: () => _confirmLogout(context),
              ),
            )
          else
            InkWell(
              onTap: () => _confirmLogout(context),
              borderRadius: BorderRadius.circular(AppColors.borderRadius),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppColors.borderRadius),
                ),
                child: const SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: NeverScrollableScrollPhysics(),
                  child: SizedBox(
                    width: 232,
                    child: Row(
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          size: 18,
                          color: AppColors.danger,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Logout',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.danger,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Confirm Logout',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        content: const Text(
          'Are you sure you want to log out of White Coat Academy Admin Portal?',
          style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              if (Scaffold.of(context).isDrawerOpen) {
                Navigator.pop(context);
              }
              await context.read<AuthProvider>().logout();
              if (context.mounted) {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AdminLoginScreen(),
                  ),
                  (route) => false,
                );
              }
            },
            child: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

