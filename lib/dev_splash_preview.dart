// TEMPORARY dev-only entrypoint to visually preview SplashScreen without
// requiring Firebase to be configured. Not part of the app; safe to delete.
// Run with: flutter run -d chrome -t lib/dev_splash_preview.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/screens/onboarding_screen.dart';

void main() {
  runApp(
    ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const OnboardingScreen(),
      ),
    ),
  );
}
