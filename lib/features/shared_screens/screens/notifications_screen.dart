import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/relative_time.dart';
import '../../../providers/notifications_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../notifications_builder.dart';

/// Shared Notifications screen (Screen 31), reached from the bell on every
/// dashboard. The feed is derived from existing data for the signed-in role
/// (see `notifications_builder.dart`); read state is per device (see
/// `notifications_provider.dart`).
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, NotificationItem item) async {
    await ref.read(notificationReadStateProvider.notifier).markRead(item.id);
    if (!context.mounted) return;
    final route = item.route;
    if (route != null) {
      context.push(route);
      return;
    }
    // No screen for this item in the user's role: show it in full instead.
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(child: Text(item.body)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(notificationFeedProvider);
    final read = ref.watch(notificationReadStateProvider);
    final unread = ref.watch(unreadNotificationCountProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Notifications', style: AppTextStyles.titleLarge),
        actions: [
          TextButton(
            onPressed: unread == 0 ? null : () => ref.read(notificationReadStateProvider.notifier).markAllRead(),
            child: const Text('Mark all as read'),
          ),
        ],
      ),
      body: SafeArea(child: _body(context, ref, feed, read)),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, NotificationFeed feed, NotificationReadState read) {
    if (feed.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (feed.allFailed) {
      return const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load your notifications. Please try again later.',
      );
    }
    if (feed.items.isEmpty && feed.failedSources.isEmpty) {
      return const EmptyState(
        icon: Icons.notifications_none_outlined,
        title: "You're all caught up",
        message: "New announcements and updates will show up here.",
      );
    }

    final now = DateTime.now();
    bool isToday(DateTime t) => t.year == now.year && t.month == now.month && t.day == now.day;
    final today = feed.items.where((i) => isToday(i.timestamp)).toList();
    final earlier = feed.items.where((i) => !isToday(i.timestamp)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
      children: [
        if (feed.failedSources.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Some notifications could not be loaded right now.',
                    style: AppTextStyles.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        if (feed.items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: Text("Nothing else to show.", style: AppTextStyles.bodySmall, textAlign: TextAlign.center),
          ),
        for (final (label, items) in [('Today', today), ('Earlier', earlier)])
          if (items.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.md, AppSpacing.xs, AppSpacing.xs),
              child: Text(label, style: AppTextStyles.titleMedium),
            ),
            for (final item in items)
              _NotificationRow(
                item: item,
                unread: read.loaded && read.isUnread(item),
                now: now,
                onTap: () => _open(context, ref, item),
              ),
          ],
      ],
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.unread, required this.now, required this.onTap});

  final NotificationItem item;
  final bool unread;
  final DateTime now;
  final VoidCallback onTap;

  static IconData _icon(NotificationType type) => switch (type) {
        NotificationType.announcement => Icons.campaign_outlined,
        NotificationType.application => Icons.assignment_outlined,
        NotificationType.attendance => Icons.fact_check_outlined,
        NotificationType.certificate => Icons.workspace_premium_outlined,
        NotificationType.grading => Icons.grading_outlined,
        NotificationType.account => Icons.person_add_alt_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final time = relativeTime(item.timestamp, now: now);
    return Semantics(
      button: true,
      label: '${unread ? 'Unread. ' : ''}${item.title}. ${item.body}. $time',
      excludeSemantics: true,
      child: Material(
        color: unread ? AppColors.primarySoft.withValues(alpha: 0.45) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                  child: Icon(_icon(item.type), size: 18, color: AppColors.primary),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      Text(item.body, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(time, style: AppTextStyles.bodySmall.copyWith(fontSize: 11)),
                    if (unread) ...[
                      const SizedBox(height: 6),
                      Container(
                        key: ValueKey('unread-${item.id}'),
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
