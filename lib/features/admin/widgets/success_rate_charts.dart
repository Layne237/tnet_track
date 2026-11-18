import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../analytics_calculator.dart';

/// Success rate per year, shared by Analytics Home (Screen 26) and Detailed
/// Analytics (Screen 29). Two or more years draw a line; a single year draws
/// one labelled bar instead, because a lone dot with no line is meaningless
/// and fl_chart's [LineChart] draws nothing else for it.
///
/// Sizes itself to its parent; wrap it in a fixed-height box.
class SuccessRateByYearChart extends StatelessWidget {
  const SuccessRateByYearChart({super.key, required this.byYear});

  final Map<int, CompletionTally> byYear;

  @override
  Widget build(BuildContext context) {
    final years = byYear.keys.toList()..sort();
    if (years.length == 1) {
      final year = years.single;
      return SuccessRateBarChart(
        bars: [(label: '$year', tally: byYear[year]!)],
        emptyMessage: '$year: no evaluated students yet.',
      );
    }

    final spots = [
      for (final year in years)
        if (byYear[year]!.rate != null) FlSpot(year.toDouble(), byYear[year]!.rate!),
    ];
    if (spots.isEmpty) {
      return Center(
        child: Text('No evaluated cohorts yet.', style: AppTextStyles.bodySmall),
      );
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 1,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: _percentAxis,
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

/// One bar per category (a year, or a training) on a 0–100% scale. Bars
/// with a zero denominator are omitted from the plot — the caller's text
/// rows show them as "—". Labels should be short (e.g. a year or initials);
/// the full names belong in the accompanying rows.
class SuccessRateBarChart extends StatelessWidget {
  const SuccessRateBarChart({
    super.key,
    required this.bars,
    this.emptyMessage = 'No evaluated students yet.',
  });

  final List<({String label, CompletionTally tally})> bars;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final plotted = [
      for (final bar in bars)
        if (bar.tally.rate != null) bar,
    ];
    if (plotted.isEmpty) {
      return Center(child: Text(emptyMessage, style: AppTextStyles.bodySmall));
    }

    return BarChart(
      BarChartData(
        maxY: 1,
        alignment: plotted.length == 1
            ? BarChartAlignment.center
            : BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: _percentAxis,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final i = value.round();
                if (i < 0 || i >= plotted.length) return const SizedBox.shrink();
                return Text(plotted[i].label, style: AppTextStyles.bodySmall);
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < plotted.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: plotted[i].tally.rate!,
                  color: AppColors.primary,
                  width: plotted.length == 1 ? 40 : 28,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

final _percentAxis = AxisTitles(
  sideTitles: SideTitles(
    showTitles: true,
    reservedSize: 36,
    getTitlesWidget: (value, meta) =>
        Text('${(value * 100).round()}%', style: AppTextStyles.bodySmall),
  ),
);
