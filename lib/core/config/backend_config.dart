import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../mock/mock_backend.dart';

/// The one switch between the in-memory mock backend and the real Firebase
/// project. Off by default, so `flutter run`, `flutter test` and the Vercel
/// build keep using [MockBackend] exactly as before:
///
/// ```
/// flutter run --dart-define=USE_FIREBASE=true
/// flutter build web --dart-define=USE_FIREBASE=true
/// ```
const bool kUseFirebase = bool.fromEnvironment('USE_FIREBASE', defaultValue: false);

/// The backend instances every service falls back to when it isn't handed
/// one explicitly (tests hand theirs in). This is the only place that picks
/// between the real SDK and [MockBackend].
abstract final class AppBackend {
  static FirebaseAuth get auth => kUseFirebase ? FirebaseAuth.instance : MockBackend.auth;

  static FirebaseFirestore get firestore => kUseFirebase ? FirebaseFirestore.instance : MockBackend.firestore;

  /// Null on the mock: there is no mock storage, and nothing in the UI
  /// uploads files yet (materials are links).
  static FirebaseStorage? get storage => kUseFirebase ? FirebaseStorage.instance : null;

  /// Called once from `main()` before `runApp`.
  ///
  /// Firebase mode: initialises the default app from `firebase_options.dart`
  /// and waits for Auth to restore a persisted session (asynchronous on the
  /// web), so the splash screen sees the right `currentUser`. No seeding and
  /// no demo accounts.
  ///
  /// Mock mode: seeds [MockBackend] with the demo data, as before. Firebase
  /// isn't initialised at all.
  static Future<void> init() async {
    if (!kUseFirebase) {
      await MockBackend.seedIfNeeded();
      return;
    }
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    try {
      await FirebaseAuth.instance.authStateChanges().first.timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('Auth session restore did not finish in time: $error');
    }
  }
}
