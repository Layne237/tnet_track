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
import '../../../shared/widgets/status_badge.dart';
import '../program_summary.dart';

const int _titleMaxLength = 80;
const int _descriptionMaxLength = 600;

/// Admin management screen for training programmes (Screen 28): every
/// programme, published or not, with search, an All/Open/Closed filter, a
/// details sheet, and a create/edit form with a curriculum editor.
///
/// Never deletes a programme — cohorts, students, grades and certificates
/// reference trainings by id, so removing one would corrupt that history.
/// "Close" sets [TrainingModel.isPublished] to false (hidden from the public
/// catalogue and the application flow); "Reopen" sets it back. Closing never
/// touches the programme's cohorts or students.
class TrainingProgramsManagementScreen extends ConsumerStatefulWidget {
  const TrainingProgramsManagementScreen({super.key});

  @override
  ConsumerState<TrainingProgramsManagementScreen> createState() =>
      _TrainingProgramsManagementScreenState();
}

class _TrainingProgramsManagementScreenState
    extends ConsumerState<TrainingProgramsManagementScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  ProgramStatusFilter _filter = ProgramStatusFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = ProgramStatusFilter.all;
    });
  }

  void _openDetails(ProgramSummary summary) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (_) => _ProgramDetailSheet(
        trainingId: summary.training.id,
        onEdit: (training) => openProgramEditor(context, training: training),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openProgramEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('New programme'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                style: AppTextStyles.bodyMedium,
                decoration: const InputDecoration(
                  hintText: 'Search by title…',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  for (final (label, value) in const [
                    ('All', ProgramStatusFilter.all),
                    ('Open', ProgramStatusFilter.open),
                    ('Closed', ProgramStatusFilter.closed),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: _FilterChip(
                        label: label,
                        selected: _filter == value,
                        onTap: () => setState(() => _filter = value),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: summariesAsync.when(
                data: (summaries) {
                  if (summaries.isEmpty) {
                    return EmptyState(
                      icon: Icons.collections_bookmark_outlined,
                      title: 'No programmes yet',
                      message:
                          'Programmes you create will show up here, ready for intake.',
                      actionLabel: 'New programme',
                      onAction: () => openProgramEditor(context),
                    );
                  }
                  final filtered = filterProgramSummaries(
                    summaries,
                    query: _query,
                    filter: _filter,
                  );
                  if (filtered.isEmpty) {
                    return EmptyState(
                      icon: Icons.search_off,
                      title: 'No matching programmes',
                      message: 'No programmes match your search and filter.',
                      actionLabel: 'Clear filters',
                      onAction: _clearFilters,
                    );
                  }
                  final openCount = summaries.where((s) => s.isOpen).length;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      96, // clear the floating action button
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Text(
                          '${summaries.length} programme${summaries.length == 1 ? '' : 's'} · '
                          '$openCount open',
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                      for (final summary in filtered)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _ProgramRow(
                            summary: summary,
                            onTap: () => _openDetails(summary),
                          ),
                        ),
                    ],
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (error, stackTrace) => const EmptyState(
                  icon: Icons.error_outline,
                  title: 'Something went wrong',
                  message: 'Could not load training programmes. Please try again later.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the create (no [training]) or edit form as a modal sheet.
void openProgramEditor(BuildContext context, {TrainingModel? training}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
    ),
    builder: (_) => _ProgramEditorSheet(training: training),
  );
}

StatusBadge _statusBadge(bool open) => StatusBadge(
      status: open ? AppStatus.success : AppStatus.neutral,
      label: open ? 'Open' : 'Closed',
    );

String _plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border),
          ),
          child: Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgramRow extends StatelessWidget {
  const _ProgramRow({required this.summary, required this.onTap});

  final ProgramSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final training = summary.training;
    final category = training.category;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: AppCard(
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
                _statusBadge(summary.isOpen),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                _Meta(
                  icon: Icons.schedule_outlined,
                  label: _plural(training.durationWeeks, 'wk'),
                ),
                _Meta(
                  icon: Icons.layers_outlined,
                  label: _plural(summary.cohortCount, 'cohort'),
                ),
                _Meta(
                  icon: Icons.groups_2_outlined,
                  label: _plural(summary.enrolledCount, 'student'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.textSecondary),
        const SizedBox(width: 5),
        Text(label, style: AppTextStyles.bodySmall),
      ],
    );
  }
}

/// Full details for one programme plus its Edit and Close/Reopen actions.
/// Watches the live summary by id, so the status flips in place after a
/// close/reopen.
class _ProgramDetailSheet extends ConsumerStatefulWidget {
  const _ProgramDetailSheet({required this.trainingId, required this.onEdit});

  final String trainingId;
  final void Function(TrainingModel training) onEdit;

  @override
  ConsumerState<_ProgramDetailSheet> createState() => _ProgramDetailSheetState();
}

class _ProgramDetailSheetState extends ConsumerState<_ProgramDetailSheet> {
  bool _isToggling = false;

  Future<void> _toggleOpen(ProgramSummary summary) async {
    final training = summary.training;
    final closing = training.isPublished;

    if (closing && summary.liveCohortCount > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => _CloseProgramDialog(summary: summary),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isToggling = true);
    try {
      await ref
          .read(trainingRepositoryProvider)
          .update(training.id, {'isPublished': !closing});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            closing
                ? '${training.title} closed. It no longer appears in the public catalogue.'
                : '${training.title} reopened for applications.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't update this programme. Please try again.")),
      );
    } finally {
      if (mounted) setState(() => _isToggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summaries = ref.watch(programSummariesProvider).valueOrNull ?? const [];
    final summary = summaries.where((s) => s.training.id == widget.trainingId).firstOrNull;
    if (summary == null) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    final training = summary.training;
    final modules = List<TrainingModuleItem>.of(training.curriculum)
      ..sort((a, b) => a.order.compareTo(b.order));
    final rate = summary.completionRate;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (training.category != null && training.category!.isNotEmpty) ...[
                Text(
                  training.category!.toUpperCase(),
                  style: AppTextStyles.label.copyWith(color: AppColors.primary),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(training.title, style: AppTextStyles.titleLarge)),
                  const SizedBox(width: AppSpacing.sm),
                  _statusBadge(summary.isOpen),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  _Meta(
                    icon: Icons.schedule_outlined,
                    label: _plural(training.durationWeeks, 'week'),
                  ),
                  _Meta(
                    icon: Icons.layers_outlined,
                    label: '${_plural(summary.cohortCount, 'cohort')} '
                        '(${summary.liveCohortCount} active/upcoming)',
                  ),
                  _Meta(
                    icon: Icons.groups_2_outlined,
                    label: _plural(summary.enrolledCount, 'student'),
                  ),
                  if (rate != null)
                    _Meta(
                      icon: Icons.trending_up,
                      label: '${(rate * 100).round()}% completion',
                    ),
                  if (summary.leadTrainer != null)
                    _Meta(icon: Icons.person_outline, label: summary.leadTrainer!.name),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Description', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                training.description,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Prerequisites', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              if (training.prerequisites.isEmpty)
                Text('None', style: AppTextStyles.bodySmall)
              else
                for (final p in training.prerequisites)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text('• $p', style: AppTextStyles.bodyMedium),
                  ),
              const SizedBox(height: AppSpacing.lg),
              Text('Curriculum', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              if (modules.isEmpty)
                Text('No modules yet', style: AppTextStyles.bodySmall)
              else
                for (final module in modules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${module.order}. ${module.title}',
                          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (module.description != null)
                          Text(module.description!, style: AppTextStyles.bodySmall),
                      ],
                    ),
                  ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Edit',
                      icon: Icons.edit_outlined,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onEdit(training);
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: PrimaryButton(
                      label: training.isPublished ? 'Close' : 'Reopen',
                      icon: training.isPublished ? Icons.lock_outline : Icons.lock_open_outlined,
                      isLoading: _isToggling,
                      onPressed: () => _toggleOpen(summary),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CloseProgramDialog extends StatelessWidget {
  const _CloseProgramDialog({required this.summary});

  final ProgramSummary summary;

  @override
  Widget build(BuildContext context) {
    final n = summary.liveCohortCount;
    return AlertDialog(
      title: Text('Close ${summary.training.title}?'),
      content: Text(
        'This programme has ${_plural(n, 'active or upcoming cohort')}. '
        '${n == 1 ? 'It is' : 'They are'} not affected — cohorts keep running '
        'and their students stay enrolled.\n\n'
        'Closing only hides the programme from the public catalogue, so no '
        'new applications come in. You can reopen it at any time.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Close programme'),
        ),
      ],
    );
  }
}

/// One editable curriculum module inside [_ProgramEditorSheet]. Holds its own
/// controllers so adding/removing/reordering rows doesn't fight the form.
class _ModuleDraft {
  _ModuleDraft({String title = '', String description = '', this.originalOrder})
      : titleController = TextEditingController(text: title),
        descriptionController = TextEditingController(text: description);

  final TextEditingController titleController;
  final TextEditingController descriptionController;

  /// The module's `order` when the form opened, or null for a new module.
  final int? originalOrder;

  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
  }
}

const String _otherCategory = '__other__';

/// Create-or-edit form for a programme. When [training] is null it creates a
/// new programme under a Firestore auto-id; otherwise it edits that training
/// in place, preserving its id, creation date, image and published state
/// (Close/Reopen lives on the details sheet, behind its confirmation).
class _ProgramEditorSheet extends ConsumerStatefulWidget {
  const _ProgramEditorSheet({this.training});

  final TrainingModel? training;

  @override
  ConsumerState<_ProgramEditorSheet> createState() => _ProgramEditorSheetState();
}

class _ProgramEditorSheetState extends ConsumerState<_ProgramEditorSheet> {
  final _formKey = GlobalKey<FormState>();

  late final _titleController = TextEditingController(text: widget.training?.title ?? '');
  late final _otherCategoryController = TextEditingController();
  late final _durationController = TextEditingController(
    text: (widget.training?.durationWeeks ?? 0) == 0 ? '' : '${widget.training!.durationWeeks}',
  );
  late final _descriptionController =
      TextEditingController(text: widget.training?.description ?? '');
  late final _prerequisitesController = TextEditingController(
    text: widget.training?.prerequisites.join('\n') ?? '',
  );

  late String? _category = widget.training?.category;
  bool _publishImmediately = true;

  late final List<_ModuleDraft> _modules = [
    for (final module in List<TrainingModuleItem>.of(widget.training?.curriculum ?? const [])
      ..sort((a, b) => a.order.compareTo(b.order)))
      _ModuleDraft(
        title: module.title,
        description: module.description ?? '',
        originalOrder: module.order,
      ),
  ];

  bool _isSaving = false;
  String? _errorMessage;

  bool get _isNew => widget.training == null;

  /// True when an existing module now sits at a different position. Materials
  /// and attendance are keyed on module `order`, so this re-links them.
  bool get _existingModulesMoved {
    for (var i = 0; i < _modules.length; i++) {
      final original = _modules[i].originalOrder;
      if (original != null && original != i + 1) return true;
    }
    return false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _otherCategoryController.dispose();
    _durationController.dispose();
    _descriptionController.dispose();
    _prerequisitesController.dispose();
    for (final module in _modules) {
      module.dispose();
    }
    super.dispose();
  }

  void _moveModule(int from, int to) {
    setState(() => _modules.insert(to, _modules.removeAt(from)));
  }

  Future<void> _save() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final category = _category == _otherCategory
          ? _otherCategoryController.text.trim()
          : _category!;
      final repository = ref.read(trainingRepositoryProvider);
      final existing = widget.training;
      final training = TrainingModel(
        id: existing?.id ?? repository.newId(),
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: category,
        durationWeeks: int.parse(_durationController.text.trim()),
        prerequisites: parsePrerequisites(_prerequisitesController.text),
        curriculum: buildCurriculum([
          for (final m in _modules)
            (title: m.titleController.text, description: m.descriptionController.text),
        ]),
        imageUrl: existing?.imageUrl,
        isPublished: existing?.isPublished ?? _publishImmediately,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      if (existing == null) {
        await repository.create(training.id, training);
      } else {
        await repository.update(training.id, training.toFirestore());
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text(_isNew ? '${training.title} created.' : 'Changes saved.')),
      );
    } catch (_) {
      // Keep everything the admin typed; only surface the error.
      if (mounted) {
        setState(() => _errorMessage = "Couldn't save this programme. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTrainings = ref.watch(allTrainingsForStaffProvider).valueOrNull ?? const [];
    final categories = <String>{
      for (final t in allTrainings)
        if (t.category != null && t.category!.trim().isNotEmpty) t.category!.trim(),
      if (_category != null && _category != _otherCategory) _category!,
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_isNew ? 'New Programme' : 'Edit Programme', style: AppTextStyles.titleLarge),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _titleController,
                    maxLength: _titleMaxLength,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (v) {
                      final required = Validators.required(v, fieldName: 'Title');
                      if (required != null) return required;
                      if (v!.trim().length > _titleMaxLength) {
                        return 'Title must be $_titleMaxLength characters or fewer';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    key: const ValueKey('category'),
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in categories) DropdownMenuItem(value: c, child: Text(c)),
                      const DropdownMenuItem(value: _otherCategory, child: Text('Other…')),
                    ],
                    onChanged: (value) => setState(() => _category = value),
                    validator: (v) => v == null ? 'Category is required' : null,
                  ),
                  if (_category == _otherCategory) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _otherCategoryController,
                      decoration: const InputDecoration(labelText: 'New category'),
                      validator: (v) => Validators.required(v, fieldName: 'Category'),
                    ),
                  ],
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
                    maxLines: 4,
                    maxLength: _descriptionMaxLength,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      alignLabelWithHint: true,
                    ),
                    validator: (v) {
                      final required = Validators.required(v, fieldName: 'Description');
                      if (required != null) return required;
                      if (v!.trim().length > _descriptionMaxLength) {
                        return 'Description must be $_descriptionMaxLength characters or fewer';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _prerequisitesController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Prerequisites (optional)',
                      helperText: 'One per line, or separated by commas',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Curriculum', style: AppTextStyles.titleMedium),
                      TextButton.icon(
                        onPressed: () => setState(() => _modules.add(_ModuleDraft())),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add module'),
                      ),
                    ],
                  ),
                  if (_modules.isEmpty)
                    Text('No modules yet.', style: AppTextStyles.bodySmall),
                  for (var i = 0; i < _modules.length; i++) ...[
                    _ModuleEditor(
                      key: ObjectKey(_modules[i]),
                      index: i,
                      draft: _modules[i],
                      onMoveUp: i == 0 ? null : () => _moveModule(i, i - 1),
                      onMoveDown: i == _modules.length - 1 ? null : () => _moveModule(i, i + 1),
                      onRemove: () => setState(() => _modules.removeAt(i).dispose()),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (!_isNew && _existingModulesMoved)
                    Text(
                      'Heads-up: materials and attendance are linked to module '
                      'numbers, so moving existing modules re-links them to the '
                      'new positions.',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.warning),
                    ),
                  if (_isNew) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Publish immediately', style: AppTextStyles.bodyMedium),
                      subtitle: Text(
                        'Visible in the public catalogue and open for applications.',
                        style: AppTextStyles.bodySmall,
                      ),
                      value: _publishImmediately,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) => setState(() => _publishImmediately = value),
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _errorMessage!,
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: _isNew ? 'Create programme' : 'Save changes',
                    isLoading: _isSaving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModuleEditor extends StatelessWidget {
  const _ModuleEditor({
    super.key,
    required this.index,
    required this.draft,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final int index;
  final _ModuleDraft draft;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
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
            children: [
              Expanded(
                child: Text(
                  'Module ${index + 1}',
                  style: AppTextStyles.label.copyWith(color: AppColors.textSecondary),
                ),
              ),
              IconButton(
                onPressed: onMoveUp,
                icon: const Icon(Icons.arrow_upward, size: 18),
                tooltip: 'Move up',
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: onMoveDown,
                icon: const Icon(Icons.arrow_downward, size: 18),
                tooltip: 'Move down',
                visualDensity: VisualDensity.compact,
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
            validator: (v) => Validators.required(v, fieldName: 'Module title'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: draft.descriptionController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Short description (optional)'),
          ),
        ],
      ),
    );
  }
}
