import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Linear progress bar for course/module progress (e.g. "6 of 12 modules
/// completed").
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.value,
    this.color = AppColors.primary,
    this.backgroundColor = AppColors.border,
    this.height = 8,
    this.label,
  });

  /// Progress from 0.0 to 1.0.
  final double value;
  final Color color;
  final Color backgroundColor;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!, style: AppTextStyles.bodySmall),
          const SizedBox(height: 6),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: height,
            backgroundColor: backgroundColor,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

/// Circular ring progress indicator used for dashboard KPIs (e.g.
/// attendance rate, completion rate) with the percentage rendered in the
/// center.
class AppProgressRing extends StatelessWidget {
  const AppProgressRing({
    super.key,
    required this.value,
    this.color = AppColors.primary,
    this.backgroundColor = AppColors.border,
    this.size = 88,
    this.strokeWidth = 8,
    this.centerLabel,
  });

  /// Progress from 0.0 to 1.0.
  final double value;
  final Color color;
  final Color backgroundColor;
  final double size;
  final double strokeWidth;

  /// Optional override for the center text; defaults to a "NN%" label.
  final String? centerLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: strokeWidth,
              valueColor: AlwaysStoppedAnimation<Color>(backgroundColor),
            ),
          ),
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: clamped,
              strokeWidth: strokeWidth,
              strokeCap: StrokeCap.round,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              backgroundColor: Colors.transparent,
            ),
          ),
          Text(
            centerLabel ?? '${(clamped * 100).round()}%',
            style: AppTextStyles.titleMedium,
          ),
        ],
      ),
    );
  }
}
