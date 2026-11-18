import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/notifications_provider.dart';
import '../../../l10n/l10n.dart';

/// The bell in every dashboard's top bar. Opens Notifications; the badge
/// shows the unread count from the same provider the screen uses.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider);
    return IconButton(
      key: const ValueKey('notification-bell'),
      tooltip: unread == 0
          ? context.l10n.notificationsBellTooltip
          : context.l10n.notificationsBellTooltipUnread(unread),
      onPressed: () => context.push(AppRoutes.notificationsPath),
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: AppColors.error,
        label: Text(unread > 9 ? '9+' : '$unread', key: const ValueKey('notification-badge')),
        child: const Icon(Icons.notifications_none_outlined, color: AppColors.textPrimary),
      ),
    );
  }
}
