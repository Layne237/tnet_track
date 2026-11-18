import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/grade_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/trainer_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/features/admin/analytics_calculator.dart';
import 'package:tnet_track/features/admin/screens/detailed_analytics_screen.dart';

// ---------------------------------------------------------------------------
// Hand-computed fixture
//
//   cohort  training  year  status     trainers   source            passed/evaluated
//   c1      tA        2023  completed  X          grades 3✓ 1✗      3/4
//   c2      tB        2023  completed  Y          grades 1✓ 1✗      1/2
//   c3      tA        2024  completed  X, Y       grades 2✓ 2✗      2/4
//   c4      tB        2024  completed  Y          student status    1/2  (active student excluded)
//   c5      tA        2026  ACTIVE     X          grades 1✓         ignored
//   c6      tB        2025  completed  X          nobody            0/0  ("—")
//
//   All:  7/12 over 5 cohorts. By year: 2023 4/6, 2024 3/6, 2025 0/0.
// ---------------------------------------------------------------------------

final _trainings = [
  TrainingModel(
    id: 'tA',
    title: 'Web, "Pro" Track',
    description: '',
    durationWeeks: 8,
    createdAt: DateTime(2022),
  ),
  TrainingModel(id: 'tB', title: 'Data', description: '', durationWeeks: 8, createdAt: DateTime(2022)),
];

final _trainers = [
  TrainerModel(id: 'X', name: 'Xavier', email: 'x@t.cm', phone: '1', createdAt: DateTime(2022)),
  TrainerModel(id: 'Y', name: 'Yvonne', email: 'y@t.cm', phone: '2', createdAt: DateTime(2022)),
];

CohortModel _cohort(
  String id,
  String trainingId,
  int year,
  List<String> trainerIds, {
  CohortStatus status = CohortStatus.completed,
  List<String> studentIds = const [],
}) {
  return CohortModel(
    id: id,
    name: id.toUpperCase(),
    trainingId: trainingId,
    trainerIds: trainerIds,
    studentIds: studentIds,
    startDate: DateTime(year, 1),
    endDate: DateTime(year, 11, 30),
    status: status,
    createdAt: DateTime(year),
  );
}

final _cohorts = [
  _cohort('c1', 'tA', 2023, ['X']),
  _cohort('c2', 'tB', 2023, ['Y']),
  _cohort('c3', 'tA', 2024, ['X', 'Y']),
  _cohort('c4', 'tB', 2024, ['Y'], studentIds: ['sOk', 'sDrop', 'sActive']),
  _cohort('c5', 'tA', 2026, ['X'], status: CohortStatus.active),
  _cohort('c6', 'tB', 2025, ['X']),
];

List<GradeModel> _gradesFor(String cohortId, int passed, int failed) => [
      for (var i = 0; i < passed + failed; i++)
        GradeModel(
          id: '$cohortId-$i',
          studentId: '$cohortId-s$i',
          cohortId: cohortId,
          trainingId: 'x',
          passed: i < passed,
          evaluatedByTrainerId: 'X',
          evaluatedAt: DateTime(2024),
        ),
    ];

final _grades = [
  ..._gradesFor('c1', 3, 1),
  ..._gradesFor('c2', 1, 1),
  ..._gradesFor('c3', 2, 2),
  ..._gradesFor('c5', 1, 0),
];

StudentModel _student(String id, EnrollmentStatus status) => StudentModel(
      id: id,
      name: id,
      email: '$id@t.cm',
      phone: '1',
      enrolledTracks: const [],
      status: status,
      createdAt: DateTime(2022),
    );

final _students = [
  _student('sOk', EnrollmentStatus.completed),
  _student('sDrop', EnrollmentStatus.droppedOut),
  _student('sActive', EnrollmentStatus.active),
];

AnalyticsKpis _kpis([AnalyticsFilter filter = AnalyticsFilter.none]) =>
    analyticsKpis(cohorts: _cohorts, grades: _grades, students: _students, filter: filter);

AnalyticsKpis _expect(int passed, int evaluated, int cohorts) => AnalyticsKpis(
      tally: CompletionTally(passed: passed, evaluated: evaluated),
      cohortCount: cohorts,
    );

List<CohortBreakdownRow> _rows(AnalyticsFilter filter) => cohortBreakdown(
      cohorts: _cohorts,
      grades: _grades,
      students: _students,
      trainings: _trainings,
      trainers: _trainers,
      filter: filter,
    );

String _text(WidgetTester tester, String kpiLabel) =>
    tester.widget<Text>(find.byKey(ValueKey('kpi-$kpiLabel'))).data!;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pick(WidgetTester tester, String fieldKey, String option) async {
  await tester.tap(find.byKey(ValueKey(fieldKey)));
  await _settle(tester);
  await tester.tap(find.text(option).last);
  await _settle(tester);
}

void main() {
  group('analytics filters (pure)', () {
    test('no filter equals Screen 26\'s figures', () {
      final screen26Overall = overallCompletionTally(cohorts: _cohorts, grades: _grades, students: _students);
      final screen26ByYear = completionTallyByYear(cohorts: _cohorts, grades: _grades, students: _students);

      expect(_kpis(), _expect(7, 12, 5));
      expect(_kpis().tally, screen26Overall);
      expect(formatRate(_kpis().tally.rate), '58%');
      expect(screen26ByYear, {
        2023: const CompletionTally(passed: 4, evaluated: 6),
        2024: const CompletionTally(passed: 3, evaluated: 6),
        2025: CompletionTally.zero,
      });
      expect(
        completionTallyByYear(
          cohorts: _cohorts,
          grades: _grades,
          students: _students,
          filter: AnalyticsFilter.none,
        ),
        screen26ByYear,
      );
    });

    test('year filter', () {
      expect(_kpis(const AnalyticsFilter(year: 2024)), _expect(3, 6, 2));
      expect(_kpis(const AnalyticsFilter(year: 2023)), _expect(4, 6, 2));
    });

    test('theme filter ignores non-completed cohorts', () {
      expect(_kpis(const AnalyticsFilter(trainingId: 'tA')), _expect(5, 8, 2));
      expect(_kpis(const AnalyticsFilter(trainingId: 'tB')), _expect(2, 4, 3));
    });

    test('trainer filter counts a multi-trainer cohort for each trainer', () {
      // c3 (X + Y) is in both.
      expect(_kpis(const AnalyticsFilter(trainerId: 'X')), _expect(5, 8, 3)); // c1, c3, c6
      expect(_kpis(const AnalyticsFilter(trainerId: 'Y')), _expect(4, 8, 3)); // c2, c3, c4
      expect(_rows(const AnalyticsFilter(trainerId: 'X')).map((r) => r.cohortId), contains('c3'));
      expect(_rows(const AnalyticsFilter(trainerId: 'Y')).map((r) => r.cohortId), contains('c3'));
    });

    test('combinations AND together', () {
      expect(_kpis(const AnalyticsFilter(year: 2024, trainerId: 'X')), _expect(2, 4, 1));
      expect(_kpis(const AnalyticsFilter(year: 2023, trainingId: 'tB', trainerId: 'Y')), _expect(1, 2, 1));
    });

    test('an empty combination is "no data", not 0%', () {
      final empty = _kpis(const AnalyticsFilter(year: 2026, trainingId: 'tA')); // c5 is active
      expect(empty.hasData, isFalse);
      expect(empty.cohortCount, 0);
      expect(empty.tally.rate, isNull);
      expect(formatRate(empty.tally.rate), '—');
      expect(_rows(const AnalyticsFilter(year: 2026)), isEmpty);
    });

    test('a matching cohort with nobody evaluated is data with a "—" rate', () {
      final k = _kpis(const AnalyticsFilter(year: 2025));
      expect(k.hasData, isTrue);
      expect(formatRate(k.tally.rate), '—');
    });

    test('per-theme tallies for a year, and Year options from completed cohorts only', () {
      expect(
        completionTallyByTraining(
          cohorts: _cohorts,
          grades: _grades,
          students: _students,
          filter: const AnalyticsFilter(year: 2024),
        ),
        {
          'tA': const CompletionTally(passed: 2, evaluated: 4),
          'tB': const CompletionTally(passed: 1, evaluated: 2),
        },
      );
      expect(completedCohortYears(_cohorts), [2023, 2024, 2025]); // 2026 is active only
    });

    test('breakdown rows resolve titles and trainer names, newest first', () {
      final rows = _rows(const AnalyticsFilter(trainingId: 'tA'));
      // Records compare lists by identity, so trainer names are joined.
      expect(rows.map((r) => (r.cohortName, r.year, r.trainerNames.join('|'), r.tally)).toList(), [
        ('C3', 2024, 'Xavier|Yvonne', const CompletionTally(passed: 2, evaluated: 4)),
        ('C1', 2023, 'Xavier', const CompletionTally(passed: 3, evaluated: 4)),
      ]);
      expect(rows.first.trainingTitle, 'Web, "Pro" Track');
    });
  });

  group('CSV export (pure)', () {
    test('escapes commas and quotes and ends with a totals row', () {
      final csv = breakdownCsv(_rows(const AnalyticsFilter(trainingId: 'tA')));
      expect(
        csv,
        'Training,Cohort,Year,Trainers,Evaluated,Passed,Completion rate\r\n'
        '"Web, ""Pro"" Track",C3,2024,Xavier; Yvonne,4,2,50%\r\n'
        '"Web, ""Pro"" Track",C1,2023,Xavier,4,3,75%\r\n'
        'Total,2 cohorts,,,8,5,63%\r\n',
      );
    });

    test('a zero denominator leaves the rate cell empty', () {
      expect(
        breakdownCsv(_rows(const AnalyticsFilter(year: 2025))),
        'Training,Cohort,Year,Trainers,Evaluated,Passed,Completion rate\r\n'
        'Data,C6,2025,Xavier,0,0,\r\n'
        'Total,1 cohort,,,0,0,\r\n',
      );
    });

    test('csvField quotes newlines, CRs, commas and quotes only when needed', () {
      expect(csvField('plain'), 'plain');
      expect(csvField('a\nb'), '"a\nb"');
      expect(csvField('a\rb'), '"a\rb"');
      expect(csvField('say "hi"'), '"say ""hi"""');
      expect(csvField('a,b'), '"a,b"');
    });
  });

  group('DetailedAnalyticsScreen on seeded MockBackend', () {
    testWidgets('renders Screen 26\'s numbers unfiltered, and filters update KPIs and rows', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 3200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await MockBackend.seedIfNeeded();

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: DetailedAnalyticsScreen())),
      );
      await _settle(tester);

      // Seed history: 20 passed / 32 evaluated over 6 completed cohorts —
      // the same 63% Analytics Home shows.
      expect(_text(tester, 'Students evaluated'), '32');
      expect(_text(tester, 'Students passed'), '20');
      expect(_text(tester, 'Completion rate'), '63%');
      expect(_text(tester, 'Cohorts included'), '6');
      expect(find.text(completionRateCaption), findsOneWidget);
      expect(find.text('Success rate by year'), findsOneWidget);
      expect(find.text('Breakdown · 6 cohorts'), findsOneWidget);
      expect(find.text('Data Analysis — DA1'), findsOneWidget);

      // Year 2024: FL5 3/5 + MK1 1/5.
      await _pick(tester, 'filter-year-null', '2024');
      expect(_text(tester, 'Students evaluated'), '10');
      expect(_text(tester, 'Students passed'), '4');
      expect(_text(tester, 'Completion rate'), '40%');
      expect(_text(tester, 'Cohorts included'), '2');
      expect(find.text('Success rate by theme, 2024'), findsOneWidget);
      expect(find.text('Frontend Development — FL5'), findsOneWidget);
      expect(find.text('Digital Marketing — MK1'), findsOneWidget);
      expect(find.text('Data Analysis — DA1'), findsNothing);

      // + trainer Léa Fouda (Data only, 2023/2025): nothing matches.
      await _pick(tester, 'filter-trainer-null', 'Léa Fouda');
      expect(find.text('No completed cohorts match these filters'), findsOneWidget);
      expect(find.text('Cohorts with several trainers count fully for each of them.'), findsOneWidget);
      expect(find.byKey(const ValueKey('kpi-Completion rate')), findsNothing);

      await tester.tap(find.text('Reset filters').last);
      await _settle(tester);
      expect(_text(tester, 'Students evaluated'), '32');
      expect(_text(tester, 'Cohorts included'), '6');

      // Theme filter: Data Analysis → DA1 3/5 + DA2 5/6 = 8/11.
      await _pick(tester, 'filter-theme-null', 'Data Analysis');
      expect(_text(tester, 'Students passed'), '8');
      expect(_text(tester, 'Students evaluated'), '11');
      expect(_text(tester, 'Completion rate'), '73%');
      expect(find.text('Success rate by year — Data Analysis'), findsOneWidget);
      expect(find.text('Breakdown · 2 cohorts'), findsOneWidget);
    });
  });
}
