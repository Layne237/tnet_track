import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/data/models/certificate_model.dart';
import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/repositories/certificate_repository.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/student/screens/materials_screen.dart';
import 'package:tnet_track/features/student/screens/my_certificate_screen.dart';
import 'package:tnet_track/features/student/screens/student_profile_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/student_provider.dart';

StudentRepository _studentRepo(FakeFirebaseFirestore firestore) => StudentRepository(
      service: FirestoreService<StudentModel>(
        collectionPath: 'students',
        fromFirestore: StudentModel.fromFirestore,
        toFirestore: (s) => s.toFirestore(),
        firestore: firestore,
      ),
    );

class _FailingCertificateRepository extends CertificateRepository {
  @override
  Stream<List<CertificateModel>> watchByStudent(String studentId) {
    return Stream.error(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing or insufficient permissions.',
      ),
    );
  }
}

void main() {
  test('watchForUser uses users/{uid}.studentId and never needs students/{uid}', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('auth-uid').set({
      'email': 'nelly.applicant@example.cm',
      'fullName': 'Nelly Applicant',
      'role': 'student',
      'studentId': 'TNT-CODE-0001',
    });
    await firestore.collection('students').doc('TNT-CODE-0001').set({
      'name': 'Nelly Applicant',
      'email': 'nelly.applicant@example.cm',
      'phone': '+237 690 00 00 04',
      'enrolledTracks': ['training-x'],
      'currentCohortId': 'cohort-x',
      'status': 'active',
      'createdAt': Timestamp.now(),
    });

    final repo = _studentRepo(firestore);
    expect((await repo.resolveForUser('auth-uid', 'nelly.applicant@example.cm'))?.id, 'TNT-CODE-0001');
    expect((await repo.watchForUser('auth-uid', 'nelly.applicant@example.cm').first)?.id, 'TNT-CODE-0001');
  });

  test('a freshly signed-up user with no student doc resolves to null, not an error', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('fresh-uid').set({
      'email': 'fresh@thenet.cm',
      'fullName': 'Fresh Student',
      'role': 'student',
      'createdAt': Timestamp.now(),
    });

    final repo = _studentRepo(firestore);
    expect(await repo.resolveForUser('fresh-uid', 'fresh@thenet.cm'), isNull);
    expect(await repo.watchForUser('fresh-uid', 'fresh@thenet.cm').first, isNull);

    final container = ProviderContainer(
      overrides: [
        authStateChangesProvider.overrideWith(
          (ref) => Stream.value(MockUser(uid: 'fresh-uid', email: 'fresh@thenet.cm')),
        ),
        studentRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    expect(await container.read(currentStudentProvider.future), isNull);
    expect(await container.read(currentCohortProvider.future), isNull);
    expect(await container.read(myCertificatesProvider.future), isEmpty);
    expect(await container.read(myTrainingMaterialsProvider.future), isEmpty);
  });

  testWidgets('Profile, Materials and Certificate show clean pending states for a new sign-up', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('fresh-uid').set({
      'email': 'fresh@thenet.cm',
      'fullName': 'Fresh Student',
      'role': 'student',
      'createdAt': Timestamp.now(),
    });

    final overrides = [
      authStateChangesProvider.overrideWith(
        (ref) => Stream.value(MockUser(uid: 'fresh-uid', email: 'fresh@thenet.cm')),
      ),
      studentRepositoryProvider.overrideWithValue(_studentRepo(firestore)),
    ];

    for (final entry in {
      const StudentProfileScreen(): 'Profile not set up yet',
      const MaterialsScreen(): 'No active training yet',
      const MyCertificateScreen(): 'No active training yet',
    }.entries) {
      await tester.pumpWidget(
        ProviderScope(overrides: overrides, child: MaterialApp(home: entry.key)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text(entry.value), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  test('myCertificatesProvider recovers from a permission-denied error with an empty list', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('students').doc('auth-uid').set({
      'name': 'Student',
      'email': 'student@thenet.cm',
      'phone': '+237 690 00 00 00',
      'enrolledTracks': <String>[],
      'status': 'active',
      'createdAt': Timestamp.now(),
    });

    final container = ProviderContainer(
      overrides: [
        authStateChangesProvider.overrideWith(
          (ref) => Stream.value(MockUser(uid: 'auth-uid', email: 'student@thenet.cm')),
        ),
        studentRepositoryProvider.overrideWithValue(_studentRepo(firestore)),
        certificateRepositoryProvider.overrideWithValue(_FailingCertificateRepository()),
      ],
    );
    addTearDown(container.dispose);

    expect(await container.read(myCertificatesProvider.future), isEmpty);
  });
}
