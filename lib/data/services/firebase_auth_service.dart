import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/mock/mock_backend.dart';

/// Thin wrapper around [FirebaseAuth] used by repositories/providers so the
/// rest of the app never touches the Firebase SDK directly.
///
/// Falls back to [MockBackend.auth] when no Firebase project is configured
/// yet (see `main.dart`), so sign-in/sign-up and auth state work end-to-end
/// against in-memory data instead of throwing.
class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : MockBackend.auth);

  final FirebaseAuth _auth;

  /// Real Firebase's `authStateChanges()` always replays the current user
  /// to a new listener immediately on subscribe. [MockBackend.auth]'s
  /// stream doesn't (it's a bare broadcast stream), so a listener that
  /// starts watching *after* sign-in already happened — e.g. a dashboard
  /// provider that only mounts once the router lands there — would wait
  /// forever for an event that already passed. Prepending the current
  /// value here makes both backends behave the same way.
  Stream<User?> get authStateChanges async* {
    yield currentUser;
    yield* _auth.authStateChanges();
  }

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    return _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() {
    return _auth.signOut();
  }
}
