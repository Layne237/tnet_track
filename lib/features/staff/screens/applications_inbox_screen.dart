import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/application_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';

enum _InboxTab { newApplications, reviewed }

/// Inbox of prospective-student applications for staff to review.
///
/// Approve/reject here is a **status change only** — it does not create a
/// [StudentModel] or assign a cohort. That happens on the Assign-to-Cohort
/// screen instead, reachable either from here (an "Assign to Cohort" button
/// on approved cards in the Reviewed tab) or from Student Registry (for an
/// existing student with no current cohort).
class ApplicationsInboxScreen extends ConsumerStatefulWidget {
  const ApplicationsInboxScreen({super.key});

  @override
  ConsumerState<ApplicationsInboxScreen> createState() => _ApplicationsInboxScreenState();
}

class _ApplicationsInboxScreenState extends ConsumerState<ApplicationsInboxScreen> {
  _InboxTab _tab = _InboxTab.newApplications;

  /// The application currently being approved/rejected, so only that
  /// card's buttons disable — not the whole list.
  String? _processingId;

  // Refreshed every build via `ref.watch` below — see Attendance Marking's
  // identical comment on why a bare `ref.read` in an event handler isn't
  // safe here (it can still be loading if nothing else has watched it yet).
  String? _currentStaffUid;

  Future<bool> _confirmReject(ApplicationModel application) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject this application?'),
        content: Text('${application.applicantName} will be marked as rejected.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Reject', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _approve(ApplicationModel application) => _setStatus(application, ApplicationStatus.approved);

  Future<void> _reject(ApplicationModel application) async {
    final confirmed = await _confirmReject(application);
    if (!confirmed) return;
    await _setStatus(application, ApplicationStatus.rejected);
  }

  Future<void> _setStatus(ApplicationModel application, ApplicationStatus status) async {
    final staffUid = _currentStaffUid;
    if (staffUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't determine who's signed in. Please try again.")),
      );
      return;
    }

    setState(() => _processingId = application.id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(applicationRepositoryProvider).update(application.id, {
        'status': status.name,
        'reviewedByStaffId': staffUid,
        'reviewedAt': Timestamp.fromDate(DateTime.now()),
      });
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(status == ApplicationStatus.approved ? 'Application approved.' : 'Application rejected.')),
      );
      // No manual refresh needed: applicationsByStatusProvider(submitted)
      // and (approved/rejected) are live Firestore listeners — this status
      // write alone moves the card from New to Reviewed.
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't update this application. Please try again.")));
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    _currentStaffUid = ref.watch(authStateChangesProvider).valueOrNull?.uid;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Applications Inbox', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: _TabChip(
                      label: 'New',
                      selected: _tab == _InboxTab.newApplications,
                      onTap: () => setState(() => _tab = _InboxTab.newApplications),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _TabChip(
                      label: 'Reviewed',
                      selected: _tab == _InboxTab.reviewed,
                      onTap: () => setState(() => _tab = _InboxTab.reviewed),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _tab == _InboxTab.newApplications
                  ? _NewApplicationsList(
                      processingId: _processingId,
                      onApprove: _approve,
                      onReject: _reject,
                    )
                  : const _ReviewedApplicationsList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({required this.label, required this.selected, required this.onTap});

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
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _NewApplicationsList extends ConsumerWidget {
  const _NewApplicationsList({required this.processingId, required this.onApprove, required this.onReject});

  final String? processingId;
  final void Function(ApplicationModel application) onApprove;
  final void Function(ApplicationModel application) onReject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applicationsAsync = ref.watch(applicationsByStatusProvider(ApplicationStatus.submitted));

    return applicationsAsync.when(
      data: (applications) {
        if (applications.isEmpty) {
          return const EmptyState(
            icon: Icons.inbox_outlined,
            title: 'No new applications',
            message: 'Submitted applications will show up here for review.',
          );
        }
        final sorted = List<ApplicationModel>.of(applications)
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
        return ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          children: [
            for (final application in sorted)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _NewApplicationCard(
                  application: application,
                  isProcessing: processingId == application.id,
                  onApprove: () => onApprove(application),
                  onReject: () => onReject(application),
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load applications. Please try again later.',
      ),
    );
  }
}

class _NewApplicationCard extends ConsumerWidget {
  const _NewApplicationCard({
    required this.application,
    required this.isProcessing,
    required this.onApprove,
    required this.onReject,
  });

  final ApplicationModel application;
  final bool isProcessing;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(application.trainingId)).valueOrNull;
    final note = application.motivationNote;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(application.applicantName, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(
            '${training?.title ?? 'Training'} · ${DateFormat.yMMMd().format(application.submittedAt)}',
            style: AppTextStyles.bodySmall,
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(note, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isProcessing ? null : onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                  ),
                  child: const Text('Reject'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(label: 'Approve', isLoading: isProcessing, onPressed: isProcessing ? null : onApprove),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewedApplicationsList extends ConsumerWidget {
  const _ReviewedApplicationsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final approvedAsync = ref.watch(applicationsByStatusProvider(ApplicationStatus.approved));
    final rejectedAsync = ref.watch(applicationsByStatusProvider(ApplicationStatus.rejected));

    if (approvedAsync.isLoading && rejectedAsync.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final combined = [...approvedAsync.valueOrNull ?? const [], ...rejectedAsync.valueOrNull ?? const []]
      ..sort((a, b) => (b.reviewedAt ?? b.submittedAt).compareTo(a.reviewedAt ?? a.submittedAt));
    final loadFailed = approvedAsync.hasError || rejectedAsync.hasError;

    return Column(
      children: [
        if (loadFailed)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Couldn't load some reviewed applications.",
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
              ),
            ),
          ),
        Expanded(
          child: combined.isEmpty
              ? const EmptyState(
                  icon: Icons.history_outlined,
                  title: 'No reviewed applications yet',
                  message: 'Applications you approve or reject will show up here.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                  children: [
                    for (final application in combined)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _ReviewedApplicationCard(application: application),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ReviewedApplicationCard extends ConsumerWidget {
  const _ReviewedApplicationCard({required this.application});

  final ApplicationModel application;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(application.trainingId)).valueOrNull;
    final (status, label) = switch (application.status) {
      ApplicationStatus.approved => (AppStatus.success, 'Approved'),
      ApplicationStatus.rejected => (AppStatus.error, 'Rejected'),
      // "Reviewed" only ever queries approved/rejected, but the switch
      // must be exhaustive — fall back honestly rather than mislabeling.
      ApplicationStatus.submitted || ApplicationStatus.pending => (AppStatus.neutral, 'Pending'),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(application.applicantName, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      '${training?.title ?? 'Training'} · ${DateFormat.yMMMd().format(application.submittedAt)}',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge(status: status, label: label),
            ],
          ),
          if (application.status == ApplicationStatus.approved) ...[
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Assign to Cohort',
              icon: Icons.add_task_outlined,
              expand: false,
              onPressed: () => context.push(AppRoutes.assignCohortFromApplicationPath(application.id)),
            ),
          ],
        ],
      ),
    );
  }
}
