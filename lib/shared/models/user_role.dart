/// The 6 user roles in TNET TRACK. Prospective students browse and apply
/// without an account, so they are represented but never persisted as an
/// authenticated user role in Firestore.
enum UserRole {
  superAdmin,
  staff,
  trainer,
  student,
  prospectiveStudent,
  alumni;

  String get label {
    switch (this) {
      case UserRole.superAdmin:
        return 'Super Admin';
      case UserRole.staff:
        return 'Staff / Coordinator';
      case UserRole.trainer:
        return 'Trainer';
      case UserRole.student:
        return 'Student';
      case UserRole.prospectiveStudent:
        return 'Prospective Student';
      case UserRole.alumni:
        return 'Alumni';
    }
  }

  /// Whether this role requires authentication. Prospective students use
  /// the public flow without signing in.
  bool get requiresAuth => this != UserRole.prospectiveStudent;

  static UserRole fromString(String value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.prospectiveStudent,
    );
  }
}
