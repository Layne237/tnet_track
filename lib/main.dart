import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/mock/mock_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // TODO: run `flutterfire configure` to generate lib/firebase_options.dart,
  // then pass `options: DefaultFirebaseOptions.currentPlatform` here. Until
  // then this relies on platform-native config files (google-services.json /
  // GoogleService-Info.plist) being present.
  //
  // Firebase isn't connected yet in this environment, so initialization is
  // expected to fail — caught here (rather than left to crash `main`) so the
  // app still boots either way.
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Firebase.initializeApp() failed — running without Firebase: $error');
  }

  // No real project configured: FirebaseAuthService/FirestoreService fall
  // back to MockBackend's in-memory Auth/Firestore stand-ins, so seed them
  // with demo data before anything queries them.
  if (Firebase.apps.isEmpty) {
    await MockBackend.seedIfNeeded();
  }

  runApp(const ProviderScope(child: TnetTrackApp()));
}
