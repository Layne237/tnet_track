import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants/app_constants.dart';
import '../../data/services/firebase_auth_service.dart';
import '../../shared/models/user_role.dart';

/// App-level auth orchestration: wraps [FirebaseAuthService] and resolves
/// the authenticated user's [UserRole] from the `users` collection so
/// [AppRouter] can redirect to the correct role home screen after login.
///
/// Like [FirebaseAuthService], this degrades gracefully when Firebase isn't
/// configured yet: [getUserRole] returns null instead of throwing, since
/// [currentUser] is already null in that case and callers shouldn't reach
/// this with a real uid until Firebase is actually connected.
///
/// Note: the Riverpod provider for this class (`authServiceProvider`) lives
/// in `lib/providers/auth_provider.dart`, not here — don't redeclare it in
/// this file. Router redirect logic and `currentUserRoleProvider` both
/// depend on [getUserRole] existing on this class.
class AuthService {
  AuthService({
    FirebaseAuthService? firebaseAuthService,
    FirebaseFirestore? firestore,
  })  : _firebaseAuthService = firebaseAuthService ?? FirebaseAuthService(),
        _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseAuthService _firebaseAuthService;
  final FirebaseFirestore? _firestore;

  Stream<User?> get authStateChanges => _firebaseAuthService.authStateChanges;

  User? get currentUser => _firebaseAuthService.currentUser;

  Future<UserRole?> getCurrentUserRole() async {
    final user = currentUser;
    if (user == null) return null;
    return getUserRole(user.uid);
  }

  Future<UserRole?> getUserRole(String uid) async {
    final firestore = _firestore;
    if (firestore == null) return null;
    final doc = await firestore.collection(AppConstants.usersCollection).doc(uid).get();
    final roleString = doc.data()?['role'] as String?;
    if (roleString == null) return null;
    return UserRole.fromString(roleString);
  }

  Future<User?> signIn({required String email, required String password}) async {
    final credential = await _firebaseAuthService.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credential.user;
  }

  Future<User?> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    final credential = await _firebaseAuthService.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    final firestore = _firestore;
    if (user != null && firestore != null) {
      await firestore.collection(AppConstants.usersCollection).doc(user.uid).set({
        'email': email,
        'fullName': fullName,
        'phone': phone,
        'role': UserRole.student.name,
        'createdAt': Timestamp.now(),
      });
    }
    return user;
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _firebaseAuthService.sendPasswordResetEmail(email);
  }

  Future<void> signOut() {
    return _firebaseAuthService.signOut();
  }
}
