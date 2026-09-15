import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';

/// Confirmation shown after an application is submitted, displaying the
/// tracking reference code (e.g. "TNT-FL7-0042") and next steps.
class ApplicationConfirmationScreen extends StatelessWidget {
  const ApplicationConfirmationScreen({super.key, required this.referenceCode});

  final String referenceCode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.lg),
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle, size: 72, color: AppColors.success),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Application submitted!',
                textAlign: TextAlign.center,
                style: AppTextStyles.headlineLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                "Thanks for applying to THE NET. We've received your application and our team will review it shortly.",
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),

              _buildReferenceCode(context),
              const SizedBox(height: AppSpacing.xl),

              Align(
                alignment: Alignment.centerLeft,
                child: Text('What happens next', style: AppTextStyles.titleMedium),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildTimelineStep(
                number: '1',
                title: 'Application review',
                description: "THE NET's staff will review your application within a few days.",
                isLast: false,
              ),
              _buildTimelineStep(
                number: '2',
                title: 'Notification',
                description: "You'll be notified by email or phone once a decision is made.",
                isLast: false,
              ),
              _buildTimelineStep(
                number: '3',
                title: 'Enrollment',
                description: "If approved, you'll be assigned to a cohort and can start training.",
                isLast: true,
              ),

              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'Back to Trainings',
                onPressed: () => context.go('/'),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReferenceCode(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your tracking reference', style: AppTextStyles.label),
                const SizedBox(height: 4),
                Text(
                  referenceCode,
                  style: AppTextStyles.titleLarge.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy_outlined, color: AppColors.textSecondary),
            tooltip: 'Copy reference code',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: referenceCode));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Reference code copied')),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineStep({
    required String number,
    required String title,
    required String description,
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  number,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: AppColors.border),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(description, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
