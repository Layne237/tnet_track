import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tnet_track/app.dart';
import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/cohort_model.dart';
import 'package:tnet_track/data/models/trainer_model.dart';
import 'package:tnet_track/data/models/user_account_model.dart';
import 'package:tnet_track/data/repositories/cohort_repository.dart';
import 'package:tnet_track/data/repositories/trainer_repository.dart';
import 'package:tnet_track/data/repositories/user_account_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/admin/account_management_rules.dart';
import 'package:tnet_track/features/admin/account_provisioning_service.dart';
import 'package:tnet_track/features/admin/screens/trainer_staff_management_screen.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/providers/admin_provider.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/trainer_provider.dart';
import 'package:tnet_track/shared/models/user_role.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

UserAccountModel _account({
  required String uid,
  String? fullName,
  UserRole role = UserRole.trainer,
  bool isActive = true,
  String? email,
  String? phone,
}) {
  return UserAccountModel(
    uid: uid,
    fullName: fullName ?? uid,
    email: email ?? '$uid@thenet.cm',
    phone: phone ?? '+237 600 00 00 00',
    role: role,
    isActive: isActive,
    createdAt: DateTime(2024),
  );
}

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

/// Writes a raw `users/{uid}` doc directly — mirrors how the app and seed
/// data store accounts, independent of [UserAccountModel.toFirestore].
Future<void> _seedUser(
  FakeFirebaseFirestore firestore, {
  required String uid,
  required String fullName,
  required String role,
  bool isActive = true,
  String? email,
  String? phone,
}) {
  return firestore.collection('users').doc(uid).set({
    'email': email ?? '$uid@thenet.cm',
    'fullName': fullName,
    'phone': phone ?? '+237 600 00 00 00',
    'role': role,
    'isActive': isActive,
    'createdAt': Timestamp.now(),
  });
}

/// Pumps [TrainerStaffManagementScreen] against an isolated [firestore],
/// overriding every provider the screen reaches for so nothing touches the
/// process-wide [MockBackend] singleton.
Future<void> _pumpScreen(
  WidgetTester tester,
  FakeFirebaseFirestore firestore, {
  MockUser? signedInUser,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userAccountRepositoryProvider.overrideWithValue(
          UserAccountRepository(
            service: _service<UserAccountModel>(
              firestore,
              'users',
              UserAccountModel.fromFirestore,
              (a) => a.toFirestore(),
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
        accountProvisioningServiceProvider.overrideWithValue(
          MockAccountProvisioningService(firestore: firestore),
        ),
        authServiceProvider.overrideWithValue(AuthService(firestore: firestore)),
        authStateChangesProvider.overrideWith(
          (ref) => Stream.value(signedInUser),
        ),
      ],
      child: const MaterialApp(home: TrainerStaffManagementScreen()),
    ),
  );
  await _settle(tester);
}

/// Advances the clock in small, bounded steps. Used instead of
/// `pumpAndSettle()`: the modal sheets and dialogs here contain text fields
/// whose blinking caret is a perpetually-repeating animation, so
/// `pumpAndSettle()` times out the moment a field is focused.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Taps a widget by its text. [first] targets the earliest match instead of
/// the latest — needed for chip labels that also appear inside the list
/// (e.g. the "Inactive" filter chip vs. an account's "Inactive" badge, where
/// the chip comes first in the tree).
Future<void> _tapText(WidgetTester tester, String text, {bool first = false}) async {
  final finder = find.text(text);
  final target = first ? finder.first : finder.last;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target, warnIfMissed: false);
  await _settle(tester);
}

/// Same delay-based pump `auth_flow_test.dart` uses — `pumpAndSettle()`
/// would hang forever on the splash screen's perpetually-repeating dot
/// animation.
Future<void> _pumpPastSplash(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 2, milliseconds: 200));
  await tester.pump();
  await tester.pump();
}

void main() {
  // -------------------------------------------------------------------------
  // deactivationBlockReason — pure rule, independently testable
  // -------------------------------------------------------------------------
  group('deactivationBlockReason', () {
    test('allows deactivating an ordinary trainer who is not you', () {
      expect(
        deactivationBlockReason(
          target: _account(uid: 't1'),
          currentUid: 'admin',
          allAccounts: [_account(uid: 't1')],
        ),
        isNull,
      );
    });

    test('blocks deactivating your own account (self-lockout)', () {
      expect(
        deactivationBlockReason(
          target: _account(uid: 'admin'),
          currentUid: 'admin',
          allAccounts: [_account(uid: 'admin')],
        ),
        "You can't deactivate your own account.",
      );
    });

    test('blocks deactivating the last active Super Admin', () {
      final target = _account(uid: 'admin', role: UserRole.superAdmin);
      expect(
        deactivationBlockReason(
          target: target,
          currentUid: 'someone-else',
          allAccounts: [target],
        ),
        'This is the last active Super Admin and cannot be deactivated.',
      );
    });

    test('allows deactivating a Super Admin when another active one exists', () {
      final target = _account(uid: 'admin', role: UserRole.superAdmin);
      final other = _account(uid: 'admin-2', role: UserRole.superAdmin);
      expect(
        deactivationBlockReason(
          target: target,
          currentUid: 'someone-else',
          allAccounts: [target, other],
        ),
        isNull,
      );
    });

    test(
      'an already-inactive Super Admin does not count as keeping the last active one company',
      () {
        final target = _account(uid: 'admin', role: UserRole.superAdmin);
        final inactiveOther = _account(
          uid: 'admin-2',
          role: UserRole.superAdmin,
          isActive: false,
        );
        expect(
          deactivationBlockReason(
            target: target,
            currentUid: 'someone-else',
            allAccounts: [target, inactiveOther],
          ),
          isNotNull,
        );
      },
    );

    test(
      'an already-inactive Super Admin target is not blocked by the last-Super-Admin rule',
      () {
        final target = _account(
          uid: 'admin',
          role: UserRole.superAdmin,
          isActive: false,
        );
        expect(
          deactivationBlockReason(
            target: target,
            currentUid: 'someone-else',
            allAccounts: [target],
          ),
          isNull,
        );
      },
    );
  });

  // -------------------------------------------------------------------------
  // MockAccountProvisioningService — no UI, isolated Firestore
  // -------------------------------------------------------------------------
  group('MockAccountProvisioningService', () {
    late FakeFirebaseFirestore firestore;

    setUp(() => firestore = FakeFirebaseFirestore());

    test('creates a trainer: users doc + trainers doc, active by default', () async {
      final service = MockAccountProvisioningService(firestore: firestore);

      final uid = await service.createAccount(
        email: 'new.trainer@thenet.cm',
        fullName: 'New Trainer',
        phone: '+237 600 11 22 33',
        role: UserRole.trainer,
        temporaryPassword: 'temporary1',
      );

      final userDoc = await firestore.collection('users').doc(uid).get();
      expect(userDoc.exists, isTrue);
      expect(userDoc.data()!['email'], 'new.trainer@thenet.cm');
      expect(userDoc.data()!['fullName'], 'New Trainer');
      expect(userDoc.data()!['role'], 'trainer');
      expect(userDoc.data()!['isActive'], isTrue);

      final trainerDoc = await firestore.collection('trainers').doc(uid).get();
      expect(trainerDoc.exists, isTrue);
      expect(trainerDoc.data()!['name'], 'New Trainer');
    });

    test('creates a staff account without a trainers doc', () async {
      final service = MockAccountProvisioningService(firestore: firestore);

      final uid = await service.createAccount(
        email: 'new.staff@thenet.cm',
        fullName: 'New Staff',
        phone: '+237 600 44 55 66',
        role: UserRole.staff,
        temporaryPassword: 'temporary2',
      );

      final userDoc = await firestore.collection('users').doc(uid).get();
      expect(userDoc.data()!['role'], 'staff');

      final trainerDoc = await firestore.collection('trainers').doc(uid).get();
      expect(trainerDoc.exists, isFalse);
    });

    test('throws DuplicateEmailException when the email already has a users doc', () async {
      await _seedUser(
        firestore,
        uid: 'existing',
        fullName: 'Existing Person',
        role: 'trainer',
        email: 'dup@thenet.cm',
      );
      final service = MockAccountProvisioningService(firestore: firestore);

      await expectLater(
        service.createAccount(
          email: 'dup@thenet.cm',
          fullName: 'Another',
          phone: '+237 600 77 88 99',
          role: UserRole.trainer,
          temporaryPassword: 'temporary3',
        ),
        throwsA(isA<DuplicateEmailException>()),
      );
    });
  });

  // -------------------------------------------------------------------------
  // TrainerStaffManagementScreen — widget tests against an isolated store
  // -------------------------------------------------------------------------
  group('TrainerStaffManagementScreen', () {
    late FakeFirebaseFirestore firestore;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      await firestore.collection('users').doc('t-zed').set({
        'email': 'zed@thenet.cm',
        'fullName': 'Zed Trainer',
        'phone': '+237 600 00 00 01',
        'role': 'trainer',
        'isActive': true,
        'createdAt': Timestamp.now(),
      });
      await firestore.collection('users').doc('s-amy').set({
        'email': 'amy@thenet.cm',
        'fullName': 'Amy Staff',
        'phone': '+237 600 00 00 02',
        'role': 'staff',
        'isActive': true,
        'createdAt': Timestamp.now(),
      });
      await firestore.collection('users').doc('t-bob').set({
        'email': 'bob@thenet.cm',
        'fullName': 'Bob Inactive',
        'phone': '+237 600 00 00 03',
        'role': 'trainer',
        'isActive': false,
        'createdAt': Timestamp.now(),
      });
    });

    testWidgets('lists trainers and staff together, sorted by full name', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      expect(find.text('Amy Staff'), findsOneWidget);
      expect(find.text('Bob Inactive'), findsOneWidget);
      expect(find.text('Zed Trainer'), findsOneWidget);
      // "Inactive" appears twice: the filter chip, plus Bob's status badge.
      expect(find.text('Inactive'), findsNWidgets(2));
    });

    testWidgets('an empty store shows the empty state', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, FakeFirebaseFirestore());

      expect(find.text('No trainers or staff yet'), findsOneWidget);
    });

    testWidgets('search narrows the list by name (case-insensitive)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await tester.enterText(find.byType(TextField), 'amy');
      await _settle(tester);

      expect(find.text('Amy Staff'), findsOneWidget);
      expect(find.text('Zed Trainer'), findsNothing);
      expect(find.text('Bob Inactive'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await _settle(tester);
      expect(find.text('No matches'), findsOneWidget);
    });

    testWidgets('role filters narrow the list to trainers / staff / inactive', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Staff');
      expect(find.text('Amy Staff'), findsOneWidget);
      expect(find.text('Zed Trainer'), findsNothing);
      expect(find.text('Bob Inactive'), findsNothing);

      await _tapText(tester, 'Trainers');
      expect(find.text('Zed Trainer'), findsOneWidget);
      expect(find.text('Bob Inactive'), findsOneWidget);
      expect(find.text('Amy Staff'), findsNothing);

      await _tapText(tester, 'Inactive', first: true);
      expect(find.text('Bob Inactive'), findsOneWidget);
      expect(find.text('Zed Trainer'), findsNothing);
      expect(find.text('Amy Staff'), findsNothing);
    });

    testWidgets('tapping a row opens a read-only detail sheet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Zed Trainer');

      expect(find.text('Details'), findsOneWidget);
      // Shown both in the list row and again in the detail sheet.
      expect(find.text('zed@thenet.cm'), findsWidgets);
      expect(find.text('+237 600 00 00 01'), findsOneWidget);
      expect(find.text('Deactivate'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
    });

    testWidgets('adding a trainer creates the account and writes a trainers doc', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = FakeFirebaseFirestore();
      await _pumpScreen(tester, store);

      await _tapText(tester, 'Add account');

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Nina New');
      await tester.enterText(fields.at(1), 'nina@thenet.cm');
      await tester.enterText(fields.at(2), '+237 600 55 66 77');
      await tester.enterText(fields.at(3), 'temporary9');
      await _settle(tester);

      await _tapText(tester, 'Create account');
      expect(find.text('Account created'), findsOneWidget);
      await _tapText(tester, 'Done');

      final users = await store.collection('users').get();
      final created = users.docs.firstWhere(
        (d) => d.data()['email'] == 'nina@thenet.cm',
      );
      expect(created.data()['role'], 'trainer');
      expect(created.data()['isActive'], isTrue);

      final trainerDoc = await store
          .collection('trainers')
          .doc(created.id)
          .get();
      expect(trainerDoc.exists, isTrue);
      expect(trainerDoc.data()!['name'], 'Nina New');
    });

    testWidgets('adding a staff account does not write a trainers doc', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = FakeFirebaseFirestore();
      await _pumpScreen(tester, store);

      await _tapText(tester, 'Add account');
      await _tapText(tester, 'Staff');

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Sam Staff');
      await tester.enterText(fields.at(1), 'sam@thenet.cm');
      await tester.enterText(fields.at(2), '+237 600 11 22 44');
      await tester.enterText(fields.at(3), 'temporary8');
      await _settle(tester);

      await _tapText(tester, 'Create account');
      expect(find.text('Account created'), findsOneWidget);
      await _tapText(tester, 'Done');

      final users = await store.collection('users').get();
      final created = users.docs.firstWhere(
        (d) => d.data()['email'] == 'sam@thenet.cm',
      );
      expect(created.data()['role'], 'staff');

      final trainerDoc = await store
          .collection('trainers')
          .doc(created.id)
          .get();
      expect(trainerDoc.exists, isFalse);
    });

    testWidgets('adding an account with a duplicate email shows a specific error', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Add account');

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Copy Cat');
      await tester.enterText(fields.at(1), 'zed@thenet.cm');
      await tester.enterText(fields.at(2), '+237 600 99 88 77');
      await tester.enterText(fields.at(3), 'temporary7');
      await _settle(tester);

      await _tapText(tester, 'Create account');

      expect(
        find.text('An account already exists with this email.'),
        findsOneWidget,
      );
      // Still on the sheet, nothing created.
      expect(find.text('Account created'), findsNothing);
    });

    testWidgets('deactivating a trainer through the detail sheet flips isActive off', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Zed Trainer');
      await _tapText(tester, 'Deactivate');

      expect(find.text('Deactivate this account?'), findsOneWidget);
      // The confirm action in the dialog (the button behind it shares the label).
      await _tapText(tester, 'Deactivate');

      final doc = await firestore.collection('users').doc('t-zed').get();
      expect(doc.data()!['isActive'], isFalse);
    });

    testWidgets('reactivating an inactive trainer flips isActive back on', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _pumpScreen(tester, firestore);

      await _tapText(tester, 'Bob Inactive');
      expect(find.text('Reactivate'), findsOneWidget);
      await _tapText(tester, 'Reactivate');

      // Reactivation has no confirmation dialog — it applies immediately.
      final doc = await firestore.collection('users').doc('t-bob').get();
      expect(doc.data()!['isActive'], isTrue);
    });
  });

  // -------------------------------------------------------------------------
  // Router force-sign-out of a deactivated live session
  // -------------------------------------------------------------------------
  group('Deactivated live session (router)', () {
    testWidgets(
      'a signed-in user whose account was deactivated on the server is forced '
      'out to /login with an explanatory message',
      (tester) async {
        await MockBackend.seedIfNeeded();
        await MockBackend.auth.signOut();
        SharedPreferences.setMockInitialValues({'onboarding_seen': true});

        // Establish a live session, then deactivate the account out-of-band —
        // exactly what happens when an admin deactivates someone who is
        // already signed in elsewhere.
        final authService = AuthService();
        await authService.signIn(
          email: MockBackend.demoTrainerEmail,
          password: MockBackend.demoTrainerPassword,
        );
        await MockBackend.firestore
            .collection('users')
            .doc('trainer-jp')
            .update({'isActive': false});
        addTearDown(() async {
          await MockBackend.firestore
              .collection('users')
              .doc('trainer-jp')
              .update({'isActive': true});
          await MockBackend.auth.signOut();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const TnetTrackApp(),
          ),
        );
        await _pumpPastSplash(tester);
        // Let the async redirect resolve (role lookup + isActive check) and
        // land on /login. Poll instead of pumpAndSettle(), which could spin
        // on the route-redirect spinner's repeating indicator.
        for (var i = 0; i < 40 && find.text('Welcome back').evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(container.read(authServiceProvider).currentUser, isNull);
        expect(find.text('Welcome back'), findsOneWidget); // on /login
        expect(
          find.text('This account has been deactivated. Contact the administrator.'),
          findsOneWidget,
        );
      },
    );
  });
}
