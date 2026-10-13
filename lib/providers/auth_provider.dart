import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_service.dart';
import '../shared/models/user_role.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// A one-shot message the router's redirect sets right before forcing a
/// sign-out and sending the user to `/login` — currently only used for "this
/// account has been deactivated." [LoginScreen] reads and clears it once, so
/// it doesn't reappear on a later, unrelated visit to the login screen.
final authErrorMessageProvider = StateProvider<String?>((ref) => null);

/// Emits the current Firebase [User], or null when signed out. Drives the
/// router's redirect logic between the public/auth flows and role homes.
final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

/// Resolves the signed-in user's [UserRole] from Firestore. Null while
/// signed out, or if the user document has no role assigned yet.
final currentUserRoleProvider = FutureProvider<UserRole?>((ref) async {
  final authState = ref.watch(authStateChangesProvider);
  final user = authState.value;
  if (user == null) return null;
  return ref.watch(authServiceProvider).getUserRole(user.uid);
});
