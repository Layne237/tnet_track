import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tnet_track/app.dart';
import 'package:tnet_track/core/mock/mock_backend.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/providers/auth_provider.dart';
import 'package:tnet_track/shared/models/user_role.dart';

/// Pumps the splash screen's fixed 2s minimum-display delay the same way
/// `test/widget_test.dart` does — `pumpAndSettle()` would hang forever on
/// its perpetually-repeating dot animation. The leading bare `pump()`
/// matters: without it, the `Future.delayed` timer splash's `initState`
/// schedules isn't reliably captured by the very next duration-pump's
/// clock advance, and `pumpWidget`'s own implicit first frame isn't a
/// substitute for it.
Future<void> _pumpPastSplash(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 2, milliseconds: 200));
  await tester.pump();
  await tester.pump();
}

void main() {
  // These exercise the real MockBackend singleton and AuthService exactly
  // as the running app does — no isolated fake data, since the point is to
  // confirm the actual demo-login/mock-auth wiring, not a synthetic stand-in
  // of it.

  group('AuthService against MockBackend (no UI)', () {
    test('both demo accounts sign in with the right identity, and switching between them does not bleed state', () async {
      await MockBackend.seedIfNeeded();
      final authService = AuthService();

      final student = await authService.signIn(
        email: MockBackend.demoStudentEmail,
        password: MockBackend.demoStudentPassword,
      );
      expect(student?.uid, 'demo-student');
      expect(authService.currentUser?.uid, 'demo-student');
      expect(await authService.getCurrentUserRole(), UserRole.student);

      // Switch directly to the trainer account without signing out first —
      // the specific risk flagged when the trainer demo login was added.
      final trainer = await authService.signIn(
        email: MockBackend.demoTrainerEmail,
        password: MockBackend.demoTrainerPassword,
      );
      expect(trainer?.uid, 'trainer-jp');
      expect(authService.currentUser?.uid, 'trainer-jp'); // not still demo-student
      expect(await authService.getCurrentUserRole(), UserRole.trainer);
    });

    test('every demo account (one per UserRole, plus the sparse/alumni extras) signs in with its right uid and role', () async {
      await MockBackend.seedIfNeeded();
      final authService = AuthService();

      const accounts = [
        (email: MockBackend.demoStudentEmail, password: MockBackend.demoStudentPassword, uid: 'demo-student', role: UserRole.student),
        (email: MockBackend.demoTrainerEmail, password: MockBackend.demoTrainerPassword, uid: 'trainer-jp', role: UserRole.trainer),
        (email: MockBackend.demoStaffEmail, password: MockBackend.demoStaffPassword, uid: 'demo-staff', role: UserRole.staff),
        (email: MockBackend.demoAdminEmail, password: MockBackend.demoAdminPassword, uid: 'demo-admin', role: UserRole.superAdmin),
        (email: MockBackend.demoStudent2Email, password: MockBackend.demoStudent2Password, uid: 'demo-student-2', role: UserRole.student),
        (email: MockBackend.demoAlumniEmail, password: MockBackend.demoAlumniPassword, uid: 'demo-alumni', role: UserRole.alumni),
      ];

      for (final account in accounts) {
        final user = await authService.signIn(email: account.email, password: account.password);
        expect(user?.uid, account.uid, reason: '${account.email} should sign in as ${account.uid}');
        expect(authService.currentUser?.uid, account.uid);
        expect(await authService.getCurrentUserRole(), account.role, reason: '${account.email} should resolve to ${account.role}');
      }
    });

    test('a wrong password throws and leaves the current session untouched', () async {
      await MockBackend.seedIfNeeded();
      final authService = AuthService();
      await authService.signIn(email: MockBackend.demoStudentEmail, password: MockBackend.demoStudentPassword);

      await expectLater(
        authService.signIn(email: MockBackend.demoStudentEmail, password: 'wrong-password'),
        throwsA(anything),
      );
      // The failed attempt didn't sign anyone out or corrupt the session.
      expect(authService.currentUser?.uid, 'demo-student');
    });
  });

  group('Login screen (full app)', () {
    // MockBackend.auth is a process-wide singleton (persists across
    // testWidgets calls within this file, same as real Firebase persists a
    // session across screens) — sign out first so splash actually routes to
    // /login instead of treating a previous test's session as still active.
    setUp(() async {
      await MockBackend.seedIfNeeded();
      await MockBackend.auth.signOut();
    });

    testWidgets('signing in as the demo student reaches Student Home', (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TnetTrackApp()));
      await _pumpPastSplash(tester);

      expect(find.text('Welcome back'), findsOneWidget); // on /login

      await tester.enterText(find.byType(TextFormField).at(0), MockBackend.demoStudentEmail);
      await tester.enterText(find.byType(TextFormField).at(1), MockBackend.demoStudentPassword);
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back to TNET TRACK'), findsOneWidget); // Student Home's subtitle
      expect(find.text('Quick access'), findsOneWidget);
    });

    testWidgets('signing in as the demo trainer reaches Trainer Home', (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TnetTrackApp()));
      await _pumpPastSplash(tester);

      expect(find.text('Welcome back'), findsOneWidget); // on /login

      await tester.enterText(find.byType(TextFormField).at(0), MockBackend.demoTrainerEmail);
      await tester.enterText(find.byType(TextFormField).at(1), MockBackend.demoTrainerPassword);
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();

      expect(find.text('My Cohorts'), findsOneWidget); // Trainer Home section header
      expect(find.textContaining('Frontend Development'), findsWidgets); // their assigned cohort
    });

    testWidgets('a wrong password shows an inline error and stays on the login screen', (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TnetTrackApp()));
      await _pumpPastSplash(tester);

      await tester.enterText(find.byType(TextFormField).at(0), MockBackend.demoStudentEmail);
      await tester.enterText(find.byType(TextFormField).at(1), 'not-the-right-password');
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();

      expect(find.text('Invalid email/phone or password. Please try again.'), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget); // still on /login, not crashed/stuck
      expect(tester.takeException(), isNull);
    });

    testWidgets('signing out from Settings returns to the login screen', (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const TnetTrackApp()));
      await _pumpPastSplash(tester);

      await tester.enterText(find.byType(TextFormField).at(0), MockBackend.demoStudentEmail);
      await tester.enterText(find.byType(TextFormField).at(1), MockBackend.demoStudentPassword);
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(find.text('Quick access'), findsOneWidget); // Student Home

      // Dashboard avatar -> /settings (Screen 32), then Log out + confirm.
      await tester.tap(find.byKey(const ValueKey('dashboard-avatar')));
      await tester.pumpAndSettle();
      // The Settings list builds lazily — scroll until the button exists.
      final logout = find.byKey(const ValueKey('logout-button'));
      await tester.scrollUntilVisible(logout, 300, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      await tester.tap(logout);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Log out'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget); // back on /login
      expect(container.read(authServiceProvider).currentUser, isNull);
    });
  });
}
