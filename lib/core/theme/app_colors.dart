import 'package:flutter/material.dart';

/// Central color palette for TNET TRACK, matching the exported design system.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0EA5E9);
  static const Color primaryDark = Color(0xFF0284C7);
  static const Color primaryDarker = Color(0xFF075985);

  /// Light tint of [primary], used behind icon marks (e.g. onboarding).
  static const Color primarySoft = Color(0xFFE0F2FE);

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

  /// Full-bleed gradient used behind the splash screen, per the design
  /// export (`linear-gradient(165deg, #0EA5E9 0%, #0284C7 55%, #075985 100%)`).
  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment(-0.3, -1),
    end: Alignment(0.3, 1),
    colors: [primary, primaryDark, primaryDarker],
    stops: [0.0, 0.55, 1.0],
  );
}
