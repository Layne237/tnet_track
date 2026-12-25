import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tnet_track/data/models/application_model.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/models/training_model.dart';
import 'package:tnet_track/data/repositories/application_repository.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/repositories/training_repository.dart';
import 'package:tnet_track/data/services/firebase_auth_service.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/features/staff/screens/assign_cohort_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/staff_provider.dart';
import 'package:tnet_track/providers/student_provider.dart'
    show
        currentCohortProvider,
        currentStudentProvider,
        studentRepositoryProvider,
        trainingRepositoryProvider;
import 'package:tnet_track/providers/trainer_provider.dart'
    show cohortRepositoryProvider;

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

Future<void> _seedTrainingAndCohort(FakeFirebaseFirestore firestore) async {
  await firestore.collection('trainings').doc('training-x').set({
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
  await firestore.collection('cohorts').doc('cohort-x').set({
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
}

void main() {
  group('ApplicationRepository public reference-code lookup', () {
    test('submit uses the referenceCode as the doc id, and getByReferenceCode reads directly by id', () async {
      final firestore = FakeFirebaseFirestore();
      final repo = ApplicationRepository(
        service: _service(
          firestore,
          'applications',
          ApplicationModel.fromFirestore,
          (a) => a.toFirestore(),
        ),
      );

      const code = 'TNT-FL7-0042';
      final application = ApplicationModel(
        id: code,
        referenceCode: code,
        applicantName: 'Awa Njoya',
        email: 'awa.njoya@example.cm',
        phone: '+237 690 00 00 01',
        trainingId: 'training-frontend',
        submittedAt: DateTime(2026, 12, 25),
      );

      expect(await repo.submit(application), code);
      // Public firestore.rules only allows get when resource.data.referenceCode
      // == applicationId, i.e. a direct doc(referenceCode).get() — no where query.
      final stored = await firestore.collection('applications').doc(code).get();
      expect(stored.exists, isTrue);
      expect(stored.data()?['referenceCode'], code);

      final fetched = await repo.getByReferenceCode(code);
      expect(fetched, isNotNull);
      expect(fetched!.id, code);
      expect(fetched.referenceCode, code);
      expect(fetched.applicantName, 'Awa Njoya');
      expect(await repo.getByReferenceCode('TNT-UNKNOWN-0000'), isNull);
    });

    test('create with a mismatched id is rejected by the repository assertion', () {
      final firestore = FakeFirebaseFirestore();
      final repo = ApplicationRepository(
        service: _service(
          firestore,
          'applications',
          ApplicationModel.fromFirestore,
          (a) => a.toFirestore(),
        ),
      );
      expect(
        () => repo.create(
          'some-other-id',
          ApplicationModel(
            id: 'TNT-FL-0001',
            referenceCode: 'TNT-FL-0001',
            applicantName: 'Test',
            email: 'test@example.cm',
            phone: '+237 690 00 00 02',
            trainingId: 'training-x',
            submittedAt: DateTime(2026),
          ),
        ),
        throwsAssertionError,
      );
    });
  });

  group('Applicant-to-Auth-UID linking', () {
    testWidgets(
      'an applicant assigned a cohort by staff is linked to their new Auth account on sign-up',
      (tester) async {
        final firestore = FakeFirebaseFirestore();
        await _seedTrainingAndCohort(firestore);
        await firestore.collection('users').doc('staff-1').set({
          'email': 'staff@test.cm',
          'fullName': 'Staff',
          'phone': '+237 690 00 00 03',
          'role': 'staff',
        });

        const referenceCode = 'TNT-TEST-0001';
        const rawEmail = 'Nelly.Applicant@Example.CM';
        const normalizedEmail = 'nelly.applicant@example.cm';
        await firestore.collection('applications').doc(referenceCode).set({
          'referenceCode': referenceCode,
          'applicantName': 'Nelly Applicant',
          'email': rawEmail,
          'phone': '+237 690 00 00 04',
          'trainingId': 'training-x',
          'preferredCohortId': 'cohort-x',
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

        final appService = _service(
          firestore,
          'applications',
          ApplicationModel.fromFirestore,
          (a) => a.toFirestore(),
        );
        final studentService = _service(
          firestore,
          'students',
          StudentModel.fromFirestore,
          (s) => s.toFirestore(),
        );
        final cohortService = _service(
          firestore,
          'cohorts',
          CohortModel.fromFirestore,
          (c) => c.toFirestore(),
        );
        final trainingService = _service(
          firestore,
          'trainings',
          TrainingModel.fromFirestore,
          (t) => t.toFirestore(),
        );
        final authService = AuthService(
          firebaseAuthService: FirebaseAuthService(firebaseAuth: MockFirebaseAuth()),
          firestore: firestore,
        );

        final router = GoRouter(
          initialLocation: '/base',
          routes: [
            GoRoute(
              path: '/base',
              builder: (context, state) => const Scaffold(body: SizedBox.shrink()),
            ),
            GoRoute(
              path: '/assign',
              builder: (context, state) =>
                  AssignCohortScreen(applicationId: referenceCode),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateChangesProvider.overrideWith(
                (ref) => Stream.value(MockUser(uid: 'staff-1', email: 'staff@test.cm')),
              ),
              authServiceProvider.overrideWithValue(authService),
              applicationRepositoryProvider.overrideWithValue(
                ApplicationRepository(service: appService),
              ),
              trainingRepositoryProvider.overrideWithValue(
                TrainingRepository(service: trainingService),
              ),
              cohortRepositoryProvider.overrideWithValue(
                CohortRepository(service: cohortService),
              ),
              studentRepositoryProvider.overrideWithValue(
                StudentRepository(service: studentService),
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        router.go('/assign');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Assign'));
        await tester.pumpAndSettle();

        // Staff created the pre-signup student record under the application id
        // with a normalized lowercase email.
        final pending = await studentService.collection.doc(referenceCode).get();
        expect(pending.exists, isTrue);
        expect(pending.data()?.email, normalizedEmail);
        expect(pending.data()?.currentCohortId, 'cohort-x');
        final cohortAfterAssign =
            await cohortService.collection.doc('cohort-x').get();
        expect(cohortAfterAssign.data()?.studentIds, contains(referenceCode));

        // Now the applicant signs up with mixed-case email.
        final user = await authService.signUp(
          email: rawEmail,
          password: 'password123',
          fullName: 'Nelly Applicant',
        );
        expect(user, isNotNull);
        expect(user!.email, normalizedEmail);

        final userDoc = await firestore.collection('users').doc(user.uid).get();
        expect(userDoc.data()?['email'], normalizedEmail);
        expect(userDoc.data()?['studentId'], referenceCode);

        // The post-login link step is idempotent.
        await authService.ensureStudentLink(user);
        expect(
          (await firestore.collection('users').doc(user.uid).get()).data()?['studentId'],
          referenceCode,
        );

        // The student's repository resolves by uid first, then falls back to
        // the linked email-matched record so their cohort, progress and
        // materials appear immediately.
        final repo = StudentRepository(service: studentService);
        final resolved = await repo.resolveForUser(user.uid, normalizedEmail);
        expect(resolved?.id, referenceCode);
        expect(resolved?.email, normalizedEmail);
        expect(resolved?.currentCohortId, 'cohort-x');
        expect(resolved?.enrolledTracks, contains('training-x'));
      },
    );

    test('linked student providers expose the pre-signup cohort and track immediately', () async {
      final firestore = FakeFirebaseFirestore();
      await _seedTrainingAndCohort(firestore);
      await firestore.collection('cohorts').doc('cohort-x').update({
        'studentIds': ['TNT-TEST-0001'],
      });
      await firestore.collection('students').doc('TNT-TEST-0001').set({
        'name': 'Nelly Applicant',
        'email': 'nelly.applicant@example.cm',
        'phone': '+237 690 00 00 04',
        'enrolledTracks': ['training-x'],
        'currentCohortId': 'cohort-x',
        'status': 'active',
        'createdAt': Timestamp.now(),
      });
      await firestore.collection('users').doc('new-auth-uid').set({
        'email': 'nelly.applicant@example.cm',
        'fullName': 'Nelly Applicant',
        'phone': '+237 690 00 00 04',
        'role': 'student',
        'studentId': 'TNT-TEST-0001',
      });

      final studentService = _service(
        firestore,
        'students',
        StudentModel.fromFirestore,
        (s) => s.toFirestore(),
      );
      final cohortService = _service(
        firestore,
        'cohorts',
        CohortModel.fromFirestore,
        (c) => c.toFirestore(),
      );
      final trainingService = _service(
        firestore,
        'trainings',
        TrainingModel.fromFirestore,
        (t) => t.toFirestore(),
      );
      final container = ProviderContainer(
        overrides: [
          authStateChangesProvider.overrideWith(
            (ref) => Stream.value(
              MockUser(uid: 'new-auth-uid', email: 'nelly.applicant@example.cm'),
            ),
          ),
          studentRepositoryProvider.overrideWithValue(
            StudentRepository(service: studentService),
          ),
          cohortRepositoryProvider.overrideWithValue(
            CohortRepository(service: cohortService),
          ),
          trainingRepositoryProvider.overrideWithValue(
            TrainingRepository(service: trainingService),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        (await container.read(currentStudentProvider.future))?.id,
        'TNT-TEST-0001',
      );
      expect(
        (await container.read(currentCohortProvider.future))?.id,
        'cohort-x',
      );
    });

    test('ensureStudentLink links an existing student account created before the link field existed', () async {
      final firestore = FakeFirebaseFirestore();
      const email = 'existing.student@example.cm';
      const referenceCode = 'TNT-FL-0099';
      await firestore.collection('students').doc(referenceCode).set({
        'name': 'Existing Student',
        'email': email,
        'phone': '+237 690 00 00 05',
        'enrolledTracks': ['training-x'],
        'currentCohortId': 'cohort-x',
        'status': 'active',
        'createdAt': Timestamp.now(),
      });
      await firestore.collection('users').doc('legacy-uid').set({
        'email': email,
        'fullName': 'Existing Student',
        'phone': '+237 690 00 00 05',
        'role': 'student',
      });

      final authService = AuthService(
        firebaseAuthService: FirebaseAuthService(
          firebaseAuth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'legacy-uid', email: email),
          ),
        ),
        firestore: firestore,
      );
      await authService.ensureStudentLink();

      expect(
        (await firestore.collection('users').doc('legacy-uid').get()).data()?['studentId'],
        referenceCode,
      );
      // Non-student accounts are untouched.
      await firestore.collection('users').doc('staff-uid').set({
        'email': 'staff@example.cm',
        'fullName': 'Staff',
        'phone': '+237 690 00 00 06',
        'role': 'staff',
      });
      final staffAuth = AuthService(
        firebaseAuthService: FirebaseAuthService(
          firebaseAuth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'staff-uid', email: 'staff@example.cm'),
          ),
        ),
        firestore: firestore,
      );
      await staffAuth.ensureStudentLink();
      expect(
        (await firestore.collection('users').doc('staff-uid').get()).data()?['studentId'],
        isNull,
      );
    });
  });
}
