import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tnet_track/app.dart';
import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/data/models/user_account_model.dart';
import 'package:tnet_track/data/repositories/user_account_repository.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/shared_screens/screens/settings_screen.dart';
import 'package:tnet_track/providers/admin_provider.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/providers/locale_provider.dart';

// ---------------------------------------------------------------------------
// Helpers (full app on the seeded MockBackend)
// ---------------------------------------------------------------------------

Future<void> _settle(WidgetTester tester, [int steps = 20]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<ProviderContainer> _startApp(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TnetTrackApp()));
  // Past the splash's delay.
  await tester.pump();
  await tester.pump(const Duration(seconds: 2, milliseconds: 200));
  await _settle(tester);
  return container;
}

/// "Restarts" the app: tears the widget tree and providers down, then starts
/// a fresh container — only SharedPreferences (and the mock backend) remain.
Future<ProviderContainer> _restartApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await _settle(tester, 3);
  return _startApp(tester);
}

Future<void> _login(WidgetTester tester, String email, String password, {String button = 'Log in'}) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  await tester.tap(find.widgetWithText(ElevatedButton, button));
  await _settle(tester, 30);
}

Future<void> _openSettingsFromStudentHome(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('dashboard-avatar')));
  await _settle(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back).last);
  await _settle(tester);
}

Future<void> _logout(WidgetTester tester, {required String label}) async {
  final button = find.byKey(const ValueKey('logout-button'));
  await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).last);
  await _settle(tester, 3);
  await tester.tap(button);
  await _settle(tester, 5);
  await tester.tap(find.widgetWithText(TextButton, label));
  await _settle(tester, 30);
}

String? _badge(WidgetTester tester) {
  final f = find.byKey(const ValueKey('notification-badge'));
  return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
}

class _FailingUserAccountRepository extends UserAccountRepository {
  _FailingUserAccountRepository(FakeFirebaseFirestore fs)
      : super(
          service: FirestoreService<UserAccountModel>(
            collectionPath: 'users',
            fromFirestore: UserAccountModel.fromFirestore,
            toFirestore: (a) => a.toFirestore(),
            firestore: fs,
          ),
        );

  @override
  Future<void> update(String uid, Map<String, dynamic> data) async => throw Exception('offline');
}

// ---------------------------------------------------------------------------

void main() {
  group('resolveAppLocale', () {
    test('explicit choice wins; else device en/fr; else English', () {
      expect(resolveAppLocale(const Locale('fr'), [const Locale('en', 'US')]), const Locale('fr'));
      expect(resolveAppLocale(null, [const Locale('fr', 'CM')]), const Locale('fr'));
      expect(resolveAppLocale(null, [const Locale('de'), const Locale('en', 'GB')]), const Locale('en'));
      expect(resolveAppLocale(null, [const Locale('de')]), const Locale('en'));
    });
  });

  group('Settings on the seeded MockBackend (full app)', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      await MockBackend.seedIfNeeded();
      await MockBackend.auth.signOut();
    });
    tearDown(() async {
      await MockBackend.auth.signOut();
      await MockBackend.firestore.collection('users').doc('demo-student').update({'notificationPrefs': {}});
    });

    testWidgets('French changes Settings, Notifications and Login; survives a restart; English restores', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _startApp(tester);
      expect(find.text('Welcome back'), findsOneWidget);
      await _login(tester, MockBackend.demoStudentEmail, MockBackend.demoStudentPassword);
      await _openSettingsFromStudentHome(tester);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lang-fr')));
      await _settle(tester);
      expect(find.text('Paramètres'), findsOneWidget);
      expect(find.text('Compte'), findsOneWidget);
      expect(find.text('Changer le mot de passe'), findsOneWidget);
      expect(find.text('Annonces'), findsOneWidget);
      expect(find.text('Settings'), findsNothing);

      // Notifications, via the bell on the dashboard.
      await _back(tester);
      await tester.tap(find.byKey(const ValueKey('notification-bell')));
      await _settle(tester);
      expect(find.byTooltip('Tout marquer comme lu'), findsOneWidget);
      expect(find.text('Plus tôt'), findsOneWidget);
      expect(find.text('Votre certificat est prêt'), findsOneWidget);
      expect(find.byTooltip('Mark all as read'), findsNothing);
      await _back(tester);

      // Log out (in French) → Login in French.
      await _openSettingsFromStudentHome(tester);
      await _logout(tester, label: 'Se déconnecter');
      expect(find.text('Bon retour'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Se connecter'), findsOneWidget);

      // Restart: the choice was persisted.
      expect((await SharedPreferences.getInstance()).getString('app_locale'), 'fr');
      await _restartApp(tester);
      expect(find.text('Bon retour'), findsOneWidget);
      expect(find.text('E-mail ou téléphone'), findsOneWidget);

      // Back to English.
      await _login(tester, MockBackend.demoStudentEmail, MockBackend.demoStudentPassword, button: 'Se connecter');
      await _openSettingsFromStudentHome(tester);
      expect(find.text('Paramètres'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lang-en')));
      await _settle(tester);
      expect(find.text('Settings'), findsOneWidget);
      await _logout(tester, label: 'Log out');
      expect(find.text('Welcome back'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getString('app_locale'), 'en');
    });

    testWidgets('turning Certificate off removes it from the feed and the bell badge', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _startApp(tester);
      await _login(tester, MockBackend.demoStudentEmail, MockBackend.demoStudentPassword);
      expect(_badge(tester), '5'); // 4 announcements + 1 certificate

      await _openSettingsFromStudentHome(tester);
      await tester.tap(find.byKey(const ValueKey('pref-certificate')));
      await _settle(tester);
      final doc = await MockBackend.firestore.collection('users').doc('demo-student').get();
      expect((doc.data()!['notificationPrefs'] as Map)['certificate'], isFalse);

      await _back(tester);
      expect(_badge(tester), '4');
      await tester.tap(find.byKey(const ValueKey('notification-bell')));
      await _settle(tester);
      expect(find.text('Your certificate is ready'), findsNothing);
      expect(find.text('Welcome to FL7!'), findsOneWidget);
    });

    testWidgets('logout returns to Login; the next account sees none of the previous user\'s data', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await _startApp(tester);
      await _login(tester, MockBackend.demoStudentEmail, MockBackend.demoStudentPassword);
      expect(_badge(tester), '5');
      await _openSettingsFromStudentHome(tester);
      expect(find.text('Aïcha Mballa'), findsOneWidget);
      await _logout(tester, label: 'Log out');

      expect(find.text('Welcome back'), findsOneWidget);
      expect(container.read(authServiceProvider).currentUser, isNull);

      await _login(tester, MockBackend.demoTrainerEmail, MockBackend.demoTrainerPassword);
      expect(find.text('Aïcha Mballa'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('notification-bell')));
      await _settle(tester);
      expect(find.text('Your certificate is ready'), findsNothing); // student-only item
      expect(
        find.textContaining(RegExp(r'^(Mark attendance for FL7 today|Attendance not marked for FL7)$')),
        findsWidgets,
      );
      await _back(tester);

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await _settle(tester);
      expect(find.text('Jean-Paul Ateba'), findsOneWidget);
      expect(find.text('Trainer'), findsOneWidget);
      expect(find.text('Aïcha Mballa'), findsNothing);
      expect(find.text('Edit profile'), findsNothing);
      expect(find.text('Your account details are managed by the administrator.'), findsOneWidget);
      expect(container.read(currentUserAccountProvider).valueOrNull?.uid, 'trainer-jp');
    });
  });

  group('Settings preference save failure', () {
    testWidgets('a failed save reverts the toggle and shows an error', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fs = FakeFirebaseFirestore();
      await fs.collection('users').doc('staff-1').set({
        'email': 'staff@t.cm',
        'fullName': 'Sandra Staff',
        'phone': '+237 600 00 00 00',
        'role': 'staff',
        'createdAt': Timestamp.fromDate(DateTime(2024)),
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userAccountRepositoryProvider.overrideWithValue(_FailingUserAccountRepository(fs)),
            authStateChangesProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'staff-1'))),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await _settle(tester);
      expect(find.text('Sandra Staff'), findsOneWidget);

      SwitchListTile toggle() => tester.widget<SwitchListTile>(find.byKey(const ValueKey('pref-announcement')));
      expect(toggle().value, isTrue);

      await tester.tap(find.byKey(const ValueKey('pref-announcement')));
      await _settle(tester);
      expect(find.text("Couldn't save your preference. Please try again."), findsOneWidget);
      expect(toggle().value, isTrue);
      expect((await fs.collection('users').doc('staff-1').get()).data()!['notificationPrefs'], isNull);
    });
  });
}
