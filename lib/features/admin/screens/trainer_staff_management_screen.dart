import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/trainer_model.dart';
import '../../../data/models/user_account_model.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/models/user_role.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/secondary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../account_management_rules.dart';
import '../account_provisioning_service.dart';

enum _AccountFilter { all, trainers, staff, inactive }

/// Admin management screen for trainer and staff accounts: list, create,
/// edit, and deactivate/reactivate — never delete, since historical
/// cohorts reference trainers by id and deleting one would corrupt that
/// record.
class TrainerStaffManagementScreen extends ConsumerStatefulWidget {
  const TrainerStaffManagementScreen({super.key});

  @override
  ConsumerState<TrainerStaffManagementScreen> createState() => _TrainerStaffManagementScreenState();
}

class _TrainerStaffManagementScreenState extends ConsumerState<TrainerStaffManagementScreen> {
  String _searchQuery = '';
  _AccountFilter _filter = _AccountFilter.all;

  List<UserAccountModel> _applyFilters(List<UserAccountModel> accounts) {
    final query = _searchQuery.trim().toLowerCase();
    return accounts.where((a) {
      final matchesSearch = query.isEmpty || a.fullName.toLowerCase().contains(query);
      final matchesFilter = switch (_filter) {
        _AccountFilter.all => true,
        _AccountFilter.trainers => a.role == UserRole.trainer,
        _AccountFilter.staff => a.role == UserRole.staff,
        _AccountFilter.inactive => !a.isActive,
      };
      return matchesSearch && matchesFilter;
    }).toList();
  }

  void _openDetail(UserAccountModel account) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (context) => _AccountDetailSheet(account: account),
    );
  }

  void _openAddAccount() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (context) => const _AddAccountSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(trainerStaffAccountsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Trainers & Staff', style: AppTextStyles.titleLarge),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddAccount,
        icon: const Icon(Icons.person_add_alt_outlined),
        label: const Text('Add account'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = value),
                style: AppTextStyles.bodyMedium,
                decoration: const InputDecoration(hintText: 'Search by name…', prefixIcon: Icon(Icons.search)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              // Horizontally scrollable so all four chips stay reachable on
              // the narrowest supported widths (the app caps web at 480 and
              // ships to phones) instead of overflowing.
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (label, value) in const [
                      ('All', _AccountFilter.all),
                      ('Trainers', _AccountFilter.trainers),
                      ('Staff', _AccountFilter.staff),
                      ('Inactive', _AccountFilter.inactive),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: _FilterChip(
                          label: label,
                          selected: _filter == value,
                          onTap: () => setState(() => _filter = value),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: accountsAsync.when(
                data: (accounts) {
                  if (accounts.isEmpty) {
                    return const EmptyState(
                      icon: Icons.badge_outlined,
                      title: 'No trainers or staff yet',
                      message: 'Accounts you add will show up here.',
                    );
                  }
                  final filtered = _applyFilters(accounts);
                  if (filtered.isEmpty) {
                    return const EmptyState(
                      icon: Icons.search_off,
                      title: 'No matches',
                      message: 'No accounts match your search and filters.',
                    );
                  }
                  final sorted = List<UserAccountModel>.of(filtered)
                    ..sort((a, b) => a.fullName.compareTo(b.fullName));
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xxl),
                    children: [
                      for (final account in sorted)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _AccountRow(account: account, onTap: () => _openDetail(account)),
                        ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
                error: (error, stackTrace) => const EmptyState(
                  icon: Icons.error_outline,
                  title: 'Something went wrong',
                  message: 'Could not load trainers and staff. Please try again later.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border),
          ),
          child: Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountRow extends ConsumerWidget {
  const _AccountRow({required this.account, required this.onTap});

  final UserAccountModel account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTrainer = account.role == UserRole.trainer;
    final trainer = isTrainer ? ref.watch(trainerByIdProvider(account.uid)).valueOrNull : null;
    final cohorts = isTrainer ? ref.watch(cohortsByTrainerIdProvider(account.uid)).valueOrNull ?? const [] : const <CohortModel>[];
    final activeOrUpcoming = cohorts.where((c) => c.status != CohortStatus.completed).length;

    final hasPhoto = trainer?.profilePhotoUrl != null && trainer!.profilePhotoUrl!.isNotEmpty;

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primarySoft,
            backgroundImage: hasPhoto ? NetworkImage(trainer.profilePhotoUrl!) : null,
            child: hasPhoto
                ? null
                : Text(_initials(account.fullName), style: AppTextStyles.label.copyWith(color: AppColors.primary)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        account.fullName,
                        style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    StatusBadge(status: AppStatus.neutral, label: account.role.label),
                  ],
                ),
                const SizedBox(height: 2),
                Text(account.email, style: AppTextStyles.bodySmall, overflow: TextOverflow.ellipsis),
                if (isTrainer) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (trainer != null && trainer.specializations.isNotEmpty) trainer.specializations.join(', '),
                      '$activeOrUpcoming cohort${activeOrUpcoming == 1 ? '' : 's'}',
                    ].join(' · '),
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (!account.isActive) ...[
            const SizedBox(width: AppSpacing.xs),
            const StatusBadge(status: AppStatus.error, label: 'Inactive'),
          ],
        ],
      ),
    );
  }
}

/// Read-only detail + Edit + Deactivate/Reactivate, all in one sheet (the
/// same shape as Student Registry's detail sheet switching into an edit
/// form in place, rather than juggling multiple sheets).
class _AccountDetailSheet extends ConsumerStatefulWidget {
  const _AccountDetailSheet({required this.account});

  final UserAccountModel account;

  @override
  ConsumerState<_AccountDetailSheet> createState() => _AccountDetailSheetState();
}

class _AccountDetailSheetState extends ConsumerState<_AccountDetailSheet> {
  bool _isEditing = false;
  bool _isSaving = false;
  String? _errorMessage;

  late final _nameController = TextEditingController(text: widget.account.fullName);
  late final _phoneController = TextEditingController(text: widget.account.phone);
  late final _bioController = TextEditingController();
  late final _specializationsController = TextEditingController();
  bool _isLeadTrainer = false;
  bool _trainerFieldsInitialized = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _specializationsController.dispose();
    super.dispose();
  }

  void _initTrainerFieldsIfNeeded(TrainerModel? trainer) {
    if (_trainerFieldsInitialized || trainer == null) return;
    _trainerFieldsInitialized = true;
    _bioController.text = trainer.bio ?? '';
    _specializationsController.text = trainer.specializations.join(', ');
    _isLeadTrainer = trainer.isLeadTrainer;
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final account = widget.account;
      final newName = _nameController.text.trim();
      final newPhone = _phoneController.text.trim();

      await ref.read(userAccountRepositoryProvider).update(account.uid, {'fullName': newName, 'phone': newPhone});

      if (account.role == UserRole.trainer) {
        final specializations = _specializationsController.text
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        final bio = _bioController.text.trim();
        await ref.read(trainerRepositoryProvider).update(account.uid, {
          'name': newName,
          'phone': newPhone,
          'bio': bio.isEmpty ? null : bio,
          'specializations': specializations,
          'isLeadTrainer': _isLeadTrainer,
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account updated.')));
      setState(() => _isEditing = false);
    } catch (_) {
      setState(() => _errorMessage = "Couldn't save changes. Please try again.");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _toggleActive(List<CohortModel> trainerCohorts) async {
    final account = widget.account;

    if (account.isActive) {
      final currentUid = ref.read(authStateChangesProvider).valueOrNull?.uid;
      final allAccounts = ref.read(trainerStaffAccountsProvider).valueOrNull ?? const [];
      final blockReason = currentUid == null
          ? null
          : deactivationBlockReason(target: account, currentUid: currentUid, allAccounts: allAccounts);
      if (blockReason != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(blockReason)));
        return;
      }

      final activeOrUpcoming = trainerCohorts.where((c) => c.status != CohortStatus.completed).length;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Deactivate this account?'),
          content: Text(
            activeOrUpcoming > 0
                ? '${account.fullName} is currently assigned to $activeOrUpcoming active or upcoming '
                    'cohort${activeOrUpcoming == 1 ? '' : 's'}. Deactivating them will not change those '
                    'assignments.'
                : 'This will prevent ${account.fullName} from signing in.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('Deactivate', style: TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await ref.read(userAccountRepositoryProvider).update(account.uid, {'isActive': !account.isActive});
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.account;
    final isTrainer = account.role == UserRole.trainer;
    final trainerAsync = isTrainer ? ref.watch(trainerByIdProvider(account.uid)) : null;
    final trainer = trainerAsync?.valueOrNull;
    final trainerCohorts = isTrainer ? ref.watch(cohortsByTrainerIdProvider(account.uid)).valueOrNull ?? const [] : const <CohortModel>[];
    if (isTrainer) _initTrainerFieldsIfNeeded(trainer);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.primarySoft,
                      child: Text(
                        _initials(account.fullName),
                        style: AppTextStyles.headlineSmall.copyWith(color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(account.fullName, style: AppTextStyles.headlineSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(status: AppStatus.neutral, label: account.role.label),
                        if (!account.isActive) ...[
                          const SizedBox(width: AppSpacing.xs),
                          const StatusBadge(status: AppStatus.error, label: 'Inactive'),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (!_isEditing) ...[
                Text('Details', style: AppTextStyles.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    children: [
                      _InfoRow(icon: Icons.email_outlined, label: 'Email', value: account.email),
                      _InfoRow(icon: Icons.phone_outlined, label: 'Phone', value: account.phone),
                      if (isTrainer) ...[
                        _InfoRow(
                          icon: Icons.star_outline,
                          label: 'Specializations',
                          value: (trainer?.specializations.isNotEmpty ?? false)
                              ? trainer!.specializations.join(', ')
                              : 'None listed',
                        ),
                        _InfoRow(
                          icon: Icons.groups_2_outlined,
                          label: 'Assigned cohorts',
                          value: '${trainerCohorts.length}',
                          isLast: trainer?.bio == null || trainer!.bio!.isEmpty,
                        ),
                        if (trainer?.bio != null && trainer!.bio!.isNotEmpty)
                          _InfoRow(icon: Icons.notes_outlined, label: 'Bio', value: trainer.bio!, isLast: true),
                      ] else
                        const SizedBox.shrink(),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Edit',
                        icon: Icons.edit_outlined,
                        onPressed: () => setState(() => _isEditing = true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: PrimaryButton(
                        label: account.isActive ? 'Deactivate' : 'Reactivate',
                        icon: account.isActive ? Icons.block_outlined : Icons.check_circle_outline,
                        onPressed: () => _toggleActive(trainerCohorts),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Text('Edit Account', style: AppTextStyles.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _phoneController,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                if (isTrainer) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _bioController,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Bio', alignLabelWithHint: true),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _specializationsController,
                    decoration: const InputDecoration(labelText: 'Specializations (comma-separated)'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Lead trainer', style: AppTextStyles.bodyMedium),
                    value: _isLeadTrainer,
                    activeThumbColor: AppColors.primary,
                    onChanged: (value) => setState(() => _isLeadTrainer = value),
                  ),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_errorMessage!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Cancel',
                        onPressed: _isSaving ? null : () => setState(() => _isEditing = false),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: PrimaryButton(label: 'Save', isLoading: _isSaving, onPressed: _save),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, this.isLast = false});

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.bodySmall),
                Text(value, style: AppTextStyles.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddAccountSheet extends ConsumerStatefulWidget {
  const _AddAccountSheet();

  @override
  ConsumerState<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends ConsumerState<_AddAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  UserRole _role = UserRole.trainer;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _generatePassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
    final random = Random();
    final generated = List.generate(10, (_) => chars[random.nextInt(chars.length)]).join();
    setState(() => _passwordController.text = generated);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(accountProvisioningServiceProvider).createAccount(
            email: _emailController.text.trim(),
            fullName: _fullNameController.text.trim(),
            phone: _phoneController.text.trim(),
            role: _role,
            temporaryPassword: _passwordController.text,
          );

      if (!mounted) return;
      // Show the temporary password while this sheet (and its context) is
      // still mounted — popping the sheet first would leave nothing valid
      // to show a follow-up dialog from.
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Account created'),
          content: Text(
            'Temporary password for ${_fullNameController.text.trim()}:\n\n'
            '${_passwordController.text}\n\n'
            'Share this with them directly — once real Firebase is connected, this would send an invite or '
            'password-reset email instead.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Done')),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      setState(() {
        _errorMessage = e is DuplicateEmailException
            ? 'An account already exists with this email.'
            : "Couldn't create this account. Please try again.";
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Add Account', style: AppTextStyles.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _FilterChip(
                        label: 'Trainer',
                        selected: _role == UserRole.trainer,
                        onTap: () => setState(() => _role = UserRole.trainer),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _FilterChip(
                        label: 'Staff',
                        selected: _role == UserRole.staff,
                        onTap: () => setState(() => _role = UserRole.staff),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => Validators.required(v, fieldName: 'Full name'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: Validators.email,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  validator: Validators.phone,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: 'Temporary password',
                    suffixIcon: TextButton(onPressed: _generatePassword, child: const Text('Generate')),
                  ),
                  validator: (v) => Validators.minLength(v, 6, fieldName: 'Temporary password'),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_errorMessage!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
                ],
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(label: 'Create account', isLoading: _isSubmitting, onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
