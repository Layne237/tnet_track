import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/application_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

const _genderOptions = ['Male', 'Female', 'Prefer not to say'];
const _educationOptions = [
  'Secondary / Baccalauréat',
  'Vocational / Technical',
  'University',
  'Other',
];

/// Application form a prospective student fills out for a chosen track.
/// Submitting creates an [ApplicationModel] and routes to the confirmation
/// screen with a tracking reference code.
class ApplicationFormScreen extends ConsumerStatefulWidget {
  const ApplicationFormScreen({super.key, required this.trainingId});

  final String trainingId;

  @override
  ConsumerState<ApplicationFormScreen> createState() => _ApplicationFormScreenState();
}

class _ApplicationFormScreenState extends ConsumerState<ApplicationFormScreen> {
  final _pageController = PageController();
  int _currentStep = 0;

  final _step1FormKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  final _motivationController = TextEditingController();

  String? _gender;
  String? _highestEducation;
  String? _preferredCohortId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authServiceProvider).currentUser;
    if (user != null) {
      _nameController.text = user.displayName ?? '';
      _emailController.text = user.email ?? '';
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    _motivationController.dispose();
    super.dispose();
  }

  void _goToStep2() {
    if (_step1FormKey.currentState!.validate()) {
      setState(() => _currentStep = 1);
      _pageController.nextPage(
        duration: AppConstants.defaultAnimationDuration,
        curve: Curves.easeInOut,
      );
    }
  }

  void _goBackToStep1() {
    setState(() => _currentStep = 0);
    _pageController.previousPage(
      duration: AppConstants.defaultAnimationDuration,
      curve: Curves.easeInOut,
    );
  }

  String _generateReferenceCode(TrainingModel training) {
    final letters = training.title.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final prefix = letters.isEmpty ? 'TNT' : letters.substring(0, letters.length >= 3 ? 3 : letters.length);
    final suffix = (Random().nextInt(9000) + 1000).toString();
    return 'TNT-$prefix-$suffix';
  }

  Future<void> _submitApplication(TrainingModel training) async {
    setState(() => _isSubmitting = true);

    final referenceCode = _generateReferenceCode(training);

    final application = ApplicationModel(
      id: '',
      referenceCode: referenceCode,
      applicantName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      trainingId: training.id,
      preferredCohortId: _preferredCohortId,
      gender: _gender,
      city: _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
      highestEducation: _highestEducation,
      motivationNote: _motivationController.text.trim().isEmpty ? null : _motivationController.text.trim(),
      submittedAt: DateTime.now(),
    );

    try {
      final repository = ref.read(applicationRepositoryProvider);
      await repository.submit(application);
    } catch (e) {
      if (Firebase.apps.isEmpty) {
        // No Firebase project configured yet (see main.dart) — nothing was
        // actually submitted. Let the flow continue so the confirmation
        // screen can still be previewed.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Preview mode: Firebase isn't connected yet, so nothing was submitted."),
            ),
          );
        }
      } else {
        if (mounted) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Something went wrong. Please try again.')),
          );
        }
        return;
      }
    }

    if (!mounted) return;
    context.go(AppRoutes.applicationConfirmationPath(referenceCode));
  }

  @override
  Widget build(BuildContext context) {
    final trainingAsync = ref.watch(trainingByIdProvider(widget.trainingId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () {
            if (_currentStep == 1) {
              _goBackToStep1();
            } else {
              context.pop();
            }
          },
        ),
        title: Text('Apply Now', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: trainingAsync.when(
          data: (training) {
            if (training == null) {
              return EmptyState(
                icon: Icons.error_outline,
                title: 'Training not found',
                message: 'This training may no longer be available.',
                actionLabel: 'Go back',
                onAction: () => context.pop(),
              );
            }
            return _buildForm(training);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load this training. Please try again later.',
            actionLabel: 'Go back',
            onAction: () => context.pop(),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(TrainingModel training) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
          child: Row(
            children: [
              _buildStepDot(isActive: true, isCurrent: _currentStep == 0),
              Expanded(
                child: Container(
                  height: 2,
                  color: _currentStep >= 1 ? AppColors.primary : AppColors.border,
                ),
              ),
              _buildStepDot(isActive: _currentStep >= 1, isCurrent: _currentStep == 1),
            ],
          ),
        ),
        Expanded(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildStep1(),
              _buildStep2(training),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepDot({required bool isActive, required bool isCurrent}) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isActive ? AppColors.primary : AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: isActive ? AppColors.primary : AppColors.border),
      ),
      child: Icon(
        isActive && !isCurrent ? Icons.check : null,
        size: 16,
        color: AppColors.textOnPrimary,
      ),
    );
  }

  Widget _buildStep1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: _step1FormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Personal information', style: AppTextStyles.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            Text('Step 1 of 2', style: AppTextStyles.bodySmall),
            const SizedBox(height: AppSpacing.lg),

            Text('Full name', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _nameController,
              validator: (v) => Validators.required(v, fieldName: 'Full name'),
              decoration: _inputDecoration(hint: 'Your full name'),
            ),
            const SizedBox(height: AppSpacing.md),

            Text('Email', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              decoration: _inputDecoration(hint: 'you@example.com'),
            ),
            const SizedBox(height: AppSpacing.md),

            Text('Phone number', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
              decoration: _inputDecoration(hint: '6XX XXX XXX'),
            ),
            const SizedBox(height: AppSpacing.md),

            Text('Gender (optional)', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              decoration: _inputDecoration(hint: 'Select gender'),
              items: _genderOptions
                  .map((g) => DropdownMenuItem(value: g, child: Text(g, style: AppTextStyles.bodyMedium)))
                  .toList(),
              onChanged: (value) => setState(() => _gender = value),
            ),
            const SizedBox(height: AppSpacing.md),

            Text('City (optional)', style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _cityController,
              decoration: _inputDecoration(hint: 'e.g. Douala'),
            ),
            const SizedBox(height: AppSpacing.xl),

            PrimaryButton(label: 'Continue', onPressed: _goToStep2),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2(TrainingModel training) {
    final cohortsAsync = ref.watch(cohortsByTrainingProvider(training.id));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Track & availability', style: AppTextStyles.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text('Step 2 of 2', style: AppTextStyles.bodySmall),
          const SizedBox(height: AppSpacing.lg),

          Text('Training', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.input),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(training.title, style: AppTextStyles.bodyMedium),
          ),
          const SizedBox(height: AppSpacing.md),

          Text('Preferred cohort (optional)', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.sm),
          cohortsAsync.when(
            data: (cohorts) {
              if (cohorts.isEmpty) {
                return Text(
                  'No cohorts scheduled yet for this track — staff will reach out to place you once one opens.',
                  style: AppTextStyles.bodySmall,
                );
              }
              return DropdownButtonFormField<String?>(
                initialValue: _preferredCohortId,
                decoration: _inputDecoration(hint: 'No preference'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('No preference')),
                  ...cohorts.map(
                    (c) => DropdownMenuItem<String?>(
                      value: c.id,
                      child: Text(_cohortLabel(c), style: AppTextStyles.bodyMedium),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _preferredCohortId = value),
              );
            },
            loading: () => const LinearProgressIndicator(color: AppColors.primary),
            error: (error, stackTrace) => Text(
              'Could not load cohorts. You can still apply — staff will follow up.',
              style: AppTextStyles.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          Text('Highest education (optional)', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<String>(
            initialValue: _highestEducation,
            decoration: _inputDecoration(hint: 'Select level'),
            items: _educationOptions
                .map((e) => DropdownMenuItem(value: e, child: Text(e, style: AppTextStyles.bodyMedium)))
                .toList(),
            onChanged: (value) => setState(() => _highestEducation = value),
          ),
          const SizedBox(height: AppSpacing.md),

          Text('Why do you want to join? (optional)', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: _motivationController,
            maxLines: 4,
            decoration: _inputDecoration(hint: 'Tell us a bit about your goals'),
          ),
          const SizedBox(height: AppSpacing.xl),

          PrimaryButton(
            label: 'Submit Application',
            isLoading: _isSubmitting,
            onPressed: _isSubmitting ? null : () => _submitApplication(training),
          ),
        ],
      ),
    );
  }

  String _cohortLabel(CohortModel cohort) {
    return cohort.schedule == null ? cohort.name : '${cohort.name} • ${cohort.schedule}';
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: const BorderSide(color: AppColors.error),
      ),
    );
  }
}
