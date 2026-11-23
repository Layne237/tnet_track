import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/core/routing/app_router.dart';
import 'package:tnet_track/data/models/attendance_model.dart';
import 'package:tnet_track/data/models/certificate_model.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/grade_model.dart';
import 'package:tnet_track/data/models/material_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/trainer_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/attendance_repository.dart';
import 'package:tnet_track/data/repositories/certificate_repository.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/grade_repository.dart';
import 'package:tnet_track/data/repositories/material_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/trainer_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/data/services/storage_service.dart';
import 'package:tnet_track/features/student/screens/materials_screen.dart';
import 'package:tnet_track/features/student/screens/my_certificate_screen.dart';
import 'package:tnet_track/features/trainer/screens/attendance_marking_screen.dart';
import 'package:tnet_track/features/trainer/screens/cohort_roster_screen.dart';
import 'package:tnet_track/features/trainer/screens/grading_evaluation_screen.dart';
import 'package:tnet_track/features/trainer/screens/materials_upload_screen.dart';
import 'package:tnet_track/features/trainer/screens/trainer_home_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/student_provider.dart'
    show trainingRepositoryProvider, studentRepositoryProvider, certificateRepositoryProvider, materialRepositoryProvider;
import 'package:tnet_track/providers/trainer_provider.dart';

/// Builds a [FirestoreService] pointed at an isolated [firestore] instance
/// — shared by every group below instead of each redefining its own copy.
FirestoreService<T> service<T>(
  FakeFirebaseFirestore firestore,
  String path,
  T Function(DocumentSnapshot<Map<String, dynamic>>) from,
  Map<String, dynamic> Function(T) to,
) {
  return FirestoreService<T>(collectionPath: path, fromFirestore: from, toFirestore: to, firestore: firestore);
}

class _RecordingStorageService extends StorageService {
  String? uploadedUrl;

  @override
  Future<String> uploadMaterial({
    required String trainingId,
    required String fileName,
    required List<int> bytes,
  }) async {
    uploadedUrl = 'https://res.cloudinary.com/demo/$fileName';
    return uploadedUrl!;
  }
}

void main() {
  const uid = 'test-trainer';
  const trainingId = 'test-training';
  const cohortId = 'test-cohort';

  /// Builds an isolated (non-shared) mock backend with one trainer, one
  /// training, and [cohorts] assigned to that trainer, then pumps
  /// [TrainerHomeScreen] behind a minimal two-route GoRouter so navigation
  /// out of a cohort card can be asserted precisely.
  Future<void> pumpWithCohorts(WidgetTester tester, List<Map<String, dynamic>> cohorts) async {
    final fakeFirestore = FakeFirebaseFirestore();
    await fakeFirestore.collection('trainers').doc(uid).set({
      'name': 'Test Trainer',
      'email': 'trainer@test.cm',
      'phone': '+237 600 00 00 00',
      'bio': null,
      'profilePhotoUrl': null,
      'specializations': <String>[],
      'assignedCohortIds': cohorts.map((c) => c['id'] as String).toList(),
      'isLeadTrainer': true,
      'createdAt': Timestamp.now(),
    });
    await fakeFirestore.collection('trainings').doc(trainingId).set({
      'title': 'Test Track',
      'description': 'A track for testing.',
      'category': null,
      'durationWeeks': 8,
      'prerequisites': <String>[],
      'curriculum': <Map<String, dynamic>>[],
      'imageUrl': null,
      'isPublished': true,
      'createdAt': Timestamp.now(),
    });
    for (final cohort in cohorts) {
      await fakeFirestore.collection('cohorts').doc(cohort['id'] as String).set(cohort);
    }

    final trainerRepository = TrainerRepository(
      service: FirestoreService<TrainerModel>(
        collectionPath: 'trainers',
        fromFirestore: TrainerModel.fromFirestore,
        toFirestore: (t) => t.toFirestore(),
        firestore: fakeFirestore,
      ),
    );
    final cohortRepository = CohortRepository(
      service: FirestoreService<CohortModel>(
        collectionPath: 'cohorts',
        fromFirestore: CohortModel.fromFirestore,
        toFirestore: (c) => c.toFirestore(),
        firestore: fakeFirestore,
      ),
    );
    final trainingRepository = TrainingRepository(
      service: FirestoreService<TrainingModel>(
        collectionPath: 'trainings',
        fromFirestore: TrainingModel.fromFirestore,
        toFirestore: (t) => t.toFirestore(),
        firestore: fakeFirestore,
      ),
    );
    final mockUser = MockUser(uid: uid, email: 'trainer@test.cm');

    // A minimal two-route GoRouter — real navigation, not a stub — so
    // tapping a cohort card can be asserted to land on the exact roster
    // route/param AppRoutes.cohortRosterPath produces.
    final router = GoRouter(
      initialLocation: '/trainer/home',
      routes: [
        GoRoute(path: '/trainer/home', builder: (context, state) => const TrainerHomeScreen()),
        GoRoute(
          path: '/trainer/cohorts/:cohortId/roster',
          builder: (context, state) => Scaffold(body: Text('Roster for ${state.pathParameters['cohortId']}')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
          trainerRepositoryProvider.overrideWithValue(trainerRepository),
          cohortRepositoryProvider.overrideWithValue(cohortRepository),
          trainingRepositoryProvider.overrideWithValue(trainingRepository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('no cohorts assigned shows the empty state', (tester) async {
    await pumpWithCohorts(tester, []);

    expect(find.text('No cohorts assigned yet'), findsOneWidget);
  });

  testWidgets(
    'an assigned cohort shows resolved training title, stats, status, and navigates to its roster route on tap',
    (tester) async {
      // Sanity check that this test's route pattern matches the real
      // AppRoutes helper Screen 17 will be registered under.
      expect(AppRoutes.cohortRosterPath(cohortId), '/trainer/cohorts/$cohortId/roster');

      await pumpWithCohorts(tester, [
        {
          'name': 'TT1',
          'trainingId': trainingId,
          'trainerIds': [uid],
          'studentIds': ['s1', 's2', 's3'],
          'startDate': Timestamp.fromDate(DateTime(2026, 1, 5)),
          'endDate': Timestamp.fromDate(DateTime(2026, 4, 5)),
          'status': 'active',
          'maxCapacity': 20,
          'location': 'Douala',
          'schedule': 'Mon/Wed/Fri, 6-9pm',
          'createdAt': Timestamp.now(),
        },
      ]..first['id'] = cohortId);

      expect(find.textContaining('1'), findsWidgets); // "1 Cohort" stat
      expect(find.text('Test Track'), findsOneWidget); // resolved via trainingByIdProvider
      expect(find.text('Cohort TT1 · 3 students'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget); // StatusBadge label
      expect(find.text('Mon/Wed/Fri, 6-9pm'), findsOneWidget); // schedule shown as-is

      await tester.tap(find.text('Test Track'));
      await tester.pumpAndSettle();

      expect(find.text('Roster for $cohortId'), findsOneWidget);
    },
  );

  group('Cohort Roster', () {
    testWidgets(
      'the seeded FL7 cohort renders with the real seeded attendance summary',
      (tester) async {
        // Uses the app's actual MockBackend singleton (not isolated fake
        // data) specifically so this confirms the aggregation against what
        // main.dart really seeds — not just synthetic test data.
        await MockBackend.seedIfNeeded();

        final router = GoRouter(
          initialLocation: '/trainer/cohorts/cohort-fl7/roster',
          routes: [
            GoRoute(
              path: '/trainer/cohorts/:cohortId/roster',
              builder: (context, state) => CohortRosterScreen(cohortId: state.pathParameters['cohortId']!),
            ),
            GoRoute(
              path: '/trainer/cohorts/:cohortId/attendance',
              builder: (context, state) => Scaffold(body: Text('Attendance for ${state.pathParameters['cohortId']}')),
            ),
            GoRoute(
              path: '/trainer/cohorts/:cohortId/grading',
              builder: (context, state) => Scaffold(body: Text('Grading for ${state.pathParameters['cohortId']}')),
            ),
          ],
        );

        await tester.pumpWidget(ProviderScope(child: MaterialApp.router(routerConfig: router)));
        await tester.pumpAndSettle();

        expect(find.textContaining('Frontend Development'), findsWidgets);
        expect(find.text('1 student'), findsOneWidget);
        expect(find.text('Active'), findsOneWidget);
        expect(find.text('Aïcha Mballa'), findsOneWidget);
        // MockBackend seeds exactly 2 "present" attendance records for the
        // demo student in this cohort (modules 1 and 2) — see mock_backend.dart.
        expect(find.text('2/2 sessions'), findsOneWidget);

        await tester.tap(find.text('Attendance'));
        await tester.pumpAndSettle();
        expect(find.text('Attendance for cohort-fl7'), findsOneWidget);
      },
    );

    testWidgets('an empty cohort shows "no students enrolled" without blocking on it', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      await fakeFirestore.collection('trainings').doc('t1').set({
        'title': 'Empty Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 4,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('cohorts').doc('empty-cohort').set({
        'name': 'EC1',
        'trainingId': 't1',
        'trainerIds': <String>['t-1'],
        'studentIds': <String>[],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'upcoming',
        'maxCapacity': null,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });

      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (context, state) => const CohortRosterScreen(cohortId: 'empty-cohort')),
          GoRoute(
            path: '/trainer/cohorts/:cohortId/grading',
            builder: (context, state) => Scaffold(body: Text('Grading for ${state.pathParameters['cohortId']}')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cohortRepositoryProvider.overrideWithValue(
              CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore())),
            ),
            studentRepositoryProvider.overrideWithValue(
              StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
            ),
            attendanceRepositoryProvider.overrideWithValue(
              AttendanceRepository(service: service(fakeFirestore, 'attendance', AttendanceModel.fromFirestore, (a) => a.toFirestore())),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No students enrolled yet'), findsOneWidget);
      // The title still resolves fine even with no roster to show.
      expect(find.textContaining('Empty Track'), findsWidgets);

      await tester.tap(find.text('Grading'));
      await tester.pumpAndSettle();
      expect(find.text('Grading for empty-cohort'), findsOneWidget);
    });
  });

  group('Attendance Marking', () {
    const trainerUid = 'test-trainer-2';
    const trainingId2 = 'test-training-2';
    const cohortId2 = 'test-cohort-2';
    const student1 = 'student-a';
    const student2 = 'student-b';

    /// Builds an isolated cohort of 2 students and pumps
    /// [AttendanceMarkingScreen] for it. [existingAttendance] entries are
    /// written under `attendance/{id}` as-is, so callers control the doc id
    /// directly (needed to test the pre-fill-from-existing-record path).
    Future<FakeFirebaseFirestore> pumpAttendanceScreen(
      WidgetTester tester, {
      List<Map<String, dynamic>> existingAttendance = const [],
    }) async {
      final fakeFirestore = FakeFirebaseFirestore();
      await fakeFirestore.collection('trainers').doc(trainerUid).set({
        'name': 'Trainer Two',
        'email': 'trainer2@test.cm',
        'phone': '+237 600 00 00 01',
        'bio': null,
        'profilePhotoUrl': null,
        'specializations': <String>[],
        'assignedCohortIds': [cohortId2],
        'isLeadTrainer': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('trainings').doc(trainingId2).set({
        'title': 'Attendance Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 4,
        'prerequisites': <String>[],
        'curriculum': [
          {'order': 1, 'title': 'Module One', 'description': null},
        ],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      for (final (id, name) in [(student1, 'Student A'), (student2, 'Student B')]) {
        await fakeFirestore.collection('students').doc(id).set({
          'name': name,
          'email': '$id@test.cm',
          'phone': '+237 600 00 00 0${id == student1 ? 2 : 3}',
          'enrolledTracks': <String>[],
          'currentCohortId': null,
          'profilePhotoUrl': null,
          'status': 'active',
          'gender': null,
          'dateOfBirth': null,
          'city': null,
          'highestEducation': null,
          'isEmployed': null,
          'employer': null,
          'createdAt': Timestamp.now(),
        });
      }
      await fakeFirestore.collection('cohorts').doc(cohortId2).set({
        'name': 'AT1',
        'trainingId': trainingId2,
        'trainerIds': [trainerUid],
        'studentIds': [student1, student2],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'active',
        'maxCapacity': null,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });
      for (final record in existingAttendance) {
        final data = Map<String, dynamic>.from(record)..remove('id');
        await fakeFirestore.collection('attendance').doc(record['id'] as String).set(data);
      }

      final mockUser = MockUser(uid: trainerUid, email: 'trainer2@test.cm');
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const AttendanceMarkingScreen(cohortId: cohortId2)),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            trainerRepositoryProvider.overrideWithValue(
              TrainerRepository(service: service(fakeFirestore, 'trainers', TrainerModel.fromFirestore, (t) => t.toFirestore())),
            ),
            cohortRepositoryProvider.overrideWithValue(
              CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore())),
            ),
            studentRepositoryProvider.overrideWithValue(
              StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
            ),
            attendanceRepositoryProvider.overrideWithValue(
              AttendanceRepository(service: service(fakeFirestore, 'attendance', AttendanceModel.fromFirestore, (a) => a.toFirestore())),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets(
      'marking present then re-saving as absent updates the same record instead of duplicating',
      (tester) async {
        final fakeFirestore = await pumpAttendanceScreen(tester);

        // One "Present" chip per student row; tap Student A's (listed first).
        expect(find.text('Present'), findsNWidgets(2));
        await tester.tap(find.text('Present').first);
        await tester.pump();
        expect(find.text('Save Attendance (1/2)'), findsOneWidget);

        await tester.tap(find.text('Save Attendance (1/2)'));
        await tester.pumpAndSettle();
        // Let the confirmation SnackBar's own timer/animation fully clear so
        // it can't intercept the next tap's hit test.
        await tester.pump(const Duration(seconds: 5));

        final afterFirstSave = await fakeFirestore.collection('attendance').where('cohortId', isEqualTo: cohortId2).get();
        expect(afterFirstSave.docs, hasLength(1));
        expect(afterFirstSave.docs.first.data()['status'], 'present');
        expect(afterFirstSave.docs.first.data()['studentId'], student1);

        // Re-mark the same student Absent for the same date and save again.
        await tester.tap(find.text('Absent').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Attendance (1/2)'));
        await tester.pumpAndSettle();

        final afterSecondSave = await fakeFirestore.collection('attendance').where('cohortId', isEqualTo: cohortId2).get();
        expect(afterSecondSave.docs, hasLength(1)); // updated in place, not duplicated
        expect(afterSecondSave.docs.first.data()['status'], 'absent');
      },
    );

    testWidgets('a partial save only writes the students that were actually marked', (tester) async {
      final fakeFirestore = await pumpAttendanceScreen(tester);

      await tester.tap(find.text('Late').first); // Student A only
      await tester.pump();
      await tester.tap(find.text('Save Attendance (1/2)'));
      await tester.pumpAndSettle();

      final docs = await fakeFirestore.collection('attendance').where('cohortId', isEqualTo: cohortId2).get();
      expect(docs.docs, hasLength(1));
      expect(docs.docs.single.data()['studentId'], student1);
      expect(docs.docs.single.data()['status'], 'late');
    });

    testWidgets('reopening for a date with an existing record pre-fills the selection', (tester) async {
      final dateOnly = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      final dateKey = dateOnly.toIso8601String().split('T').first;

      await pumpAttendanceScreen(
        tester,
        existingAttendance: [
          {
            'id': '${cohortId2}_${student1}_$dateKey',
            'studentId': student1,
            'cohortId': cohortId2,
            'sessionDate': Timestamp.fromDate(dateOnly),
            'status': 'late',
            'markedByTrainerId': trainerUid,
            'moduleId': null,
            'notes': null,
            'createdAt': Timestamp.fromDate(dateOnly),
          },
        ],
      );

      // Pre-filled from the existing record without tapping anything.
      expect(find.text('Save Attendance (1/2)'), findsOneWidget);
    });
  });

  group('Grading & Evaluation', () {
    const trainerUid = 'test-trainer-3';
    const trainingId3 = 'test-training-3';
    const cohortId3 = 'test-cohort-3';
    const student1 = 'grade-student-a';
    const student2 = 'grade-student-b';

    /// Builds an isolated 2-student cohort and pumps
    /// [GradingEvaluationScreen] for it. [existingGrades]/
    /// [existingCertificates] entries are written under their own id as
    /// given, so callers control doc ids directly.
    Future<FakeFirebaseFirestore> pumpGradingScreen(
      WidgetTester tester, {
      List<Map<String, dynamic>> existingGrades = const [],
      List<Map<String, dynamic>> existingCertificates = const [],
    }) async {
      final fakeFirestore = FakeFirebaseFirestore();
      await fakeFirestore.collection('trainers').doc(trainerUid).set({
        'name': 'Trainer Three',
        'email': 'trainer3@test.cm',
        'phone': '+237 600 00 00 04',
        'bio': null,
        'profilePhotoUrl': null,
        'specializations': <String>[],
        'assignedCohortIds': [cohortId3],
        'isLeadTrainer': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('trainings').doc(trainingId3).set({
        'title': 'Grading Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      for (final (id, name) in [(student1, 'Grade Student A'), (student2, 'Grade Student B')]) {
        await fakeFirestore.collection('students').doc(id).set({
          'name': name,
          'email': '$id@test.cm',
          'phone': '+237 600 00 00 0${id == student1 ? 5 : 6}',
          'enrolledTracks': [trainingId3],
          'currentCohortId': cohortId3,
          'profilePhotoUrl': null,
          'status': 'active',
          'gender': null,
          'dateOfBirth': null,
          'city': null,
          'highestEducation': null,
          'isEmployed': null,
          'employer': null,
          'createdAt': Timestamp.now(),
        });
      }
      await fakeFirestore.collection('cohorts').doc(cohortId3).set({
        'name': 'GT1',
        'trainingId': trainingId3,
        'trainerIds': [trainerUid],
        'studentIds': [student1, student2],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'active',
        'maxCapacity': null,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });
      for (final grade in existingGrades) {
        final data = Map<String, dynamic>.from(grade)..remove('id');
        await fakeFirestore.collection('grades').doc(grade['id'] as String).set(data);
      }
      for (final certificate in existingCertificates) {
        final data = Map<String, dynamic>.from(certificate)..remove('id');
        await fakeFirestore.collection('certificates').doc(certificate['id'] as String).set(data);
      }

      final mockUser = MockUser(uid: trainerUid, email: 'trainer3@test.cm');
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const GradingEvaluationScreen(cohortId: cohortId3)),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            trainerRepositoryProvider.overrideWithValue(
              TrainerRepository(service: service(fakeFirestore, 'trainers', TrainerModel.fromFirestore, (t) => t.toFirestore())),
            ),
            cohortRepositoryProvider.overrideWithValue(
              CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore())),
            ),
            studentRepositoryProvider.overrideWithValue(
              StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
            ),
            gradeRepositoryProvider.overrideWithValue(
              GradeRepository(service: service(fakeFirestore, 'grades', GradeModel.fromFirestore, (g) => g.toFirestore())),
            ),
            certificateRepositoryProvider.overrideWithValue(
              CertificateRepository(service: service(fakeFirestore, 'certificates', CertificateModel.fromFirestore, (c) => c.toFirestore())),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets('marking a student Pass creates a grade record and unlocks a new certificate', (tester) async {
      final fakeFirestore = await pumpGradingScreen(tester);

      expect(find.text('Pass'), findsNWidgets(2)); // one per student row
      await tester.tap(find.text('Pass').first); // Student A, listed first
      await tester.pump();
      expect(find.text('Submit Evaluations (1/2)'), findsOneWidget);

      await tester.tap(find.text('Submit Evaluations (1/2)'));
      await tester.pumpAndSettle();

      final grades = await fakeFirestore.collection('grades').where('cohortId', isEqualTo: cohortId3).get();
      expect(grades.docs, hasLength(1));
      expect(grades.docs.first.data()['studentId'], student1);
      expect(grades.docs.first.data()['passed'], true);

      final certs = await fakeFirestore.collection('certificates').where('studentId', isEqualTo: student1).get();
      expect(certs.docs, hasLength(1));
      expect(certs.docs.first.data()['isUnlocked'], true);
      expect(certs.docs.first.data()['trainingId'], trainingId3);
      expect(certs.docs.first.data()['certificateNumber'], matches(RegExp(r'^TNT-\d{4}-\d{4}$')));
    });

    testWidgets('passing a student with an existing locked certificate updates it in place, not a duplicate', (tester) async {
      final fakeFirestore = await pumpGradingScreen(
        tester,
        existingCertificates: [
          {
            'id': 'existing-cert-1',
            'studentId': student1,
            'trainingId': trainingId3,
            'cohortId': cohortId3,
            'certificateNumber': '',
            'isUnlocked': false,
            'dateIssued': null,
            'pdfUrl': null,
            'qrCodeData': null,
            'createdAt': Timestamp.now(),
          },
        ],
      );

      await tester.tap(find.text('Pass').first);
      await tester.pump();
      await tester.tap(find.text('Submit Evaluations (1/2)'));
      await tester.pumpAndSettle();

      final certs = await fakeFirestore.collection('certificates').where('studentId', isEqualTo: student1).get();
      expect(certs.docs, hasLength(1)); // updated, not duplicated
      expect(certs.docs.first.id, 'existing-cert-1');
      expect(certs.docs.first.data()['isUnlocked'], true);
    });

    testWidgets('marking Fail does not touch an existing certificate', (tester) async {
      final fakeFirestore = await pumpGradingScreen(
        tester,
        existingCertificates: [
          {
            'id': 'existing-cert-2',
            'studentId': student1,
            'trainingId': trainingId3,
            'cohortId': cohortId3,
            'certificateNumber': 'TNT-2026-0001',
            'isUnlocked': false,
            'dateIssued': null,
            'pdfUrl': null,
            'qrCodeData': null,
            'createdAt': Timestamp.now(),
          },
        ],
      );

      await tester.tap(find.text('Fail').first);
      await tester.pump();
      await tester.tap(find.text('Submit Evaluations (1/2)'));
      await tester.pumpAndSettle();

      final cert = await fakeFirestore.collection('certificates').doc('existing-cert-2').get();
      expect(cert.data()!['isUnlocked'], false); // untouched
    });

    testWidgets('a partial submit only writes the student actually evaluated', (tester) async {
      final fakeFirestore = await pumpGradingScreen(tester);

      await tester.tap(find.text('Fail').first); // Student A only
      await tester.pump();
      await tester.tap(find.text('Submit Evaluations (1/2)'));
      await tester.pumpAndSettle();

      final grades = await fakeFirestore.collection('grades').where('cohortId', isEqualTo: cohortId3).get();
      expect(grades.docs, hasLength(1));
      expect(grades.docs.single.data()['studentId'], student1);
    });

    testWidgets('re-submitting the same student updates their grade record instead of duplicating', (tester) async {
      final fakeFirestore = await pumpGradingScreen(tester);

      await tester.tap(find.text('Pass').first);
      await tester.pump();
      await tester.tap(find.text('Submit Evaluations (1/2)'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5)); // let the confirmation SnackBar clear

      await tester.tap(find.text('Fail').first); // flip Student A to Fail
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Evaluations (1/2)'));
      await tester.pumpAndSettle();

      final grades = await fakeFirestore.collection('grades').where('cohortId', isEqualTo: cohortId3).get();
      expect(grades.docs, hasLength(1)); // updated, not duplicated
      expect(grades.docs.first.data()['passed'], false);
    });

    testWidgets(
      'a passing evaluation here unlocks the certificate shown on the student-side My Certificate screen',
      (tester) async {
        final fakeFirestore = await pumpGradingScreen(
          tester,
          existingCertificates: [
            {
              'id': 'existing-cert-3',
              'studentId': student1,
              'trainingId': trainingId3,
              'cohortId': cohortId3,
              'certificateNumber': '',
              'isUnlocked': false,
              'dateIssued': null,
              'pdfUrl': null,
              'qrCodeData': null,
              'createdAt': Timestamp.now(),
            },
          ],
        );

        await tester.tap(find.text('Pass').first);
        await tester.pump();
        await tester.tap(find.text('Submit Evaluations (1/2)'));
        await tester.pumpAndSettle();

        // Now pump the STUDENT-side screen signed in as that same student
        // and confirm it shows the certificate as unlocked. Unmount first —
        // pumping a new ProviderScope with a different override count
        // directly on top of the still-mounted trainer-side one updates it
        // in place instead of replacing it, which Riverpod rejects.
        await tester.pumpWidget(const SizedBox.shrink());
        final studentMockUser = MockUser(uid: student1, email: '$student1@test.cm');

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith((ref) => Stream.value(studentMockUser)),
              certificateRepositoryProvider.overrideWithValue(
                CertificateRepository(
                  service: service(fakeFirestore, 'certificates', CertificateModel.fromFirestore, (c) => c.toFirestore()),
                ),
              ),
              studentRepositoryProvider.overrideWithValue(
                StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
              ),
              cohortRepositoryProvider.overrideWithValue(
                CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
              ),
              trainingRepositoryProvider.overrideWithValue(
                TrainingRepository(service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore())),
              ),
            ],
            child: const MaterialApp(home: MyCertificateScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Issued'), findsOneWidget);
        expect(find.text('Will unlock once your training is marked complete'), findsNothing);
      },
    );
  });

  group('Materials Upload', () {
    const trainerUid = 'test-trainer-4';
    const trainingId4 = 'test-training-4';
    const cohortId4 = 'test-cohort-4';
    const studentUid = 'materials-student';

    Future<FakeFirebaseFirestore> pumpMaterialsUploadScreen(
      WidgetTester tester, {
      List<Map<String, dynamic>> existingMaterials = const [],
      MaterialFilePicker? pickFile,
      StorageService? storageService,
    }) async {
      final fakeFirestore = FakeFirebaseFirestore();
      await fakeFirestore.collection('trainers').doc(trainerUid).set({
        'name': 'Trainer Four',
        'email': 'trainer4@test.cm',
        'phone': '+237 600 00 00 07',
        'bio': null,
        'profilePhotoUrl': null,
        'specializations': <String>[],
        'assignedCohortIds': [cohortId4],
        'isLeadTrainer': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('trainings').doc(trainingId4).set({
        'title': 'Materials Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': [
          {'order': 1, 'title': 'Module One', 'description': null},
          {'order': 2, 'title': 'Module Two', 'description': null},
        ],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('cohorts').doc(cohortId4).set({
        'name': 'MT1',
        'trainingId': trainingId4,
        'trainerIds': [trainerUid],
        'studentIds': [studentUid],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'active',
        'maxCapacity': null,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('students').doc(studentUid).set({
        'name': 'Materials Student',
        'email': '$studentUid@test.cm',
        'phone': '+237 600 00 00 08',
        'enrolledTracks': [trainingId4],
        'currentCohortId': cohortId4,
        'profilePhotoUrl': null,
        'status': 'active',
        'gender': null,
        'dateOfBirth': null,
        'city': null,
        'highestEducation': null,
        'isEmployed': null,
        'employer': null,
        'createdAt': Timestamp.now(),
      });
      for (final material in existingMaterials) {
        await fakeFirestore.collection('materials').add(material);
      }

      final mockUser = MockUser(uid: trainerUid, email: 'trainer4@test.cm');
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (context, state) => const MaterialsUploadScreen(cohortId: cohortId4)),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            trainerRepositoryProvider.overrideWithValue(
              TrainerRepository(service: service(fakeFirestore, 'trainers', TrainerModel.fromFirestore, (t) => t.toFirestore())),
            ),
            cohortRepositoryProvider.overrideWithValue(
              CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore())),
            ),
            materialRepositoryProvider.overrideWithValue(
              MaterialRepository(service: service(fakeFirestore, 'materials', MaterialModel.fromFirestore, (m) => m.toFirestore())),
            ),
            if (pickFile != null) materialFilePickerProvider.overrideWithValue(pickFile),
            if (storageService != null) storageServiceProvider.overrideWithValue(storageService),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets('shows existing materials grouped by module', (tester) async {
      await pumpMaterialsUploadScreen(
        tester,
        existingMaterials: [
          {
            'trainingId': trainingId4,
            'moduleOrder': 1,
            'title': 'Slides One',
            'fileType': 'pdf',
            'fileUrl': 'https://example.com/slides-one',
            'uploadedByTrainerId': trainerUid,
            'uploadedAt': Timestamp.now(),
          },
          {
            'trainingId': trainingId4,
            'moduleOrder': 2,
            'title': 'Video Two',
            'fileType': 'video',
            'fileUrl': 'https://example.com/video-two',
            'uploadedByTrainerId': trainerUid,
            'uploadedAt': Timestamp.now(),
          },
        ],
      );

      expect(find.textContaining('Materials Track'), findsWidgets);
      expect(find.text('Module One'), findsOneWidget);
      expect(find.text('Slides One'), findsOneWidget);
      expect(find.text('Module Two'), findsOneWidget);
      expect(find.text('Video Two'), findsOneWidget);
    });

    testWidgets('an empty training shows "no materials uploaded yet"', (tester) async {
      await pumpMaterialsUploadScreen(tester);
      expect(find.text('No materials uploaded yet'), findsOneWidget);
    });

    testWidgets('adding a material writes it with the right fields and shows it immediately', (tester) async {
      final fakeFirestore = await pumpMaterialsUploadScreen(tester);

      await tester.tap(find.text('Add Material').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('External Link'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'New Resource');
      await tester.enterText(find.widgetWithText(TextFormField, 'Link (Google Drive, YouTube, etc.)'), 'https://example.com/new-resource');
      await tester.tap(find.widgetWithText(DropdownButtonFormField<int?>, 'Module'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Module Two').last); // dropdown menu entry
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Material').last); // the sheet's submit button
      await tester.pumpAndSettle();

      final docs = await fakeFirestore.collection('materials').where('trainingId', isEqualTo: trainingId4).get();
      expect(docs.docs, hasLength(1));
      expect(docs.docs.first.data()['title'], 'New Resource');
      expect(docs.docs.first.data()['moduleOrder'], 2);
      expect(docs.docs.first.data()['uploadedByTrainerId'], trainerUid);
      expect(docs.docs.first.data()['fileType'], 'link');

      expect(find.text('New Resource'), findsOneWidget);
      expect(find.text('Material added.'), findsOneWidget);
    });

    testWidgets('external link mode validates HTTPS URLs', (tester) async {
      final fakeFirestore = await pumpMaterialsUploadScreen(tester);

      await tester.tap(find.text('Add Material').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('External Link'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Bad Link');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Link (Google Drive, YouTube, etc.)'),
        'not-a-url',
      );
      await tester.tap(find.widgetWithText(DropdownButtonFormField<int?>, 'Module'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Module One').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Material').last);
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid HTTPS URL'), findsOneWidget);
      final docs = await fakeFirestore.collection('materials').where('trainingId', isEqualTo: trainingId4).get();
      expect(docs.docs, isEmpty);
    });

    testWidgets('upload file mode saves the URL returned by StorageService', (tester) async {
      final recordingStorage = _RecordingStorageService();
      final fakeFirestore = await pumpMaterialsUploadScreen(
        tester,
        pickFile: () async => const PickedMaterialFile(
          name: 'notes.pdf',
          size: 1234,
          bytes: [1, 2, 3, 4],
        ),
        storageService: recordingStorage,
      );

      await tester.tap(find.text('Add Material').first);
      await tester.pumpAndSettle();

      expect(find.text('Upload File'), findsOneWidget);
      expect(find.text('External Link'), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, 'Link (Google Drive, YouTube, etc.)'),
        findsNothing,
      );

      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Notes PDF');
      await tester.tap(find.widgetWithText(DropdownButtonFormField<int?>, 'Module'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Module One').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose File'));
      await tester.pumpAndSettle();

      expect(find.text('notes.pdf'), findsOneWidget);
      expect(find.text('1.2 KB'), findsOneWidget);
      expect(recordingStorage.uploadedUrl, isNull);

      await tester.tap(find.text('Add Material').last);
      await tester.pumpAndSettle();

      expect(recordingStorage.uploadedUrl, 'https://res.cloudinary.com/demo/notes.pdf');
      final docs = await fakeFirestore.collection('materials').where('trainingId', isEqualTo: trainingId4).get();
      expect(docs.docs, hasLength(1));
      expect(docs.docs.first.data()['title'], 'Notes PDF');
      expect(docs.docs.first.data()['fileType'], 'pdf');
      expect(docs.docs.first.data()['fileUrl'], 'https://res.cloudinary.com/demo/notes.pdf');
      expect(find.text('Notes PDF'), findsOneWidget);
    });

    testWidgets('deleting a material asks for confirmation, then removes it', (tester) async {
      final fakeFirestore = await pumpMaterialsUploadScreen(
        tester,
        existingMaterials: [
          {
            'trainingId': trainingId4,
            'moduleOrder': 1,
            'title': 'To Delete',
            'fileType': 'pdf',
            'fileUrl': 'https://example.com/to-delete',
            'uploadedByTrainerId': trainerUid,
            'uploadedAt': Timestamp.now(),
          },
        ],
      );

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this material?'), findsOneWidget);

      // Cancel first — confirms nothing is deleted on a dismissed dialog.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('To Delete'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      final docs = await fakeFirestore.collection('materials').where('trainingId', isEqualTo: trainingId4).get();
      expect(docs.docs, isEmpty);
      expect(find.text('To Delete'), findsNothing);
    });

    testWidgets(
      'a material added here is immediately visible on the student-side Materials screen',
      (tester) async {
        final fakeFirestore = await pumpMaterialsUploadScreen(tester);

        await tester.tap(find.text('Add Material').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('External Link'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Shared Resource');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Link (Google Drive, YouTube, etc.)'),
          'https://example.com/shared-resource',
        );
        await tester.tap(find.widgetWithText(DropdownButtonFormField<int?>, 'Module'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Module One').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Material').last);
        await tester.pumpAndSettle();

        // Unmount the trainer-side tree (different override count) before
        // pumping the student-side one — see the Grading & Evaluation
        // cross-screen test above for why.
        await tester.pumpWidget(const SizedBox.shrink());
        final studentMockUser = MockUser(uid: studentUid, email: '$studentUid@test.cm');

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith((ref) => Stream.value(studentMockUser)),
              studentRepositoryProvider.overrideWithValue(
                StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
              ),
              cohortRepositoryProvider.overrideWithValue(
                CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
              ),
              trainingRepositoryProvider.overrideWithValue(
                TrainingRepository(service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore())),
              ),
              materialRepositoryProvider.overrideWithValue(
                MaterialRepository(service: service(fakeFirestore, 'materials', MaterialModel.fromFirestore, (m) => m.toFirestore())),
              ),
            ],
            child: const MaterialApp(home: MaterialsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Shared Resource'), findsOneWidget);
      },
    );
  });
}
