import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/grade_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/trainer_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/grade_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/trainer_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/admin/analytics_calculator.dart';
import 'package:tnet_track/features/admin/program_summary.dart';
import 'package:tnet_track/features/admin/screens/training_programs_management_screen.dart';
import 'package:tnet_track/providers/student_provider.dart';
import 'package:tnet_track/providers/trainer_provider.dart';

// ---------------------------------------------------------------------------
// Model builders (for the pure calculator tests)
// ---------------------------------------------------------------------------

TrainingModel _training(String id, String title, {bool isPublished = true}) {
  return TrainingModel(
    id: id,
    title: title,
    description: '$title description',
    category: 'Category',
    durationWeeks: 8,
    createdAt: DateTime(2024),
    isPublished: isPublished,
  );
}

CohortModel _cohort({
  required String id,
  required String trainingId,
  List<String> studentIds = const [],
  List<String> trainerIds = const [],
  CohortStatus status = CohortStatus.active,
}) {
  return CohortModel(
    id: id,
    name: id.toUpperCase(),
    trainingId: trainingId,
    trainerIds: trainerIds,
    studentIds: studentIds,
    startDate: DateTime(2024, 1),
    endDate: DateTime(2024, 6),
    status: status,
    createdAt: DateTime(2024),
  );
}

TrainerModel _trainer(String id, {bool isLead = false}) {
  return TrainerModel(
    id: id,
    name: 'Trainer $id',
    email: '$id@thenet.cm',
    phone: '+237 600 00 00 00',
    isLeadTrainer: isLead,
    createdAt: DateTime(2024),
  );
}

GradeModel _grade({
  required String cohortId,
  required String studentId,
  String trainingId = 't1',
  required bool passed,
}) {
  return GradeModel(
    id: '$cohortId-$studentId',
    studentId: studentId,
    cohortId: cohortId,
    trainingId: trainingId,
    passed: passed,
    evaluatedByTrainerId: 'tr',
    evaluatedAt: DateTime(2024),
  );
}

StudentModel _student(String id, {EnrollmentStatus status = EnrollmentStatus.active}) {
  return StudentModel(
    id: id,
    name: 'Student $id',
    email: '$id@thenet.cm',
    phone: '+237 600 00 00 00',
    enrolledTracks: const [],
    status: status,
    createdAt: DateTime(2024),
  );
}

// ---------------------------------------------------------------------------
// Widget-test helpers
// ---------------------------------------------------------------------------

FirestoreService<T> _service<T>(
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

/// Pumps [TrainingProgramsManagementScreen] against an isolated [firestore],
/// overriding every repository the summary provider reaches for so nothing
/// touches the process-wide [MockBackend] singleton.
Future<void> _pumpScreen(
  WidgetTester tester,
  FakeFirebaseFirestore firestore,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        trainingRepositoryProvider.overrideWithValue(
          TrainingRepository(
            service: _service<TrainingModel>(
              firestore,
              'trainings',
              TrainingModel.fromFirestore,
              (t) => t.toFirestore(),
            ),
          ),
        ),
        cohortRepositoryProvider.overrideWithValue(
          CohortRepository(
            service: _service<CohortModel>(
              firestore,
              'cohorts',
              CohortModel.fromFirestore,
              (c) => c.toFirestore(),
            ),
          ),
        ),
        trainerRepositoryProvider.overrideWithValue(
          TrainerRepository(
            service: _service<TrainerModel>(
              firestore,
              'trainers',
              TrainerModel.fromFirestore,
              (t) => t.toFirestore(),
            ),
          ),
        ),
        gradeRepositoryProvider.overrideWithValue(
          GradeRepository(
            service: _service<GradeModel>(
              firestore,
              'grades',
              GradeModel.fromFirestore,
              (g) => g.toFirestore(),
            ),
          ),
        ),
        studentRepositoryProvider.overrideWithValue(
          StudentRepository(
            service: _service<StudentModel>(
              firestore,
              'students',
              StudentModel.fromFirestore,
              (s) => s.toFirestore(),
            ),
          ),
        ),
      ],
      child: const MaterialApp(home: TrainingProgramsManagementScreen()),
    ),
  );
  await _settle(tester);
}

/// Advances the clock in small, bounded steps. Used instead of
/// `pumpAndSettle()`: the editor sheet contains text fields whose blinking
/// caret is a perpetually-repeating animation, so `pumpAndSettle()` times out
/// the moment a field is focused.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Taps a widget by its text. [first] targets the earliest match instead of
/// the latest.
Future<void> _tapText(WidgetTester tester, String text, {bool first = false}) async {
  final finder = find.text(text);
  final target = first ? finder.first : finder.last;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target, warnIfMissed: false);
  await _settle(tester);
}

// ---------------------------------------------------------------------------
// Raw-doc seeding (for the widget tests)
// ---------------------------------------------------------------------------

Future<void> _seedTraining(
  FakeFirebaseFirestore firestore, {
  required String id,
  required String title,
  String description = 'A description.',
  String? category,
  int durationWeeks = 8,
  bool isPublished = true,
  List<Map<String, dynamic>> curriculum = const [],
  DateTime? createdAt,
}) {
  return firestore.collection('trainings').doc(id).set({
    'title': title,
    'description': description,
    'category': category,
    'durationWeeks': durationWeeks,
    'prerequisites': const <String>[],
    'curriculum': curriculum,
    'imageUrl': null,
    'isPublished': isPublished,
    'createdAt': Timestamp.fromDate(createdAt ?? DateTime(2024)),
  });
}

Future<void> _seedCohort(
  FakeFirebaseFirestore firestore, {
  required String id,
  required String trainingId,
  required String name,
  List<String> trainerIds = const [],
  List<String> studentIds = const [],
  String status = 'active',
}) {
  return firestore.collection('cohorts').doc(id).set({
    'name': name,
    'trainingId': trainingId,
    'trainerIds': trainerIds,
    'studentIds': studentIds,
    'startDate': Timestamp.fromDate(DateTime(2024, 1)),
    'endDate': Timestamp.fromDate(DateTime(2024, 6)),
    'status': status,
    'maxCapacity': null,
    'location': null,
    'schedule': null,
    'createdAt': Timestamp.fromDate(DateTime(2024)),
  });
}

Future<void> _seedTrainer(
  FakeFirebaseFirestore firestore, {
  required String id,
  required String name,
  bool isLeadTrainer = false,
}) {
  return firestore.collection('trainers').doc(id).set({
    'name': name,
    'email': '$id@thenet.cm',
    'phone': '+237 600 00 00 00',
    'bio': null,
    'profilePhotoUrl': null,
    'specializations': const <String>[],
    'assignedCohortIds': const <String>[],
    'isLeadTrainer': isLeadTrainer,
    'createdAt': Timestamp.fromDate(DateTime(2024)),
  });
}

Future<void> _seedStudent(
  FakeFirebaseFirestore firestore, {
  required String id,
  String status = 'active',
}) {
  return firestore.collection('students').doc(id).set({
    'name': 'Student $id',
    'email': '$id@thenet.cm',
    'phone': '+237 600 00 00 00',
    'enrolledTracks': const <String>[],
    'currentCohortId': null,
    'profilePhotoUrl': null,
    'status': status,
    'createdAt': Timestamp.fromDate(DateTime(2024)),
  });
}

Future<void> _seedGrade(
  FakeFirebaseFirestore firestore, {
  required String id,
  required String cohortId,
  required String studentId,
  required String trainingId,
  required bool passed,
}) {
  return firestore.collection('grades').doc(id).set({
    'studentId': studentId,
    'cohortId': cohortId,
    'trainingId': trainingId,
    'score': null,
    'passed': passed,
    'notes': null,
    'evaluatedByTrainerId': 'tr',
    'evaluatedAt': Timestamp.fromDate(DateTime(2024)),
  });
}

void main() {
  // -------------------------------------------------------------------------
  // buildProgramSummaries — pure calculator, independently testable
  // -------------------------------------------------------------------------
  group('buildProgramSummaries', () {
    test('counts each student once across a training\'s cohorts', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Frontend')],
        cohorts: [
          _cohort(id: 'c1', trainingId: 't1', studentIds: ['s1', 's2']),
          _cohort(
            id: 'c2',
            trainingId: 't1',
            studentIds: ['s2', 's3'],
            status: CohortStatus.completed,
          ),
        ],
        trainers: const [],
        grades: const [],
        students: [_student('s1'), _student('s2'), _student('s3')],
      );

      expect(summaries, hasLength(1));
      expect(summaries.single.enrolledCount, 3);
    });

    test('the enrolled count spans all cohorts, not just the current one', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Frontend'), _training('t2', 'Data')],
        cohorts: [
          _cohort(id: 'c1', trainingId: 't1', studentIds: ['s1']),
          _cohort(id: 'c2', trainingId: 't2', studentIds: ['s1', 's2']),
        ],
        trainers: const [],
        grades: const [],
        students: [_student('s1'), _student('s2')],
      );

      final byId = {for (final s in summaries) s.training.id: s};
      expect(byId['t1']!.enrolledCount, 1);
      expect(byId['t2']!.enrolledCount, 2);
    });

    test('aggregates completion across completed cohorts, ignoring the rest', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Frontend')],
        cohorts: [
          _cohort(
            id: 'c1',
            trainingId: 't1',
            studentIds: ['s1', 's2'],
            status: CohortStatus.completed,
          ),
          _cohort(
            id: 'c2',
            trainingId: 't1',
            studentIds: ['s3'],
            status: CohortStatus.active,
          ),
        ],
        trainers: const [],
        grades: [
          _grade(cohortId: 'c1', studentId: 's1', passed: true),
          _grade(cohortId: 'c1', studentId: 's2', passed: false),
          // An in-progress cohort's grade must not leak into the rate.
          _grade(cohortId: 'c2', studentId: 's3', passed: true),
        ],
        students: [_student('s1'), _student('s2'), _student('s3')],
      );

      expect(
        summaries.single.completion,
        const CompletionTally(passed: 1, evaluated: 2),
      );
      expect(summaries.single.completionRate, 0.5);
    });

    test('prefers a lead trainer, falling back to the first on record', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Frontend')],
        cohorts: [
          _cohort(id: 'c1', trainingId: 't1', trainerIds: ['tr1']),
          _cohort(id: 'c2', trainingId: 't1', trainerIds: ['tr2']),
        ],
        trainers: [
          _trainer('tr1'),
          _trainer('tr2', isLead: true),
        ],
        grades: const [],
        students: const [],
      );

      expect(summaries.single.leadTrainer?.id, 'tr2');
    });

    test('sorts programs alphabetically by title, case-insensitively', () {
      final summaries = buildProgramSummaries(
        trainings: [
          _training('t1', 'Zebra Skills'),
          _training('t2', 'apple Basics'),
          _training('t3', 'Marketing'),
        ],
        cohorts: const [],
        trainers: const [],
        grades: const [],
        students: const [],
      );

      expect(
        summaries.map((s) => s.training.title).toList(),
        ['apple Basics', 'Marketing', 'Zebra Skills'],
      );
    });

    test('a training with no cohorts has no enrollment, completion, or trainer', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Lonely Track')],
        cohorts: const [],
        trainers: const [],
        grades: const [],
        students: const [],
      );

      final summary = summaries.single;
      expect(summary.enrolledCount, 0);
      expect(summary.completion, CompletionTally.zero);
      expect(summary.completionRate, isNull);
      expect(summary.leadTrainer, isNull);
      expect(summary.isOpen, isTrue);
    });

    test('isOpen mirrors the training\'s published flag', () {
      final summaries = buildProgramSummaries(
        trainings: [
          _training('t1', 'Open', isPublished: true),
          _training('t2', 'Closed', isPublished: false),
        ],
        cohorts: const [],
        trainers: const [],
        grades: const [],
        students: const [],
      );

      final byId = {for (final s in summaries) s.training.id: s};
      expect(byId['t1']!.isOpen, isTrue);
      expect(byId['t2']!.isOpen, isFalse);
    });
  });

  // -------------------------------------------------------------------------
  // TrainingProgramsManagementScreen — widget tests against an isolated store
  // -------------------------------------------------------------------------
  group('TrainingProgramsManagementScreen', () {
    late FakeFirebaseFirestore firestore;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      await _seedTraining(
        firestore,
        id: 'training-frontend',
        title: 'Frontend Development',
        category: 'Web Development',
        durationWeeks: 12,
        isPublished: true,
        curriculum: [
          {'order': 1, 'title': 'HTML & CSS', 'description': 'Markup.'},
        ],
      );
      await _seedTraining(
        firestore,
        id: 'training-data',
        title: 'Data Analysis',
        category: 'Data',
        durationWeeks: 10,
        isPublished: false,
      );
      await _seedTrainer(
        firestore,
        id: 'trainer-jp',
        name: 'Jean Paul',
        isLeadTrainer: true,
      );
      // Frontend: an active cohort plus a completed one that yields a 100%
      // completion rate; both share students so the distinct count stays 2.
      await _seedCohort(
        firestore,
        id: 'cohort-fl7',
        trainingId: 'training-frontend',
        name: 'FL7',
        trainerIds: ['trainer-jp'],
        studentIds: ['s1', 's2'],
        status: 'active',
      );
      await _seedCohort(
        firestore,
        id: 'cohort-fl1',
        trainingId: 'training-frontend',
        name: 'FL1',
        trainerIds: ['trainer-jp'],
        studentIds: ['s1'],
        status: 'completed',
      );
      await _seedGrade(
        firestore,
        id: 'g-fl1-s1',
        cohortId: 'cohort-fl1',
        studentId: 's1',
        trainingId: 'training-frontend',
        passed: true,
      );
      // Data: an upcoming cohort, no trainer, one student.
      await _seedCohort(
        firestore,
        id: 'cohort-da3',
        trainingId: 'training-data',
        name: 'DA3',
        studentIds: ['s3'],
        status: 'upcoming',
      );
      for (final id in ['s1', 's2', 's3']) {
        await _seedStudent(firestore, id: id);
      }
    });

    testWidgets('lists programs with category, enrollment, rate and state', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      expect(find.text('2 programs · 1 open for intake'), findsOneWidget);

      expect(find.text('Frontend Development'), findsOneWidget);
      expect(find.text('WEB DEVELOPMENT'), findsOneWidget);
      expect(find.text('2 enrolled'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Jean Paul'), findsOneWidget);

      expect(find.text('Data Analysis'), findsOneWidget);
      expect(find.text('DATA'), findsOneWidget);
      expect(find.text('1 enrolled'), findsOneWidget);

      // Frontend is open, Data is closed.
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
    });

    testWidgets('toggling the status pill flips the published flag', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Open');

      final doc = await firestore
          .collection('trainings')
          .doc('training-frontend')
          .get();
      expect(doc.data()!['isPublished'], isFalse);

      // Both programs now read Closed; the header drops to zero open.
      expect(find.text('Closed'), findsNWidgets(2));
      expect(find.text('Open'), findsNothing);
      expect(find.text('2 programs · 0 open for intake'), findsOneWidget);
    });

    testWidgets('reopening a closed program flips the flag back on', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Closed');

      final doc = await firestore
          .collection('trainings')
          .doc('training-data')
          .get();
      expect(doc.data()!['isPublished'], isTrue);
    });

    testWidgets('an empty store shows the empty state', (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, FakeFirebaseFirestore());

      expect(find.text('No programs yet'), findsOneWidget);
      expect(find.text('0 programs · 0 open for intake'), findsOneWidget);
    });

    testWidgets('creating a program writes a published training with its curriculum', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = FakeFirebaseFirestore();
      await _pumpScreen(tester, store);

      await _tapText(tester, 'New');
      expect(find.text('New Program'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Cloud Computing');
      await tester.enterText(fields.at(1), 'Cloud');
      await tester.enterText(fields.at(2), '6');
      await tester.enterText(fields.at(3), 'Learn the cloud.');
      await _settle(tester);

      await _tapText(tester, 'Add module');
      final withModule = find.byType(TextFormField);
      await tester.enterText(withModule.at(5), 'Cloud 101');
      await _settle(tester);

      await _tapText(tester, 'Create program');

      final trainings = await store.collection('trainings').get();
      final created = trainings.docs.firstWhere(
        (d) => d.data()['title'] == 'Cloud Computing',
      );
      expect(created.data()['category'], 'Cloud');
      expect(created.data()['durationWeeks'], 6);
      expect(created.data()['isPublished'], isTrue);
      final curriculum = created.data()['curriculum'] as List;
      expect(curriculum, hasLength(1));
      expect((curriculum.single as Map)['title'], 'Cloud 101');
    });

    testWidgets('editing a program updates it in place, without creating another', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = FakeFirebaseFirestore();
      await _seedTraining(
        store,
        id: 'training-only',
        title: 'Original Title',
        category: 'Original',
        durationWeeks: 8,
      );
      await _pumpScreen(tester, store);

      await _tapText(tester, 'Edit');
      expect(find.text('Edit Program'), findsOneWidget);
      // Prefilled from the existing program.
      expect(find.text('Original Title'), findsWidgets);

      await tester.enterText(find.byType(TextFormField).at(0), 'Renamed Title');
      await _settle(tester);
      await _tapText(tester, 'Save changes');

      final trainings = await store.collection('trainings').get();
      expect(trainings.docs, hasLength(1));
      expect(trainings.docs.single.data()['title'], 'Renamed Title');
    });

    testWidgets('a validation error blocks saving an incomplete program', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(600, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = FakeFirebaseFirestore();
      await _pumpScreen(tester, store);

      await _tapText(tester, 'New');
      await _tapText(tester, 'Create program');

      expect(find.text('Title is required'), findsOneWidget);
      expect(find.text('Enter a valid number of weeks'), findsOneWidget);
      expect(find.text('Description is required'), findsOneWidget);

      final trainings = await store.collection('trainings').get();
      expect(trainings.docs, isEmpty);
    });
  });
}
