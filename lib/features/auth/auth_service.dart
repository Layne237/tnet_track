import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_constants.dart';
import '../../core/config/backend_config.dart';
import '../../core/mock/mock_backend.dart' show MockBackend;
import '../../data/services/firebase_auth_service.dart';
import '../../shared/models/user_role.dart';

/// Thrown by [AuthService.signIn] when the credentials are correct but the
/// account has been deactivated by an admin (Trainer & Staff Management,
/// Screen 27) — kept distinct from a plain wrong-password failure so
/// [LoginScreen] can show a specific message instead of the generic one.
class AccountDeactivatedException implements Exception {
  const AccountDeactivatedException();

  @override
  String toString() => 'This account has been deactivated.';
}

/// Thrown by [AuthService.signIn] when the credentials are correct but there
/// is no `users/{uid}` document (or it has no `role`) — e.g. an account made
/// by hand in the Firebase console. The user is signed straight back out.
class AccountNotSetUpException implements Exception {
  const AccountNotSetUpException();

  @override
  String toString() => 'This account has not been set up.';
}

/// App-level auth orchestration: wraps [FirebaseAuthService] and resolves
/// the authenticated user's [UserRole] from the `users` collection so
/// [AppRouter] can redirect to the correct role home screen after login.
///
/// Falls back to [MockBackend.firestore] when no Firebase project is
/// configured yet (see `main.dart`), so [getUserRole] and [signUp] work
/// end-to-end against in-memory data instead of degrading to null/no-op.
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
        _firestore = firestore ?? AppBackend.firestore;

  final FirebaseAuthService _firebaseAuthService;
  final FirebaseFirestore _firestore;

  Stream<User?> get authStateChanges => _firebaseAuthService.authStateChanges;

  User? get currentUser => _firebaseAuthService.currentUser;

  Future<UserRole?> getCurrentUserRole() async {
    final user = currentUser;
    if (user == null) return null;
    return getUserRole(user.uid);
  }

  Future<UserRole?> getUserRole(String uid) async {
    final doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
    final roleString = doc.data()?['role'] as String?;
    if (roleString == null) return null;
    return UserRole.fromString(roleString);
  }

  /// The raw `users/{uid}` fields beyond just `role` — `email`, `fullName`,
  /// `phone` — for screens that need more than the role alone (e.g. Staff
  /// Home's greeting). There's no dedicated model for this (staff/admin
  /// have no profile collection, unlike students/trainers — see
  /// architecture notes); callers read whichever keys they need.
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
    return doc.data();
  }

  /// The uid of an existing `users/{uid}` doc with this email, or null if no
  /// account has signed up with it yet. Used to link an approved application
  /// to the applicant's real account (if they already created one) rather
  /// than minting a second identity for the same person — see Assign to
  /// Cohort (Screen 24).
  Future<String?> findUserIdByEmail(String email) async {
    final results = await _firestore
        .collection(AppConstants.usersCollection)
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    return results.docs.isEmpty ? null : results.docs.first.id;
  }

  Future<User?> signIn({required String email, required String password}) async {
    final credential = await _firebaseAuthService.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) return null;
    // Credentials were accepted before the users/{uid} doc is even read —
    // if it's missing (no role) or deactivated, sign straight back out
    // rather than leaving the user authenticated.
    Map<String, dynamic>? profile;
    try {
      profile = (await _firestore.collection(AppConstants.usersCollection).doc(user.uid).get()).data();
    } catch (_) {
      await _firebaseAuthService.signOut();
      rethrow;
    }
    if (profile?['role'] is! String) {
      await _firebaseAuthService.signOut();
      throw const AccountNotSetUpException();
    }
    if (profile?['isActive'] == false) {
      await _firebaseAuthService.signOut();
      throw const AccountDeactivatedException();
    }
    return user;
  }

  /// Whether the `users/{uid}` doc has `isActive` set to anything other
  /// than `false`. A missing field means the doc predates this feature and
  /// is treated as active, so existing seeded accounts keep working
  /// without a migration.
  Future<bool> isAccountActive(String uid) async {
    final doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
    return (doc.data()?['isActive'] as bool?) ?? true;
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
    if (user != null) {
      await _firestore.collection(AppConstants.usersCollection).doc(user.uid).set({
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
