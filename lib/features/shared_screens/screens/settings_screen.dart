import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/user_account_model.dart';
import '../../../l10n/l10n.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/notifications_provider.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/models/user_role.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/status_badge.dart';
import '../notifications_builder.dart';
import 'notifications_screen.dart' show roleLabel;

/// Settings (Screen 32), shared by every signed-in role: account info,
/// notification preferences, language, about, and log out. Fully translated.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final accountAsync = ref.watch(currentUserAccountProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.canPop() ? context.pop() : null,
        ),
        title: Text(l10n.settingsTitle, style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: accountAsync.when(
          data: (account) => account == null
              ? EmptyState(
                  icon: Icons.person_off_outlined,
                  title: l10n.settingsProfileLoadError,
                  actionLabel: l10n.retry,
                  onAction: () => ref.invalidate(currentUserAccountProvider),
                )
              : _SettingsBody(account: account),
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => EmptyState(
            icon: Icons.error_outline,
            title: l10n.settingsProfileLoadError,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(currentUserAccountProvider),
          ),
        ),
      ),
    );
  }
}

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody({required this.account});

  final UserAccountModel account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
      children: [
        _SectionHeader(l10n.settingsAccount),
        _AccountCard(account: account),
        const SizedBox(height: AppSpacing.lg),
        _SectionHeader(l10n.settingsNotifications),
        _NotificationPrefsCard(account: account),
        const SizedBox(height: AppSpacing.lg),
        _SectionHeader(l10n.settingsLanguage),
        const _LanguageCard(),
        const SizedBox(height: AppSpacing.lg),
        _SectionHeader(l10n.settingsAbout),
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppConstants.appName, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
                    Text(l10n.aboutVersion(AppConstants.appVersion), style: AppTextStyles.bodySmall),
                    Text(l10n.aboutBuiltFor, style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const _LogoutButton(),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.xs, 0, AppSpacing.xs, AppSpacing.sm),
    child: Text(label, style: AppTextStyles.titleMedium),
  );
}

// ---------------------------------------------------------------------------
// Account
// ---------------------------------------------------------------------------

class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.account});

  final UserAccountModel account;

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settingsChangePassword),
        content: Text(l10n.settingsChangePasswordBody(account.email)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.settingsSendLink)),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      // Firebase Auth sends the reset email on both backends (firebase_auth_mocks
      // accepts the call locally in mock mode; real Firebase sends it through
      // the configured password-reset template). No re-authentication needed.
      await ref.read(authServiceProvider).sendPasswordResetEmail(account.email);
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.settingsResetSent(account.email))));
    } catch (error) {
      debugPrint('Password reset failed for ${account.email}: $error');
      if (!context.mounted) return;
      final message = switch (error) {
        FirebaseAuthException(code: 'user-not-found') => l10n.settingsResetNotFound(account.email),
        FirebaseAuthException(code: 'too-many-requests') => l10n.settingsResetTooManyRequests,
        _ => l10n.settingsResetFailed,
      };
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final role = account.role;
    final isStudent = role == UserRole.student || role == UserRole.alumni;
    // Photos live on the role's own profile model, not the users doc.
    final photoUrl = isStudent
        ? ref.watch(currentStudentProvider).valueOrNull?.profilePhotoUrl
        : role == UserRole.trainer
        ? ref.watch(currentTrainerProvider).valueOrNull?.profilePhotoUrl
        : null;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primarySoft,
                backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
                onBackgroundImageError: hasPhoto ? (_, _) {} : null,
                child: hasPhoto ? null : const Icon(Icons.person, size: 28, color: AppColors.primary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.fullName.isEmpty ? account.email : account.fullName,
                      style: AppTextStyles.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    StatusBadge(status: AppStatus.neutral, label: roleLabel(role, l10n)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoLine(icon: Icons.email_outlined, label: l10n.settingsEmail, value: account.email),
          if (account.phone.isNotEmpty)
            _InfoLine(icon: Icons.phone_outlined, label: l10n.settingsPhone, value: account.phone),
          const Divider(height: AppSpacing.lg),
          if (isStudent)
            _ActionLine(
              icon: Icons.edit_outlined,
              label: l10n.settingsEditProfile,
              onTap: () => context.push('/student/profile'),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(l10n.settingsManagedByAdmin, style: AppTextStyles.bodySmall),
            ),
          _ActionLine(
            icon: Icons.lock_reset_outlined,
            label: l10n.settingsChangePassword,
            onTap: () => _changePassword(context, ref),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.bodySmall),
              Text(value, style: AppTextStyles.bodyMedium, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ActionLine extends StatelessWidget {
  const _ActionLine({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(AppRadius.input),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(label, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.primary)),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Notification preferences
// ---------------------------------------------------------------------------

String _categoryLabel(NotificationType type, AppLocalizations l10n) => switch (type) {
  NotificationType.announcement => l10n.prefAnnouncement,
  NotificationType.application => l10n.prefApplication,
  NotificationType.attendance => l10n.prefAttendance,
  NotificationType.certificate => l10n.prefCertificate,
  NotificationType.grading => l10n.prefGrading,
  NotificationType.account => l10n.prefAccount,
};

class _NotificationPrefsCard extends ConsumerStatefulWidget {
  const _NotificationPrefsCard({required this.account});

  final UserAccountModel account;

  @override
  ConsumerState<_NotificationPrefsCard> createState() => _NotificationPrefsCardState();
}

class _NotificationPrefsCardState extends ConsumerState<_NotificationPrefsCard> {
  /// Optimistic values while a save is in flight; dropped on success (the
  /// live doc then shows the saved value) and on failure (reverting).
  final _pending = <String, bool>{};

  Future<void> _toggle(NotificationType type, bool value) async {
    final key = type.name;
    final messenger = ScaffoldMessenger.of(context);
    final failedText = context.l10n.settingsPrefSaveFailed;
    setState(() => _pending[key] = value);
    try {
      await ref.read(userAccountRepositoryProvider).update(widget.account.uid, {
        'notificationPrefs': {...widget.account.notificationPrefs, key: value},
      });
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failedText)));
    } finally {
      if (mounted) setState(() => _pending.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final categories = notificationCategoriesFor(widget.account.role);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      // A transparent Material between the card's coloured box and the
      // SwitchListTiles, so their ink splashes paint (and Flutter's
      // "ListTile in a DecoratedBox" assertion doesn't fire).
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.settingsNotificationsHint, style: AppTextStyles.bodySmall),
            for (final type in categories)
              SwitchListTile(
                key: ValueKey('pref-${type.name}'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.primary,
                title: Text(_categoryLabel(type, l10n), style: AppTextStyles.bodyMedium),
                value: _pending[type.name] ?? widget.account.isNotificationCategoryOn(type.name),
                onChanged: _pending.containsKey(type.name) ? null : (v) => _toggle(type, v),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Language
// ---------------------------------------------------------------------------

class _LanguageCard extends ConsumerWidget {
  const _LanguageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = Localizations.localeOf(context).languageCode;
    return AppCard(
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: 'en',
              label: Text(l10n.languageEnglish, key: const ValueKey('lang-en')),
            ),
            ButtonSegment(
              value: 'fr',
              label: Text(l10n.languageFrench, key: const ValueKey('lang-fr')),
            ),
          ],
          selected: {current},
          onSelectionChanged: (selection) => ref.read(localeProvider.notifier).setLocale(Locale(selection.first)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Logout
// ---------------------------------------------------------------------------

class _LogoutButton extends ConsumerWidget {
  const _LogoutButton();

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.logout),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(authServiceProvider).signOut();
    // Most per-user providers already rebuild from authStateChangesProvider;
    // invalidating them as well guarantees the next account signed in on
    // this device never sees cached data or unread counts from this one.
    for (final provider in <ProviderOrFamily>[
      currentUserRoleProvider,
      currentUserAccountProvider,
      currentStudentProvider,
      currentCohortProvider,
      myCertificatesProvider,
      myApplicationsProvider,
      myAnnouncementsProvider,
      currentTrainerProvider,
      myCohortsProvider,
      myCohortsAttendanceProvider,
      currentStaffProfileProvider,
      notificationReadStateProvider,
      unfilteredNotificationFeedProvider,
    ]) {
      ref.invalidate(provider);
    }
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return OutlinedButton.icon(
      key: const ValueKey('logout-button'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.error,
        side: const BorderSide(color: AppColors.error),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      ),
      onPressed: () => _logout(context, ref),
      icon: const Icon(Icons.logout),
      label: Text(l10n.logout),
    );
  }
}
