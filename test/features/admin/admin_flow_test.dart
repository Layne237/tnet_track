import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/grade_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/grade_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/admin/analytics_calculator.dart';
import 'package:tnet_track/features/admin/screens/analytics_home_screen.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/trainer_provider.dart'
    show cohortRepositoryProvider, gradeRepositoryProvider;
import 'package:tnet_track/providers/student_provider.dart'
    show studentRepositoryProvider, trainingRepositoryProvider;

FirestoreService<T> service<T>(
  FakeFirebaseFirestore firestore,
  String path,
  T Function(DocumentSnapshot<Map<String, dynamic>>) from,
  Map<String, dynamic> Function(T) to,
) {
  return FirestoreService<T>(
    collectionPath: path,
    fromFirestore: from,
    toFirestore: to,
    firestore: firestore,
  );
}

CohortModel _cohort({
  required String id,
  required String trainingId,
  CohortStatus status = CohortStatus.completed,
  List<String> studentIds = const [],
  required DateTime endDate,
}) {
  return CohortModel(
    id: id,
    name: id,
    trainingId: trainingId,
    studentIds: studentIds,
    startDate: endDate.subtract(const Duration(days: 180)),
    endDate: endDate,
    status: status,
    createdAt: endDate.subtract(const Duration(days: 200)),
  );
}

StudentModel _student({
  required String id,
  EnrollmentStatus status = EnrollmentStatus.active,
  List<String> enrolledTracks = const [],
}) {
  return StudentModel(
    id: id,
    name: id,
    email: '$id@test.cm',
    phone: '+237 600 00 00 00',
    enrolledTracks: enrolledTracks,
    status: status,
    createdAt: DateTime(2024),
  );
}

GradeModel _grade({
  required String studentId,
  required String cohortId,
  required bool passed,
}) {
  return GradeModel(
    id: '${cohortId}_$studentId',
    studentId: studentId,
    cohortId: cohortId,
    trainingId: 'irrelevant-for-this-calc',
    passed: passed,
    evaluatedByTrainerId: 'trainer-x',
    evaluatedAt: DateTime(2024),
  );
}

TrainingModel _training({required String id, required String title}) {
  return TrainingModel(
    id: id,
    title: title,
    description: 'd',
    durationWeeks: 4,
    createdAt: DateTime(2023),
  );
}

void main() {
  group('cohortCompletionTally', () {
    test(
      'an in-progress (non-completed) cohort is always zero, even if grades exist for it',
      () {
        final cohort = _cohort(
          id: 'c-active',
          trainingId: 't1',
          status: CohortStatus.active,
          endDate: DateTime(2024),
        );
        final tally = cohortCompletionTally(
          cohort: cohort,
          grades: [_grade(studentId: 's1', cohortId: 'c-active', passed: true)],
          studentsById: const {},
        );
        expect(tally, CompletionTally.zero);
      },
    );

    test(
      'uses GradeModel records as the source of truth when any exist for the cohort',
      () {
        final cohort = _cohort(
          id: 'c1',
          trainingId: 't1',
          studentIds: const ['s1', 's2', 's3'],
          endDate: DateTime(2024),
        );
        final tally = cohortCompletionTally(
          cohort: cohort,
          grades: [
            _grade(studentId: 's1', cohortId: 'c1', passed: true),
            _grade(studentId: 's2', cohortId: 'c1', passed: false),
            _grade(studentId: 's3', cohortId: 'c1', passed: true),
          ],
          // Deliberately contradicts the student statuses below — grades win.
          studentsById: {
            's1': _student(id: 's1', status: EnrollmentStatus.droppedOut),
            's2': _student(id: 's2', status: EnrollmentStatus.completed),
            's3': _student(id: 's3', status: EnrollmentStatus.active),
          },
        );
        expect(tally, const CompletionTally(passed: 2, evaluated: 3));
      },
    );

    test(
      'falls back to StudentModel.status when no grades exist for the cohort',
      () {
        final cohort = _cohort(
          id: 'c2',
          trainingId: 't1',
          studentIds: const ['s1', 's2', 's3', 's4'],
          endDate: DateTime(2024),
        );
        final tally = cohortCompletionTally(
          cohort: cohort,
          grades: const [],
          studentsById: {
            's1': _student(id: 's1', status: EnrollmentStatus.completed),
            's2': _student(id: 's2', status: EnrollmentStatus.alumni),
            's3': _student(id: 's3', status: EnrollmentStatus.droppedOut),
            // s4 is still "active" despite the cohort being completed — a
            // data inconsistency that must be excluded, not counted either way.
          },
        );
        expect(tally, const CompletionTally(passed: 2, evaluated: 3));
      },
    );

    test(
      'the empty case: no roster and no grades is a zero tally, not an error',
      () {
        final cohort = _cohort(
          id: 'c-empty',
          trainingId: 't1',
          endDate: DateTime(2024),
        );
        final tally = cohortCompletionTally(
          cohort: cohort,
          grades: const [],
          studentsById: const {},
        );
        expect(tally, CompletionTally.zero);
        expect(tally.rate, isNull);
      },
    );
  });

  group('CompletionTally.rate', () {
    test('is null for a zero denominator, never 0% or NaN', () {
      expect(CompletionTally.zero.rate, isNull);
      expect(const CompletionTally(passed: 0, evaluated: 0).rate, isNull);
    });

    test('is a plain fraction otherwise', () {
      expect(const CompletionTally(passed: 3, evaluated: 4).rate, 0.75);
    });
  });

  group('overallCompletionTally', () {
    test(
      'sums only completed cohorts, excluding an in-progress one entirely',
      () {
        final cohorts = [
          _cohort(
            id: 'c1',
            trainingId: 't1',
            studentIds: const ['s1', 's2'],
            endDate: DateTime(2024),
          ),
          _cohort(
            id: 'c-active',
            trainingId: 't1',
            status: CohortStatus.active,
            studentIds: const ['s3'],
            endDate: DateTime(2024),
          ),
          _cohort(
            id: 'c3',
            trainingId: 't2',
            studentIds: const ['s4'],
            endDate: DateTime(2024, 6),
          ),
        ];
        final students = [
          _student(id: 's1', status: EnrollmentStatus.completed),
          _student(id: 's2', status: EnrollmentStatus.droppedOut),
          _student(
            id: 's3',
            status: EnrollmentStatus.completed,
          ), // in c-active, must not count
          _student(id: 's4', status: EnrollmentStatus.alumni),
        ];
        final grades = [_grade(studentId: 's4', cohortId: 'c3', passed: true)];

        final tally = overallCompletionTally(
          cohorts: cohorts,
          grades: grades,
          students: students,
        );
        // c1 (no grades, fallback): 1 passed / 2 evaluated. c3 (grades): 1/1.
        // c-active contributes nothing.
        expect(tally, const CompletionTally(passed: 2, evaluated: 3));
      },
    );

    test('the empty case', () {
      final tally = overallCompletionTally(
        cohorts: const [],
        grades: const [],
        students: const [],
      );
      expect(tally, CompletionTally.zero);
    });
  });

  group('completionTallyByYear', () {
    test(
      'groups by endDate year and keeps a zero-denominator year rather than dropping it',
      () {
        final cohorts = [
          _cohort(
            id: 'c1',
            trainingId: 't1',
            studentIds: const ['s1', 's2'],
            endDate: DateTime(2023, 12, 1),
          ),
          _cohort(
            id: 'c2',
            trainingId: 't2',
            studentIds: const ['s3'],
            endDate: DateTime(2023, 6, 1),
          ),
          _cohort(
            id: 'c-active',
            trainingId: 't1',
            status: CohortStatus.active,
            endDate: DateTime(2024, 1, 1),
          ),
          // A completed cohort nobody was ever evaluated for.
          _cohort(
            id: 'c-zero',
            trainingId: 't2',
            endDate: DateTime(2025, 1, 1),
          ),
        ];
        final students = [
          _student(id: 's1', status: EnrollmentStatus.completed),
          _student(id: 's2', status: EnrollmentStatus.droppedOut),
          _student(id: 's3', status: EnrollmentStatus.completed),
        ];

        final byYear = completionTallyByYear(
          cohorts: cohorts,
          grades: const [],
          students: students,
        );

        expect(byYear.keys, containsAll(<int>[2023, 2025]));
        expect(
          byYear.containsKey(2024),
          isFalse,
        ); // the in-progress cohort's year never appears
        expect(
          byYear[2023],
          const CompletionTally(passed: 2, evaluated: 3),
        ); // c1 (1/2) + c2 (1/1)
        expect(byYear[2025], CompletionTally.zero);
        expect(byYear[2025]!.rate, isNull);
      },
    );

    test('the empty case', () {
      expect(
        completionTallyByYear(
          cohorts: const [],
          grades: const [],
          students: const [],
        ),
        <int, CompletionTally>{},
      );
    });
  });

  group('popularThemes', () {
    test(
      'counts a student once per training in enrolledTracks, sorted largest first',
      () {
        final students = [
          _student(id: 's1', enrolledTracks: const ['t1']),
          _student(id: 's2', enrolledTracks: const ['t1', 't2']),
          _student(id: 's3', enrolledTracks: const ['t2']),
        ];
        final trainings = [
          _training(id: 't1', title: 'Frontend'),
          _training(id: 't2', title: 'Data'),
        ];

        final themes = popularThemes(students: students, trainings: trainings);

        // Both end up with a count of 2 (s2 counts once for each of its two
        // tracks) — order between equal counts isn't guaranteed, so compare
        // as a set rather than asserting a fixed order.
        expect(themes.length, 2);
        expect(themes.toSet(), {
          const ThemeEnrollment(label: 'Frontend', studentCount: 2),
          const ThemeEnrollment(label: 'Data', studentCount: 2),
        });
      },
    );

    test('folds everything beyond the top 5 into a single "Other" slice', () {
      final trainings = [
        for (var i = 1; i <= 6; i++) _training(id: 't$i', title: 'Track $i'),
      ];
      // t1..t6 with descending enrollment: 10,8,6,4,3,1.
      final counts = {'t1': 10, 't2': 8, 't3': 6, 't4': 4, 't5': 3, 't6': 1};
      final students = <StudentModel>[];
      var seq = 0;
      counts.forEach((trainingId, enrollmentCount) {
        for (var i = 0; i < enrollmentCount; i++) {
          students.add(_student(id: 's${seq++}', enrolledTracks: [trainingId]));
        }
      });

      final themes = popularThemes(students: students, trainings: trainings);

      expect(themes.length, 6); // top 5 + "Other"
      expect(themes.sublist(0, 5).map((t) => t.label), [
        'Track 1',
        'Track 2',
        'Track 3',
        'Track 4',
        'Track 5',
      ]);
      expect(
        themes.last,
        const ThemeEnrollment(label: 'Other', studentCount: 1),
      );
    });

    test(
      'does not add an "Other" slice when there are 5 or fewer trainings',
      () {
        final trainings = [
          for (var i = 1; i <= 5; i++) _training(id: 't$i', title: 'Track $i'),
        ];
        final students = [
          for (var i = 1; i <= 5; i++)
            _student(id: 's$i', enrolledTracks: ['t$i']),
        ];

        final themes = popularThemes(students: students, trainings: trainings);

        expect(themes.length, 5);
        expect(themes.any((t) => t.label == 'Other'), isFalse);
      },
    );

    test('the empty case', () {
      expect(
        popularThemes(students: const [], trainings: const []),
        <ThemeEnrollment>[],
      );
    });
  });

  group('totalStudentsAllTime / activeCohortsCount', () {
    test('count plainly, including the empty case', () {
      expect(totalStudentsAllTime(const []), 0);
      expect(totalStudentsAllTime([_student(id: 's1'), _student(id: 's2')]), 2);

      expect(activeCohortsCount(const []), 0);
      final cohorts = [
        _cohort(
          id: 'c1',
          trainingId: 't1',
          status: CohortStatus.active,
          endDate: DateTime(2024),
        ),
        _cohort(
          id: 'c2',
          trainingId: 't1',
          status: CohortStatus.upcoming,
          endDate: DateTime(2024),
        ),
        _cohort(
          id: 'c3',
          trainingId: 't1',
          status: CohortStatus.completed,
          endDate: DateTime(2024),
        ),
      ];
      expect(activeCohortsCount(cohorts), 1);
    });
  });

  group('Analytics Home screen', () {
    testWidgets(
      'against the real seeded MockBackend data: KPI numbers, year labels, and theme titles reflect the real '
      'seed plus the demo history added for this screen',
      (tester) async {
        // The dashboard's ListView has more content than the default test
        // viewport — grow the surface instead of scrolling, so every
        // assertion below can just use find.text() directly.
        await tester.binding.setSurfaceSize(const Size(400, 2600));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await MockBackend.seedIfNeeded();
        final mockUser = MockUser(
          uid: 'demo-admin',
          email: MockBackend.demoAdminEmail,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
            ],
            child: const MaterialApp(home: AnalyticsHomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hi, Carine 👋'), findsOneWidget);

        // Total Students: the 3 original demo accounts (Aïcha, Hervé,
        // Sandrine) + 32 historical students added for this screen's charts.
        expect(find.text('35'), findsOneWidget);
        // Active Cohorts: only cohort-fl7 — every historical cohort is
        // "completed" and cohort-da3 is "upcoming".
        expect(find.text('1'), findsOneWidget);
        // Completion Rate: 20 passed / 32 evaluated across the 6 historical
        // completed cohorts (cohort-fl7/da3 contribute nothing — neither
        // is completed) = 62.5%, rounds to 63%.
        expect(find.text('63%'), findsOneWidget);

        // Year chart: all 3 historical years appear (axis label + the
        // accessible text-fallback row both render the bare year).
        expect(find.text('2023'), findsWidgets);
        expect(find.text('2024'), findsWidgets);
        expect(find.text('2025'), findsWidgets);

        // Themes donut legend: all 3 trainings with any enrollment resolve
        // to their real titles with the hand-computed count/share — all
        // enrolledTracks entries across all 35 students: Frontend 13
        // (Aïcha + Sandrine + 11 historical), Data 11, Marketing 10, out of
        // 34 total (≤5 trainings, so no "Other" slice).
        expect(find.text('Frontend Development (13 · 38%)'), findsOneWidget);
        expect(find.text('Data Analysis (11 · 32%)'), findsOneWidget);
        expect(find.text('Digital Marketing (10 · 29%)'), findsOneWidget);
        expect(find.textContaining('Other'), findsNothing);
      },
    );

    testWidgets(
      'an empty (but not erroring) data source shows "no data yet" states without blanking the KPIs',
      (tester) async {
        // A fully isolated fakeFirestore with zero cohorts/students/grades —
        // every underlying stream resolves to empty data once the first
        // frame settles, proving each KPI/chart renders from its own
        // provider independently (empty totals, not a frozen spinner or a
        // crash) rather than all depending on one shared combined state.
        final fakeFirestore = FakeFirebaseFirestore();
        const adminUid = 'empty-admin';
        await fakeFirestore.collection('users').doc(adminUid).set({
          'email': 'empty-admin@test.cm',
          'fullName': 'Empty Admin',
          'phone': '+237 600 00 00 99',
          'role': 'superAdmin',
        });

        final mockUser = MockUser(uid: adminUid, email: 'empty-admin@test.cm');

        await tester.binding.setSurfaceSize(const Size(400, 2600));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
              authServiceProvider.overrideWithValue(
                AuthService(firestore: fakeFirestore),
              ),
              studentRepositoryProvider.overrideWithValue(
                StudentRepository(
                  service: service(
                    fakeFirestore,
                    'students',
                    StudentModel.fromFirestore,
                    (s) => s.toFirestore(),
                  ),
                ),
              ),
              cohortRepositoryProvider.overrideWithValue(
                CohortRepository(
                  service: service(
                    fakeFirestore,
                    'cohorts',
                    CohortModel.fromFirestore,
                    (c) => c.toFirestore(),
                  ),
                ),
              ),
              gradeRepositoryProvider.overrideWithValue(
                GradeRepository(
                  service: service(
                    fakeFirestore,
                    'grades',
                    GradeModel.fromFirestore,
                    (g) => g.toFirestore(),
                  ),
                ),
              ),
              trainingRepositoryProvider.overrideWithValue(
                TrainingRepository(
                  service: service(
                    fakeFirestore,
                    'trainings',
                    TrainingModel.fromFirestore,
                    (t) => t.toFirestore(),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: AnalyticsHomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hi, Empty 👋'), findsOneWidget);
        expect(
          find.text('0'),
          findsNWidgets(2),
        ); // Total Students and Active Cohorts
        expect(
          find.text('—'),
          findsOneWidget,
        ); // Completion Rate — zero denominator
        expect(find.text('No completed cohorts yet'), findsOneWidget);
        expect(find.text('No enrollment data yet'), findsOneWidget);
      },
    );
  });
}
