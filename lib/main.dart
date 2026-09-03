import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // TODO: run `flutterfire configure` to generate lib/firebase_options.dart,
  // then pass `options: DefaultFirebaseOptions.currentPlatform` here. Until
  // then this relies on platform-native config files (google-services.json /
  // GoogleService-Info.plist) being present.
  //
  // Firebase isn't connected yet in this environment, so initialization is
  // expected to fail — caught here (rather than left to crash `main`) so the
  // app still boots and runs as a signed-out user. Firebase-backed services
  // (FirebaseAuthService, AuthService, StorageService) each check
  // `Firebase.apps.isNotEmpty` and degrade gracefully instead of throwing.
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Firebase.initializeApp() failed — running without Firebase: $error');
  }

  runApp(const ProviderScope(child: TnetTrackApp()));
}
