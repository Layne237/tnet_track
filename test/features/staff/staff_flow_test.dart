import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/announcement_model.dart';
import 'package:tnet_track/data/models/application_model.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/trainer_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/announcement_repository.dart';
import 'package:tnet_track/data/repositories/application_repository.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/trainer_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/features/staff/screens/announcement_composer_screen.dart';
import 'package:tnet_track/features/staff/screens/applications_inbox_screen.dart';
import 'package:tnet_track/features/staff/screens/assign_cohort_screen.dart';
import 'package:tnet_track/features/staff/screens/staff_home_screen.dart';
import 'package:tnet_track/features/staff/screens/student_registry_screen.dart';
import 'package:tnet_track/features/student/screens/announcements_screen.dart';
import 'package:tnet_track/features/student/screens/student_home_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/staff_provider.dart';
import 'package:tnet_track/providers/student_provider.dart'
    show trainingRepositoryProvider, studentRepositoryProvider;
import 'package:tnet_track/providers/trainer_provider.dart'
    show cohortRepositoryProvider, trainerRepositoryProvider;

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

void main() {
  testWidgets(
    'against the real seeded MockBackend data: greeting, and the real 1 active / 1 upcoming / 0 pending counts',
    (tester) async {
      await MockBackend.seedIfNeeded();
      final mockUser = MockUser(
        uid: 'demo-staff',
        email: MockBackend.demoStaffEmail,
      );

      String? pushedLocation;
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const StaffHomeScreen(),
          ),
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
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hi, Brice 👋'), findsOneWidget);
      // 3 "submitted" applications are seeded for the staff demo account to
      // review (see MockBackend._seed()'s `applications` block).
      expect(find.text('3'), findsOneWidget); // Pending Applications
      expect(
        find.text('1'),
        findsNWidgets(2),
      ); // Active Cohorts (FL7) and Upcoming Cohorts (DA3)

      await tester.tap(find.text('Pending Applications'));
      await tester.pumpAndSettle();
      expect(pushedLocation, '/staff/applications');
      expect(find.text('Applications Inbox'), findsOneWidget);
    },
  );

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
      for (final (code, status) in [
        ('A1', 'submitted'),
        ('A2', 'submitted'),
        ('A3', 'rejected'),
      ]) {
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
      for (final (id, status) in [
        ('c1', 'active'),
        ('c2', 'active'),
        ('c3', 'upcoming'),
        ('c4', 'completed'),
      ]) {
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
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const StaffHomeScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
            // currentStaffProfileProvider reads via authServiceProvider, not
            // a repository provider — without this override it falls back
            // to AuthService()'s own default firestore (the shared mock
            // singleton), missing this test's isolated staff user doc.
            authServiceProvider.overrideWithValue(
              AuthService(firestore: fakeFirestore),
            ),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(
                  fakeFirestore,
                  'applications',
                  ApplicationModel.fromFirestore,
                  (a) => a.toFirestore(),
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
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hi, Test 👋'), findsOneWidget);
      expect(
        find.text('2'),
        findsNWidgets(2),
      ); // Pending Applications (2 submitted) and Active Cohorts (2)
      expect(
        find.text('1'),
        findsOneWidget,
      ); // Upcoming Cohorts — the completed one doesn't count toward either
    },
  );

  testWidgets(
    'the pending-applications count resolves independently of the cohort counts (and vice versa)',
    (tester) async {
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
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const StaffHomeScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
            authServiceProvider.overrideWithValue(
              AuthService(firestore: applicationsFirestore),
            ),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(
                  applicationsFirestore,
                  'applications',
                  ApplicationModel.fromFirestore,
                  (a) => a.toFirestore(),
                ),
              ),
            ),
            cohortRepositoryProvider.overrideWithValue(
              CohortRepository(
                service: service(
                  cohortsFirestore,
                  'cohorts',
                  CohortModel.fromFirestore,
                  (c) => c.toFirestore(),
                ),
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pending Applications'), findsOneWidget);
      expect(find.text('1'), findsOneWidget); // the one submitted application
      expect(
        find.text('0'),
        findsNWidgets(2),
      ); // Active and Upcoming Cohorts, correctly empty
    },
  );

  group('Applications Inbox', () {
    testWidgets('all 3 seeded submitted applications show up in the New tab', (
      tester,
    ) async {
      await MockBackend.seedIfNeeded();
      final mockUser = MockUser(
        uid: 'demo-staff',
        email: MockBackend.demoStaffEmail,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
          ],
          child: const MaterialApp(home: ApplicationsInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fabrice Mbarga'), findsOneWidget);
      expect(find.text('Larissa Ebodé'), findsOneWidget);
      expect(find.text('Steve Talla'), findsOneWidget);
      expect(find.text('Approve'), findsNWidgets(3));
    });

    Future<FakeFirebaseFirestore> pumpInboxWithOneApplication(
      WidgetTester tester, {
      String? motivationNote,
    }) async {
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
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(
                  fakeFirestore,
                  'applications',
                  ApplicationModel.fromFirestore,
                  (a) => a.toFirestore(),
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
          child: const MaterialApp(home: ApplicationsInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets(
      'approving moves the application from New to Reviewed (badged Approved) with no manual refresh, and sets reviewedByStaffId/reviewedAt',
      (tester) async {
        final fakeFirestore = await pumpInboxWithOneApplication(
          tester,
          motivationNote: 'Excited to learn.',
        );

        expect(find.text('Jordan Mballa'), findsOneWidget);
        expect(find.text('Excited to learn.'), findsOneWidget);

        await tester.tap(find.text('Approve'));
        await tester.pumpAndSettle();

        // Gone from New — no confirmation dialog needed for Approve, and no
        // manual refresh call anywhere in _setStatus; this is purely the
        // live stream re-querying after the status write.
        expect(find.text('Jordan Mballa'), findsNothing);
        expect(find.text('Application approved.'), findsOneWidget);

        final doc = await fakeFirestore
            .collection('applications')
            .doc('app-1')
            .get();
        expect(doc.data()!['status'], 'approved');
        expect(doc.data()!['reviewedByStaffId'], 'inbox-staff');
        expect(doc.data()!['reviewedAt'], isNotNull);

        await tester.tap(find.text('Reviewed'));
        await tester.pumpAndSettle();

        expect(find.text('Jordan Mballa'), findsOneWidget);
        expect(find.text('Approved'), findsOneWidget);
      },
    );

    testWidgets(
      'rejecting asks for confirmation first; cancelling leaves it in New untouched',
      (tester) async {
        final fakeFirestore = await pumpInboxWithOneApplication(tester);

        await tester.tap(find.text('Reject'));
        await tester.pumpAndSettle();
        expect(find.text('Reject this application?'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(find.text('Jordan Mballa'), findsOneWidget); // still in New
        final doc = await fakeFirestore
            .collection('applications')
            .doc('app-1')
            .get();
        expect(doc.data()!['status'], 'submitted'); // untouched
      },
    );

    testWidgets(
      'confirming rejection moves the application to Reviewed, badged Rejected',
      (tester) async {
        final fakeFirestore = await pumpInboxWithOneApplication(tester);

        await tester.tap(find.text('Reject'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text('Reject').last,
        ); // the dialog's own Reject button
        await tester.pumpAndSettle();

        expect(find.text('Jordan Mballa'), findsNothing);
        final doc = await fakeFirestore
            .collection('applications')
            .doc('app-1')
            .get();
        expect(doc.data()!['status'], 'rejected');

        await tester.tap(find.text('Reviewed'));
        await tester.pumpAndSettle();
        expect(find.text('Rejected'), findsOneWidget);
      },
    );

    testWidgets(
      'both tabs show their own empty state when there is nothing to show',
      (tester) async {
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
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
              applicationRepositoryProvider.overrideWithValue(
                ApplicationRepository(
                  service: service(
                    fakeFirestore,
                    'applications',
                    ApplicationModel.fromFirestore,
                    (a) => a.toFirestore(),
                  ),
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
      },
    );
  });

  group('Student Registry', () {
    testWidgets(
      'against the real seeded MockBackend data: all 3 seeded students show up',
      (tester) async {
        await MockBackend.seedIfNeeded();
        final mockUser = MockUser(
          uid: 'demo-staff',
          email: MockBackend.demoStaffEmail,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
            ],
            child: const MaterialApp(home: StudentRegistryScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // The registry now also carries Screen 26's demo history (32 extra
        // alphabetically-sorted students), so these 3 names can land well
        // below the fold in the test's fixed viewport — scroll to each one
        // rather than assuming it's already built/visible. `find.byType(
        // Scrollable)` alone is ambiguous here (the search TextField has
        // its own internal Scrollable too), so target the results list
        // specifically.
        final resultsList = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Aïcha Mballa'),
          200,
          scrollable: resultsList,
        );
        expect(find.text('Aïcha Mballa'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Hervé Nkoulou'),
          200,
          scrollable: resultsList,
        );
        expect(find.text('Hervé Nkoulou'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Sandrine Eyenga'),
          200,
          scrollable: resultsList,
        );
        expect(find.text('Sandrine Eyenga'), findsOneWidget);
      },
    );

    Future<FakeFirebaseFirestore> pumpRegistryWithStudents(
      WidgetTester tester,
    ) async {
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
        (
          id: 's1',
          name: 'Alice Fotso',
          track: 'training-fe',
          status: 'active',
          cohortId: 'cohort-1',
        ),
        (
          id: 's2',
          name: 'Bruno Mballa',
          track: 'training-fe',
          status: 'completed',
          cohortId: null,
        ),
        (
          id: 's3',
          name: 'Alice Ngo',
          track: 'training-da',
          status: 'active',
          cohortId: 'cohort-2',
        ),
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
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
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
          child: const MaterialApp(home: StudentRegistryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return fakeFirestore;
    }

    testWidgets(
      'search, track filter, and status filter all narrow the list together, not independently',
      (tester) async {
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
        await tester.tap(
          find.widgetWithText(DropdownButtonFormField<String?>, 'All').first,
        ); // Track dropdown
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
        await tester.tap(
          find.widgetWithText(
            DropdownButtonFormField<EnrollmentStatus?>,
            'All',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Completed').last);
        await tester.pumpAndSettle();

        expect(find.text('Bruno Mballa'), findsOneWidget);
        expect(find.text('Alice Fotso'), findsNothing);
        expect(find.text('Alice Ngo'), findsNothing);
      },
    );

    testWidgets(
      'no matches is shown distinctly from a genuinely empty registry',
      (tester) async {
        await pumpRegistryWithStudents(tester);

        await tester.enterText(find.byType(TextField), 'Nobody Named This');
        await tester.pumpAndSettle();

        expect(find.text('No matches'), findsOneWidget);
        expect(
          find.text('No students yet'),
          findsNothing,
        ); // registry isn't actually empty
      },
    );

    testWidgets(
      'tapping a student opens a read-only detail sheet; Assign to Cohort only shows when unassigned',
      (tester) async {
        await pumpRegistryWithStudents(tester);

        // Bruno has no currentCohortId.
        await tester.tap(find.text('Bruno Mballa'));
        await tester.pumpAndSettle();
        expect(
          find.text('Completed'),
          findsWidgets,
        ); // status badge in the sheet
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
      },
    );

    testWidgets(
      'tapping Assign to Cohort navigates to the correct per-student route',
      (tester) async {
        final fakeFirestore = await pumpRegistryWithStudents(tester);

        final router = GoRouter(
          initialLocation: '/students',
          routes: [
            GoRoute(
              path: '/students',
              builder: (context, state) => const StudentRegistryScreen(),
            ),
            GoRoute(
              path: '/staff/students/:studentId/assign-cohort',
              builder: (context, state) => Scaffold(
                body: Text('Assign for ${state.pathParameters['studentId']}'),
              ),
            ),
          ],
        );
        final mockUser = MockUser(
          uid: 'registry-staff',
          email: 'registry-staff@test.cm',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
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
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Bruno Mballa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Assign to Cohort'));
        await tester.pumpAndSettle();

        expect(find.text('Assign for s2'), findsOneWidget);
      },
    );
  });

  group('Assign to Cohort', () {
    // AssignCohortScreen's success path calls `context.pop()` (go_router),
    // which throws "There is nothing to pop" on a single-page stack — so
    // any test that completes a successful assign needs a real 2-page
    // GoRouter stack (a base route plus the assign route pushed onto it),
    // not a bare `MaterialApp(home: ...)`. Tests that never reach a
    // successful assign (not-found states, a disabled-full-cohort check)
    // don't need this.
    Future<
      ({
        FakeFirebaseFirestore firestore,
        String applicationId,
        String cohortId,
        GoRouter router,
      })
    >
    pumpAssignFromApplication(
      WidgetTester tester, {
      String? matchedUserEmail,
    }) async {
      final fakeFirestore = FakeFirebaseFirestore();
      const staffUid = 'assign-staff';
      await fakeFirestore.collection('users').doc(staffUid).set({
        'email': 'assign-staff@test.cm',
        'fullName': 'Assign Staffer',
        'phone': '+237 600 00 00 50',
        'role': 'staff',
      });
      if (matchedUserEmail != null) {
        await fakeFirestore.collection('users').doc('matched-uid').set({
          'email': matchedUserEmail,
          'fullName': 'Nouvel Applicant',
          'phone': '+237 600 00 00 51',
          'role': 'student',
        });
      }
      await fakeFirestore.collection('trainings').doc('training-x').set({
        'title': 'Test Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      const cohortId = 'cohort-x';
      await fakeFirestore.collection('cohorts').doc(cohortId).set({
        'name': 'X1',
        'trainingId': 'training-x',
        'trainerIds': <String>[],
        'studentIds': <String>[],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'upcoming',
        'maxCapacity': 5,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });
      const applicationId = 'app-assign-1';
      await fakeFirestore.collection('applications').doc(applicationId).set({
        'referenceCode': 'TNT-X-0099',
        'applicantName': 'Nouvel Applicant',
        'email': matchedUserEmail ?? 'nouvel.applicant@test.cm',
        'phone': '+237 600 00 00 52',
        'trainingId': 'training-x',
        'preferredCohortId': cohortId,
        'status': 'approved',
        'gender': null,
        'dateOfBirth': null,
        'city': null,
        'highestEducation': null,
        'motivationNote': null,
        'reviewedByStaffId': staffUid,
        'reviewedAt': Timestamp.now(),
        'submittedAt': Timestamp.now(),
      });

      final mockUser = MockUser(uid: staffUid, email: 'assign-staff@test.cm');
      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (context, state) =>
                const Scaffold(body: SizedBox.shrink()),
          ),
          GoRoute(
            path: '/assign',
            builder: (context, state) =>
                AssignCohortScreen(applicationId: applicationId),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
            authServiceProvider.overrideWithValue(
              AuthService(firestore: fakeFirestore),
            ),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(
                  fakeFirestore,
                  'applications',
                  ApplicationModel.fromFirestore,
                  (a) => a.toFirestore(),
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
            trainerRepositoryProvider.overrideWithValue(
              TrainerRepository(
                service: service(
                  fakeFirestore,
                  'trainers',
                  TrainerModel.fromFirestore,
                  (t) => t.toFirestore(),
                ),
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      router.push('/assign');
      await tester.pumpAndSettle();

      return (
        firestore: fakeFirestore,
        applicationId: applicationId,
        cohortId: cohortId,
        router: router,
      );
    }

    testWidgets(
      'against the real seeded MockBackend data: approving then assigning Fabrice Mbarga creates a real '
      'StudentModel, adds him to cohort-fl7.studentIds, and sets his currentCohortId',
      (tester) async {
        await MockBackend.seedIfNeeded();

        final matches = await MockBackend.firestore
            .collection('applications')
            .where('applicantName', isEqualTo: 'Fabrice Mbarga')
            .get();
        final applicationId = matches.docs.first.id;
        await MockBackend.firestore
            .collection('applications')
            .doc(applicationId)
            .update({'status': 'approved'});

        final mockUser = MockUser(
          uid: 'demo-staff',
          email: MockBackend.demoStaffEmail,
        );
        final router = GoRouter(
          initialLocation: '/base',
          routes: [
            GoRoute(
              path: '/base',
              builder: (context, state) =>
                  const Scaffold(body: SizedBox.shrink()),
            ),
            GoRoute(
              path: '/assign',
              builder: (context, state) =>
                  AssignCohortScreen(applicationId: applicationId),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        router.push('/assign');
        await tester.pumpAndSettle();

        expect(find.text('Fabrice Mbarga'), findsOneWidget);
        expect(find.text('fabrice.mbarga@example.cm'), findsOneWidget);
        expect(find.text('Applied to Frontend Development'), findsOneWidget);

        // cohort-fl7 is his preferredCohortId — Assign should already be
        // enabled without tapping any cohort option first, proving the
        // preselection.
        await tester.tap(find.text('Assign'));
        await tester.pumpAndSettle();

        expect(find.text('Student assigned to cohort.'), findsOneWidget);

        final student = await StudentRepository().getById(applicationId);
        expect(student, isNotNull);
        expect(student!.name, 'Fabrice Mbarga');
        expect(student.currentCohortId, 'cohort-fl7');
        expect(student.enrolledTracks, contains('training-frontend'));
        expect(student.status, EnrollmentStatus.active);

        final cohort = await CohortRepository().getById('cohort-fl7');
        expect(cohort!.studentIds, contains(applicationId));
      },
    );

    testWidgets(
      'tapping Assign again after a successful assignment (retrying, or re-opening the same approved card) is '
      'blocked rather than duplicating anything — exactly one student doc and one studentIds entry',
      (tester) async {
        final result = await pumpAssignFromApplication(tester);

        await tester.tap(
          find.text('Assign'),
        ); // preferredCohortId preselects cohort-x
        await tester.pumpAndSettle();
        expect(find.text('Student assigned to cohort.'), findsOneWidget);
        // The success SnackBar has no running animation while visible (just a
        // Timer), so pumpAndSettle() alone can return before it's gone,
        // leaving its overlay sitting over the next page's button — pump
        // past its default duration explicitly (same gotcha as Applications
        // Inbox's sequential-tap tests).
        await tester.pump(const Duration(seconds: 5));

        result.router.push('/assign');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Assign'));
        await tester.pumpAndSettle();

        expect(
          find.text('This student is already in this cohort.'),
          findsOneWidget,
        );

        final students = await result.firestore.collection('students').get();
        expect(students.docs.length, 1);
        final cohortDoc = await result.firestore
            .collection('cohorts')
            .doc(result.cohortId)
            .get();
        final studentIds = List<String>.from(
          cohortDoc.data()!['studentIds'] as List,
        );
        expect(studentIds, [result.applicationId]);
      },
    );

    testWidgets(
      'when the applicant already has a users/{uid} account (matched by email), the student doc is created '
      'under that uid rather than a newly generated id',
      (tester) async {
        final result = await pumpAssignFromApplication(
          tester,
          matchedUserEmail: 'existing.person@test.cm',
        );

        await tester.tap(find.text('Assign'));
        await tester.pumpAndSettle();
        expect(find.text('Student assigned to cohort.'), findsOneWidget);

        final matchedDoc = await result.firestore
            .collection('students')
            .doc('matched-uid')
            .get();
        expect(matchedDoc.exists, isTrue);
        expect(matchedDoc.data()!['email'], 'existing.person@test.cm');

        final fallbackDoc = await result.firestore
            .collection('students')
            .doc(result.applicationId)
            .get();
        expect(
          fallbackDoc.exists,
          isFalse,
        ); // did NOT fall back to a generated/application-based id
      },
    );

    testWidgets('a full cohort is shown but disabled, and cannot be selected', (
      tester,
    ) async {
      final fakeFirestore = FakeFirebaseFirestore();
      await fakeFirestore.collection('trainings').doc('training-full').set({
        'title': 'Full Track',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('cohorts').doc('cohort-full').set({
        'name': 'F1',
        'trainingId': 'training-full',
        'trainerIds': <String>[],
        'studentIds': ['someone-else'],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'upcoming',
        'maxCapacity': 1,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });
      const applicationId = 'app-full-1';
      await fakeFirestore.collection('applications').doc(applicationId).set({
        'referenceCode': 'TNT-F-0001',
        'applicantName': 'Late Applicant',
        'email': 'late@test.cm',
        'phone': '+237 600 00 00 60',
        'trainingId': 'training-full',
        'preferredCohortId': null,
        'status': 'approved',
        'gender': null,
        'dateOfBirth': null,
        'city': null,
        'highestEducation': null,
        'motivationNote': null,
        'reviewedByStaffId': 'staff-1',
        'reviewedAt': Timestamp.now(),
        'submittedAt': Timestamp.now(),
      });

      final mockUser = MockUser(uid: 'full-staff', email: 'full-staff@test.cm');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
            applicationRepositoryProvider.overrideWithValue(
              ApplicationRepository(
                service: service(
                  fakeFirestore,
                  'applications',
                  ApplicationModel.fromFirestore,
                  (a) => a.toFirestore(),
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
          ],
          child: MaterialApp(
            home: AssignCohortScreen(applicationId: applicationId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Full'), findsOneWidget);
      await tester.tap(
        find.text('Full'),
      ); // tapping the full card's own label — no-op, AppCard.onTap is null when full
      await tester.pumpAndSettle();

      final assignButton = tester.widget<ElevatedButton>(
        find.byType(ElevatedButton),
      );
      expect(
        assignButton.onPressed,
        isNull,
      ); // stays disabled — nothing got selected
    });

    testWidgets(
      'no eligible cohorts for the application\'s track shows a distinct empty state',
      (tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        await fakeFirestore.collection('trainings').doc('training-lonely').set({
          'title': 'Lonely Track',
          'description': 'd',
          'category': null,
          'durationWeeks': 6,
          'prerequisites': <String>[],
          'curriculum': <Map<String, dynamic>>[],
          'imageUrl': null,
          'isPublished': true,
          'createdAt': Timestamp.now(),
        });
        const applicationId = 'app-lonely-1';
        await fakeFirestore.collection('applications').doc(applicationId).set({
          'referenceCode': 'TNT-L-0001',
          'applicantName': 'Lonely Applicant',
          'email': 'lonely@test.cm',
          'phone': '+237 600 00 00 70',
          'trainingId': 'training-lonely',
          'preferredCohortId': null,
          'status': 'approved',
          'gender': null,
          'dateOfBirth': null,
          'city': null,
          'highestEducation': null,
          'motivationNote': null,
          'reviewedByStaffId': 'staff-1',
          'reviewedAt': Timestamp.now(),
          'submittedAt': Timestamp.now(),
        });

        final mockUser = MockUser(
          uid: 'lonely-staff',
          email: 'lonely-staff@test.cm',
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
              applicationRepositoryProvider.overrideWithValue(
                ApplicationRepository(
                  service: service(
                    fakeFirestore,
                    'applications',
                    ApplicationModel.fromFirestore,
                    (a) => a.toFirestore(),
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
            ],
            child: MaterialApp(
              home: AssignCohortScreen(applicationId: applicationId),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('No open cohorts for this track yet.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "end-to-end: assigning the sparse demo student (Hervé, no cohort) through this screen makes Student Home "
      'show that cohort immediately after',
      (tester) async {
        await MockBackend.seedIfNeeded();
        const studentUid = 'demo-student-2';

        final staffUser = MockUser(
          uid: 'demo-staff',
          email: MockBackend.demoStaffEmail,
        );
        final router = GoRouter(
          initialLocation: '/base',
          routes: [
            GoRoute(
              path: '/base',
              builder: (context, state) =>
                  const Scaffold(body: SizedBox.shrink()),
            ),
            GoRoute(
              path: '/assign',
              builder: (context, state) =>
                  const AssignCohortScreen(studentId: studentUid),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(staffUser),
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        router.push('/assign');
        await tester.pumpAndSettle();

        // No preferredCohortId for a direct student assignment — pick the
        // upcoming Data Analysis cohort (DA3) explicitly.
        await tester.tap(find.textContaining('DA3'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Assign'));
        await tester.pumpAndSettle();

        expect(find.text('Student assigned to cohort.'), findsOneWidget);

        // Switch the tree to the signed-in student's own Student Home.
        await tester.pumpWidget(const SizedBox.shrink());
        final studentUser = MockUser(
          uid: studentUid,
          email: MockBackend.demoStudent2Email,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(studentUser),
              ),
            ],
            child: const MaterialApp(home: StudentHomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Data Analysis'), findsOneWidget);
      },
    );

    testWidgets(
      'Applications Inbox: an approved card has an Assign to Cohort button that navigates to the application '
      'entry point',
      (tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        const staffUid = 'inbox-assign-staff';
        await fakeFirestore.collection('users').doc(staffUid).set({
          'email': 'inbox-assign-staff@test.cm',
          'fullName': 'Inbox Assign Staffer',
          'phone': '+237 600 00 00 80',
          'role': 'staff',
        });
        await fakeFirestore.collection('trainings').doc('training-y').set({
          'title': 'Inbox Assign Track',
          'description': 'd',
          'category': null,
          'durationWeeks': 6,
          'prerequisites': <String>[],
          'curriculum': <Map<String, dynamic>>[],
          'imageUrl': null,
          'isPublished': true,
          'createdAt': Timestamp.now(),
        });
        const applicationId = 'app-inbox-approved-1';
        await fakeFirestore.collection('applications').doc(applicationId).set({
          'referenceCode': 'TNT-Y-0001',
          'applicantName': 'Approved Applicant',
          'email': 'approved@test.cm',
          'phone': '+237 600 00 00 81',
          'trainingId': 'training-y',
          'preferredCohortId': null,
          'status': 'approved',
          'gender': null,
          'dateOfBirth': null,
          'city': null,
          'highestEducation': null,
          'motivationNote': null,
          'reviewedByStaffId': staffUid,
          'reviewedAt': Timestamp.now(),
          'submittedAt': Timestamp.now(),
        });

        final mockUser = MockUser(
          uid: staffUid,
          email: 'inbox-assign-staff@test.cm',
        );
        final router = GoRouter(
          initialLocation: '/inbox',
          routes: [
            GoRoute(
              path: '/inbox',
              builder: (context, state) => const ApplicationsInboxScreen(),
            ),
            GoRoute(
              path: '/staff/applications/:applicationId/assign-cohort',
              builder: (context, state) => Scaffold(
                body: Text(
                  'Assign for app ${state.pathParameters['applicationId']}',
                ),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
              applicationRepositoryProvider.overrideWithValue(
                ApplicationRepository(
                  service: service(
                    fakeFirestore,
                    'applications',
                    ApplicationModel.fromFirestore,
                    (a) => a.toFirestore(),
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
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Reviewed'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Assign to Cohort'));
        await tester.pumpAndSettle();

        expect(find.text('Assign for app $applicationId'), findsOneWidget);
      },
    );
  });

  group('Announcement Composer', () {
    testWidgets(
      "Staff Home's Announcements quick-access tile pushes to the composer route",
      (tester) async {
        await MockBackend.seedIfNeeded();
        final mockUser = MockUser(
          uid: 'demo-staff',
          email: MockBackend.demoStaffEmail,
        );

        String? pushedLocation;
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const StaffHomeScreen(),
            ),
            GoRoute(
              path: '/staff/announcements/new',
              builder: (context, state) {
                pushedLocation = '/staff/announcements/new';
                return const Scaffold(body: Text('Composer'));
              },
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Announcements'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Announcements'));
        await tester.pumpAndSettle();

        expect(pushedLocation, '/staff/announcements/new');
        expect(find.text('Composer'), findsOneWidget);
      },
    );

    Future<({FakeFirebaseFirestore firestore, GoRouter router})> pumpComposer(
      WidgetTester tester,
    ) async {
      final fakeFirestore = FakeFirebaseFirestore();
      const staffUid = 'announce-staff';
      await fakeFirestore.collection('users').doc(staffUid).set({
        'email': 'announce-staff@test.cm',
        'fullName': 'Chantal Biya',
        'phone': '+237 600 00 00 90',
        'role': 'staff',
      });
      await fakeFirestore.collection('trainings').doc('training-a').set({
        'title': 'Track A',
        'description': 'd',
        'category': null,
        'durationWeeks': 6,
        'prerequisites': <String>[],
        'curriculum': <Map<String, dynamic>>[],
        'imageUrl': null,
        'isPublished': true,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('cohorts').doc('cohort-a1').set({
        'name': 'A1',
        'trainingId': 'training-a',
        'trainerIds': <String>[],
        'studentIds': <String>[],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.now(),
        'status': 'active',
        'maxCapacity': null,
        'location': null,
        'schedule': null,
        'createdAt': Timestamp.now(),
      });
      await fakeFirestore.collection('students').doc('student-in').set({
        'name': 'Student In',
        'email': 'student-in@test.cm',
        'phone': '+237 600 00 00 91',
        'enrolledTracks': ['training-a'],
        'currentCohortId': 'cohort-a1',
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
      await fakeFirestore.collection('students').doc('student-out').set({
        'name': 'Student Out',
        'email': 'student-out@test.cm',
        'phone': '+237 600 00 00 92',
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

      final mockUser = MockUser(uid: staffUid, email: 'announce-staff@test.cm');
      final router = GoRouter(
        initialLocation: '/base',
        routes: [
          GoRoute(
            path: '/base',
            builder: (context, state) =>
                const Scaffold(body: SizedBox.shrink()),
          ),
          GoRoute(
            path: '/compose',
            builder: (context, state) => const AnnouncementComposerScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateChangesProvider.overrideWith(
              (ref) => Stream.value(mockUser),
            ),
            // currentStaffProfileProvider resolves postedByName through
            // AuthService.getUserProfile — without this override it defaults
            // to AuthService() pointing at the real MockBackend.firestore
            // singleton instead of this test's isolated fakeFirestore, so
            // the staff name never resolves and Publish fails silently.
            authServiceProvider.overrideWithValue(
              AuthService(firestore: fakeFirestore),
            ),
            announcementRepositoryProvider.overrideWithValue(
              AnnouncementRepository(
                service: service(
                  fakeFirestore,
                  'announcements',
                  AnnouncementModel.fromFirestore,
                  (a) => a.toFirestore(),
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
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return (firestore: fakeFirestore, router: router);
    }

    Future<void> publishAnnouncement(
      WidgetTester tester,
      GoRouter router, {
      required String title,
      required String message,
      String audienceLabel = 'Everyone',
      String? pickLabel,
    }) async {
      router.push('/compose');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), title);
      await tester.enterText(find.byType(TextField).at(1), message);
      await tester.ensureVisible(find.text(audienceLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(audienceLabel));
      await tester.pumpAndSettle();

      if (pickLabel != null) {
        await tester.ensureVisible(
          find.byType(DropdownButtonFormField<String?>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String?>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(pickLabel).last);
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(find.text('Publish'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(find.text('Announcement published.'), findsOneWidget);
      // Flush the success SnackBar's full duration before the next push —
      // same gotcha as Assign to Cohort's retry test: pumpAndSettle() alone
      // can return while it's still sitting over the next page.
      await tester.pump(const Duration(seconds: 5));
    }

    testWidgets(
      'publishing one announcement per audience reaches only the right students on their own Announcements '
      "screen, postedByName shows the real staff name, and exactly one of cohortId/trainingId is ever set",
      (tester) async {
        final result = await pumpComposer(tester);

        await publishAnnouncement(
          tester,
          result.router,
          title: 'Broadcast Notice',
          message: 'For everyone.',
        );
        await publishAnnouncement(
          tester,
          result.router,
          title: 'Track Notice',
          message: 'For Track A.',
          audienceLabel: 'A track',
          pickLabel: 'Track A',
        );
        await publishAnnouncement(
          tester,
          result.router,
          title: 'Cohort Notice',
          message: 'For cohort A1.',
          audienceLabel: 'A cohort',
          pickLabel: 'Track A — A1 (Active)',
        );

        final docs = await result.firestore.collection('announcements').get();
        expect(docs.docs.length, 3);
        for (final doc in docs.docs) {
          final data = doc.data();
          expect(data['postedByName'], 'Chantal Biya');
          final hasCohort = data['cohortId'] != null;
          final hasTraining = data['trainingId'] != null;
          expect(hasCohort && hasTraining, isFalse); // never both set together
        }

        Future<void> pumpStudentAnnouncements(String uid, String email) async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authStateChangesProvider.overrideWith(
                  (ref) => Stream.value(MockUser(uid: uid, email: email)),
                ),
                announcementRepositoryProvider.overrideWithValue(
                  AnnouncementRepository(
                    service: service(
                      result.firestore,
                      'announcements',
                      AnnouncementModel.fromFirestore,
                      (a) => a.toFirestore(),
                    ),
                  ),
                ),
                studentRepositoryProvider.overrideWithValue(
                  StudentRepository(
                    service: service(
                      result.firestore,
                      'students',
                      StudentModel.fromFirestore,
                      (s) => s.toFirestore(),
                    ),
                  ),
                ),
                cohortRepositoryProvider.overrideWithValue(
                  CohortRepository(
                    service: service(
                      result.firestore,
                      'cohorts',
                      CohortModel.fromFirestore,
                      (c) => c.toFirestore(),
                    ),
                  ),
                ),
              ],
              child: const MaterialApp(home: AnnouncementsScreen()),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpStudentAnnouncements('student-in', 'student-in@test.cm');
        expect(find.text('Broadcast Notice'), findsOneWidget);
        expect(find.text('Track Notice'), findsOneWidget);
        expect(find.text('Cohort Notice'), findsOneWidget);

        await pumpStudentAnnouncements('student-out', 'student-out@test.cm');
        expect(find.text('Broadcast Notice'), findsOneWidget);
        expect(find.text('Track Notice'), findsNothing);
        expect(find.text('Cohort Notice'), findsNothing);
      },
    );

    testWidgets(
      'Publish stays disabled until the chosen audience has a concrete selection',
      (tester) async {
        final fakeFirestore = FakeFirebaseFirestore();
        await fakeFirestore.collection('trainings').doc('training-only').set({
          'title': 'Only Track',
          'description': 'd',
          'category': null,
          'durationWeeks': 6,
          'prerequisites': <String>[],
          'curriculum': <Map<String, dynamic>>[],
          'imageUrl': null,
          'isPublished': true,
          'createdAt': Timestamp.now(),
        });
        final mockUser = MockUser(
          uid: 'disabled-staff',
          email: 'disabled-staff@test.cm',
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(mockUser),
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
            ],
            child: const MaterialApp(home: AnnouncementComposerScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).at(0), 'Title');
        await tester.enterText(find.byType(TextField).at(1), 'Message body');
        await tester.pumpAndSettle();

        // "Everyone" is the default audience — Publish is already enabled.
        // The button sits below the fold in the default test viewport, so
        // scroll it into view before reading its widget — off-screen Sliver
        // children aren't built at all, and find.byType would find nothing.
        await tester.ensureVisible(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        var publishButton = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(publishButton.onPressed, isNotNull);

        // Switch to "A track" — disabled again until a track is actually picked.
        await tester.ensureVisible(find.text('A track'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('A track'));
        await tester.pumpAndSettle();
        expect(
          find.text('No tracks available'),
          findsNothing,
        ); // training-only exists
        await tester.ensureVisible(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        publishButton = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(publishButton.onPressed, isNull);

        await tester.ensureVisible(
          find.byType(DropdownButtonFormField<String?>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String?>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Only Track').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        publishButton = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(publishButton.onPressed, isNotNull);

        // Switch to "A cohort" — none exist, so a distinct empty state shows
        // and Publish disables again.
        await tester.ensureVisible(find.text('A cohort'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('A cohort'));
        await tester.pumpAndSettle();
        expect(find.text('No cohorts available'), findsOneWidget);
        await tester.ensureVisible(find.byType(ElevatedButton));
        await tester.pumpAndSettle();
        publishButton = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(publishButton.onPressed, isNull);
      },
    );
  });
}
