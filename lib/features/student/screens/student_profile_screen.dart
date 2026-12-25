import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/firestore_error.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/student_model.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/secondary_button.dart';
import '../../../shared/widgets/status_badge.dart';

/// The student's own profile: personal details, training history across
/// tracks (see [StudentModel.enrolledTracks]), and an edit sheet for the
/// fields they're allowed to self-manage.
class StudentProfileScreen extends ConsumerWidget {
  const StudentProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentAsync = ref.watch(currentStudentProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        // Same convention as Materials/Announcements/Certificate: back
        // button as `leading`, logo in `actions`.
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Profile', style: AppTextStyles.titleLarge),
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
              // Signed in, but no student record has been provisioned yet
              // (fresh sign-up, or awaiting cohort assignment by staff).
              return const EmptyState(
                icon: Icons.person_outline,
                title: 'Profile not set up yet',
                message: 'Your profile will appear here once your enrolment is confirmed.',
              );
            }
            return _ProfileBody(student: student);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) {
            logFirestoreError(
              AppConstants.studentsCollection,
              'currentStudentProvider (Profile)',
              error,
              stackTrace,
            );
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Something went wrong',
              message: 'Could not load your profile. Please try again later.',
            );
          },
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.student});

  final StudentModel student;

  static (AppStatus, String) _statusStyle(EnrollmentStatus status) {
    switch (status) {
      case EnrollmentStatus.active:
        return (AppStatus.success, 'Active');
      case EnrollmentStatus.alumni:
        return (AppStatus.success, 'Alumni');
      case EnrollmentStatus.completed:
        return (AppStatus.neutral, 'Completed');
      case EnrollmentStatus.droppedOut:
        return (AppStatus.error, 'Dropped Out');
    }
  }

  void _openEdit(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (context) => _EditProfileSheet(student: student),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (status, statusLabel) = _statusStyle(student.status);
    final hasPhoto = student.profilePhotoUrl != null && student.profilePhotoUrl!.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: AppColors.primarySoft,
                backgroundImage: hasPhoto ? NetworkImage(student.profilePhotoUrl!) : null,
                child: hasPhoto ? null : const Icon(Icons.person, size: 36, color: AppColors.primary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(student.name, style: AppTextStyles.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              StatusBadge(status: status, label: statusLabel),
              const SizedBox(height: AppSpacing.md),
              SecondaryButton(
                label: 'Edit Profile',
                icon: Icons.edit_outlined,
                expand: false,
                onPressed: () => _openEdit(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Personal Info', style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            children: [
              _InfoRow(icon: Icons.email_outlined, label: 'Email', value: student.email),
              _InfoRow(icon: Icons.phone_outlined, label: 'Phone', value: student.phone),
              if (student.gender != null && student.gender!.isNotEmpty)
                _InfoRow(icon: Icons.wc_outlined, label: 'Gender', value: student.gender!),
              if (student.dateOfBirth != null)
                _InfoRow(
                  icon: Icons.cake_outlined,
                  label: 'Date of birth',
                  value: DateFormat.yMMMd().format(student.dateOfBirth!),
                ),
              if (student.city != null && student.city!.isNotEmpty)
                _InfoRow(icon: Icons.location_on_outlined, label: 'City', value: student.city!),
              if (student.highestEducation != null && student.highestEducation!.isNotEmpty)
                _InfoRow(icon: Icons.school_outlined, label: 'Highest education', value: student.highestEducation!),
              if (student.isEmployed != null)
                _InfoRow(
                  icon: Icons.work_outline,
                  label: 'Employment',
                  value: student.isEmployed! ? 'Employed' : 'Not employed',
                  isLast: !(student.isEmployed! && student.employer != null && student.employer!.isNotEmpty),
                ),
              if (student.isEmployed == true && student.employer != null && student.employer!.isNotEmpty)
                _InfoRow(icon: Icons.business_outlined, label: 'Employer', value: student.employer!, isLast: true),
            ],
          ),
        ),
        if (student.status == EnrollmentStatus.alumni) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('Alumni Wall', style: AppTextStyles.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          _AlumniWallCard(student: student),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('My Training History', style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (student.enrolledTracks.isEmpty)
          Text(
            'No trainings yet',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          )
        else
          Column(
            children: [
              for (final trainingId in student.enrolledTracks)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _TrainingHistoryRow(trainingId: trainingId),
                ),
            ],
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, this.isLast = false});

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.bodySmall),
                Text(value, style: AppTextStyles.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The alumnus's own alumni-wall choice and testimonial. Says plainly when
/// THE NET has hidden a consenting alumnus, so the choice isn't silently
/// overridden from their point of view.
class _AlumniWallCard extends StatelessWidget {
  const _AlumniWallCard({required this.student});

  final StudentModel student;

  @override
  Widget build(BuildContext context) {
    final String statusText;
    if (!student.showOnAlumniWall) {
      statusText = "You're not on the alumni wall. Turn it on from Edit Profile.";
    } else if (student.wallHiddenByAdmin) {
      statusText = "You've opted in, but THE NET has hidden your card for now.";
    } else {
      statusText = "You're shown on the alumni wall.";
    }
    final testimonial = student.testimonial;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(statusText, style: AppTextStyles.bodyMedium),
          if (testimonial != null && testimonial.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Your testimonial', style: AppTextStyles.bodySmall),
            Text('“$testimonial”', style: AppTextStyles.bodyMedium.copyWith(fontStyle: FontStyle.italic)),
          ],
        ],
      ),
    );
  }
}

/// Resolves one [StudentModel.enrolledTracks] id to its training title.
/// Renders nothing while the id can't be resolved — still loading, or a
/// deleted/missing training — per Screen 15's spec: skip silently rather
/// than show a broken row.
class _TrainingHistoryRow extends ConsumerWidget {
  const _TrainingHistoryRow({required this.trainingId});

  final String trainingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(trainingId)).valueOrNull;
    if (training == null) return const SizedBox.shrink();

    return AppCard(
      onTap: () => context.push(AppRoutes.programDetailPath(trainingId)),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.chip)),
            child: const Icon(Icons.school_outlined, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(training.title, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

/// Edit sheet for the fields a student may self-manage. `name`, `email`,
/// `status`, `enrolledTracks`, and `currentCohortId` are intentionally not
/// editable here — those are staff/admin-managed or tied to auth.
class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.student});

  final StudentModel student;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _phoneController = TextEditingController(text: widget.student.phone);
  late final _cityController = TextEditingController(text: widget.student.city ?? '');
  late final _genderController = TextEditingController(text: widget.student.gender ?? '');
  late final _highestEducationController = TextEditingController(text: widget.student.highestEducation ?? '');
  late final _employerController = TextEditingController(text: widget.student.employer ?? '');
  late final _testimonialController = TextEditingController(text: widget.student.testimonial ?? '');
  late bool _showOnAlumniWall = widget.student.showOnAlumniWall;

  bool get _isAlumni => widget.student.status == EnrollmentStatus.alumni;

  late DateTime? _dateOfBirth = widget.student.dateOfBirth;
  late bool _isEmployed = widget.student.isEmployed ?? false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    _cityController.dispose();
    _genderController.dispose();
    _highestEducationController.dispose();
    _employerController.dispose();
    _testimonialController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 18),
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final employer = _employerController.text.trim();
    final data = <String, dynamic>{
      'phone': _phoneController.text.trim(),
      'city': _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
      'gender': _genderController.text.trim().isEmpty ? null : _genderController.text.trim(),
      'dateOfBirth': _dateOfBirth == null ? null : Timestamp.fromDate(_dateOfBirth!),
      'highestEducation': _highestEducationController.text.trim().isEmpty ? null : _highestEducationController.text.trim(),
      'isEmployed': _isEmployed,
      'employer': _isEmployed && employer.isNotEmpty ? employer : null,
      // Consent and testimonial are the alumnus's own; wallHiddenByAdmin is
      // never written from here.
      if (_isAlumni) ...{
        'showOnAlumniWall': _showOnAlumniWall,
        'testimonial': _testimonialController.text.trim().isEmpty ? null : _testimonialController.text.trim(),
      },
    };

    try {
      await ref.read(studentRepositoryProvider).update(widget.student.id, data);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (error, stackTrace) {
      logFirestoreError(
        AppConstants.studentsCollection,
        'update students/${widget.student.id} (Profile)',
        error,
        stackTrace,
      );
      if (!mounted) return;
      setState(() => _errorMessage = "Couldn't save your changes. Please try again.");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Edit Profile', style: AppTextStyles.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                    validator: Validators.phone,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _cityController,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _genderController,
                    decoration: const InputDecoration(labelText: 'Gender'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  InkWell(
                    onTap: _pickDateOfBirth,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Date of birth'),
                      child: Text(
                        _dateOfBirth == null ? 'Select date' : DateFormat.yMMMd().format(_dateOfBirth!),
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: _dateOfBirth == null ? AppColors.textSecondary : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _highestEducationController,
                    decoration: const InputDecoration(labelText: 'Highest education'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isEmployed,
                    activeThumbColor: AppColors.primary,
                    title: Text('Currently employed', style: AppTextStyles.bodyMedium),
                    onChanged: (value) => setState(() => _isEmployed = value),
                  ),
                  if (_isEmployed) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextFormField(
                      controller: _employerController,
                      decoration: const InputDecoration(labelText: 'Employer'),
                    ),
                  ],
                  if (_isAlumni) ...[
                    const SizedBox(height: AppSpacing.md),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _showOnAlumniWall,
                      activeThumbColor: AppColors.primary,
                      title: Text('Show me on the alumni wall', style: AppTextStyles.bodyMedium),
                      subtitle: Text(
                        'Your photo, name, track, job and testimonial.',
                        style: AppTextStyles.bodySmall,
                      ),
                      onChanged: (value) => setState(() => _showOnAlumniWall = value),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextFormField(
                      controller: _testimonialController,
                      maxLength: 300,
                      minLines: 2,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Your testimonial',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(_errorMessage!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(label: 'Save', isLoading: _isSaving, onPressed: _save),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
