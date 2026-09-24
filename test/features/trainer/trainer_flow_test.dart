import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tnet_track/core/routing/app_router.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/trainer_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/trainer_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/trainer/screens/trainer_home_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/student_provider.dart' show trainingRepositoryProvider;
import 'package:tnet_track/providers/trainer_provider.dart';

// TODO: widget/unit tests for the rest of the Trainer flow (cohort roster,
// attendance marking, materials upload, grading & evaluation).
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
}
