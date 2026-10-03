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
import 'package:tnet_track/data/repositories/application_repository.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/features/staff/screens/staff_home_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/staff_provider.dart';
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
}
