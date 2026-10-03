import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/material_model.dart';
import '../../../data/models/trainer_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';

/// Upload flow for training materials (slides, documents, links) shared
/// with a cohort's students. Materials are keyed by `trainingId`, not
/// `cohortId` — this screen is reached with a cohort id from the route, so
/// `cohort.trainingId` is resolved first and used for every query/write.
///
/// No real file storage is wired up yet (the app runs on the mock backend;
/// `StorageService` exists but throws until a real Firebase project is
/// configured — see its own doc comment). The add-material form is a manual
/// title/type/link entry instead of a real file picker + upload, same
/// principle as Attendance Marking not needing one.
class MaterialsUploadScreen extends ConsumerStatefulWidget {
  const MaterialsUploadScreen({super.key, required this.cohortId});

  final String cohortId;

  @override
  ConsumerState<MaterialsUploadScreen> createState() => _MaterialsUploadScreenState();
}

class _MaterialsUploadScreenState extends ConsumerState<MaterialsUploadScreen> {
  // Refreshed every build via `ref.watch` below — see Attendance Marking's
  // identical comment on why a bare `ref.read` in an event handler isn't
  // safe here (it can still be loading if nothing else has watched it yet).
  TrainerModel? _currentTrainer;

  Future<void> _openAddForm(String trainingId, List<TrainingModuleItem> curriculum) async {
    final trainer = _currentTrainer;
    if (trainer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't determine who's signed in. Please try again.")),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (sheetContext) => _AddMaterialSheet(trainingId: trainingId, trainerId: trainer.id, curriculum: curriculum),
    );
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
        title: cohortAsync.valueOrNull != null
            ? _UploadTitle(trainingId: cohortAsync.valueOrNull!.trainingId)
            : const Text('Materials'),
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
            return _TrainingSection(trainingId: cohort.trainingId, onAddMaterial: _openAddForm);
          },
          loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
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

class _UploadTitle extends ConsumerWidget {
  const _UploadTitle({required this.trainingId});

  final String trainingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final training = ref.watch(trainingByIdProvider(trainingId)).valueOrNull;
    final title = training == null ? 'Materials' : 'Materials — ${training.title}';
    return Text(title, style: AppTextStyles.titleLarge, overflow: TextOverflow.ellipsis);
  }
}

class _TrainingSection extends ConsumerWidget {
  const _TrainingSection({required this.trainingId, required this.onAddMaterial});

  final String trainingId;
  final void Function(String trainingId, List<TrainingModuleItem> curriculum) onAddMaterial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainingAsync = ref.watch(trainingByIdProvider(trainingId));

    return trainingAsync.when(
      data: (training) {
        if (training == null) {
          return const EmptyState(
            icon: Icons.error_outline,
            title: 'Training not found',
            message: 'This training may no longer be available.',
          );
        }
        return _MaterialsSection(
          training: training,
          onAddMaterial: () => onAddMaterial(trainingId, training.curriculum),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      error: (error, stackTrace) => const EmptyState(
        icon: Icons.error_outline,
        title: 'Something went wrong',
        message: 'Could not load this training. Please try again later.',
      ),
    );
  }
}

class _MaterialsSection extends ConsumerWidget {
  const _MaterialsSection({required this.training, required this.onAddMaterial});

  final TrainingModel training;
  final VoidCallback onAddMaterial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final materialsAsync = ref.watch(materialsByTrainingProvider(training.id));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
          child: PrimaryButton(label: 'Add Material', icon: Icons.add, onPressed: onAddMaterial),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: materialsAsync.when(
            data: (materials) {
              if (materials.isEmpty) {
                return const EmptyState(
                  icon: Icons.folder_open_outlined,
                  title: 'No materials uploaded yet',
                  message: 'Materials you add will show up here, grouped by module.',
                );
              }
              return _MaterialsList(training: training, materials: materials);
            },
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
            error: (error, stackTrace) => const EmptyState(
              icon: Icons.error_outline,
              title: 'Something went wrong',
              message: 'Could not load materials. Please try again later.',
            ),
          ),
        ),
      ],
    );
  }
}

/// Groups materials by module the same way Screen 12 (Student Materials)
/// does — ascending `moduleOrder`, headed by the module's real title where
/// one still exists in the curriculum.
class _MaterialsList extends StatelessWidget {
  const _MaterialsList({required this.training, required this.materials});

  final TrainingModel training;
  final List<MaterialModel> materials;

  @override
  Widget build(BuildContext context) {
    final byModule = <int, List<MaterialModel>>{};
    for (final material in materials) {
      byModule.putIfAbsent(material.moduleOrder, () => []).add(material);
    }
    final moduleOrders = byModule.keys.toList()..sort();

    String moduleTitle(int order) {
      for (final module in training.curriculum) {
        if (module.order == order) return module.title;
      }
      return 'Module $order';
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
      children: [
        for (final order in moduleOrders) ...[
          Text(moduleTitle(order), style: AppTextStyles.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final material in (byModule[order]!..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt))))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _MaterialRow(material: material),
            ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _MaterialRow extends ConsumerWidget {
  const _MaterialRow({required this.material});

  final MaterialModel material;

  static IconData _iconFor(MaterialFileType type) {
    switch (type) {
      case MaterialFileType.pdf:
        return Icons.picture_as_pdf_outlined;
      case MaterialFileType.video:
        return Icons.play_circle_outline;
      case MaterialFileType.link:
        return Icons.link;
      case MaterialFileType.doc:
        return Icons.description_outlined;
      case MaterialFileType.other:
        return Icons.insert_drive_file_outlined;
    }
  }

  static String _labelFor(MaterialFileType type) {
    switch (type) {
      case MaterialFileType.pdf:
        return 'PDF';
      case MaterialFileType.video:
        return 'Video';
      case MaterialFileType.link:
        return 'Link';
      case MaterialFileType.doc:
        return 'Document';
      case MaterialFileType.other:
        return 'File';
    }
  }

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(material.fileUrl);
    var opened = false;
    if (uri != null && uri.hasScheme) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't open this resource.")));
    }
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this material?'),
        content: Text('Students will no longer see "${material.title}".'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirmDelete(context);
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(materialRepositoryProvider).delete(material.id);
      messenger.showSnackBar(const SnackBar(content: Text('Material deleted.')));
    } catch (error) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't delete this material. Please try again.")));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      onTap: () => _open(context),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            alignment: Alignment.center,
            child: Icon(_iconFor(material.fileType), color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  material.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${_labelFor(material.fileType)} · ${DateFormat.yMMMd().format(material.uploadedAt)}',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
    );
  }
}

class _AddMaterialSheet extends ConsumerStatefulWidget {
  const _AddMaterialSheet({required this.trainingId, required this.trainerId, required this.curriculum});

  final String trainingId;
  final String trainerId;
  final List<TrainingModuleItem> curriculum;

  @override
  ConsumerState<_AddMaterialSheet> createState() => _AddMaterialSheetState();
}

class _AddMaterialSheetState extends ConsumerState<_AddMaterialSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _fileUrlController = TextEditingController();
  MaterialFileType _fileType = MaterialFileType.link;
  int? _selectedModuleOrder;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _fileUrlController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await ref.read(materialRepositoryProvider).add(
            MaterialModel(
              id: '', // ignored on write — Firestore assigns the real id.
              trainingId: widget.trainingId,
              moduleOrder: _selectedModuleOrder!, // non-null: the Form validated it.
              title: _titleController.text.trim(),
              fileType: _fileType,
              fileUrl: _fileUrlController.text.trim(),
              uploadedByTrainerId: widget.trainerId,
              uploadedAt: DateTime.now(),
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Material added.')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = "Couldn't add this material. Please try again.");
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
                  Text('Add Material', style: AppTextStyles.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (value) => Validators.required(value, fieldName: 'Title'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<MaterialFileType>(
                    initialValue: _fileType,
                    decoration: const InputDecoration(labelText: 'File type'),
                    items: MaterialFileType.values
                        .map((type) => DropdownMenuItem(value: type, child: Text(_MaterialRow._labelFor(type))))
                        .toList(),
                    onChanged: (type) => setState(() => _fileType = type ?? _fileType),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _fileUrlController,
                    decoration: const InputDecoration(labelText: 'Link (Google Drive, YouTube, etc.)'),
                    keyboardType: TextInputType.url,
                    // TODO: replace manual fileUrl entry with a real file
                    // picker + upload once Firebase Storage is connected —
                    // StorageService (lib/data/services/storage_service.dart)
                    // exists but throws until a real project is configured,
                    // and the mock backend has no storage equivalent to fall
                    // back to the way FirestoreService/FirebaseAuthService do.
                    validator: (value) => Validators.required(value, fieldName: 'Link'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedModuleOrder,
                    decoration: const InputDecoration(labelText: 'Module'),
                    items: (List<TrainingModuleItem>.of(widget.curriculum)..sort((a, b) => a.order.compareTo(b.order)))
                        .map((m) => DropdownMenuItem<int?>(value: m.order, child: Text(m.title)))
                        .toList(),
                    onChanged: (order) => setState(() => _selectedModuleOrder = order),
                    validator: (value) => value == null ? 'Select a module' : null,
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(_errorMessage!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(label: 'Add Material', isLoading: _isSaving, onPressed: _save),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
