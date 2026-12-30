import 'package:flutter/material.dart';
import 'package:homeopathy/admin/providers/admin_notification_provider.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:provider/provider.dart';
import '../../screens/notifications/notification_screen.dart';
import '../../screens/students/subscription/subscription_ui_models.dart';

class AdminHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool showSearch;
  final VoidCallback? onMenuPressed;
  final bool showMenuButton;

  const AdminHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.showSearch = true,
    this.onMenuPressed,
    this.showMenuButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 768;
    final bool isCompact = width < 520;
    final bool showSearch = width >= 1100;
    final bool showProfileDetails = width >= 840;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final headerBg = isDark ? theme.colorScheme.surface : AppColors.surface;
    final headerBorder = isDark ? theme.dividerTheme.color ?? const Color(0xFF334155) : AppColors.border;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final searchBg = isDark ? theme.scaffoldBackgroundColor : AppColors.scaffoldBg;
    final searchHintColor = isDark ? const Color(0xFF64748B) : AppColors.textLight;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 24,
        vertical: isMobile ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: headerBg,
        border: Border(bottom: BorderSide(color: headerBorder)),
      ),
      child: Row(
        children: [
          if (showMenuButton) ...[
            IconButton(
              onPressed: onMenuPressed,
              icon: Icon(Icons.menu_rounded, color: primaryTextColor),
              tooltip: 'Open Navigation',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            ),
            const SizedBox(width: 8),
          ],

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: isCompact ? 20 : (isMobile ? 24 : 28),
                    fontWeight: FontWeight.bold,
                    color: primaryTextColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          if (showSearch) ...[
            const SizedBox(width: 16),
            SizedBox(
              width: 240,
              height: 40,
              child: TextField(
                style: TextStyle(color: primaryTextColor, fontSize: 14),
                decoration: InputDecoration(
                  hintText: "Search...",
                  hintStyle: TextStyle(color: searchHintColor, fontSize: 15),
                  prefixIcon: Icon(Icons.search, color: searchHintColor, size: 18),
                  filled: true,
                  fillColor: searchBg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: headerBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: headerBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
                  ),
                ),
              ),
            ),
          ],



          // Notifications
          Builder(
            builder: (context) {
              AdminNotificationProvider? notifProvider;
              try {
                notifProvider = Provider.of<AdminNotificationProvider>(context);
              } on ProviderNotFoundException {
                notifProvider = null;
              }

              if (notifProvider != null) {
                final np = notifProvider;
                if (!np.hasLoaded && !np.isLoading && np.errorMessage == null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    np.ensureLoaded();
                  });
                }
                return _buildNotificationBellButton(
                  context: context,
                  unread: np.globalUnreadCount,
                  iconColor: secondaryTextColor,
                );
              }

              return AnimatedBuilder(
                animation: SubscriptionUiStore.instance,
                builder: (context, _) {
                  return _buildNotificationBellButton(
                    context: context,
                    unread: SubscriptionUiStore.instance.unreadNotificationCount,
                    iconColor: secondaryTextColor,
                  );
                },
              );
            },
          ),

          const SizedBox(width: 8),

          // User Profile Pill
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: showProfileDetails ? 12 : 6,
              vertical: showProfileDetails ? 8 : 6,
            ),
            decoration: BoxDecoration(
              color: isDark ? theme.scaffoldBackgroundColor : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: headerBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: isCompact ? 14 : 16,
                  backgroundColor: AppColors.accent,
                  child: Text(
                    "AD",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: isCompact ? 11 : 12,
                    ),
                  ),
                ),
                if (showProfileDetails) ...[
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "ADMIN",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: primaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        "Super Admin",
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                 
                 
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationBellButton({
    required BuildContext context,
    required int unread,
    required Color iconColor,
  }) {
    final String badgeText = unread > 99 ? '99+' : '$unread';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const NotificationScreen(),
              ),
            );
          },
          tooltip: 'Notifications',
          icon: Icon(
            Icons.notifications_none_rounded,
            color: iconColor,
            size: 20,
          ),
        ),
        if (unread > 0)
          Positioned(
            right: 6,
            top: 6,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

