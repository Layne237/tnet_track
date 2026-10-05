import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/application_model.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/application_repository.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/features/staff/screens/applications_inbox_screen.dart';
import 'package:tnet_track/features/staff/screens/staff_home_screen.dart';
import 'package:tnet_track/features/staff/screens/student_registry_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/staff_provider.dart';
import 'package:tnet_track/providers/student_provider.dart' show trainingRepositoryProvider, studentRepositoryProvider;
import 'package:tnet_track/providers/trainer_provider.dart' show cohortRepositoryProvider;

FirestoreService<T> service<T>(
  FakeFirebaseFirestore firestore,
  String path,
  T Function(DocumentSnapshot<Map<String, dynamic>>) from,
  Map<String, dynamic> Function(T) to,
) {
  return FirestoreService<T>(collectionPath: path, fromFirestore: from, toFirestore: to, firestore: firestore);
}

void main() {
  testWidgets('against the real seeded MockBackend data: greeting, and the real 1 active / 1 upcoming / 0 pending counts', (
    tester,
  ) async {
    await MockBackend.seedIfNeeded();
    final mockUser = MockUser(uid: 'demo-staff', email: MockBackend.demoStaffEmail);

    String? pushedLocation;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (context, state) => const StaffHomeScreen()),
        GoRoute(
          path: '/staff/applications',
          builder: (context, state) {
            pushedLocation = '/staff/applications';
            return const Scaffold(body: Text('Applications Inbox'));
          },
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser))],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hi, Brice 👋'), findsOneWidget);
    // 3 "submitted" applications are seeded for the staff demo account to
    // review (see MockBackend._seed()'s `applications` block).
    expect(find.text('3'), findsOneWidget); // Pending Applications
    expect(find.text('1'), findsNWidgets(2)); // Active Cohorts (FL7) and Upcoming Cohorts (DA3)

    await tester.tap(find.text('Pending Applications'));
    await tester.pumpAndSettle();
    expect(pushedLocation, '/staff/applications');
    expect(find.text('Applications Inbox'), findsOneWidget);
  });

  testWidgets(
    'counts only submitted applications as pending, and correctly splits active vs upcoming cohorts',
    (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      const staffUid = 'test-staff';
      await fakeFirestore.collection('users').doc(staffUid).set({
        'email': 'staff@test.cm',
        'fullName': 'Test Staffer',
        'phone': '+237 600 00 00 09',
        'role': 'staff',
      });

      // 2 submitted (should count), 1 rejected (should not).
      for (final (code, status) in [('A1', 'submitted'), ('A2', 'submitted'), ('A3', 'rejected')]) {
        await fakeFirestore.collection('applications').add({
          'referenceCode': code,
          'applicantName': 'Applicant $code',
          'email': '$code@test.cm',
          'phone': '+237 600 00 00 10',
          'trainingId': 'training-x',
          'preferredCohortId': null,
          'status': status,
          'gender': null,
          'dateOfBirth': null,
          'city': null,
          'highestEducation': null,
          'motivationNote': null,
          'reviewedByStaffId': null,
          'reviewedAt': null,
          'submittedAt': Timestamp.now(),
        });
      }

      // 2 active, 1 upcoming, 1 completed (completed shouldn't count toward either stat).
      for (final (id, status) in [('c1', 'active'), ('c2', 'active'), ('c3', 'upcoming'), ('c4', 'completed')]) {
        await fakeFirestore.collection('cohorts').doc(id).set({
          'name': id,
          'trainingId': 'training-x',
          'trainerIds': <String>[],
          'studentIds': <String>[],
          'startDate': Timestamp.now(),
          'endDate': Timestamp.now(),
          'status': status,
          'maxCapacity': null,
          'location': null,
          'schedule': null,
          'createdAt': Timestamp.now(),
        });
      }

      final mockUser = MockUser(uid: staffUid, email: 'staff@test.cm');
      final router = GoRouter(
        routes: [GoRoute(path: '/', builder: (context, state) => const StaffHomeScreen())],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            // currentStaffProfileProvider reads via authServiceProvider, not
            // a repository provider — without this override it falls back
            // to AuthService()'s own default firestore (the shared mock
            // singleton), missing this test's isolated staff user doc.
            authServiceProvider.overrideWithValue(AuthService(firestore: fakeFirestore)),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(fakeFirestore, 'applications', ApplicationModel.fromFirestore, (a) => a.toFirestore()),
              ),
            ),
            cohortRepositoryProvider.overrideWithValue(
              CohortRepository(service: service(fakeFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore())),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hi, Test 👋'), findsOneWidget);
      expect(find.text('2'), findsNWidgets(2)); // Pending Applications (2 submitted) and Active Cohorts (2)
      expect(find.text('1'), findsOneWidget); // Upcoming Cohorts — the completed one doesn't count toward either
    },
  );

  testWidgets('the pending-applications count resolves independently of the cohort counts (and vice versa)', (
    tester,
  ) async {
    // Two fully separate fake backends — proves each stat is wired to its
    // own stream rather than accidentally sharing state, which is the
    // precondition for "one tile's data problem can't affect another's"
    // (Cohort Roster's attendance-summary isolation applies the same way).
    final applicationsFirestore = FakeFirebaseFirestore();
    final cohortsFirestore = FakeFirebaseFirestore();
    const staffUid = 'test-staff-2';
    await applicationsFirestore.collection('users').doc(staffUid).set({
      'email': 'staff2@test.cm',
      'fullName': 'Resilient Staffer',
      'phone': '+237 600 00 00 11',
      'role': 'staff',
    });
    await applicationsFirestore.collection('applications').add({
      'referenceCode': 'A1',
      'applicantName': 'Applicant A1',
      'email': 'a1@test.cm',
      'phone': '+237 600 00 00 12',
      'trainingId': 'training-x',
      'preferredCohortId': null,
      'status': 'submitted',
      'gender': null,
      'dateOfBirth': null,
      'city': null,
      'highestEducation': null,
      'motivationNote': null,
      'reviewedByStaffId': null,
      'reviewedAt': null,
      'submittedAt': Timestamp.now(),
    });
    // cohortsFirestore is left with zero cohorts — Active/Upcoming should
    // both resolve to "0", not loading forever or breaking the other tile.

    final mockUser = MockUser(uid: staffUid, email: 'staff2@test.cm');
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (context, state) => const StaffHomeScreen())],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
          authServiceProvider.overrideWithValue(AuthService(firestore: applicationsFirestore)),
          applicationRepositoryProvider.overrideWithValue(
            ApplicationRepository(
              service: service(applicationsFirestore, 'applications', ApplicationModel.fromFirestore, (a) => a.toFirestore()),
            ),
          ),
          cohortRepositoryProvider.overrideWithValue(
            CohortRepository(
              service: service(cohortsFirestore, 'cohorts', CohortModel.fromFirestore, (c) => c.toFirestore()),
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pending Applications'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // the one submitted application
    expect(find.text('0'), findsNWidgets(2)); // Active and Upcoming Cohorts, correctly empty
  });

  group('Applications Inbox', () {
    testWidgets('all 3 seeded submitted applications show up in the New tab', (tester) async {
      await MockBackend.seedIfNeeded();
      final mockUser = MockUser(uid: 'demo-staff', email: MockBackend.demoStaffEmail);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser))],
          child: const MaterialApp(home: ApplicationsInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fabrice Mbarga'), findsOneWidget);
      expect(find.text('Larissa Ebodé'), findsOneWidget);
      expect(find.text('Steve Talla'), findsOneWidget);
      expect(find.text('Approve'), findsNWidgets(3));
    });

    Future<FakeFirebaseFirestore> pumpInboxWithOneApplication(WidgetTester tester, {String? motivationNote}) async {
      final fakeFirestore = FakeFirebaseFirestore();
      const staffUid = 'inbox-staff';
      await fakeFirestore.collection('users').doc(staffUid).set({
        'email': 'inbox-staff@test.cm',
        'fullName': 'Inbox Staffer',
        'phone': '+237 600 00 00 20',
        'role': 'staff',
      });
      await fakeFirestore.collection('trainings').doc('training-x').set({
        'title': 'Inbox Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('applications').doc('app-1').set({
        'referenceCode': 'TNT-X-0001',
        'applicantName': 'Jordan Mballa',
        'email': 'jordan@test.cm',
        'phone': '+237 600 00 00 21',
        'trainingId': 'training-x',
        'preferredCohortId': null,
        'status': 'submitted',
        'gender': null,
        'dateOfBirth': null,
        'city': null,
        'highestEducation': null,
        'motivationNote': motivationNote,
        'reviewedByStaffId': null,
        'reviewedAt': null,
        'submittedAt': Timestamp.now(),
      });

      final mockUser = MockUser(uid: staffUid, email: 'inbox-staff@test.cm');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(fakeFirestore, 'applications', ApplicationModel.fromFirestore, (a) => a.toFirestore()),
              ),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(
                service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore()),
              ),
            ),
          ],
          child: const MaterialApp(home: ApplicationsInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets(
      'approving moves the application from New to Reviewed (badged Approved) with no manual refresh, and sets reviewedByStaffId/reviewedAt',
      (tester) async {
        final fakeFirestore = await pumpInboxWithOneApplication(tester, motivationNote: 'Excited to learn.');

        expect(find.text('Jordan Mballa'), findsOneWidget);
        expect(find.text('Excited to learn.'), findsOneWidget);

        await tester.tap(find.text('Approve'));
        await tester.pumpAndSettle();

        // Gone from New — no confirmation dialog needed for Approve, and no
        // manual refresh call anywhere in _setStatus; this is purely the
        // live stream re-querying after the status write.
        expect(find.text('Jordan Mballa'), findsNothing);
        expect(find.text('Application approved.'), findsOneWidget);

        final doc = await fakeFirestore.collection('applications').doc('app-1').get();
        expect(doc.data()!['status'], 'approved');
        expect(doc.data()!['reviewedByStaffId'], 'inbox-staff');
        expect(doc.data()!['reviewedAt'], isNotNull);

        await tester.tap(find.text('Reviewed'));
        await tester.pumpAndSettle();

        expect(find.text('Jordan Mballa'), findsOneWidget);
        expect(find.text('Approved'), findsOneWidget);
      },
    );

    testWidgets('rejecting asks for confirmation first; cancelling leaves it in New untouched', (tester) async {
      final fakeFirestore = await pumpInboxWithOneApplication(tester);

      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Reject this application?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Jordan Mballa'), findsOneWidget); // still in New
      final doc = await fakeFirestore.collection('applications').doc('app-1').get();
      expect(doc.data()!['status'], 'submitted'); // untouched
    });

    testWidgets('confirming rejection moves the application to Reviewed, badged Rejected', (tester) async {
      final fakeFirestore = await pumpInboxWithOneApplication(tester);

      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject').last); // the dialog's own Reject button
      await tester.pumpAndSettle();

      expect(find.text('Jordan Mballa'), findsNothing);
      final doc = await fakeFirestore.collection('applications').doc('app-1').get();
      expect(doc.data()!['status'], 'rejected');

      await tester.tap(find.text('Reviewed'));
      await tester.pumpAndSettle();
      expect(find.text('Rejected'), findsOneWidget);
    });

    testWidgets('both tabs show their own empty state when there is nothing to show', (tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      const staffUid = 'empty-inbox-staff';
      await fakeFirestore.collection('users').doc(staffUid).set({
        'email': 'empty@test.cm',
        'fullName': 'Empty Staffer',
        'phone': '+237 600 00 00 22',
        'role': 'staff',
      });
      final mockUser = MockUser(uid: staffUid, email: 'empty@test.cm');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(fakeFirestore, 'applications', ApplicationModel.fromFirestore, (a) => a.toFirestore()),
              ),
            ),
          ],
          child: const MaterialApp(home: ApplicationsInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No new applications'), findsOneWidget);

      await tester.tap(find.text('Reviewed'));
      await tester.pumpAndSettle();
      expect(find.text('No reviewed applications yet'), findsOneWidget);
    });
  });

  group('Student Registry', () {
    testWidgets('against the real seeded MockBackend data: all 3 seeded students show up', (tester) async {
      await MockBackend.seedIfNeeded();
      final mockUser = MockUser(uid: 'demo-staff', email: MockBackend.demoStaffEmail);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser))],
          child: const MaterialApp(home: StudentRegistryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aïcha Mballa'), findsOneWidget);
      expect(find.text('Hervé Nkoulou'), findsOneWidget);
      expect(find.text('Sandrine Eyenga'), findsOneWidget);
    });

    Future<FakeFirebaseFirestore> pumpRegistryWithStudents(WidgetTester tester) async {
      final fakeFirestore = FakeFirebaseFirestore();
      const staffUid = 'registry-staff';
      await fakeFirestore.collection('users').doc(staffUid).set({
        'email': 'registry-staff@test.cm',
        'fullName': 'Registry Staffer',
        'phone': '+237 600 00 00 30',
        'role': 'staff',
      });
      await fakeFirestore.collection('trainings').doc('training-fe').set({
        'title': 'Frontend Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('trainings').doc('training-da').set({
        'title': 'Data Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });

      const students = [
        (id: 's1', name: 'Alice Fotso', track: 'training-fe', status: 'active', cohortId: 'cohort-1'),
        (id: 's2', name: 'Bruno Mballa', track: 'training-fe', status: 'completed', cohortId: null),
        (id: 's3', name: 'Alice Ngo', track: 'training-da', status: 'active', cohortId: 'cohort-2'),
      ];
      for (final student in students) {
        await fakeFirestore.collection('students').doc(student.id).set({
          'name': student.name,
          'email': '${student.id}@test.cm',
          'phone': '+237 600 00 00 3${student.id}',
          'enrolledTracks': [student.track],
          'currentCohortId': student.cohortId,
          'profilePhotoUrl': null,
          'status': student.status,
          'gender': null,
          'dateOfBirth': null,
          'city': null,
          'highestEducation': null,
          'isEmployed': null,
          'employer': null,
          'createdAt': Timestamp.now(),
        });
      }

      final mockUser = MockUser(uid: staffUid, email: 'registry-staff@test.cm');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            studentRepositoryProvider.overrideWithValue(
              StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(
                service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore()),
              ),
            ),
          ],
          child: const MaterialApp(home: StudentRegistryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets('search, track filter, and status filter all narrow the list together, not independently', (
      tester,
    ) async {
      await pumpRegistryWithStudents(tester);

      // Unfiltered: all 3.
      expect(find.text('Alice Fotso'), findsOneWidget);
      expect(find.text('Bruno Mballa'), findsOneWidget);
      expect(find.text('Alice Ngo'), findsOneWidget);

      // Search alone: "Alice" matches 2 of the 3 (Fotso and Ngo), not Bruno.
      await tester.enterText(find.byType(TextField), 'Alice');
      await tester.pumpAndSettle();
      expect(find.text('Alice Fotso'), findsOneWidget);
      expect(find.text('Alice Ngo'), findsOneWidget);
      expect(find.text('Bruno Mballa'), findsNothing);

      // Search "Alice" + track filter "Frontend Track": only Alice Fotso —
      // Alice Ngo is on the Data track, so the two filters combine with AND,
      // they don't just independently override each other.
      await tester.tap(find.widgetWithText(DropdownButtonFormField<String?>, 'All').first); // Track dropdown
      await tester.pumpAndSettle();
      await tester.tap(find.text('Frontend Track').last);
      await tester.pumpAndSettle();

      expect(find.text('Alice Fotso'), findsOneWidget);
      expect(find.text('Alice Ngo'), findsNothing);
      expect(find.text('Bruno Mballa'), findsNothing);

      // Clear search, keep the track filter, add a status filter: Frontend
      // Track + "Completed" should leave only Bruno (active Alice Fotso
      // excluded), proving the search box isn't what's doing the filtering.
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(DropdownButtonFormField<EnrollmentStatus?>, 'All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completed').last);
      await tester.pumpAndSettle();

      expect(find.text('Bruno Mballa'), findsOneWidget);
      expect(find.text('Alice Fotso'), findsNothing);
      expect(find.text('Alice Ngo'), findsNothing);
    });

    testWidgets('no matches is shown distinctly from a genuinely empty registry', (tester) async {
      await pumpRegistryWithStudents(tester);

      await tester.enterText(find.byType(TextField), 'Nobody Named This');
      await tester.pumpAndSettle();

      expect(find.text('No matches'), findsOneWidget);
      expect(find.text('No students yet'), findsNothing); // registry isn't actually empty
    });

    testWidgets('tapping a student opens a read-only detail sheet; Assign to Cohort only shows when unassigned', (
      tester,
    ) async {
      await pumpRegistryWithStudents(tester);

      // Bruno has no currentCohortId.
      await tester.tap(find.text('Bruno Mballa'));
      await tester.pumpAndSettle();
      expect(find.text('Completed'), findsWidgets); // status badge in the sheet
      expect(find.text('Assign to Cohort'), findsOneWidget);

      // Dismiss by tapping the scrim above the sheet (showModalBottomSheet is
      // dismissible by default) — tap a point near the top of the screen,
      // outside the sheet's own content.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Alice Fotso has a currentCohortId — no Assign to Cohort action.
      await tester.tap(find.text('Alice Fotso'));
      await tester.pumpAndSettle();
      expect(find.text('Assign to Cohort'), findsNothing);
    });

    testWidgets('tapping Assign to Cohort navigates to the correct per-student route', (tester) async {
      final fakeFirestore = await pumpRegistryWithStudents(tester);

      final router = GoRouter(
        initialLocation: '/students',
        routes: [
          GoRoute(path: '/students', builder: (context, state) => const StudentRegistryScreen()),
          GoRoute(
            path: '/staff/students/:studentId/assign-cohort',
            builder: (context, state) => Scaffold(body: Text('Assign for ${state.pathParameters['studentId']}')),
          ),
        ],
      );
      final mockUser = MockUser(uid: 'registry-staff', email: 'registry-staff@test.cm');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
            studentRepositoryProvider.overrideWithValue(
              StudentRepository(service: service(fakeFirestore, 'students', StudentModel.fromFirestore, (s) => s.toFirestore())),
            ),
            trainingRepositoryProvider.overrideWithValue(
              TrainingRepository(
                service: service(fakeFirestore, 'trainings', TrainingModel.fromFirestore, (t) => t.toFirestore()),
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bruno Mballa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign to Cohort'));
      await tester.pumpAndSettle();

      expect(find.text('Assign for s2'), findsOneWidget);
    });
  });
}
