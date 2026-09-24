import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/data/models/student_model.dart';
import 'package:tnet_track/data/repositories/student_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/student/screens/student_profile_screen.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/student_provider.dart';

// TODO: widget/unit tests for the rest of the Student flow (home, progress,
// materials, announcements, certificate).
void main() {
  testWidgets('editing a field on Student Profile persists and the screen reflects it', (tester) async {
    // Isolated fake Firestore (not MockBackend's shared singleton), so this
    // test doesn't depend on or pollute the app's seeded demo data.
    final fakeFirestore = FakeFirebaseFirestore();
    const uid = 'test-student';
    const originalPhone = '+237 655 66 77 88'; // matches the app's own seed format
    const updatedPhone = '+237 699 11 22 33';

    await fakeFirestore.collection('students').doc(uid).set({
      'name': 'Test Student',
      'email': 'test@thenet.cm',
      'phone': originalPhone,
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

    final repository = StudentRepository(
      service: FirestoreService<StudentModel>(
        collectionPath: 'students',
        fromFirestore: StudentModel.fromFirestore,
        toFirestore: (s) => s.toFirestore(),
        firestore: fakeFirestore,
      ),
    );
    final mockUser = MockUser(uid: uid, email: 'test@thenet.cm');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateChangesProvider.overrideWith((ref) => Stream.value(mockUser)),
          studentRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: StudentProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Loads and shows the seeded phone number.
    expect(find.text(originalPhone), findsOneWidget);

    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();

    // Phone is the first TextFormField in the edit sheet.
    await tester.enterText(find.byType(TextFormField).first, updatedPhone);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // The sheet closed (the profile screen itself has no text fields).
    expect(find.byType(TextFormField), findsNothing);

    // The underlying Firestore doc was actually updated...
    final saved = await fakeFirestore.collection('students').doc(uid).get();
    expect(saved.data()!['phone'], updatedPhone);

    // ...and the profile screen reactively reflects the new value.
    expect(find.text(updatedPhone), findsOneWidget);
    expect(find.text(originalPhone), findsNothing);
  });
}
