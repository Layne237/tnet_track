import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/secondary_button.dart';
import '../program_summary.dart';

/// Admin management screen for training programs: the catalogue of tracks,
/// how full each one is, and a create/edit editor for their curriculum.
/// Publish state ("open for intake" vs. "closed") is toggled straight from
/// each card.
///
/// Never deletes a program — historical cohorts and issued certificates
/// reference trainings by id, so removing one would orphan that record.
/// Closing it for intake is the supported way to retire a track.
class TrainingProgramsManagementScreen extends ConsumerWidget {
  const TrainingProgramsManagementScreen({super.key});

  Future<void> _toggleOpen(
    BuildContext context,
    WidgetRef ref,
    ProgramSummary summary,
  ) async {
    final training = summary.training;
    await ref
        .read(trainingRepositoryProvider)
        .update(training.id, {'isPublished': !training.isPublished});
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          training.isPublished
              ? '${training.title} closed for intake.'
              : '${training.title} is now open for intake.',
        ),
      ),
    );
  }

  void _openEditor(BuildContext context, {TrainingModel? training}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (context) => _ProgramEditorSheet(training: training),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summariesAsync = ref.watch(programSummariesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Training Programs', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: summariesAsync.when(
          data: (summaries) {
            final openCount = summaries.where((s) => s.isOpen).length;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${summaries.length} program${summaries.length == 1 ? '' : 's'} · '
                          '$openCount open for intake',
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      PrimaryButton(
                        label: 'New',
                        icon: Icons.add,
                        expand: false,
                        onPressed: () => _openEditor(context),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: summaries.isEmpty
                      ? const EmptyState(
                          icon: Icons.collections_bookmark_outlined,
                          title: 'No programs yet',
                          message:
                              'Programs you add will show up here, ready for intake.',
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          children: [
                            for (final summary in summaries)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.sm,
                                ),
                                child: _ProgramCard(
                                  summary: summary,
                                  onToggleOpen: () =>
                                      _toggleOpen(context, ref, summary),
                                  onEdit: () => _openEditor(
                                    context,
                                    training: summary.training,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
          loading: () =>
              const Center(child: CircularProgressIndicator(color: AppColors.primary)),
          error: (error, stackTrace) => const EmptyState(
            icon: Icons.error_outline,
            title: 'Something went wrong',
            message: 'Could not load training programs. Please try again later.',
          ),
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard({
    required this.summary,
    required this.onToggleOpen,
    required this.onEdit,
  });

  final ProgramSummary summary;
  final VoidCallback onToggleOpen;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final training = summary.training;
    final category = training.category;
    final rate = summary.completionRate;
    final trainerName = summary.leadTrainer?.name;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (category != null && category.isNotEmpty) ...[
                      Text(
                        category.toUpperCase(),
                        style: AppTextStyles.label.copyWith(
                          fontSize: 11,
                          color: AppColors.primary,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],
                    Text(
                      training.title,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _StatusPill(open: summary.isOpen, onTap: onToggleOpen),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _Meta(
                icon: Icons.schedule_outlined,
                label: '${training.durationWeeks} wk${training.durationWeeks == 1 ? '' : 's'}',
              ),
              const SizedBox(width: AppSpacing.md),
              _Meta(
                icon: Icons.groups_2_outlined,
                label: '${summary.enrolledCount} enrolled',
              ),
              const Spacer(),
              if (rate != null)
                _Meta(
                  icon: Icons.trending_up,
                  label: '${(rate * 100).round()}%',
                  color: AppColors.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: AppColors.primarySoft,
                child: Text(
                  trainerName == null ? '—' : _initials(trainerName),
                  style: AppTextStyles.label.copyWith(
                    fontSize: 10.5,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  trainerName ?? 'No trainer assigned',
                  style: AppTextStyles.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SecondaryButton(
                label: 'Edit',
                icon: Icons.edit_outlined,
                expand: false,
                onPressed: onEdit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color ?? AppColors.textSecondary),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: color,
            fontWeight: color == null ? null : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = open ? AppColors.success : AppColors.textSecondary;
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 4,
          ),
          child: Text(
            open ? 'Open' : 'Closed',
            style: AppTextStyles.label.copyWith(color: color),
          ),
        ),
      ),
    );
  }
}

/// One editable curriculum module inside [_ProgramEditorSheet]. Holds its own
/// controllers so adding/removing rows doesn't fight the parent form.
class _ModuleDraft {
  _ModuleDraft({String title = '', String description = ''})
      : titleController = TextEditingController(text: title),
        descriptionController = TextEditingController(text: description);

  final TextEditingController titleController;
  final TextEditingController descriptionController;

  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
  }
}

/// Create-or-edit form for a program, shown as a modal sheet. When
/// [training] is null it's a new program (created published/open for
/// intake); otherwise it edits that training in place, preserving its id
/// and creation date.
class _ProgramEditorSheet extends ConsumerStatefulWidget {
  const _ProgramEditorSheet({this.training});

  final TrainingModel? training;

  @override
  ConsumerState<_ProgramEditorSheet> createState() => _ProgramEditorSheetState();
}

class _ProgramEditorSheetState extends ConsumerState<_ProgramEditorSheet> {
  final _formKey = GlobalKey<FormState>();

  late final _titleController =
      TextEditingController(text: widget.training?.title ?? '');
  late final _categoryController =
      TextEditingController(text: widget.training?.category ?? '');
  late final _durationController = TextEditingController(
    text: (widget.training?.durationWeeks ?? 0) == 0
        ? ''
        : '${widget.training!.durationWeeks}',
  );
  late final _descriptionController =
      TextEditingController(text: widget.training?.description ?? '');
  late final _prerequisitesController = TextEditingController(
    text: widget.training?.prerequisites.join(', ') ?? '',
  );

  late final List<_ModuleDraft> _modules = [
    for (final module in _sortedCurriculum(widget.training))
      _ModuleDraft(
        title: module.title,
        description: module.description ?? '',
      ),
  ];

  bool _isSaving = false;
  String? _errorMessage;

  bool get _isNew => widget.training == null;

  static List<TrainingModuleItem> _sortedCurriculum(TrainingModel? training) {
    if (training == null) return const [];
    final modules = List<TrainingModuleItem>.of(training.curriculum)
      ..sort((a, b) => a.order.compareTo(b.order));
    return modules;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _durationController.dispose();
    _descriptionController.dispose();
    _prerequisitesController.dispose();
    for (final module in _modules) {
      module.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final title = _titleController.text.trim();
      final category = _categoryController.text.trim();
      final durationWeeks = int.parse(_durationController.text.trim());
      final description = _descriptionController.text.trim();
      final prerequisites = _prerequisitesController.text
          .split(',')
          .map((p) => p.trim())
          .where((p) => p.isNotEmpty)
          .toList();
      final curriculum = <TrainingModuleItem>[
        for (var i = 0; i < _modules.length; i++)
          if (_modules[i].titleController.text.trim().isNotEmpty)
            TrainingModuleItem(
              order: i + 1,
              title: _modules[i].titleController.text.trim(),
              description: _modules[i].descriptionController.text.trim().isEmpty
                  ? null
                  : _modules[i].descriptionController.text.trim(),
            ),
      ];

      final repository = ref.read(trainingRepositoryProvider);
      if (_isNew) {
        final id = 'training-${DateTime.now().microsecondsSinceEpoch}';
        await repository.create(
          id,
          TrainingModel(
            id: id,
            title: title,
            description: description,
            category: category.isEmpty ? null : category,
            durationWeeks: durationWeeks,
            prerequisites: prerequisites,
            curriculum: curriculum,
            createdAt: DateTime.now(),
          ),
        );
      } else {
        final existing = widget.training!;
        await repository.update(
          existing.id,
          TrainingModel(
            id: existing.id,
            title: title,
            description: description,
            category: category.isEmpty ? null : category,
            durationWeeks: durationWeeks,
            prerequisites: prerequisites,
            curriculum: curriculum,
            imageUrl: existing.imageUrl,
            isPublished: existing.isPublished,
            createdAt: existing.createdAt,
          ).toFirestore(),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      setState(() {
        _errorMessage = "Couldn't save this program. Please try again.";
      });
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isNew ? 'New Program' : 'Edit Program',
                  style: AppTextStyles.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (v) => Validators.required(v, fieldName: 'Title'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _categoryController,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'e.g. Web Development',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Duration (weeks)'),
                  validator: (v) {
                    final weeks = int.tryParse((v ?? '').trim());
                    if (weeks == null || weeks <= 0) {
                      return 'Enter a valid number of weeks';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) =>
                      Validators.required(v, fieldName: 'Description'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _prerequisitesController,
                  decoration: const InputDecoration(
                    labelText: 'Prerequisites (comma-separated)',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Curriculum', style: AppTextStyles.titleMedium),
                    TextButton.icon(
                      onPressed: () => setState(
                        () => _modules.add(_ModuleDraft()),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add module'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                for (var i = 0; i < _modules.length; i++) ...[
                  _ModuleEditor(
                    index: i,
                    draft: _modules[i],
                    onRemove: () => setState(() {
                      _modules.removeAt(i).dispose();
                    }),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _errorMessage!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  label: _isNew ? 'Create program' : 'Save changes',
                  isLoading: _isSaving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModuleEditor extends StatelessWidget {
  const _ModuleEditor({
    required this.index,
    required this.draft,
    required this.onRemove,
  });

  final int index;
  final _ModuleDraft draft;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.background,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Module ${index + 1}',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 18),
                color: AppColors.textSecondary,
                tooltip: 'Remove module',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          TextFormField(
            controller: draft.titleController,
            decoration: const InputDecoration(labelText: 'Module title'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: draft.descriptionController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Module description'),
          ),
        ],
      ),
    );
  }
}
