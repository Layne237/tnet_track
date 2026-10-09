import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/staff_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/empty_state.dart';
import '../analytics_calculator.dart';

/// Admin/institution dashboard: enrollment, completion, and dropout KPIs
/// at a glance, year-over-year success rate, popular-themes breakdown, and
/// quick access to the rest of the Super Admin flow. Landing screen after
/// login for the Super Admin role.
///
/// No Drawer here, by design — the original prototype called for one, but
/// Staff Home (Screen 21) was built with a quick-access grid instead, and a
/// hamburger would collide with the logo already in `leading`. Consistency
/// with the rest of the app wins over matching that one mockup.
class AnalyticsHomeScreen extends ConsumerWidget {
  const AnalyticsHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // No dedicated AdminModel/profile collection — staff and admin both
    // just have a users/{uid} doc (see currentStaffProfileProvider's own
    // doc comment); reused as-is rather than adding an admin-only copy.
    final profileAsync = ref.watch(currentStaffProfileProvider);
    final fullName = profileAsync.valueOrNull?['fullName'] as String?;
    final firstName = (fullName == null || fullName.isEmpty)
        ? 'there'
        : fullName.split(' ').first;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('Institution Overview'),
        leading: const Padding(
          padding: EdgeInsets.all(12),
          child: AppLogo(size: 24, color: AppColors.primary),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.settings_outlined,
              color: AppColors.textPrimary,
            ),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(currentStaffProfileProvider);
            ref.invalidate(totalStudentsAllTimeProvider);
            ref.invalidate(activeCohortsCountProvider);
            ref.invalidate(overallCompletionTallyProvider);
            ref.invalidate(completionTallyByYearProvider);
            ref.invalidate(popularThemesProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text('Hi, $firstName 👋', style: AppTextStyles.headlineLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Institution-wide overview',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const Row(
                children: [
                  Expanded(child: _TotalStudentsCard()),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(child: _ActiveCohortsCard()),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(child: _CompletionRateCard()),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Success Rate Over Years', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              const _YearChartCard(),
              const SizedBox(height: AppSpacing.lg),
              Text('Most Popular Themes', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              const _ThemesChartCard(),
              const SizedBox(height: AppSpacing.lg),
              Text('Quick access', style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1.5,
                children: [
                  _QuickAccessTile(
                    icon: Icons.people_alt_outlined,
                    label: 'Trainers & Staff',
                    onTap: () => context.push('/admin/trainers-staff'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.menu_book_outlined,
                    label: 'Training Programs',
                    onTap: () => context.push('/admin/programs'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.bar_chart_outlined,
                    label: 'Detailed Analytics',
                    onTap: () => context.push('/admin/analytics'),
                  ),
                  _QuickAccessTile(
                    icon: Icons.emoji_events_outlined,
                    label: 'Alumni Wall',
                    onTap: () => context.push('/admin/alumni-wall'),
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

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.label,
    required this.valueText,
    this.caption,
    this.hasError = false,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final String? caption;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: AppSpacing.sm),
          Text(
            valueText,
            style: AppTextStyles.headlineSmall.copyWith(
              color: hasError ? AppColors.error : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.bodySmall),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              style: AppTextStyles.bodySmall.copyWith(fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

class _TotalStudentsCard extends ConsumerWidget {
  const _TotalStudentsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(totalStudentsAllTimeProvider);
    return _KpiCard(
      icon: Icons.groups_outlined,
      label: 'Total Students',
      valueText: async.when(
        data: (v) => '$v',
        loading: () => '…',
        error: (_, _) => '—',
      ),
      hasError: async.hasError,
    );
  }
}

class _ActiveCohortsCard extends ConsumerWidget {
  const _ActiveCohortsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activeCohortsCountProvider);
    return _KpiCard(
      icon: Icons.groups_2_outlined,
      label: 'Active Cohorts',
      valueText: async.when(
        data: (v) => '$v',
        loading: () => '…',
        error: (_, _) => '—',
      ),
      hasError: async.hasError,
    );
  }
}

class _CompletionRateCard extends ConsumerWidget {
  const _CompletionRateCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(overallCompletionTallyProvider);
    return _KpiCard(
      icon: Icons.verified_outlined,
      label: 'Completion Rate',
      valueText: async.when(
        data: (tally) {
          final rate = tally.rate;
          return rate == null ? '—' : '${(rate * 100).round()}%';
        },
        loading: () => '…',
        error: (_, _) => '—',
      ),
      hasError: async.hasError,
      caption: 'Passed ÷ evaluated, completed cohorts only',
    );
  }
}

/// Palette used to color pie slices / line points consistently — up to 5
/// named themes plus one "Other" slice, cycling if there's ever more.
const _chartColors = [
  AppColors.primary,
  AppColors.success,
  AppColors.warning,
  AppColors.secondary,
  AppColors.primaryDark,
  AppColors.textSecondary,
];

class _YearChartCard extends ConsumerWidget {
  const _YearChartCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(completionTallyByYearProvider);

    return AppCard(
      child: async.when(
        data: (byYear) {
          if (byYear.isEmpty) {
            return const EmptyState(
              icon: Icons.show_chart_outlined,
              title: 'No completed cohorts yet',
              message:
                  'Year-by-year success rate shows up here once a cohort finishes.',
            );
          }
          final years = byYear.keys.toList()..sort();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 180,
                child: years.length == 1
                    ? _SingleYearBar(
                        year: years.first,
                        tally: byYear[years.first]!,
                      )
                    : _YearLineChart(years: years, byYear: byYear),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.sm),
              // Accessible text fallback — the same numbers the chart
              // plots, readable without seeing it. A year present in the
              // map with no evaluated students yet (a zero denominator)
              // shows "—" here rather than being dropped.
              for (final year in years)
                _YearRow(year: year, tally: byYear[year]!),
            ],
          );
        },
        loading: () => const SizedBox(
          height: 180,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
        error: (error, stackTrace) => Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            "Couldn't load the success-rate chart. Please try again later.",
            style: AppTextStyles.bodySmall,
          ),
        ),
      ),
    );
  }
}

class _YearLineChart extends StatelessWidget {
  const _YearLineChart({required this.years, required this.byYear});

  final List<int> years;
  final Map<int, CompletionTally> byYear;

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (final year in years)
        if (byYear[year]!.rate != null)
          FlSpot(year.toDouble(), byYear[year]!.rate!),
    ];
    if (spots.isEmpty) {
      return Center(
        child: Text(
          'No evaluated cohorts yet.',
          style: AppTextStyles.bodySmall,
        ),
      );
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 1,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (value, meta) => Text(
                '${(value * 100).round()}%',
                style: AppTextStyles.bodySmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final year = value.round();
                if (!years.contains(year)) return const SizedBox.shrink();
                return Text('$year', style: AppTextStyles.bodySmall);
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: false,
            color: AppColors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(show: true, color: AppColors.primarySoft),
          ),
        ],
      ),
    );
  }
}

/// A single year's bar, used instead of [_YearLineChart] when there's only
/// one data point — a lone dot with no line to connect it to is
/// meaningless, and fl_chart's [LineChart] draws nothing else for it.
class _SingleYearBar extends StatelessWidget {
  const _SingleYearBar({required this.year, required this.tally});

  final int year;
  final CompletionTally tally;

  @override
  Widget build(BuildContext context) {
    final rate = tally.rate;
    if (rate == null) {
      return Center(
        child: Text(
          '$year: no evaluated students yet.',
          style: AppTextStyles.bodySmall,
        ),
      );
    }

    return BarChart(
      BarChartData(
        maxY: 1,
        alignment: BarChartAlignment.center,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (value, meta) => Text(
                '${(value * 100).round()}%',
                style: AppTextStyles.bodySmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) =>
                  Text('$year', style: AppTextStyles.bodySmall),
            ),
          ),
        ),
        barGroups: [
          BarChartGroupData(
            x: 0,
            barRods: [
              BarChartRodData(
                toY: rate,
                color: AppColors.primary,
                width: 40,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _YearRow extends StatelessWidget {
  const _YearRow({required this.year, required this.tally});

  final int year;
  final CompletionTally tally;

  @override
  Widget build(BuildContext context) {
    final rate = tally.rate;
    final text = rate == null ? '—' : '${(rate * 100).round()}%';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$year', style: AppTextStyles.bodySmall),
          Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemesChartCard extends ConsumerWidget {
  const _ThemesChartCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(popularThemesProvider);

    return AppCard(
      child: async.when(
        data: (themes) {
          if (themes.isEmpty) {
            return const EmptyState(
              icon: Icons.pie_chart_outline,
              title: 'No enrollment data yet',
              message:
                  'Once students enroll in a track, their share shows up here.',
            );
          }
          final total = themes.fold(0, (sum, t) => sum + t.studentCount);
          return Column(
            children: [
              SizedBox(
                height: 160,
                child: PieChart(
                  PieChartData(
                    sections: [
                      for (var i = 0; i < themes.length; i++)
                        PieChartSectionData(
                          value: themes[i].studentCount.toDouble(),
                          color: _chartColors[i % _chartColors.length],
                          radius: 50,
                          showTitle: false,
                        ),
                    ],
                    centerSpaceRadius: 36,
                    sectionsSpace: 2,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              // Accessible text fallback, doubling as the legend — label,
              // raw count, and share, all readable without the chart.
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < themes.length; i++)
                    _ThemeLegendChip(
                      color: _chartColors[i % _chartColors.length],
                      label: themes[i].label,
                      count: themes[i].studentCount,
                      total: total,
                    ),
                ],
              ),
            ],
          );
        },
        loading: () => const SizedBox(
          height: 160,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
        error: (error, stackTrace) => Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            "Couldn't load the themes chart. Please try again later.",
            style: AppTextStyles.bodySmall,
          ),
        ),
      ),
    );
  }
}

class _ThemeLegendChip extends StatelessWidget {
  const _ThemeLegendChip({
    required this.color,
    required this.label,
    required this.count,
    required this.total,
  });

  final Color color;
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0 : (count / total * 100).round();
    // A training title plus its count/share can easily be too long for an
    // unconstrained Row at phone width (e.g. "Frontend Development (13 ·
    // 38%)") — bound the chip's width and let the text wrap onto a second
    // line instead of overflowing horizontally.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 160),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$label ($count · $pct%)',
              style: AppTextStyles.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.primary, size: 26),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
