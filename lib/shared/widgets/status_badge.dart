import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';

/// Generic status used across applications, attendance, cohorts, and
/// certificates. Maps to a color pill via [StatusBadge].
enum AppStatus {
  success,
  pending,
  error,
  neutral;

  Color get color {
    switch (this) {
      case AppStatus.success:
        return AppColors.success;
      case AppStatus.pending:
        return AppColors.pending;
      case AppStatus.error:
        return AppColors.error;
      case AppStatus.neutral:
        return AppColors.textSecondary;
    }
  }
}

/// A small rounded pill showing a status label in the color matching
/// [AppStatus]. Pass a custom [label] to override the enum name (e.g.
/// "Pass" / "Fail" / "In Progress" instead of "success" / "error").
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    required this.label,
  });

  final AppStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = status.color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(
        label,
        style: AppTextStyles.label.copyWith(color: color),
      ),
    );
  }
}
