import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../core/config/backend_config.dart';
import '../../core/constants/app_constants.dart';
import '../../core/mock/mock_backend.dart';
import '../../firebase_options.dart';
import '../../shared/models/user_role.dart';

/// Thrown when an account is requested for an email that already has a
/// `users/{uid}` doc.
class DuplicateEmailException implements Exception {
  const DuplicateEmailException();

  @override
  String toString() => 'An account already exists with this email.';
}

/// Creates a trainer/staff account — the one seam the admin's Trainer &
/// Staff Management screen (Screen 27) needs for account creation, kept
/// separate from the rest of [AuthService] specifically so it can be
/// swapped for a real-Firebase-safe implementation without touching the
/// screen that calls it.
///
/// Real Firebase's `createUserWithEmailAndPassword` can only ever create
/// an account for the CURRENTLY signed-in client and signs that client in
/// as the new user — calling it from an already-signed-in admin session
/// would sign the admin out and in as the account they just created. There
/// is no client-side way around that; it needs a Cloud Function (Admin
/// SDK) or a secondary `FirebaseApp` instance to provision an account
/// without disturbing the caller's own session.
abstract class AccountProvisioningService {
  Future<String> createAccount({
    required String email,
    required String fullName,
    required String phone,
    required UserRole role,
    required String temporaryPassword,
  });
}

/// Mock-backend implementation (the default): registers the credentials on
/// [MockBackend.auth] directly, which never touches the admin's session.
/// On real Firebase, [FirebaseAccountProvisioningService] is used instead.
class MockAccountProvisioningService implements AccountProvisioningService {
  MockAccountProvisioningService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? AppBackend.firestore;

  final FirebaseFirestore _firestore;

  @override
  Future<String> createAccount({
    required String email,
    required String fullName,
    required String phone,
    required UserRole role,
    required String temporaryPassword,
  }) async {
    final existing =
        await _firestore.collection(AppConstants.usersCollection).where('email', isEqualTo: email).limit(1).get();
    if (existing.docs.isNotEmpty) {
      throw const DuplicateEmailException();
    }

    final uid = 'provisioned-${DateTime.now().microsecondsSinceEpoch}';

    // Registers credentials on the same mock auth backend everything else
    // uses — the same mechanism the seeded demo accounts use (see
    // MockBackend.auth's constructor chain calling registerDemoAccount).
    // Crucially this never calls signInWithCredential/
    // createUserWithEmailAndPassword, so the admin's own session, still
    // pointed at their own MockUser, is completely untouched.
    MockBackend.auth.registerDemoAccount(
      MockUser(uid: uid, email: email, displayName: fullName),
      temporaryPassword,
    );

    await writeAccountDocs(_firestore, uid: uid, email: email, fullName: fullName, phone: phone, role: role);
    return uid;
  }
}

/// Writes `users/{uid}` (and `trainers/{uid}` for a trainer) — the same
/// documents on both backends.
Future<void> writeAccountDocs(
  FirebaseFirestore firestore, {
  required String uid,
  required String email,
  required String fullName,
  required String phone,
  required UserRole role,
}) async {
  await firestore.collection(AppConstants.usersCollection).doc(uid).set({
    'email': email,
    'fullName': fullName,
    'phone': phone,
    'role': role.name,
    'isActive': true,
    'createdAt': Timestamp.now(),
  });

  if (role == UserRole.trainer) {
    await firestore.collection(AppConstants.trainersCollection).doc(uid).set({
      'name': fullName,
      'email': email,
      'phone': phone,
      'bio': null,
      'profilePhotoUrl': null,
      'specializations': <String>[],
      'assignedCohortIds': <String>[],
      'isLeadTrainer': false,
      'createdAt': Timestamp.now(),
    });
  }
}

/// Real-Firebase implementation (Spark plan, no Cloud Functions): creates
/// the Auth user on a short-lived secondary [FirebaseApp], so the admin
/// stays signed in on the primary app, then writes `users/{uid}` with the
/// primary (admin-authenticated) Firestore, signs out of the secondary app
/// and deletes it.
class FirebaseAccountProvisioningService implements AccountProvisioningService {
  FirebaseAccountProvisioningService({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  static const _appName = 'provisioning';

  final FirebaseFirestore _firestore;

  @override
  Future<String> createAccount({
    required String email,
    required String fullName,
    required String phone,
    required UserRole role,
    required String temporaryPassword,
  }) async {
    final existing =
        await _firestore.collection(AppConstants.usersCollection).where('email', isEqualTo: email).limit(1).get();
    if (existing.docs.isNotEmpty) {
      throw const DuplicateEmailException();
    }

    // A previous attempt that crashed mid-way may have left the app behind.
    for (final app in Firebase.apps.where((a) => a.name == _appName).toList()) {
      await app.delete();
    }
    final app = await Firebase.initializeApp(name: _appName, options: DefaultFirebaseOptions.currentPlatform);
    try {
      final auth = FirebaseAuth.instanceFor(app: app);
      // Keep the new user's session in memory only (web would otherwise
      // persist it in IndexedDB under the secondary app's name).
      if (kIsWeb) await auth.setPersistence(Persistence.NONE);

      final UserCredential credential;
      try {
        credential = await auth.createUserWithEmailAndPassword(email: email, password: temporaryPassword);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') throw const DuplicateEmailException();
        rethrow;
      }
      final newUser = credential.user!;

      try {
        await writeAccountDocs(_firestore, uid: newUser.uid, email: email, fullName: fullName, phone: phone, role: role);
      } catch (_) {
        // Don't leave an Auth user with no users/{uid} doc (it couldn't sign
        // in anyway): it's still signed in on the secondary app, so it can
        // delete itself.
        try {
          await newUser.delete();
        } catch (_) {}
        rethrow;
      }

      await auth.signOut();
      return newUser.uid;
    } finally {
      await app.delete();
    }
  }
}
