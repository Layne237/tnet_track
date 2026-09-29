import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/cohort_model.dart';
import '../../../data/models/student_model.dart';
import '../../../data/models/trainer_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

/// Attendance-marking flow for a cohort's session: the trainer picks a
/// session date (and optionally a curriculum module), then marks each
/// enrolled student present/absent/late/excused.
///
/// Attendance record ids are deterministic — `'{cohortId}_{studentId}_
/// {yyyy-MM-dd}'` — so re-marking a student for a date that already has a
/// record updates it in place (via `AttendanceRepository.create`'s
/// underlying `.set()`) instead of creating a duplicate. No such convention
/// existed before this screen — the seed data writes straight to Firestore
/// with auto-generated ids, and `AttendanceRepository.create` had no real
/// caller yet.
class AttendanceMarkingScreen extends ConsumerStatefulWidget {
  const AttendanceMarkingScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  ConsumerState<AttendanceMarkingScreen> createState() =>
      _AttendanceMarkingScreenState();
}

class _AttendanceMarkingScreenState
    extends ConsumerState<AttendanceMarkingScreen> {
  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
  static String _dateKey(DateTime date) =>
      date.toIso8601String().split('T').first;

  late DateTime _selectedDate = _dateOnly(DateTime.now());
  int? _selectedModuleOrder;

  /// Existing records for [_selectedDate], keyed by studentId — used both
  /// to pre-fill selections and to preserve each record's original
  /// `createdAt`/`notes` on update rather than resetting them.
  final Map<String, AttendanceModel> _existingRecords = {};
  final Map<String, AttendanceStatus?> _selections = {};

  bool _loadingExisting = true;
  bool _existingLoadFailed = false;
  bool _isSaving = false;

  /// Latest [TrainerModel] snapshot, refreshed on every build via `build`'s
  /// `ref.watch(currentTrainerProvider)` below — so `_save` can read it
  /// synchronously instead of racing a fresh `ref.read` against a provider
  /// nothing else in this screen watches (which stayed stuck loading when
  /// tried, since nothing had ever driven it to resolve here).
  TrainerModel? _currentTrainer;

  @override
  void initState() {
    super.initState();
    _loadExistingForDate();
  }

  Future<void> _loadExistingForDate() async {
    setState(() {
      _loadingExisting = true;
      _existingLoadFailed = false;
    });
    try {
      final records = await ref
          .read(attendanceRepositoryProvider)
          .watchByCohortAndDate(widget.cohortId, _selectedDate)
          .first;
      if (!mounted) return;
      setState(() {
        _existingRecords
          ..clear()
          ..addEntries(records.map((r) => MapEntry(r.studentId, r)));
        _selections
          ..clear()
          ..addEntries(records.map((r) => MapEntry(r.studentId, r.status)));
        // If every existing record for this date agrees on one module,
        // keep the selector showing it; otherwise leave it unselected
        // rather than guessing.
        final moduleIds = records
            .map((r) => r.moduleId)
            .whereType<String>()
            .toSet();
        _selectedModuleOrder = moduleIds.length == 1
            ? int.tryParse(moduleIds.first)
            : null;
        _loadingExisting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _existingLoadFailed = true;
        _loadingExisting = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _selectedDate = _dateOnly(picked));
    await _loadExistingForDate();
  }

  void _setStatus(String studentId, AttendanceStatus status) {
    setState(() {
      // Tapping the already-selected chip clears it, so a mis-tap can be
      // undone without leaving a wrong status behind.
      _selections[studentId] = _selections[studentId] == status ? null : status;
    });
  }

  Future<void> _save() async {
    final marked = _selections.entries.where((e) => e.value != null).toList();
    if (marked.isEmpty || _isSaving) return;

    final trainer = _currentTrainer;
    if (trainer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't determine who's signed in. Please try again.")),
      );
      return;
    }

    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repository = ref.read(attendanceRepositoryProvider);
      final dateKey = _dateKey(_selectedDate);
      for (final entry in marked) {
        final studentId = entry.key;
        final existing = _existingRecords[studentId];
        final id = '${widget.cohortId}_${studentId}_$dateKey';
        await repository.create(
          id,
          AttendanceModel(
            id: id,
            studentId: studentId,
            cohortId: widget.cohortId,
            sessionDate: _selectedDate,
            status: entry.value!,
            markedByTrainerId: trainer.id,
            moduleId: _selectedModuleOrder?.toString(),
            notes: existing?.notes,
            createdAt: existing?.createdAt ?? DateTime.now(),
          ),
        );
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Attendance saved for ${marked.length} ${marked.length == 1 ? 'student' : 'students'}.',
          ),
        ),
      );
      // Reflects what was just written (existing records now include it),
      // so a second save without further changes is a safe no-op update.
      await _loadExistingForDate();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't save attendance. Your selections are unchanged — please try again.",
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cohortAsync = ref.watch(cohortByIdProvider(widget.cohortId));
    _currentTrainer = ref.watch(currentTrainerProvider).valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Mark Attendance${cohortAsync.valueOrNull != null ? ' — ${cohortAsync.valueOrNull!.name}' : ''}',
          style: AppTextStyles.titleLarge,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: cohortAsync.when(
          data: (cohort) {
            if (cohort == null) {
              return const EmptyState(
                icon: Icons.error_outline,
                title: 'Cohort not found',
                message: 'This cohort may no longer be available.',
              );
            }
            return _MarkingBody(
              cohort: cohort,
              selectedDate: _selectedDate,
              selectedModuleOrder: _selectedModuleOrder,
              onPickDate: _pickDate,
              onModuleChanged: (order) =>
                  setState(() => _selectedModuleOrder = order),
              loadingExisting: _loadingExisting,
              existingLoadFailed: _existingLoadFailed,
              selections: _selections,
              onSetStatus: _setStatus,
              isSaving: _isSaving,
              onSave: _save,
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (error, stackTrace) => const EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load this cohort. Please try again later.',
          ),
        ),
      ),
    );
  }
}

class _MarkingBody extends ConsumerWidget {
  const _MarkingBody({
    required this.cohort,
    required this.selectedDate,
    required this.selectedModuleOrder,
    required this.onPickDate,
    required this.onModuleChanged,
    required this.loadingExisting,
    required this.existingLoadFailed,
    required this.selections,
    required this.onSetStatus,
    required this.isSaving,
    required this.onSave,
  });

  final CohortModel cohort;
  final DateTime selectedDate;
  final int? selectedModuleOrder;
  final VoidCallback onPickDate;
  final ValueChanged<int?> onModuleChanged;
  final bool loadingExisting;
  final bool existingLoadFailed;
  final Map<String, AttendanceStatus?> selections;
  final void Function(String studentId, AttendanceStatus status) onSetStatus;
  final bool isSaving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final markedCount = selections.values.where((s) => s != null).length;
    final totalCount = cohort.studentIds.length;
    final training = ref
        .watch(trainingByIdProvider(cohort.trainingId))
        .valueOrNull;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            0,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onPickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(DateFormat.yMMMd().format(selectedDate)),
                    ),
                  ),
                ],
              ),
              if (training != null && training.curriculum.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: selectedModuleOrder,
                        decoration: const InputDecoration(
                          labelText: 'Module (optional)',
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('No specific module'),
                          ),
                          ...(List<TrainingModuleItem>.of(
                            training.curriculum,
                          )..sort((a, b) => a.order.compareTo(b.order))).map(
                            (m) => DropdownMenuItem<int?>(
                              value: m.order,
                              child: Text(m.title),
                            ),
                          ),
                        ],
                        onChanged: onModuleChanged,
                      ),
                    ),
                  ],
                ),
              ],
              if (existingLoadFailed) ...[
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Couldn't load this date's existing attendance — starting blank.",
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
        Expanded(
          child: loadingExisting
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                )
              : totalCount == 0
              ? const EmptyState(
                  icon: Icons.person_off_outlined,
                  title: 'No students enrolled yet',
                  message:
                      'Once staff assigns students to this cohort, they\'ll show up here.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  children: [
                    for (final studentId in cohort.studentIds)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _StudentAttendanceRow(
                          studentId: studentId,
                          status: selections[studentId],
                          onSetStatus: (status) =>
                              onSetStatus(studentId, status),
                        ),
                      ),
                  ],
                ),
        ),
        if (totalCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: PrimaryButton(
              label: 'Save Attendance ($markedCount/$totalCount)',
              isLoading: isSaving,
              onPressed: markedCount > 0 ? onSave : null,
            ),
          ),
      ],
    );
  }
}

class _StudentAttendanceRow extends ConsumerWidget {
  const _StudentAttendanceRow({
    required this.studentId,
    required this.status,
    required this.onSetStatus,
  });

  final String studentId;
  final AttendanceStatus? status;
  final ValueChanged<AttendanceStatus> onSetStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final student = ref.watch(studentByIdProvider(studentId)).valueOrNull;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(student: student),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  student?.name ?? 'Student',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final s in AttendanceStatus.values) ...[
                Expanded(
                  child: _StatusChip(
                    status: s,
                    selected: status == s,
                    onTap: () => onSetStatus(s),
                  ),
                ),
                if (s != AttendanceStatus.values.last) const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final AttendanceStatus status;
  final bool selected;
  final VoidCallback onTap;

  static Color _colorFor(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return AppColors.success;
      case AttendanceStatus.late:
        return AppColors.pending;
      case AttendanceStatus.absent:
        return AppColors.error;
      case AttendanceStatus.excused:
        return AppColors.primary;
    }
  }

  static String _labelFor(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return 'Present';
      case AttendanceStatus.late:
        return 'Late';
      case AttendanceStatus.absent:
        return 'Absent';
      case AttendanceStatus.excused:
        return 'Excused';
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(status);

    return Material(
      color: selected ? color.withValues(alpha: 0.12) : AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: selected ? color : AppColors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            _labelFor(status),
            style: AppTextStyles.bodySmall.copyWith(
              color: selected ? color : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.student});

  final StudentModel? student;

  @override
  Widget build(BuildContext context) {
    final photoUrl = student?.profilePhotoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return CircleAvatar(
      radius: 18,
      backgroundColor: AppColors.primarySoft,
      backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
      child: hasPhoto
          ? null
          : const Icon(Icons.person, size: 16, color: AppColors.primary),
    );
  }
}
