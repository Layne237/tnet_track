import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/firestore_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/certificate_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/progress_bar.dart';

/// The student's certificate(s) of completion. A student can have more than
/// one [CertificateModel] (one per finished track). Each shows locked
/// (issued but not yet approved) or unlocked (PDF + verification QR) —
/// see [_CertificateCard]. With no certificate record at all yet, a
/// locked placeholder reflects their current track's progress instead.
class MyCertificateScreen extends ConsumerWidget {
  const MyCertificateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentAsync = ref.watch(currentStudentProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        // Same convention as Materials/Announcements: back button as
        // `leading`, logo in `actions` (a `leading` logo would replace the
        // back button on a screen reached via `context.push`).
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('My Certificate', style: AppTextStyles.titleLarge),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.md),
            child: AppLogo(size: 24, color: AppColors.primary),
          ),
        ],
      ),
      body: SafeArea(
        child: studentAsync.when(
          data: (student) {
            if (student == null) {
              return EmptyState(
                icon: Icons.workspace_premium_outlined,
                title: 'No active training yet',
                message: "Once you're enrolled in a cohort, your certificate progress will show here.",
                actionLabel: 'Browse trainings',
                onAction: () => context.go('/'),
              );
            }
            return const _CertificatesBody();
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) {
            logFirestoreError(
              AppConstants.studentsCollection,
              'currentStudentProvider (Certificate)',
              error,
              stackTrace,
            );
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Something went wrong',
              message: 'Could not load your certificate. Please try again later.',
            );
          },
        ),
      ),
    );
  }
}

class _CertificatesBody extends ConsumerWidget {
  const _CertificatesBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final certificatesAsync = ref.watch(myCertificatesProvider);

    return certificatesAsync.when(
      data: (certificates) {
        if (certificates.isEmpty) return const _NoCertificateYet();

        final sorted = List<CertificateModel>.of(certificates)
          ..sort((a, b) {
            // Unlocked (dated) certificates first, newest first; any
            // undated (not-yet-issued) records trail at the end.
            if (a.dateIssued == null && b.dateIssued == null) return 0;
            if (a.dateIssued == null) return 1;
            if (b.dateIssued == null) return -1;
            return b.dateIssued!.compareTo(a.dateIssued!);
          });

        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: sorted.length,
          separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) => _CertificateCard(certificate: sorted[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) {
        logFirestoreError(
          AppConstants.certificatesCollection,
          'myCertificatesProvider (Certificate)',
          error,
          stackTrace,
        );
        return const EmptyState(
          icon: Icons.error_outline,
          title: 'Something went wrong',
          message: 'Could not load your certificate. Please try again later.',
        );
      },
    );
  }
}

/// No [CertificateModel] exists yet for this student — shown as a locked
/// placeholder tied to their current track's progress, or the shared "no
/// active training" state if they aren't enrolled in one.
class _NoCertificateYet extends ConsumerWidget {
  const _NoCertificateYet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohortAsync = ref.watch(currentCohortProvider);

    return cohortAsync.when(
      data: (cohort) {
        if (cohort == null) {
          return EmptyState(
            icon: Icons.workspace_premium_outlined,
            title: 'No active training yet',
            message: "Once you're enrolled in a cohort, your certificate progress will show here.",
            actionLabel: 'Browse trainings',
            onAction: () => context.go('/'),
          );
        }
        return _LockedProgressPlaceholder(cohort: cohort);
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) {
        logFirestoreError(
          AppConstants.cohortsCollection,
          'currentCohortProvider (Certificate)',
          error,
          stackTrace,
        );
        return const EmptyState(
          icon: Icons.error_outline,
          title: 'Something went wrong',
          message: 'Could not load your cohort. Please try again later.',
        );
      },
    );
  }
}

class _LockedProgressPlaceholder extends ConsumerWidget {
  const _LockedProgressPlaceholder({required this.cohort});

  final CohortModel cohort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainingAsync = ref.watch(trainingByIdProvider(cohort.trainingId));
    final progress = ref.watch(myTrackProgressProvider);

    return trainingAsync.when(
      data: (training) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.background, shape: BoxShape.circle),
                  child: const Icon(Icons.workspace_premium_outlined, size: 64, color: AppColors.disabled),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  training?.title ?? 'Your certificate',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Complete your training to unlock your certificate',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                ),
                if (progress != null && progress.totalModules > 0) ...[
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: 220,
                    child: AppProgressBar(
                      value: progress.ratio,
                      label: '${(progress.ratio * 100).round()}% complete',
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) {
        logFirestoreError(
          AppConstants.trainingsCollection,
          'trainingByIdProvider (Certificate)',
          error,
          stackTrace,
        );
        return const EmptyState(
          icon: Icons.error_outline,
          title: 'Something went wrong',
          message: 'Could not load this training. Please try again later.',
        );
      },
    );
  }
}

class _CertificateCard extends ConsumerWidget {
  const _CertificateCard({required this.certificate});

  final CertificateModel certificate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(certificate.trainingId)).valueOrNull;
    final unlocked = certificate.isUnlocked;

    return AppCard(
      onTap: () => _showDetail(context, training),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: unlocked ? AppColors.primarySoft : AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Icon(
                  Icons.workspace_premium,
                  color: unlocked ? AppColors.primary : AppColors.disabled,
                ),
              ),
              if (!unlocked)
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                    child: const Icon(Icons.lock, size: 14, color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  training?.title ?? 'Certificate',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: unlocked ? AppColors.textPrimary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  unlocked
                      ? 'Issued ${DateFormat.yMMMd().format(certificate.dateIssued!)}'
                      : 'Will unlock once your training is marked complete',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context, TrainingModel? training) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (context) => _CertificateDetailSheet(certificate: certificate, training: training),
    );
  }
}

class _CertificateDetailSheet extends StatelessWidget {
  const _CertificateDetailSheet({required this.certificate, required this.training});

  final CertificateModel certificate;
  final TrainingModel? training;

  Future<void> _openPdf(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final url = certificate.pdfUrl;
    final uri = url == null ? null : Uri.tryParse(url);
    var opened = false;
    if (uri != null && uri.hasScheme) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't open the certificate PDF.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = certificate.isUnlocked;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              unlocked ? Icons.workspace_premium : Icons.lock_outline,
              size: 48,
              color: unlocked ? AppColors.primary : AppColors.disabled,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              training?.title ?? 'Certificate',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleLarge,
            ),
            if (!unlocked) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Your certificate will unlock once your training is marked complete.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
            ],
            if (unlocked) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Certificate No. ${certificate.certificateNumber}',
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              Text(
                'Issued ${DateFormat.yMMMd().format(certificate.dateIssued!)}',
                style: AppTextStyles.bodySmall,
              ),
              if (certificate.qrCodeData != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: QrImageView(
                    data: certificate.qrCodeData!,
                    version: QrVersions.auto,
                    size: 180,
                    backgroundColor: AppColors.surface,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('Scan to verify', style: AppTextStyles.bodySmall),
              ],
              if (certificate.pdfUrl != null) ...[
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: 'Download PDF',
                  icon: Icons.download_outlined,
                  onPressed: () => _openPdf(context),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
