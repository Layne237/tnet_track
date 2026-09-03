import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Thin wrapper around [FirebaseAuth] used by repositories/providers so the
/// rest of the app never touches the Firebase SDK directly.
///
/// Degrades gracefully when Firebase hasn't been configured yet (see
/// `main.dart`): [currentUser] is null and [authStateChanges] emits null,
/// rather than throwing, so screens that only read auth state (e.g. the
/// splash/router redirect) work before a real Firebase project is wired up.
/// The write methods (sign in/up/out) still throw — there's no reasonable
/// "no-op" behavior for those, and by the time a user taps a real auth
/// button, a clear error is the right outcome.
class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null);

  final FirebaseAuth? _auth;

  Stream<User?> get authStateChanges => _auth?.authStateChanges() ?? Stream.value(null);

  User? get currentUser => _auth?.currentUser;

  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    return _requireAuth().signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    return _requireAuth().createUserWithEmailAndPassword(email: email, password: password);
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _requireAuth().sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() {
    return _auth?.signOut() ?? Future.value();
  }

  FirebaseAuth _requireAuth() {
    final auth = _auth;
    if (auth == null) {
      throw StateError(
        'Firebase is not configured yet. Run `flutterfire configure` before signing in/up.',
      );
    }
    return auth;
  }
}
