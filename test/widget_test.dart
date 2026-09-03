// Smoke test: the real app (lib/main.dart's TnetTrackApp) must boot and
// navigate correctly even when Firebase hasn't been configured, since
// Firebase-backed services degrade gracefully instead of throwing (see
// FirebaseAuthService, AuthService, StorageService). This test never calls
// Firebase.initializeApp(), so it exercises exactly that "not configured"
// path — matching a fresh `flutter run` in this repo today.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tnet_track/app.dart';

void main() {
  testWidgets('boots without Firebase and reaches onboarding on first launch', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: TnetTrackApp()));
    await tester.pump();

    expect(find.text('TNET TRACK'), findsOneWidget);

    // Advance past the splash's fixed 2s delay manually — pumpAndSettle
    // would hang forever on the splash's perpetually-repeating dot
    // animation.
    await tester.pump(const Duration(seconds: 2, milliseconds: 200));
    await tester.pump();
    await tester.pump();

    // Not signed in (no Firebase) + first launch (no onboarding-seen flag)
    // -> onboarding, not a crash.
    expect(find.text('Track your training journey'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
