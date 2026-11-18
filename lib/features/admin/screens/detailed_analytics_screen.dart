import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/file_export.dart';
import '../../../data/models/trainer_model.dart';
import '../../../data/models/training_model.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/student_provider.dart';
import '../../../providers/trainer_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../analytics_calculator.dart';
import '../widgets/success_rate_charts.dart';

/// Same caption as Analytics Home's Completion Rate card (Screen 26) — the
/// figures are computed by the same functions, so they must read the same.
const completionRateCaption = 'Passed ÷ evaluated, completed cohorts only';

/// Super Admin drill-down (Screen 29): Screen 26's success-rate figures,
/// filterable by year, theme (training) and trainer, with a per-cohort
/// breakdown and a CSV export of it.
///
/// Every number comes from `analytics_calculator.dart` with an
/// [AnalyticsFilter]; with no filter set they equal Screen 26's exactly.
/// Each section watches its own provider, so one failing source never blanks
/// the others, and the filters stay usable while data reloads.
class DetailedAnalyticsScreen extends ConsumerStatefulWidget {
  const DetailedAnalyticsScreen({super.key});

  @override
  ConsumerState<DetailedAnalyticsScreen> createState() => _DetailedAnalyticsScreenState();
}

class _DetailedAnalyticsScreenState extends ConsumerState<DetailedAnalyticsScreen> {
  AnalyticsFilter _filter = AnalyticsFilter.none;
  bool _exporting = false;

  void _setFilter({int? year, String? trainingId, String? trainerId}) {
    setState(() {
      _filter = AnalyticsFilter(year: year, trainingId: trainingId, trainerId: trainerId);
    });
  }

  void _reset() => setState(() => _filter = AnalyticsFilter.none);

  Future<void> _export(BuildContext buttonContext, List<CohortBreakdownRow> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      await exportTextFile(
        fileName: 'tnet-analytics-$stamp.csv',
        content: breakdownCsv(rows),
        mimeType: 'text/csv',
        subject: 'TNET TRACK completion summary',
        origin: buttonContext,
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't export the summary. Please try again.")),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kpisAsync = ref.watch(filteredAnalyticsKpisProvider(_filter));
    final rows = ref.watch(cohortBreakdownProvider(_filter)).valueOrNull;
    final noMatch = kpisAsync.valueOrNull?.hasData == false;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Detailed Analytics', style: AppTextStyles.titleLarge),
        actions: [
          Builder(
            builder: (buttonContext) => IconButton(
              tooltip: 'Export summary',
              icon: _exporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.ios_share, color: AppColors.textPrimary),
              onPressed: rows == null || rows.isEmpty || _exporting
                  ? null
                  : () => _export(buttonContext, rows),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
          children: [
            _FiltersCard(filter: _filter, onChanged: _setFilter, onReset: _reset),
            const SizedBox(height: AppSpacing.md),
            if (noMatch)
              EmptyState(
                icon: Icons.filter_alt_off_outlined,
                title: 'No completed cohorts match these filters',
                message: 'Try another year, theme or trainer.',
                actionLabel: 'Reset filters',
                onAction: _reset,
              )
            else ...[
              _KpiSection(kpisAsync: kpisAsync),
              const SizedBox(height: AppSpacing.md),
              _ChartSection(filter: _filter),
              const SizedBox(height: AppSpacing.md),
              _BreakdownSection(filter: _filter),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filters
// ---------------------------------------------------------------------------

class _FiltersCard extends ConsumerWidget {
  const _FiltersCard({required this.filter, required this.onChanged, required this.onReset});

  final AnalyticsFilter filter;
  final void Function({int? year, String? trainingId, String? trainerId}) onChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Options come from data. `valueOrNull` keeps the last loaded options
    // while a stream reloads, so the filters stay usable throughout.
    final years = completedCohortYears(ref.watch(allCohortsProvider).valueOrNull ?? const []);
    final trainings = List<TrainingModel>.of(
      ref.watch(allTrainingsForStaffProvider).valueOrNull ?? const [],
    )..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    final trainers = List<TrainerModel>.of(ref.watch(allTrainersProvider).valueOrNull ?? const [])
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Filters', style: AppTextStyles.titleMedium)),
              TextButton.icon(
                onPressed: filter.isNone ? null : onReset,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Reset filters'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _FilterDropdown<int>(
            fieldKey: 'filter-year',
            label: 'Year',
            value: filter.year,
            options: [for (final y in years) (value: y, label: '$y')],
            onChanged: (y) => onChanged(year: y, trainingId: filter.trainingId, trainerId: filter.trainerId),
          ),
          const SizedBox(height: AppSpacing.sm),
          _FilterDropdown<String>(
            fieldKey: 'filter-theme',
            label: 'Theme',
            value: filter.trainingId,
            options: [for (final t in trainings) (value: t.id, label: t.title)],
            onChanged: (id) => onChanged(year: filter.year, trainingId: id, trainerId: filter.trainerId),
          ),
          const SizedBox(height: AppSpacing.sm),
          _FilterDropdown<String>(
            fieldKey: 'filter-trainer',
            label: 'Trainer',
            value: filter.trainerId,
            options: [for (final t in trainers) (value: t.id, label: t.name)],
            onChanged: (id) => onChanged(year: filter.year, trainingId: filter.trainingId, trainerId: id),
          ),
          if (filter.trainerId != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Cohorts with several trainers count fully for each of them.',
              style: AppTextStyles.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// A dropdown whose `null` value means "All".
class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String fieldKey;
  final String label;
  final T? value;
  final List<({T value, String label})> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = [
      DropdownMenuItem<T?>(value: null, child: Text('All', style: AppTextStyles.bodyMedium)),
      for (final o in options)
        DropdownMenuItem<T?>(
          value: o.value,
          child: Text(o.label, style: AppTextStyles.bodyMedium, overflow: TextOverflow.ellipsis),
        ),
      // Keep a selection valid even if its option vanished mid-reload.
      if (value != null && !options.any((o) => o.value == value))
        DropdownMenuItem<T?>(value: value, child: Text('$value', style: AppTextStyles.bodyMedium)),
    ];
    return DropdownButtonFormField<T?>(
      // Keyed on the value so "Reset filters" (an external change) rebuilds
      // the field with the new selection.
      key: ValueKey('$fieldKey-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: items,
      onChanged: onChanged,
    );
  }
}

// ---------------------------------------------------------------------------
// KPI row
// ---------------------------------------------------------------------------

class _KpiSection extends StatelessWidget {
  const _KpiSection({required this.kpisAsync});

  final AsyncValue<AnalyticsKpis> kpisAsync;

  @override
  Widget build(BuildContext context) {
    if (kpisAsync.hasError && !kpisAsync.hasValue) {
      return const _SectionError(message: "Couldn't load the key figures. Please try again later.");
    }
    final kpis = kpisAsync.valueOrNull;
    String show(String Function(AnalyticsKpis k) pick) => kpis == null ? '…' : pick(kpis);

    final tiles = [
      ('Students evaluated', show((k) => '${k.tally.evaluated}')),
      ('Students passed', show((k) => '${k.tally.passed}')),
      ('Completion rate', show((k) => formatRate(k.tally.rate))),
      ('Cohorts included', show((k) => '${k.cohortCount}')),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - AppSpacing.sm) / 2;
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (label, value) in tiles)
                  SizedBox(width: width, child: _KpiTile(label: label, value: value)),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(completionRateCaption, style: AppTextStyles.bodySmall),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTextStyles.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Text(value, key: ValueKey('kpi-$label'), style: AppTextStyles.headlineMedium),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chart
// ---------------------------------------------------------------------------

/// Chart rule (kept deliberately simple):
/// - a **Year** filter is set → compare **themes within that year** (one bar
///   per training, still narrowed by any theme/trainer filter);
/// - otherwise → success rate **per year** (for the selected theme and/or
///   trainer, if any). One year in range draws a single labelled bar.
class _ChartSection extends ConsumerWidget {
  const _ChartSection({required this.filter});

  final AnalyticsFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainings = ref.watch(allTrainingsForStaffProvider).valueOrNull ?? const <TrainingModel>[];
    final titleById = {for (final t in trainings) t.id: t.title};

    if (filter.year != null) {
      final async = ref.watch(filteredTallyByTrainingProvider(filter));
      return _chartCard(
        title: 'Success rate by theme, ${filter.year}',
        async: async,
        build: (byTraining) {
          final entries = byTraining.entries.toList()
            ..sort((a, b) => (titleById[a.key] ?? '').compareTo(titleById[b.key] ?? ''));
          final named = [
            for (final e in entries) (title: titleById[e.key] ?? 'Unknown track', tally: e.value),
          ];
          return (
            chart: SuccessRateBarChart(
              bars: [for (final n in named) (label: _initials(n.title), tally: n.tally)],
            ),
            rows: [for (final n in named) (label: '${_initials(n.title)} · ${n.title}', tally: n.tally)],
          );
        },
      );
    }

    final async = ref.watch(filteredTallyByYearProvider(filter));
    final themeTitle = filter.trainingId == null ? null : titleById[filter.trainingId];
    return _chartCard(
      title: themeTitle == null ? 'Success rate by year' : 'Success rate by year — $themeTitle',
      async: async,
      build: (byYear) {
        final years = byYear.keys.toList()..sort();
        return (
          chart: SuccessRateByYearChart(byYear: byYear),
          rows: [for (final y in years) (label: '$y', tally: byYear[y]!)],
        );
      },
    );
  }

  Widget _chartCard<T extends Map<Object, CompletionTally>>({
    required String title,
    required AsyncValue<T> async,
    required ({Widget chart, List<({String label, CompletionTally tally})> rows}) Function(T data) build,
  }) {
    if (async.hasError && !async.hasValue) {
      return const _SectionError(message: "Couldn't load the chart. Please try again later.");
    }
    final data = async.valueOrNull;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.titleMedium),
          const SizedBox(height: AppSpacing.md),
          if (data == null)
            const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (data.isEmpty)
            Text('No completed cohorts match these filters.', style: AppTextStyles.bodySmall)
          else
            ...() {
              final built = build(data);
              return [
                SizedBox(height: 180, child: built.chart),
                const SizedBox(height: AppSpacing.sm),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.sm),
                // Text fallback: the same numbers the chart plots; a zero
                // denominator reads "—" instead of being dropped.
                for (final r in built.rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(r.label, style: AppTextStyles.bodySmall, overflow: TextOverflow.ellipsis),
                        ),
                        Text(
                          formatRate(r.tally.rate),
                          style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ];
            }(),
        ],
      ),
    );
  }
}

String _initials(String title) {
  final words = title.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  return words.take(3).map((w) => w[0].toUpperCase()).join();
}

// ---------------------------------------------------------------------------
// Breakdown table
// ---------------------------------------------------------------------------

enum _SortBy { year, rate }

class _BreakdownSection extends ConsumerStatefulWidget {
  const _BreakdownSection({required this.filter});

  final AnalyticsFilter filter;

  @override
  ConsumerState<_BreakdownSection> createState() => _BreakdownSectionState();
}

class _BreakdownSectionState extends ConsumerState<_BreakdownSection> {
  _SortBy _sortBy = _SortBy.year;
  bool _descending = true;

  void _tapSort(_SortBy by) {
    setState(() {
      if (_sortBy == by) {
        _descending = !_descending;
      } else {
        _sortBy = by;
        _descending = true;
      }
    });
  }

  List<CohortBreakdownRow> _sorted(List<CohortBreakdownRow> rows) {
    int compare(CohortBreakdownRow a, CohortBreakdownRow b) {
      switch (_sortBy) {
        case _SortBy.year:
          return a.year.compareTo(b.year);
        case _SortBy.rate:
          return a.tally.rate!.compareTo(b.tally.rate!);
      }
    }

    // One comparator (List.sort isn't stable): a "—" rate always sorts last
    // when sorting by rate, whichever the direction; ties fall back to
    // training title then cohort name.
    return List<CohortBreakdownRow>.of(rows)
      ..sort((a, b) {
        if (_sortBy == _SortBy.rate) {
          final aNull = a.tally.rate == null, bNull = b.tally.rate == null;
          if (aNull != bNull) return aNull ? 1 : -1;
          if (aNull && bNull) return _tieBreak(a, b);
        }
        final primary = _descending ? compare(b, a) : compare(a, b);
        return primary != 0 ? primary : _tieBreak(a, b);
      });
  }

  int _tieBreak(CohortBreakdownRow a, CohortBreakdownRow b) {
    final byTitle = a.trainingTitle.toLowerCase().compareTo(b.trainingTitle.toLowerCase());
    return byTitle != 0 ? byTitle : a.cohortName.compareTo(b.cohortName);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(cohortBreakdownProvider(widget.filter));
    if (async.hasError && !async.hasValue) {
      return const _SectionError(message: "Couldn't load the cohort breakdown. Please try again later.");
    }
    final rows = async.valueOrNull;
    final total = rows?.fold(CompletionTally.zero, (sum, r) => sum + r.tally);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rows == null ? 'Breakdown' : 'Breakdown · ${rows.length} cohort${rows.length == 1 ? '' : 's'}',
            style: AppTextStyles.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Text('Sort by', style: AppTextStyles.bodySmall),
              const SizedBox(width: AppSpacing.sm),
              for (final (label, by) in const [('Year', _SortBy.year), ('Rate', _SortBy.rate)])
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label),
                        if (_sortBy == by)
                          Icon(_descending ? Icons.arrow_downward : Icons.arrow_upward, size: 14),
                      ],
                    ),
                    selected: _sortBy == by,
                    onSelected: (_) => _tapSort(by),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (rows == null)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (rows.isEmpty)
            Text('No completed cohorts match these filters.', style: AppTextStyles.bodySmall)
          else ...[
            for (final row in _sorted(rows)) _BreakdownRow(row: row),
            const Divider(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total · ${total!.passed} of ${total.evaluated} passed',
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  formatRate(total.rate),
                  style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One cohort. Stacked rather than a 7-column grid so it stays readable at
/// ~360px; every table column is here, and screen readers get one sentence.
class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.row});

  final CohortBreakdownRow row;

  @override
  Widget build(BuildContext context) {
    final trainers = row.trainerNames.isEmpty ? 'No trainer' : row.trainerNames.join(', ');
    final rate = formatRate(row.tally.rate);
    return Semantics(
      label: '${row.trainingTitle}, cohort ${row.cohortName}, ${row.year}, trainers $trainers, '
          '${row.tally.passed} of ${row.tally.evaluated} passed, rate $rate',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${row.trainingTitle} — ${row.cohortName}',
                    style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text('${row.year} · $trainers', style: AppTextStyles.bodySmall),
                  Text(
                    '${row.tally.passed} passed of ${row.tally.evaluated} evaluated',
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(rate, style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary)),
          ],
        ),
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message, style: AppTextStyles.bodySmall)),
        ],
      ),
    );
  }
}
