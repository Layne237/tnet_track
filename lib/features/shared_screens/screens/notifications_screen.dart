import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import '../../../providers/notifications_provider.dart';
import '../../../shared/models/user_role.dart';
import '../../../shared/widgets/empty_state.dart';
import '../notifications_builder.dart';

/// Shared Notifications screen (Screen 31), reached from the bell on every
/// dashboard. The feed is derived from existing data for the signed-in role
/// (see `notifications_builder.dart`); read state is per device (see
/// `notifications_provider.dart`). Fully translated (English / French).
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
    final l10n = context.l10n;
    final (title, body) = localizeNotification(item, l10n, Localizations.localeOf(context));
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.close)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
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
        title: Text(l10n.notificationsTitle, style: AppTextStyles.titleLarge),
        actions: [
          // An icon with a tooltip rather than a text button: the French label
          // ("Tout marquer comme lu") is too long for a ~360px app bar and
          // would cover the back arrow.
          IconButton(
            key: const ValueKey('mark-all-read'),
            tooltip: l10n.notificationsMarkAllRead,
            icon: const Icon(Icons.done_all),
            color: AppColors.primary,
            onPressed: unread == 0 ? null : () => ref.read(notificationReadStateProvider.notifier).markAllRead(),
          ),
        ],
      ),
      body: SafeArea(child: _body(context, ref, l10n, feed, read)),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    NotificationFeed feed,
    NotificationReadState read,
  ) {
    if (feed.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (feed.allFailed) {
      return EmptyState(
        icon: Icons.error_outline,
        title: l10n.somethingWentWrong,
        message: l10n.notificationsLoadError,
      );
    }
    if (feed.items.isEmpty && feed.failedSources.isEmpty) {
      return EmptyState(
        icon: Icons.notifications_none_outlined,
        title: l10n.notificationsEmptyTitle,
        message: l10n.notificationsEmptyMessage,
      );
    }

    final now = DateTime.now();
    bool isToday(DateTime t) => t.year == now.year && t.month == now.month && t.day == now.day;
    final today = feed.items.where((i) => isToday(i.timestamp)).toList();
    final earlier = feed.items.where((i) => !isToday(i.timestamp)).toList();
    final locale = Localizations.localeOf(context);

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
                Expanded(child: Text(l10n.notificationsPartialFailure, style: AppTextStyles.bodySmall)),
              ],
            ),
          ),
        if (feed.items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: Text(l10n.notificationsNothingElse, style: AppTextStyles.bodySmall, textAlign: TextAlign.center),
          ),
        for (final (label, items) in [(l10n.notificationsToday, today), (l10n.notificationsEarlier, earlier)])
          if (items.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.md, AppSpacing.xs, AppSpacing.xs),
              child: Text(label, style: AppTextStyles.titleMedium),
            ),
            for (final item in items)
              _NotificationRow(
                item: item,
                text: localizeNotification(item, l10n, locale),
                time: localizedRelativeTime(item.timestamp, l10n, locale, now: now),
                unread: read.loaded && read.isUnread(item),
                unreadLabel: l10n.notificationsUnread,
                onTap: () => _open(context, ref, item),
              ),
          ],
      ],
    );
  }
}

/// Title and body in the current language. Generated items are translated
/// from their [NotificationText]; announcements show as their author wrote
/// them.
(String, String) localizeNotification(NotificationItem item, AppLocalizations l10n, Locale locale) {
  final text = item.text;
  if (text == null) return (item.title, item.body);
  String arg(String key) => '${text.args[key] ?? ''}';
  String training() => (text.args['training'] as String?) ?? l10n.nTrainingFallback;
  switch (text.key) {
    case NotificationTextKey.certificate:
      return (l10n.nCertificateTitle, l10n.nCertificateBody(training()));
    case NotificationTextKey.appApproved:
      return (l10n.nAppApprovedTitle, l10n.nAppApprovedBody(arg('ref')));
    case NotificationTextKey.appRejected:
      return (l10n.nAppRejectedTitle, l10n.nAppRejectedBody(arg('ref')));
    case NotificationTextKey.appReview:
      return (l10n.nAppReviewTitle, l10n.nAppReviewBody(arg('ref')));
    case NotificationTextKey.attendanceToday:
      return (l10n.nAttendanceTodayTitle(arg('cohort')), l10n.nAttendanceTodayBody);
    case NotificationTextKey.attendanceMissed:
      final date = text.args['date'] as DateTime?;
      final day = date == null ? '' : DateFormat.EEEE(locale.toLanguageTag()).format(date);
      return (l10n.nAttendanceMissedTitle(arg('cohort')), l10n.nAttendanceMissedBody(day));
    case NotificationTextKey.grading:
      return (l10n.nGradingTitle(arg('cohort')), l10n.nGradingBody((text.args['count'] as int?) ?? 0));
    case NotificationTextKey.newApplication:
      return (l10n.nNewApplicationTitle(arg('name')), '${training()} · ${arg('ref')}');
    case NotificationTextKey.newAccount:
      final role = text.args['role'];
      return (
        l10n.nNewAccountTitle(role is UserRole ? roleLabel(role, l10n) : '$role'),
        l10n.nNewAccountBody(arg('name'), arg('email')),
      );
  }
}

String roleLabel(UserRole role, AppLocalizations l10n) => switch (role) {
      UserRole.student => l10n.roleStudent,
      UserRole.alumni => l10n.roleAlumni,
      UserRole.trainer => l10n.roleTrainer,
      UserRole.staff => l10n.roleStaff,
      UserRole.superAdmin => l10n.roleSuperAdmin,
      UserRole.prospectiveStudent => l10n.roleProspectiveStudent,
    };

/// `relativeTime` (core/utils) in the current language.
String localizedRelativeTime(DateTime time, AppLocalizations l10n, Locale locale, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.inMinutes < 1) return l10n.timeJustNow;
  if (diff.inMinutes < 60) return l10n.timeMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.timeHoursAgo(diff.inHours);
  final days = DateTime(current.year, current.month, current.day)
      .difference(DateTime(time.year, time.month, time.day))
      .inDays;
  if (days <= 1) return l10n.timeYesterday;
  if (days < 7) return l10n.timeDaysAgo(days);
  return DateFormat.yMMMd(locale.toLanguageTag()).format(time);
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.item,
    required this.text,
    required this.time,
    required this.unread,
    required this.unreadLabel,
    required this.onTap,
  });

  final NotificationItem item;
  final (String, String) text;
  final String time;
  final bool unread;
  final String unreadLabel;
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
    final (title, body) = text;
    return Semantics(
      button: true,
      label: '${unread ? '$unreadLabel. ' : ''}$title. $body. $time',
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
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      Text(body, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodySmall),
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
