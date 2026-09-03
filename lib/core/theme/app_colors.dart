import 'package:flutter/material.dart';

/// Central color palette for TNET TRACK, matching the exported design system.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0EA5E9);
  static const Color secondary = Color(0xFF1F2937);

  static const Color background = Color(0xFFF9FAFB);
  static const Color surface = Color(0xFFFFFFFF);

  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  static const Color textPrimary = Color(0xFF1F2937);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  static const Color border = Color(0xFFE5E7EB);
  static const Color disabled = Color(0xFF9CA3AF);

  /// Status color used for "pending" states, distinct from warning-as-alert.
  static const Color pending = Color(0xFFF59E0B);
}
