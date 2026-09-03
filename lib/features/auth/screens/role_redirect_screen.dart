import 'package:flutter/material.dart';

/// Transient screen shown immediately after sign-in while
/// [AppRouter]'s redirect logic resolves the user's [UserRole] and
/// navigates to the matching role home screen. Should never be visible
/// for more than a moment.
class RoleRedirectScreen extends StatelessWidget {
  const RoleRedirectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
