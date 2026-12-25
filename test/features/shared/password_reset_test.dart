import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tnet_track/data/models/user_account_model.dart';
import 'package:tnet_track/data/repositories/user_account_repository.dart';
import 'package:tnet_track/data/services/firebase_auth_service.dart';
import 'package:tnet_track/data/services/firestore_service.dart';
import 'package:tnet_track/features/auth/auth_service.dart';
import 'package:tnet_track/features/shared_screens/screens/settings_screen.dart';
import 'package:tnet_track/l10n/app_localizations.dart';
import 'package:tnet_track/providers/admin_provider.dart';
import 'package:tnet_track/providers/auth_provider.dart';

class _RecordingAuthService extends AuthService {
  _RecordingAuthService(FakeFirebaseFirestore firestore, {this.error})
      : super(
          firebaseAuthService: FirebaseAuthService(firebaseAuth: MockFirebaseAuth()),
          firestore: firestore,
        );

  final Object? error;
  String? lastResetEmail;

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    lastResetEmail = email;
    if (error != null) throw error!;
  }
}

Future<void> _settle(WidgetTester tester, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_RecordingAuthService> _pumpSettings(
  WidgetTester tester, {
  required _RecordingAuthService authService,
  Locale locale = const Locale('en'),
}) async {
  final fs = FakeFirebaseFirestore();
  await fs.collection('users').doc('student-1').set({
    'email': 'student@thenet.cm',
    'fullName': 'Aïcha Mballa',
    'phone': '+237 600 00 00 01',
    'role': 'student',
    'createdAt': Timestamp.fromDate(DateTime(2024)),
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(authService),
        authStateChangesProvider.overrideWith(
          (ref) => Stream.value(MockUser(uid: 'student-1', email: 'student@thenet.cm')),
        ),
        userAccountRepositoryProvider.overrideWithValue(
          UserAccountRepository(
            service: FirestoreService<UserAccountModel>(
              collectionPath: 'users',
              fromFirestore: UserAccountModel.fromFirestore,
              toFirestore: (a) => a.toFirestore(),
              firestore: fs,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SettingsScreen(),
      ),
    ),
  );
  await _settle(tester);
  return authService;
}

Future<void> _requestReset(
  WidgetTester tester, {
  required String changePasswordLabel,
  required String sendLinkLabel,
}) async {
  final button = find.text(changePasswordLabel);
  await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).last);
  await _settle(tester, 3);
  await tester.tap(button);
  await _settle(tester, 3);
  await tester.tap(find.widgetWithText(TextButton, sendLinkLabel));
  await _settle(tester, 3);
}

void main() {
  testWidgets('Change password calls sendPasswordResetEmail and shows localized confirmation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final authService = await _pumpSettings(tester, authService: _RecordingAuthService(FakeFirebaseFirestore()));
    await _requestReset(tester, changePasswordLabel: 'Change password', sendLinkLabel: 'Send link');

    expect(authService.lastResetEmail, 'student@thenet.cm');
    expect(find.text('Password reset link sent to student@thenet.cm.'), findsOneWidget);
  });

  testWidgets('Firebase Auth errors surface clear localized feedback in both languages', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await _pumpSettings(
      tester,
      authService: _RecordingAuthService(
        FakeFirebaseFirestore(),
        error: FirebaseAuthException(code: 'too-many-requests'),
      ),
    );
    await _requestReset(tester, changePasswordLabel: 'Change password', sendLinkLabel: 'Send link');
    expect(
      find.text('Too many reset requests. Please wait a moment and try again.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await _settle(tester, 2);
    await _pumpSettings(
      tester,
      locale: const Locale('fr'),
      authService: _RecordingAuthService(
        FakeFirebaseFirestore(),
        error: FirebaseAuthException(code: 'user-not-found'),
      ),
    );
    await _requestReset(tester, changePasswordLabel: 'Changer le mot de passe', sendLinkLabel: 'Envoyer le lien');
    expect(
      find.text("Aucun compte n'a été trouvé pour student@thenet.cm."),
      findsOneWidget,
    );
  });
}
