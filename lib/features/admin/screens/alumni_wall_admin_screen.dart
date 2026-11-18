import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/student_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/secondary_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../alumni_wall.dart';

/// Admin moderation of the alumni wall (Screen 30): every alumnus as a card,
/// with their wall state.
///
/// Consent comes first: an alumnus is on the public wall only when they opted
/// in (`showOnAlumniWall`, set from their own Profile) and no admin hid them
/// (`wallHiddenByAdmin`). The admin can Hide / Restore and correct typos in
/// the testimonial and employer, but can never opt someone in — see
/// [AlumniWallModeration].
class AlumniWallAdminScreen extends ConsumerStatefulWidget {
  const AlumniWallAdminScreen({super.key});

  @override
  ConsumerState<AlumniWallAdminScreen> createState() => _AlumniWallAdminScreenState();
}

class _AlumniWallAdminScreenState extends ConsumerState<AlumniWallAdminScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  AlumniWallFilter _filter = AlumniWallFilter.all;
  String? _trackId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filter = AlumniWallFilter.all;
      _trackId = null;
    });
  }

  void _openDetail(String studentId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
      builder: (_) => _AlumnusSheet(studentId: studentId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(alumniWallEntriesProvider);
    final trainings = ref.watch(allTrainingsForStaffProvider).valueOrNull ?? const <TrainingModel>[];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Alumni Wall', style: AppTextStyles.titleLarge),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                style: AppTextStyles.bodyMedium,
                decoration: const InputDecoration(hintText: 'Search by name…', prefixIcon: Icon(Icons.search)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  for (final (label, value) in const [
                    ('All', AlumniWallFilter.all),
                    ('Visible', AlumniWallFilter.visible),
                    ('Hidden by admin', AlumniWallFilter.hiddenByAdmin),
                    ('Not on wall (no consent)', AlumniWallFilter.notOnWall),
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
            Expanded(
              child: entriesAsync.when(
                data: (entries) {
                  if (entries.isEmpty) {
                    return const EmptyState(
                      icon: Icons.diversity_3_outlined,
                      title: 'No alumni yet',
                      message: 'Graduates will show up here once they become alumni.',
                    );
                  }
                  final trackIds = {for (final e in entries) if (e.trackId != null) e.trackId!};
                  final trackOptions = trainings.where((t) => trackIds.contains(t.id)).toList()
                    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
                  final filtered = filterAlumniWallEntries(
                    entries,
                    query: _query,
                    filter: _filter,
                    trackId: _trackId,
                  );
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${entries.length} alumni · '
                                '${entries.where((e) => e.state == AlumniWallState.visible).length} visible',
                                style: AppTextStyles.bodySmall,
                              ),
                            ),
                            DropdownButton<String?>(
                              key: const ValueKey('track-filter'),
                              value: _trackId,
                              underline: const SizedBox.shrink(),
                              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary),
                              items: [
                                const DropdownMenuItem<String?>(value: null, child: Text('All tracks')),
                                for (final t in trackOptions)
                                  DropdownMenuItem<String?>(value: t.id, child: Text(t.title)),
                                if (_trackId != null && !trackOptions.any((t) => t.id == _trackId))
                                  DropdownMenuItem<String?>(value: _trackId, child: const Text('Unknown track')),
                              ],
                              onChanged: (id) => setState(() => _trackId = id),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: filtered.isEmpty
                            ? EmptyState(
                                icon: Icons.search_off,
                                title: 'No matching alumni',
                                message: 'No alumni match your search and filters.',
                                actionLabel: 'Clear filters',
                                onAction: _clearFilters,
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  AppSpacing.xs,
                                  AppSpacing.lg,
                                  AppSpacing.xxl,
                                ),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: AppSpacing.sm,
                                  crossAxisSpacing: AppSpacing.sm,
                                  mainAxisExtent: 268,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, i) => _AlumnusCard(
                                  entry: filtered[i],
                                  onTap: () => _openDetail(filtered[i].student.id),
                                ),
                              ),
                      ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
                error: (error, stackTrace) => const EmptyState(
                  icon: Icons.error_outline,
                  title: 'Something went wrong',
                  message: 'Could not load the alumni wall. Please try again later.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

StatusBadge _stateBadge(AlumniWallState state) {
  return switch (state) {
    AlumniWallState.visible => const StatusBadge(status: AppStatus.success, label: 'Visible'),
    AlumniWallState.hiddenByAdmin => const StatusBadge(status: AppStatus.pending, label: 'Hidden'),
    AlumniWallState.notOnWall => const StatusBadge(status: AppStatus.neutral, label: 'Not on wall'),
  };
}

/// "Afriland First Bank" / "Not currently employed" / null when unknown.
/// The model has no job-title field; the employer is the current job.
String? _jobLine(StudentModel s) {
  if (s.isEmployed == true) {
    return (s.employer != null && s.employer!.isNotEmpty) ? s.employer! : 'Employed';
  }
  if (s.isEmployed == false) return 'Not currently employed';
  return null;
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.student, required this.radius});

  final StudentModel student;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = student.profilePhotoUrl;
    final hasPhoto = url != null && url.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primarySoft,
      backgroundImage: hasPhoto ? NetworkImage(url) : null,
      onBackgroundImageError: hasPhoto ? (_, _) {} : null,
      child: hasPhoto ? null : Icon(Icons.person, size: radius, color: AppColors.primary),
    );
  }
}

/// The track title, resolved by id, with a "+N more" hint.
class _TrackText extends ConsumerWidget {
  const _TrackText({required this.entry, this.style, this.maxLines = 1});

  final AlumniWallEntry entry;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = entry.trackId;
    final title = id == null
        ? 'No track on record'
        : ref.watch(trainingByIdProvider(id)).valueOrNull?.title ?? '…';
    final more = entry.moreTracks > 0 ? ' +${entry.moreTracks} more' : '';
    return Text('$title$more', style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis);
  }
}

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

// ---------------------------------------------------------------------------
// Card
// ---------------------------------------------------------------------------

class _AlumnusCard extends StatelessWidget {
  const _AlumnusCard({required this.entry, required this.onTap});

  final AlumniWallEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = entry.student;
    final job = _jobLine(s);
    final testimonial = s.testimonial;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(student: s, radius: 20),
              const SizedBox(width: AppSpacing.xs),
              // Half-width cards at ~360px are narrow: let the badge scale
              // down rather than overflow.
              Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: FittedBox(fit: BoxFit.scaleDown, child: _stateBadge(entry.state)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            s.name,
            style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          _TrackText(entry: entry, style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary)),
          if (job != null)
            Text(job, style: AppTextStyles.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: Text(
              testimonial == null || testimonial.isEmpty ? 'No testimonial' : '“$testimonial”',
              style: AppTextStyles.bodySmall.copyWith(
                fontStyle: FontStyle.italic,
                color: testimonial == null || testimonial.isEmpty ? AppColors.textSecondary : null,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Detail sheet (view / edit / hide / restore)
// ---------------------------------------------------------------------------

class _AlumnusSheet extends ConsumerStatefulWidget {
  const _AlumnusSheet({required this.studentId});

  final String studentId;

  @override
  ConsumerState<_AlumnusSheet> createState() => _AlumnusSheetState();
}

class _AlumnusSheetState extends ConsumerState<_AlumnusSheet> {
  bool _editing = false;
  bool _busy = false;
  String? _error;
  final _testimonialController = TextEditingController();
  final _employerController = TextEditingController();

  @override
  void dispose() {
    _testimonialController.dispose();
    _employerController.dispose();
    super.dispose();
  }

  void _startEdit(StudentModel s) {
    _testimonialController.text = s.testimonial ?? '';
    _employerController.text = s.employer ?? '';
    setState(() {
      _editing = true;
      _error = null;
    });
  }

  Future<void> _run(Future<void> Function() action, String success, String failure) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() => _editing = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(success)));
    } catch (_) {
      // Keep the sheet (and any typed edits) open; just show why.
      if (mounted) setState(() => _error = failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hide(StudentModel s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hide ${s.name}?'),
        content: const Text(
          'They will no longer appear on the public alumni wall. Their own '
          'choice to be shown is kept, and you can restore them at any time.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Hide')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => ref.read(alumniWallModerationProvider).hide(s.id),
      '${s.name} is hidden from the alumni wall.',
      "Couldn't hide this alumnus. Please try again.",
    );
  }

  Future<void> _restore(StudentModel s) => _run(
        () => ref.read(alumniWallModerationProvider).restore(s.id),
        '${s.name} is back on the alumni wall.',
        "Couldn't restore this alumnus. Please try again.",
      );

  Future<void> _save(StudentModel s) => _run(
        () => ref.read(alumniWallModerationProvider).editDisplayFields(
              s.id,
              testimonial: _testimonialController.text,
              employer: s.isEmployed == true ? _employerController.text : null,
              adminUid: _adminUid,
            ),
        'Changes saved.',
        "Couldn't save your changes. Please try again.",
      );

  String? _adminUid;

  @override
  Widget build(BuildContext context) {
    // Watched (not just read at save time) so the signed-in admin's uid is
    // loaded by the time they save an edit, for the audit stamp.
    _adminUid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
    final entries = ref.watch(alumniWallEntriesProvider).valueOrNull ?? const <AlumniWallEntry>[];
    final entry = entries.where((e) => e.student.id == widget.studentId).firstOrNull;
    if (entry == null) {
      return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: AppColors.primary)));
    }
    final s = entry.student;
    final state = entry.state;
    final consented = state != AlumniWallState.notOnWall;
    final job = _jobLine(s);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _Avatar(student: s, radius: 28),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: AppTextStyles.titleLarge),
                          _TrackText(
                            entry: entry,
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary),
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                    _stateBadge(state),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (_editing) ...[
                  TextField(
                    controller: _testimonialController,
                    maxLength: testimonialMaxLength,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(labelText: 'Testimonial', alignLabelWithHint: true),
                  ),
                  if (s.isEmployed == true) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _employerController,
                      decoration: const InputDecoration(labelText: 'Employer'),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Only typo fixes here. Name, track and status are managed elsewhere.',
                    style: AppTextStyles.bodySmall,
                  ),
                ] else ...[
                  if (job != null) ...[
                    Text('Current job', style: AppTextStyles.bodySmall),
                    Text(job, style: AppTextStyles.bodyMedium),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  Text('Testimonial', style: AppTextStyles.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    s.testimonial == null || s.testimonial!.isEmpty ? 'No testimonial yet.' : '“${s.testimonial}”',
                    style: AppTextStyles.bodyMedium.copyWith(fontStyle: FontStyle.italic),
                  ),
                  if (s.wallEditedByAdminAt != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Last corrected by an admin on ${DateFormat.yMMMd().format(s.wallEditedByAdminAt!)}',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ],
                if (!consented) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '${s.name} hasn\'t opted in to the alumni wall. Only they can '
                    'change that, from their own profile.',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_error!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
                ],
                const SizedBox(height: AppSpacing.lg),
                if (_editing)
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: 'Cancel',
                          onPressed: _busy ? null : () => setState(() => _editing = false),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: PrimaryButton(label: 'Save', isLoading: _busy, onPressed: () => _save(s)),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: 'Edit',
                          onPressed: consented && !_busy ? () => _startEdit(s) : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: PrimaryButton(
                          label: state == AlumniWallState.hiddenByAdmin ? 'Restore' : 'Hide',
                          isLoading: _busy,
                          onPressed: !consented
                              ? null
                              : state == AlumniWallState.hiddenByAdmin
                                  ? () => _restore(s)
                                  : () => _hide(s),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
