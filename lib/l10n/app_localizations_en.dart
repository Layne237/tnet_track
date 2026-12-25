// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get retry => 'Retry';

  @override
  String get somethingWentWrong => 'Something went wrong';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsEmail => 'Email';

  @override
  String get settingsPhone => 'Phone';

  @override
  String get settingsEditProfile => 'Edit profile';

  @override
  String get settingsManagedByAdmin =>
      'Your account details are managed by the administrator.';

  @override
  String get settingsChangePassword => 'Change password';

  @override
  String settingsChangePasswordBody(String email) {
    return 'We\'ll email a password reset link to $email.';
  }

  @override
  String get settingsSendLink => 'Send link';

  @override
  String settingsResetSent(String email) {
    return 'Password reset link sent to $email.';
  }

  @override
  String get settingsResetFailed =>
      'Couldn\'t send the reset link. Please try again.';

  @override
  String settingsResetNotFound(String email) {
    return 'No account was found for $email.';
  }

  @override
  String get settingsResetTooManyRequests =>
      'Too many reset requests. Please wait a moment and try again.';

  @override
  String get settingsProfileLoadError => 'Couldn\'t load your account.';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsNotificationsHint =>
      'Choose what appears in your notifications and on the bell.';

  @override
  String get settingsPrefSaveFailed =>
      'Couldn\'t save your preference. Please try again.';

  @override
  String get prefAnnouncement => 'Announcements';

  @override
  String get prefApplication => 'Application updates';

  @override
  String get prefAttendance => 'Attendance reminders';

  @override
  String get prefCertificate => 'Certificate';

  @override
  String get prefGrading => 'Grading reminders';

  @override
  String get prefAccount => 'New accounts';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFrench => 'Français';

  @override
  String get settingsAbout => 'About';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutBuiltFor => 'Built for THE NET, Douala';

  @override
  String get logout => 'Log out';

  @override
  String get logoutConfirmTitle => 'Log out?';

  @override
  String get logoutConfirmBody =>
      'You\'ll need to sign in again to use TNET TRACK on this device.';

  @override
  String get roleStudent => 'Student';

  @override
  String get roleAlumni => 'Alumni';

  @override
  String get roleTrainer => 'Trainer';

  @override
  String get roleStaff => 'Staff';

  @override
  String get roleSuperAdmin => 'Super Admin';

  @override
  String get roleProspectiveStudent => 'Prospective student';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsMarkAllRead => 'Mark all as read';

  @override
  String get notificationsToday => 'Today';

  @override
  String get notificationsEarlier => 'Earlier';

  @override
  String get notificationsEmptyTitle => 'You\'re all caught up';

  @override
  String get notificationsEmptyMessage =>
      'New announcements and updates will show up here.';

  @override
  String get notificationsLoadError =>
      'Could not load your notifications. Please try again later.';

  @override
  String get notificationsPartialFailure =>
      'Some notifications could not be loaded right now.';

  @override
  String get notificationsNothingElse => 'Nothing else to show.';

  @override
  String get notificationsUnread => 'Unread';

  @override
  String get notificationsBellTooltip => 'Notifications';

  @override
  String notificationsBellTooltipUnread(int count) {
    return 'Notifications, $count unread';
  }

  @override
  String get timeJustNow => 'Just now';

  @override
  String timeMinutesAgo(int n) {
    return '${n}m ago';
  }

  @override
  String timeHoursAgo(int n) {
    return '${n}h ago';
  }

  @override
  String get timeYesterday => 'Yesterday';

  @override
  String timeDaysAgo(int n) {
    return '$n days ago';
  }

  @override
  String get nTrainingFallback => 'a training programme';

  @override
  String get nCertificateTitle => 'Your certificate is ready';

  @override
  String nCertificateBody(String training) {
    return 'Your $training certificate is available to view and share.';
  }

  @override
  String get nAppApprovedTitle => 'Application approved';

  @override
  String nAppApprovedBody(String ref) {
    return 'Your application $ref was approved. Welcome to THE NET!';
  }

  @override
  String get nAppRejectedTitle => 'Application update';

  @override
  String nAppRejectedBody(String ref) {
    return 'Your application $ref was not accepted this time.';
  }

  @override
  String get nAppReviewTitle => 'Application under review';

  @override
  String nAppReviewBody(String ref) {
    return 'Your application $ref is being reviewed.';
  }

  @override
  String nAttendanceTodayTitle(String cohort) {
    return 'Mark attendance for $cohort today';
  }

  @override
  String get nAttendanceTodayBody =>
      'Today\'s session has no attendance record yet.';

  @override
  String nAttendanceMissedTitle(String cohort) {
    return 'Attendance not marked for $cohort';
  }

  @override
  String nAttendanceMissedBody(String day) {
    return 'No attendance was recorded for the session on $day.';
  }

  @override
  String nGradingTitle(String cohort) {
    return 'Grading pending for $cohort';
  }

  @override
  String nGradingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students still to evaluate.',
      one: '1 student still to evaluate.',
    );
    return '$_temp0';
  }

  @override
  String nNewApplicationTitle(String name) {
    return 'New application from $name';
  }

  @override
  String nNewAccountTitle(String role) {
    return 'New account: $role';
  }

  @override
  String nNewAccountBody(String name, String email) {
    return '$name ($email) was added.';
  }

  @override
  String get loginWelcome => 'Welcome back';

  @override
  String get loginSubtitle => 'Log in to continue to TNET TRACK';

  @override
  String get loginEmailLabel => 'Email or phone';

  @override
  String get loginEmailRequired => 'Email or phone is required';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginPasswordRequired => 'Password is required';

  @override
  String get loginPasswordTooShort => 'Password must be at least 8 characters';

  @override
  String get loginButton => 'Log in';

  @override
  String get loginNoAccount => 'Don\'t have an account?';

  @override
  String get loginCreateAccount => 'Create account';

  @override
  String get loginInvalid =>
      'Invalid email/phone or password. Please try again.';

  @override
  String get loginDeactivated =>
      'This account has been deactivated. Contact the administrator.';

  @override
  String get loginNotSetUp =>
      'This account has not been set up yet. Contact the administrator.';
}
