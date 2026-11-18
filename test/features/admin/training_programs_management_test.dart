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
import 'package:tnet_track/features/public/screens/application_form_screen.dart';
import 'package:tnet_track/features/public/screens/browse_trainings_screen.dart';
import 'package:tnet_track/features/public/screens/program_detail_screen.dart';
import 'package:tnet_track/providers/student_provider.dart';
import 'package:tnet_track/providers/trainer_provider.dart';
import 'package:tnet_track/shared/widgets/status_badge.dart';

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

StudentModel _student(
  String id, {
  EnrollmentStatus status = EnrollmentStatus.active,
  List<String> tracks = const [],
}) {
  return StudentModel(
    id: id,
    name: 'Student $id',
    email: '$id@thenet.cm',
    phone: '+237 600 00 00 00',
    enrolledTracks: tracks,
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
  FakeFirebaseFirestore firestore, {
  Widget home = const TrainingProgramsManagementScreen(),
  TrainingRepository? trainingRepository,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      // A fresh scope per pump, so switching `home` between screens is like
      // arriving at that screen anew rather than reusing cached streams.
      key: UniqueKey(),
      overrides: [
        trainingRepositoryProvider.overrideWithValue(
          trainingRepository ?? TrainingRepository(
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
      child: MaterialApp(home: home),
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
  List<String> enrolledTracks = const [],
}) {
  return firestore.collection('students').doc(id).set({
    'name': 'Student $id',
    'email': '$id@thenet.cm',
    'phone': '+237 600 00 00 00',
    'enrolledTracks': enrolledTracks,
    'currentCohortId': null,
    'profilePhotoUrl': null,
    'status': status,
    'createdAt': Timestamp.fromDate(DateTime(2024)),
  });
}

/// A training repository whose writes always fail, to prove a failed save
/// keeps the form's contents.
class _FailingTrainingRepository extends TrainingRepository {
  _FailingTrainingRepository(FakeFirebaseFirestore firestore)
      : super(
          service: _service<TrainingModel>(
            firestore,
            'trainings',
            TrainingModel.fromFirestore,
            (t) => t.toFirestore(),
          ),
        );

  @override
  Future<void> create(String id, TrainingModel training) async {
    throw Exception('offline');
  }
}

Finder _badge(String label) => find.widgetWithText(StatusBadge, label);

Future<void> _bigSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(600, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<Map<String, dynamic>> _doc(FakeFirebaseFirestore store, String path, String id) async {
  return (await store.collection(path).doc(id).get()).data()!;
}

void main() {
  // -------------------------------------------------------------------------
  // buildProgramSummaries — pure calculator, independently testable
  // -------------------------------------------------------------------------
  group('buildProgramSummaries', () {
    test('counts students whose enrolledTracks contain the training', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Frontend'), _training('t2', 'Data')],
        cohorts: const [],
        trainers: const [],
        grades: const [],
        students: [
          _student('s1', tracks: ['t1']),
          _student('s2', tracks: ['t1', 't2']),
          _student('s3', tracks: ['t2']),
          _student('s4'),
        ],
      );

      final byId = {for (final s in summaries) s.training.id: s};
      expect(byId['t1']!.enrolledCount, 2);
      expect(byId['t2']!.enrolledCount, 2);
    });

    test('counts every cohort, and active/upcoming ones separately', () {
      final summaries = buildProgramSummaries(
        trainings: [_training('t1', 'Frontend')],
        cohorts: [
          _cohort(id: 'c1', trainingId: 't1', status: CohortStatus.active),
          _cohort(id: 'c2', trainingId: 't1', status: CohortStatus.upcoming),
          _cohort(id: 'c3', trainingId: 't1', status: CohortStatus.completed),
          _cohort(id: 'c4', trainingId: 'other', status: CohortStatus.active),
        ],
        trainers: const [],
        grades: const [],
        students: const [],
      );

      expect(summaries.single.cohortCount, 3);
      expect(summaries.single.liveCohortCount, 2);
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

    test('a training with no cohorts has no counts, completion, or trainer', () {
      final summary = buildProgramSummaries(
        trainings: [_training('t1', 'Lonely Track')],
        cohorts: const [],
        trainers: const [],
        grades: const [],
        students: const [],
      ).single;

      expect(summary.cohortCount, 0);
      expect(summary.liveCohortCount, 0);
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

  group('filterProgramSummaries', () {
    final summaries = buildProgramSummaries(
      trainings: [
        _training('t1', 'Frontend Development'),
        _training('t2', 'Data Analysis', isPublished: false),
        _training('t3', 'Backend Development', isPublished: false),
      ],
      cohorts: const [],
      trainers: const [],
      grades: const [],
      students: const [],
    );
    List<String> titles(List<ProgramSummary> s) => s.map((e) => e.training.title).toList();

    test('searches titles case-insensitively', () {
      expect(
        titles(filterProgramSummaries(summaries, query: '  DEVELOP ')),
        ['Backend Development', 'Frontend Development'],
      );
    });

    test('Open / Closed follow isPublished', () {
      expect(
        titles(filterProgramSummaries(summaries, filter: ProgramStatusFilter.open)),
        ['Frontend Development'],
      );
      expect(
        titles(filterProgramSummaries(summaries, filter: ProgramStatusFilter.closed)),
        ['Backend Development', 'Data Analysis'],
      );
    });

    test('search and filter combine', () {
      expect(
        titles(filterProgramSummaries(
          summaries,
          query: 'development',
          filter: ProgramStatusFilter.closed,
        )),
        ['Backend Development'],
      );
    });
  });

  group('form helpers', () {
    test('parsePrerequisites splits on commas and new lines', () {
      expect(
        parsePrerequisites('A-Level, Laptop\nBasic English\n\n , '),
        ['A-Level', 'Laptop', 'Basic English'],
      );
    });

    test('buildCurriculum numbers modules 1..n in list order', () {
      final modules = buildCurriculum([
        (title: ' CSS ', description: ''),
        (title: 'HTML', description: 'Markup'),
      ]);
      expect(modules.map((m) => (m.order, m.title, m.description)).toList(), [
        (1, 'CSS', null),
        (2, 'HTML', 'Markup'),
      ]);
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
        description: 'Build modern web interfaces.',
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
      await _seedTrainer(firestore, id: 'trainer-jp', name: 'Jean Paul', isLeadTrainer: true);
      // Frontend: one active, one upcoming, one completed cohort.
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
        id: 'cohort-fl8',
        trainingId: 'training-frontend',
        name: 'FL8',
        status: 'upcoming',
      );
      await _seedCohort(
        firestore,
        id: 'cohort-fl1',
        trainingId: 'training-frontend',
        name: 'FL1',
        studentIds: ['s1'],
        status: 'completed',
      );
      await _seedCohort(
        firestore,
        id: 'cohort-da3',
        trainingId: 'training-data',
        name: 'DA3',
        studentIds: ['s3'],
        status: 'upcoming',
      );
      await _seedStudent(firestore, id: 's1', enrolledTracks: ['training-frontend']);
      await _seedStudent(firestore, id: 's2', enrolledTracks: ['training-frontend']);
      await _seedStudent(firestore, id: 's3', enrolledTracks: ['training-data']);
    });

    testWidgets('rows show category, duration, status, cohort and student counts', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      expect(find.text('Training Programs'), findsOneWidget);
      expect(find.text('2 programmes · 1 open'), findsOneWidget);

      expect(find.text('Frontend Development'), findsOneWidget);
      expect(find.text('WEB DEVELOPMENT'), findsOneWidget);
      expect(find.text('12 wks'), findsOneWidget);
      expect(find.text('3 cohorts'), findsOneWidget);
      expect(find.text('2 students'), findsOneWidget);

      expect(find.text('Data Analysis'), findsOneWidget);
      expect(find.text('10 wks'), findsOneWidget);
      expect(find.text('1 cohort'), findsOneWidget);
      expect(find.text('1 student'), findsOneWidget);

      expect(_badge('Open'), findsOneWidget);
      expect(_badge('Closed'), findsOneWidget);
    });

    testWidgets('search and filter chips narrow the list; no results is distinct from empty', (
      tester,
    ) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      await tester.enterText(find.byType(TextField).first, 'data');
      await _settle(tester);
      expect(find.text('Data Analysis'), findsOneWidget);
      expect(find.text('Frontend Development'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'zzz');
      await _settle(tester);
      expect(find.text('No matching programmes'), findsOneWidget);
      expect(find.text('No programmes yet'), findsNothing);

      await _tapText(tester, 'Clear filters');
      expect(find.text('Data Analysis'), findsOneWidget);
      expect(find.text('Frontend Development'), findsOneWidget);

      await _tapText(tester, 'Closed', first: true); // the chip
      expect(find.text('Data Analysis'), findsOneWidget);
      expect(find.text('Frontend Development'), findsNothing);

      await _tapText(tester, 'Open', first: true);
      expect(find.text('Data Analysis'), findsNothing);
      expect(find.text('Frontend Development'), findsOneWidget);
    });

    testWidgets('an empty store shows the empty state', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, FakeFirebaseFirestore());

      expect(find.text('No programmes yet'), findsOneWidget);
      expect(find.text('No matching programmes'), findsNothing);
    });

    testWidgets('the details sheet shows everything and offers Edit / Close, never delete', (
      tester,
    ) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Frontend Development');

      expect(find.text('Build modern web interfaces.'), findsOneWidget);
      expect(find.text('1. HTML & CSS'), findsOneWidget);
      expect(find.text('3 cohorts (2 active/upcoming)'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);

      expect(find.textContaining(RegExp('delete|remove programme', caseSensitive: false)), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byIcon(Icons.delete), findsNothing);
    });

    testWidgets('closing asks for confirmation with the live cohort count, leaves cohorts '
        'and students intact, and reopening restores it', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      final cohortsBefore = await firestore.collection('cohorts').get();
      final studentsBefore = await firestore.collection('students').get();

      await _tapText(tester, 'Frontend Development');
      await _tapText(tester, 'Close');

      expect(find.text('Close Frontend Development?'), findsOneWidget);
      expect(find.textContaining('2 active or upcoming cohorts'), findsOneWidget);
      expect(find.textContaining('not affected'), findsOneWidget);

      // Cancel leaves it open.
      await _tapText(tester, 'Cancel');
      expect((await _doc(firestore, 'trainings', 'training-frontend'))['isPublished'], isTrue);

      await _tapText(tester, 'Close');
      await _tapText(tester, 'Close programme');
      expect((await _doc(firestore, 'trainings', 'training-frontend'))['isPublished'], isFalse);

      // Nothing downstream was touched.
      final cohortsAfter = await firestore.collection('cohorts').get();
      final studentsAfter = await firestore.collection('students').get();
      expect(
        cohortsAfter.docs.map((d) => d.data()).toList(),
        cohortsBefore.docs.map((d) => d.data()).toList(),
      );
      expect(
        studentsAfter.docs.map((d) => d.data()).toList(),
        studentsBefore.docs.map((d) => d.data()).toList(),
      );

      // The sheet flips in place; reopening needs no confirmation.
      expect(find.text('Reopen'), findsOneWidget);
      await _tapText(tester, 'Reopen');
      expect(find.byType(AlertDialog), findsNothing);
      expect((await _doc(firestore, 'trainings', 'training-frontend'))['isPublished'], isTrue);
    });

    testWidgets('the dialog states 1 cohort in the singular for a single upcoming cohort', (
      tester,
    ) async {
      await _bigSurface(tester);
      await firestore.collection('trainings').doc('training-data').update({'isPublished': true});
      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Data Analysis');
      await _tapText(tester, 'Close');
      expect(find.textContaining('1 active or upcoming cohort.'), findsOneWidget);
    });

    testWidgets('closing a programme with no active/upcoming cohorts needs no confirmation', (
      tester,
    ) async {
      await _bigSurface(tester);
      final store = FakeFirebaseFirestore();
      await _seedTraining(store, id: 't-old', title: 'Old Track', category: 'Data');
      await _seedCohort(store, id: 'c-old', trainingId: 't-old', name: 'OT1', status: 'completed');
      await _pumpScreen(tester, store);

      await _tapText(tester, 'Old Track');
      await _tapText(tester, 'Close');
      expect(find.byType(AlertDialog), findsNothing);
      expect((await _doc(store, 'trainings', 't-old'))['isPublished'], isFalse);
    });

    testWidgets('create → appears in admin list and Browse; close → hidden from Browse and '
        'apply; reopen → back', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      await tester.tap(find.byType(FloatingActionButton));
      await _settle(tester);
      expect(find.text('New Programme'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Cloud Computing');
      await tester.enterText(fields.at(1), '6');
      await tester.enterText(fields.at(2), 'Learn the cloud.');
      await tester.enterText(fields.at(3), 'Laptop, Basic Linux\nEnglish');
      await tester.tap(find.byKey(const ValueKey('category')));
      await _settle(tester);
      await _tapText(tester, 'Web Development');
      await _tapText(tester, 'Add module');
      await tester.enterText(find.byType(TextFormField).at(4), 'Cloud 101');
      await _settle(tester);
      await _tapText(tester, 'Create programme');

      final trainings = await firestore.collection('trainings').get();
      final created = trainings.docs.firstWhere((d) => d.data()['title'] == 'Cloud Computing');
      // Firestore auto-id, not a title-derived slug.
      expect(created.id, hasLength(20));
      expect(created.data()['category'], 'Web Development');
      expect(created.data()['durationWeeks'], 6);
      expect(created.data()['prerequisites'], ['Laptop', 'Basic Linux', 'English']);
      expect(created.data()['isPublished'], isTrue);
      expect(created.data()['curriculum'], [
        {'order': 1, 'title': 'Cloud 101', 'description': null},
      ]);
      expect(find.text('Cloud Computing'), findsWidgets); // in the admin list
      expect(find.text('3 programmes · 2 open'), findsOneWidget);

      // Public Browse lists it.
      await _pumpScreen(tester, firestore, home: const BrowseTrainingsScreen());
      expect(find.text('Cloud Computing'), findsOneWidget);
      expect(find.text('Data Analysis'), findsNothing); // closed in the seed

      // Close it from the admin screen (no cohorts → no dialog).
      await _pumpScreen(tester, firestore);
      await _tapText(tester, 'Cloud Computing');
      await _tapText(tester, 'Close');
      expect((await _doc(firestore, 'trainings', created.id))['isPublished'], isFalse);

      await _pumpScreen(tester, firestore, home: const BrowseTrainingsScreen());
      expect(find.text('Cloud Computing'), findsNothing);

      // Still resolves by id, but takes no applications.
      await _pumpScreen(tester, firestore, home: ProgramDetailScreen(trainingId: created.id));
      expect(find.text('Cloud Computing'), findsOneWidget);
      expect(find.text('Applications are closed for this programme.'), findsOneWidget);
      expect(find.text('Apply Now'), findsNothing);

      await _pumpScreen(tester, firestore, home: ApplicationFormScreen(trainingId: created.id));
      expect(find.text('Applications closed'), findsOneWidget);

      // Reopen restores it everywhere.
      await _pumpScreen(tester, firestore);
      await _tapText(tester, 'Cloud Computing');
      await _tapText(tester, 'Reopen');

      await _pumpScreen(tester, firestore, home: const BrowseTrainingsScreen());
      expect(find.text('Cloud Computing'), findsOneWidget);
      await _pumpScreen(tester, firestore, home: ProgramDetailScreen(trainingId: created.id));
      expect(find.text('Apply Now'), findsOneWidget);
    });

    testWidgets('"Publish immediately" off creates a closed programme', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      await tester.tap(find.byType(FloatingActionButton));
      await _settle(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Draft Track');
      await tester.enterText(fields.at(1), '4');
      await tester.enterText(fields.at(2), 'Not ready yet.');
      await tester.tap(find.byKey(const ValueKey('category')));
      await _settle(tester);
      await _tapText(tester, 'Other…');
      await tester.enterText(find.byType(TextFormField).at(1), 'Design');
      await _settle(tester);
      await _tapText(tester, 'Publish immediately');
      await _tapText(tester, 'Create programme');

      final trainings = await firestore.collection('trainings').get();
      final created = trainings.docs.firstWhere((d) => d.data()['title'] == 'Draft Track');
      expect(created.data()['isPublished'], isFalse);
      expect(created.data()['category'], 'Design');

      await _pumpScreen(tester, firestore, home: const BrowseTrainingsScreen());
      expect(find.text('Draft Track'), findsNothing);
    });

    testWidgets('reordering modules persists the new order and Program Detail shows it', (
      tester,
    ) async {
      await _bigSurface(tester);
      final store = FakeFirebaseFirestore();
      await _seedTraining(
        store,
        id: 't-web',
        title: 'Web Basics',
        category: 'Web Development',
        curriculum: [
          {'order': 1, 'title': 'Alpha module', 'description': null},
          {'order': 2, 'title': 'Beta module', 'description': 'B'},
          {'order': 3, 'title': 'Gamma module', 'description': null},
        ],
      );
      await _pumpScreen(tester, store);

      await _tapText(tester, 'Web Basics');
      await _tapText(tester, 'Edit');
      expect(find.text('Edit Programme'), findsOneWidget);

      // Move Gamma (3rd) to the top: up, then up again.
      for (final index in [2, 1]) {
        final moveUp = find.byTooltip('Move up').at(index);
        await tester.ensureVisible(moveUp);
        await tester.pump();
        await tester.tap(moveUp);
        await _settle(tester);
      }
      expect(find.textContaining('re-links them'), findsOneWidget);

      await _tapText(tester, 'Save changes');

      final curriculum = (await _doc(store, 'trainings', 't-web'))['curriculum'] as List;
      expect(curriculum, [
        {'order': 1, 'title': 'Gamma module', 'description': null},
        {'order': 2, 'title': 'Alpha module', 'description': null},
        {'order': 3, 'title': 'Beta module', 'description': 'B'},
      ]);

      await _pumpScreen(tester, store, home: const ProgramDetailScreen(trainingId: 't-web'));
      final gamma = tester.getTopLeft(find.text('Gamma module')).dy;
      final alpha = tester.getTopLeft(find.text('Alpha module')).dy;
      final beta = tester.getTopLeft(find.text('Beta module')).dy;
      expect(gamma, lessThan(alpha));
      expect(alpha, lessThan(beta));
    });

    testWidgets('editing renames in place and keeps id, publish state and createdAt', (
      tester,
    ) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);
      final before = await _doc(firestore, 'trainings', 'training-data');

      await _tapText(tester, 'Data Analysis');
      await _tapText(tester, 'Edit');
      expect(find.text('Data Analysis'), findsWidgets); // prefilled
      await tester.enterText(find.byType(TextFormField).at(0), 'Data Science');
      await _settle(tester);
      await _tapText(tester, 'Save changes');

      final trainings = await firestore.collection('trainings').get();
      expect(trainings.docs, hasLength(2));
      final after = await _doc(firestore, 'trainings', 'training-data');
      expect(after['title'], 'Data Science');
      expect(after['isPublished'], before['isPublished']);
      expect(after['createdAt'], before['createdAt']);
      expect(find.text('Data Science'), findsOneWidget);
    });

    testWidgets('validation blocks an incomplete programme', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(tester, firestore);

      await tester.tap(find.byType(FloatingActionButton));
      await _settle(tester);
      await _tapText(tester, 'Add module');
      await _tapText(tester, 'Create programme');

      expect(find.text('Title is required'), findsOneWidget);
      expect(find.text('Category is required'), findsOneWidget);
      expect(find.text('Enter a valid number of weeks'), findsOneWidget);
      expect(find.text('Description is required'), findsOneWidget);
      expect(find.text('Module title is required'), findsOneWidget);

      final trainings = await firestore.collection('trainings').get();
      expect(trainings.docs, hasLength(2));
    });

    testWidgets('a failed save keeps the form contents', (tester) async {
      await _bigSurface(tester);
      await _pumpScreen(
        tester,
        firestore,
        trainingRepository: _FailingTrainingRepository(firestore),
      );

      await tester.tap(find.byType(FloatingActionButton));
      await _settle(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Unsaved Track');
      await tester.enterText(fields.at(1), '5');
      await tester.enterText(fields.at(2), 'Should survive.');
      await tester.tap(find.byKey(const ValueKey('category')));
      await _settle(tester);
      await _tapText(tester, 'Data');
      await _tapText(tester, 'Create programme');

      expect(find.text("Couldn't save this programme. Please try again."), findsOneWidget);
      expect(find.text('New Programme'), findsOneWidget);
      expect(find.text('Unsaved Track'), findsOneWidget);
      expect(find.text('Should survive.'), findsOneWidget);
    });
  });
}
