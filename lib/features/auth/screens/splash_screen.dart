import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/auth_provider.dart';

/// SharedPreferences key remembering whether the onboarding carousel has
/// already been shown to this device.
const onboardingSeenPrefKey = 'onboarding_seen';

/// Minimum time the branded splash stays visible, regardless of how fast
/// auth/onboarding-flag resolution finishes.
const _minimumSplashDuration = Duration(seconds: 2);

/// Branded launch screen. Shows the TNET TRACK wordmark for a fixed delay
/// while resolving where to send the user next:
/// - first launch (no onboarding-seen flag) -> /onboarding
/// - onboarding seen, signed out -> /login
/// - already signed in -> /role-redirect (routes to their dashboard)
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _resolveAndNavigate();
  }

  Future<void> _resolveAndNavigate() async {
    final results = await Future.wait([
      Future<void>.delayed(_minimumSplashDuration),
      SharedPreferences.getInstance(),
    ]);
    final prefs = results[1] as SharedPreferences;
    final onboardingSeen = prefs.getBool(onboardingSeenPrefKey) ?? false;
    final isLoggedIn = ref.read(authServiceProvider).currentUser != null;

    if (!mounted) return;

    if (!onboardingSeen) {
      context.go('/onboarding');
    } else if (!isLoggedIn) {
      context.go('/login');
    } else {
      context.go('/role-redirect');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.splashGradient),
        child: SizedBox.expand(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const _LogoMark(),
                  const SizedBox(height: AppSpacing.lg),
                  Column(
                    children: [
                      Text(
                        AppConstants.appName,
                        style: AppTextStyles.headlineLarge.copyWith(
                          color: AppColors.textOnPrimary,
                          letterSpacing: 4.5,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Training & Alumni Management',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textOnPrimary.withValues(alpha: 0.78),
                          letterSpacing: 0.7,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const _PulsingDots(),
                ],
              ),
              Positioned(
                bottom: AppSpacing.xl,
                child: Text(
                  '${AppConstants.organizationName} · ${AppConstants.organizationCity}'.toUpperCase(),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textOnPrimary.withValues(alpha: 0.6),
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder mark for THE NET's logo. Swap for the real logo asset once
/// it's added to assets/images/ (see design/README.md).
class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppColors.textOnPrimary.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.hub_outlined,
        size: 44,
        color: AppColors.textOnPrimary.withValues(alpha: 0.97),
      ),
    );
  }
}

/// Three dots pulsing in a staggered wave, matching the design export's
/// loading indicator.
class _PulsingDots extends StatefulWidget {
  const _PulsingDots();

  @override
  State<_PulsingDots> createState() => _PulsingDotsState();
}

class _PulsingDotsState extends State<_PulsingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (_controller.value + i * 0.16) % 1.0;
            final pulse = (math.sin(phase * 2 * math.pi) + 1) / 2;
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs - 1),
              child: Opacity(
                opacity: 0.4 + 0.6 * pulse,
                child: Transform.scale(
                  scale: 0.6 + 0.4 * pulse,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.textOnPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
