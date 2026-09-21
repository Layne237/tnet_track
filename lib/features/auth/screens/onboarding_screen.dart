import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/primary_button.dart';

/// Content for one onboarding slide.
class _Slide {
  const _Slide({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;
}

const _slides = [
  _Slide(
    icon: Icons.timeline_outlined,
    title: 'Track your training journey',
    body: 'See your progress, materials, and results all in one place.',
  ),
  _Slide(
    icon: Icons.diversity_3_outlined,
    title: 'Stay connected as alumni',
    body: "Keep your profile visible and stay part of THE NET's network after you graduate.",
  ),
  _Slide(
    icon: Icons.explore_outlined,
    title: 'Discover new programs',
    body: 'Browse and apply to new trainings THE NET offers, anytime.',
  ),
];

/// First-run onboarding carousel introducing THE NET and TNET TRACK, shown
/// once before the login/browse-trainings entry points. "Skip" and "Get
/// Started" both mark onboarding as seen and head to /login.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    _pageController.nextPage(
      duration: AppConstants.defaultAnimationDuration,
      curve: Curves.easeOut,
    );
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.onboardingSeenPrefKey, true);

    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const AppLogo(size: 28, color: AppColors.primary),
                  TextButton(
                    onPressed: _finishOnboarding,
                    style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                    child: Text('Skip', style: AppTextStyles.label.copyWith(color: AppColors.textSecondary)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (page) => setState(() => _currentPage = page),
                itemBuilder: (context, index) => _SlideContent(slide: _slides[index]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
              child: Column(
                children: [
                  _PageDots(count: _slides.length, currentIndex: _currentPage),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: isLastPage ? 'Get Started' : 'Next',
                    onPressed: isLastPage ? _finishOnboarding : _nextPage,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideContent extends StatelessWidget {
  const _SlideContent({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 214,
            height: 214,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(slide.icon, size: 82, color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineLarge.copyWith(letterSpacing: -0.5),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary, height: 1.65),
          ),
        ],
      ),
    );
  }
}

/// Page-dot indicator: the active dot expands into a pill, matching the
/// design export's `transition: all .25s` dot behavior.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.currentIndex});

  final int count;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == currentIndex;
        return AnimatedContainer(
          duration: AppConstants.defaultAnimationDuration,
          margin: const EdgeInsets.symmetric(horizontal: 3.5),
          width: isActive ? 24 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: isActive ? AppColors.primary : AppColors.border,
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
        );
      }),
    );
  }
}
