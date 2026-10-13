import '../../data/models/user_account_model.dart';
import '../../shared/models/user_role.dart';

/// Returns a user-facing reason [target] cannot be deactivated right now,
/// or `null` if deactivating it is allowed.
///
/// Two guards, independent of which role is being deactivated:
/// - An admin can never deactivate their own account (self-lockout).
/// - The last **active** `superAdmin` can never be deactivated — otherwise
///   nothing could sign in to reverse it. Only counts other accounts that
///   are both role `superAdmin` AND currently active; an already-inactive
///   superAdmin doesn't keep this one "not last".
///
/// Trainer & Staff Management (Screen 27) only ever lists `trainer`/`staff`
/// rows, so in practice neither guard is reachable through its own UI —
/// they exist here, independently testable, so the rule is correct and
/// reusable if a future screen ever manages admin accounts too.
String? deactivationBlockReason({
  required UserAccountModel target,
  required String currentUid,
  required List<UserAccountModel> allAccounts,
}) {
  if (target.uid == currentUid) {
    return "You can't deactivate your own account.";
  }

  if (target.role == UserRole.superAdmin && target.isActive) {
    final otherActiveSuperAdmins = allAccounts.where(
      (a) => a.role == UserRole.superAdmin && a.isActive && a.uid != target.uid,
    );
    if (otherActiveSuperAdmins.isEmpty) {
      return 'This is the last active Super Admin and cannot be deactivated.';
    }
  }

  return null;
}
