import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/constants/app_constants.dart';
import '../../core/mock/mock_backend.dart';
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

// TODO: real Firebase — replace MockAccountProvisioningService with one
// backed by a Cloud Function (Admin SDK) or a secondary FirebaseApp
// instance. Do NOT call createUserWithEmailAndPassword on the primary
// FirebaseAuth instance here — see this file's class-level doc comment for
// why that signs the admin out.
class MockAccountProvisioningService implements AccountProvisioningService {
  MockAccountProvisioningService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : MockBackend.firestore);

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
    if (Firebase.apps.isEmpty) {
      MockBackend.auth.registerDemoAccount(
        MockUser(uid: uid, email: email, displayName: fullName),
        temporaryPassword,
      );
    }

    await _firestore.collection(AppConstants.usersCollection).doc(uid).set({
      'email': email,
      'fullName': fullName,
      'phone': phone,
      'role': role.name,
      'isActive': true,
      'createdAt': Timestamp.now(),
    });

    if (role == UserRole.trainer) {
      await _firestore.collection(AppConstants.trainersCollection).doc(uid).set({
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

    return uid;
  }
}
