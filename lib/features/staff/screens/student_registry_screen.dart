import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/routing/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/student_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/staff_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/status_badge.dart';

/// Searchable registry of all students across tracks and cohorts, for staff
/// to look up a student's profile and training history. Read-only here —
/// editing is the student's own job (Screen 15); the only action available
/// is jumping to Assign-to-Cohort for a student with no current cohort.
class StudentRegistryScreen extends ConsumerStatefulWidget {
  const StudentRegistryScreen({super.key});

  @override
  ConsumerState<StudentRegistryScreen> createState() => _StudentRegistryScreenState();
}

class _StudentRegistryScreenState extends ConsumerState<StudentRegistryScreen> {
  String _searchQuery = '';
  String? _selectedTrainingId;
  EnrollmentStatus? _selectedStatus;

  List<StudentModel> _applyFilters(List<StudentModel> students) {
    final query = _searchQuery.trim().toLowerCase();
    return students.where((student) {
      final matchesSearch = query.isEmpty || student.name.toLowerCase().contains(query);
      final matchesTrack = _selectedTrainingId == null || student.enrolledTracks.contains(_selectedTrainingId);
      final matchesStatus = _selectedStatus == null || student.status == _selectedStatus;
      return matchesSearch && matchesTrack && matchesStatus;
    }).toList();
  }

  void _openDetail(StudentModel student) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (context) => _StudentDetailSheet(student: student),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studentsAsync = ref.watch(studentRegistryProvider);
    final trainingsAsync = ref.watch(allTrainingsForStaffProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Student Registry', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = value),
                style: AppTextStyles.bodyMedium,
                decoration: const InputDecoration(hintText: 'Search by name…', prefixIcon: Icon(Icons.search)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      initialValue: _selectedTrainingId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Track', isDense: true),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All')),
                        ...(trainingsAsync.valueOrNull ?? const <TrainingModel>[]).map(
                          (t) => DropdownMenuItem<String?>(value: t.id, child: Text(t.title, overflow: TextOverflow.ellipsis)),
                        ),
                      ],
                      onChanged: (value) => setState(() => _selectedTrainingId = value),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: DropdownButtonFormField<EnrollmentStatus?>(
                      initialValue: _selectedStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Status', isDense: true),
                      items: [
                        const DropdownMenuItem<EnrollmentStatus?>(value: null, child: Text('All')),
                        ...EnrollmentStatus.values.map(
                          (s) => DropdownMenuItem<EnrollmentStatus?>(value: s, child: Text(_statusLabel(s))),
                        ),
                      ],
                      onChanged: (value) => setState(() => _selectedStatus = value),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: studentsAsync.when(
                data: (students) {
                  if (students.isEmpty) {
                    return const EmptyState(
                      icon: Icons.people_alt_outlined,
                      title: 'No students yet',
                      message: 'Students show up here once they\'re enrolled in a track.',
                    );
                  }
                  final filtered = _applyFilters(students);
                  if (filtered.isEmpty) {
                    return const EmptyState(
                      icon: Icons.search_off,
                      title: 'No matches',
                      message: 'No students match your search and filters.',
                    );
                  }
                  final sorted = List<StudentModel>.of(filtered)..sort((a, b) => a.name.compareTo(b.name));
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                    children: [
                      for (final student in sorted)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _StudentRow(student: student, onTap: () => _openDetail(student)),
                        ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
                error: (error, stackTrace) => const EmptyState(
                  icon: Icons.error_outline,
                  title: 'Something went wrong',
                  message: 'Could not load the student registry. Please try again later.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _statusLabel(EnrollmentStatus status) {
  switch (status) {
    case EnrollmentStatus.active:
      return 'Active';
    case EnrollmentStatus.completed:
      return 'Completed';
    case EnrollmentStatus.droppedOut:
      return 'Dropped Out';
    case EnrollmentStatus.alumni:
      return 'Alumni';
  }
}

(AppStatus, String) _statusStyle(EnrollmentStatus status) {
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

class _StudentRow extends ConsumerWidget {
  const _StudentRow({required this.student, required this.onTap});

  final StudentModel student;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The most recently enrolled track, as a lightweight "current/primary"
    // stand-in — the full history is in the detail sheet; resolving via
    // currentCohortId here would mean an extra cohort fetch per row just
    // for a list-row subtitle.
    final primaryTrackId = student.enrolledTracks.isEmpty ? null : student.enrolledTracks.last;
    final training = primaryTrackId == null ? null : ref.watch(trainingByIdProvider(primaryTrackId)).valueOrNull;
    final (status, statusLabel) = _statusStyle(student.status);
    final hasPhoto = student.profilePhotoUrl != null && student.profilePhotoUrl!.isNotEmpty;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primarySoft,
            backgroundImage: hasPhoto ? NetworkImage(student.profilePhotoUrl!) : null,
            child: hasPhoto ? null : const Icon(Icons.person, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(student.name, style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(training?.title ?? 'No track yet', style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          StatusBadge(status: status, label: statusLabel),
        ],
      ),
    );
  }
}

/// Read-only profile view, same fields as the student's own Screen 15, plus
/// an Assign-to-Cohort shortcut when they have no current cohort.
class _StudentDetailSheet extends ConsumerWidget {
  const _StudentDetailSheet({required this.student});

  final StudentModel student;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (status, statusLabel) = _statusStyle(student.status);
    final hasPhoto = student.profilePhotoUrl != null && student.profilePhotoUrl!.isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: AppSpacing.lg),
              Text('Training History', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              if (student.enrolledTracks.isEmpty)
                Text('No trainings yet', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary))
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
              if (student.currentCohortId == null) ...[
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: 'Assign to Cohort',
                  icon: Icons.add_task_outlined,
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.push(AppRoutes.assignCohortPath(student.id));
                  },
                ),
              ],
            ],
          ),
        ),
      ),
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

class _TrainingHistoryRow extends ConsumerWidget {
  const _TrainingHistoryRow({required this.trainingId});

  final String trainingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(trainingId)).valueOrNull;
    if (training == null) return const SizedBox.shrink();

    return AppCard(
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
        ],
      ),
    );
  }
}
