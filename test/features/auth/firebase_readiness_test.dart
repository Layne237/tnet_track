import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tnet_track/app.dart';
import 'package:tnet_track/core/config/backend_config.dart';
import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/certificate_model.dart';
import 'package:tnet_track/data/repositories/certificate_repository.dart';
import 'package:tnet_track/data/services/firebase_auth_service.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/providers/auth_provider.dart';

/// Behaviour added so the same app runs on real Firebase: accounts without a
/// users/{uid} doc, and the transactional certificate counter.
void main() {
  test('the switch defaults to the mock backend', () {
    expect(kUseFirebase, isFalse);
    expect(AppBackend.firestore, same(MockBackend.firestore));
    expect(AppBackend.auth, same(MockBackend.auth));
    expect(AppBackend.storage, isNull);
  });

  group('AuthService.signIn without a users/{uid} doc', () {
    late CredentialCheckingMockAuth auth;
    late FakeFirebaseFirestore firestore;
    late AuthService service;

    setUp(() {
      auth = CredentialCheckingMockAuth(mockUser: MockUser(uid: 'nobody', email: 'nobody@t.cm'))
        ..registerDemoAccount(MockUser(uid: 'orphan', email: 'orphan@t.cm'), 'pw123456')
        ..registerDemoAccount(MockUser(uid: 'roleless', email: 'roleless@t.cm'), 'pw123456');
      firestore = FakeFirebaseFirestore();
      service = AuthService(
        firebaseAuthService: FirebaseAuthService(firebaseAuth: auth),
        firestore: firestore,
      );
    });

    test('no doc: throws AccountNotSetUpException and signs back out', () async {
      await expectLater(
        service.signIn(email: 'orphan@t.cm', password: 'pw123456'),
        throwsA(isA<AccountNotSetUpException>()),
      );
      expect(service.currentUser, isNull);
    });

    test('a doc without a role counts as not set up', () async {
      await firestore.collection('users').doc('roleless').set({'email': 'roleless@t.cm'});
      await expectLater(
        service.signIn(email: 'roleless@t.cm', password: 'pw123456'),
        throwsA(isA<AccountNotSetUpException>()),
      );
      expect(service.currentUser, isNull);
    });

    test('isActive == false still reports deactivated', () async {
      await firestore.collection('users').doc('orphan').set({'role': 'trainer', 'isActive': false});
      await expectLater(
        service.signIn(email: 'orphan@t.cm', password: 'pw123456'),
        throwsA(isA<AccountDeactivatedException>()),
      );
      expect(service.currentUser, isNull);
    });
  });

  group('Login and router with an account that has no users/{uid} doc (full app)', () {
    const email = 'no-profile@thenet.cm';
    const password = 'password123';

    setUp(() async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      await MockBackend.seedIfNeeded();
      MockBackend.auth.registerDemoAccount(MockUser(uid: 'no-profile', email: email), password);
      await MockBackend.auth.signOut();
    });
    tearDown(() => MockBackend.auth.signOut());

    Future<void> settle(WidgetTester tester, [int steps = 20]) async {
      for (var i = 0; i < steps; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<ProviderContainer> start(WidgetTester tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TnetTrackApp()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2, milliseconds: 200));
      await settle(tester);
      return container;
    }

    testWidgets('signing in shows "not set up" and stays signed out', (tester) async {
      final container = await start(tester);
      await tester.enterText(find.byType(TextFormField).at(0), email);
      await tester.enterText(find.byType(TextFormField).at(1), password);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log in'));
      await settle(tester, 30);

      expect(find.text('This account has not been set up yet. Contact the administrator.'), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(container.read(authServiceProvider).currentUser, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a restored session with no doc is signed out at the redirect, not stuck', (tester) async {
      // Session already live when the app starts (e.g. a persisted session).
      await MockBackend.auth.signInWithEmailAndPassword(email: email, password: password);
      final container = await start(tester);

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('This account has not been set up yet. Contact the administrator.'), findsOneWidget);
      expect(container.read(authServiceProvider).currentUser, isNull);
    });
  });

  group('CertificateRepository.issueOrUnlock (counters/{year} transaction)', () {
    late FakeFirebaseFirestore firestore;
    late CertificateRepository repository;
    final now = DateTime(2027, 3, 4);

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repository = CertificateRepository(
        service: FirestoreService<CertificateModel>(
          collectionPath: 'certificates',
          fromFirestore: CertificateModel.fromFirestore,
          toFirestore: (c) => c.toFirestore(),
          firestore: firestore,
        ),
      );
    });

    Future<Map<String, dynamic>> cert(String id) async => (await firestore.collection('certificates').doc(id).get()).data()!;

    test('numbers come from the counter, starting at 0001, at the deterministic id', () async {
      await repository.issueOrUnlock(studentId: 's1', trainingId: 't1', cohortId: 'c1', now: now);
      await repository.issueOrUnlock(studentId: 's2', trainingId: 't1', cohortId: 'c1', now: now);

      expect((await cert('t1_s1'))['certificateNumber'], 'TNT-2027-0001');
      expect((await cert('t1_s2'))['certificateNumber'], 'TNT-2027-0002');
      expect((await firestore.collection('counters').doc('2027').get()).data(), {'certificateSeq': 2});
    });

    test('re-issuing for the same student is a no-op (no second number)', () async {
      await repository.issueOrUnlock(studentId: 's1', trainingId: 't1', cohortId: 'c1', now: now);
      await repository.issueOrUnlock(studentId: 's1', trainingId: 't1', cohortId: 'c1', now: now);
      expect((await firestore.collection('certificates').get()).docs, hasLength(1));
      expect((await firestore.collection('counters').doc('2027').get()).data(), {'certificateSeq': 1});
    });

    test('a locked certificate with no number gets one when unlocked; one with a number keeps it', () async {
      await firestore.collection('counters').doc('2027').set({'certificateSeq': 41});
      for (final (id, student, number) in [('legacy-a', 'sa', ''), ('legacy-b', 'sb', 'TNT-2026-0009')]) {
        await firestore.collection('certificates').doc(id).set({
          'studentId': student,
          'trainingId': 't1',
          'cohortId': 'c1',
          'certificateNumber': number,
          'isUnlocked': false,
          'dateIssued': null,
          'createdAt': Timestamp.fromDate(now),
        });
      }
      await repository.issueOrUnlock(studentId: 'sa', trainingId: 't1', cohortId: 'c1', now: now);
      await repository.issueOrUnlock(studentId: 'sb', trainingId: 't1', cohortId: 'c1', now: now);

      expect(await cert('legacy-a'), containsPair('certificateNumber', 'TNT-2027-0042'));
      expect(await cert('legacy-a'), containsPair('isUnlocked', true));
      expect(await cert('legacy-b'), containsPair('certificateNumber', 'TNT-2026-0009'));
      expect((await firestore.collection('certificates').get()).docs, hasLength(2));
    });
  });
}
