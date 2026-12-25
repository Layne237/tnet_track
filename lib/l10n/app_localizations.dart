import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsEmail;

  /// No description provided for @settingsPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get settingsPhone;

  /// No description provided for @settingsEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get settingsEditProfile;

  /// No description provided for @settingsManagedByAdmin.
  ///
  /// In en, this message translates to:
  /// **'Your account details are managed by the administrator.'**
  String get settingsManagedByAdmin;

  /// No description provided for @settingsChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsChangePassword;

  /// No description provided for @settingsChangePasswordBody.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email a password reset link to {email}.'**
  String settingsChangePasswordBody(String email);

  /// No description provided for @settingsSendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get settingsSendLink;

  /// No description provided for @settingsResetSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset link sent to {email}.'**
  String settingsResetSent(String email);

  /// No description provided for @settingsResetFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send the reset link. Please try again.'**
  String get settingsResetFailed;

  /// No description provided for @settingsResetNotFound.
  ///
  /// In en, this message translates to:
  /// **'No account was found for {email}.'**
  String settingsResetNotFound(String email);

  /// No description provided for @settingsResetTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many reset requests. Please wait a moment and try again.'**
  String get settingsResetTooManyRequests;

  /// No description provided for @settingsProfileLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your account.'**
  String get settingsProfileLoadError;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsNotificationsHint.
  ///
  /// In en, this message translates to:
  /// **'Choose what appears in your notifications and on the bell.'**
  String get settingsNotificationsHint;

  /// No description provided for @settingsPrefSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save your preference. Please try again.'**
  String get settingsPrefSaveFailed;

  /// No description provided for @prefAnnouncement.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get prefAnnouncement;

  /// No description provided for @prefApplication.
  ///
  /// In en, this message translates to:
  /// **'Application updates'**
  String get prefApplication;

  /// No description provided for @prefAttendance.
  ///
  /// In en, this message translates to:
  /// **'Attendance reminders'**
  String get prefAttendance;

  /// No description provided for @prefCertificate.
  ///
  /// In en, this message translates to:
  /// **'Certificate'**
  String get prefCertificate;

  /// No description provided for @prefGrading.
  ///
  /// In en, this message translates to:
  /// **'Grading reminders'**
  String get prefGrading;

  /// No description provided for @prefAccount.
  ///
  /// In en, this message translates to:
  /// **'New accounts'**
  String get prefAccount;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageFrench.
  ///
  /// In en, this message translates to:
  /// **'Français'**
  String get languageFrench;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutBuiltFor.
  ///
  /// In en, this message translates to:
  /// **'Built for THE NET, Douala'**
  String get aboutBuiltFor;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ll need to sign in again to use TNET TRACK on this device.'**
  String get logoutConfirmBody;

  /// No description provided for @roleStudent.
  ///
  /// In en, this message translates to:
  /// **'Student'**
  String get roleStudent;

  /// No description provided for @roleAlumni.
  ///
  /// In en, this message translates to:
  /// **'Alumni'**
  String get roleAlumni;

  /// No description provided for @roleTrainer.
  ///
  /// In en, this message translates to:
  /// **'Trainer'**
  String get roleTrainer;

  /// No description provided for @roleStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get roleStaff;

  /// No description provided for @roleSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'Super Admin'**
  String get roleSuperAdmin;

  /// No description provided for @roleProspectiveStudent.
  ///
  /// In en, this message translates to:
  /// **'Prospective student'**
  String get roleProspectiveStudent;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get notificationsToday;

  /// No description provided for @notificationsEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get notificationsEarlier;

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'New announcements and updates will show up here.'**
  String get notificationsEmptyMessage;

  /// No description provided for @notificationsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your notifications. Please try again later.'**
  String get notificationsLoadError;

  /// No description provided for @notificationsPartialFailure.
  ///
  /// In en, this message translates to:
  /// **'Some notifications could not be loaded right now.'**
  String get notificationsPartialFailure;

  /// No description provided for @notificationsNothingElse.
  ///
  /// In en, this message translates to:
  /// **'Nothing else to show.'**
  String get notificationsNothingElse;

  /// No description provided for @notificationsUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationsUnread;

  /// No description provided for @notificationsBellTooltip.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsBellTooltip;

  /// No description provided for @notificationsBellTooltipUnread.
  ///
  /// In en, this message translates to:
  /// **'Notifications, {count} unread'**
  String notificationsBellTooltipUnread(int count);

  /// No description provided for @timeJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}m ago'**
  String timeMinutesAgo(int n);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}h ago'**
  String timeHoursAgo(int n);

  /// No description provided for @timeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get timeYesterday;

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} days ago'**
  String timeDaysAgo(int n);

  /// No description provided for @nTrainingFallback.
  ///
  /// In en, this message translates to:
  /// **'a training programme'**
  String get nTrainingFallback;

  /// No description provided for @nCertificateTitle.
  ///
  /// In en, this message translates to:
  /// **'Your certificate is ready'**
  String get nCertificateTitle;

  /// No description provided for @nCertificateBody.
  ///
  /// In en, this message translates to:
  /// **'Your {training} certificate is available to view and share.'**
  String nCertificateBody(String training);

  /// No description provided for @nAppApprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Application approved'**
  String get nAppApprovedTitle;

  /// No description provided for @nAppApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'Your application {ref} was approved. Welcome to THE NET!'**
  String nAppApprovedBody(String ref);

  /// No description provided for @nAppRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Application update'**
  String get nAppRejectedTitle;

  /// No description provided for @nAppRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'Your application {ref} was not accepted this time.'**
  String nAppRejectedBody(String ref);

  /// No description provided for @nAppReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Application under review'**
  String get nAppReviewTitle;

  /// No description provided for @nAppReviewBody.
  ///
  /// In en, this message translates to:
  /// **'Your application {ref} is being reviewed.'**
  String nAppReviewBody(String ref);

  /// No description provided for @nAttendanceTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Mark attendance for {cohort} today'**
  String nAttendanceTodayTitle(String cohort);

  /// No description provided for @nAttendanceTodayBody.
  ///
  /// In en, this message translates to:
  /// **'Today\'s session has no attendance record yet.'**
  String get nAttendanceTodayBody;

  /// No description provided for @nAttendanceMissedTitle.
  ///
  /// In en, this message translates to:
  /// **'Attendance not marked for {cohort}'**
  String nAttendanceMissedTitle(String cohort);

  /// No description provided for @nAttendanceMissedBody.
  ///
  /// In en, this message translates to:
  /// **'No attendance was recorded for the session on {day}.'**
  String nAttendanceMissedBody(String day);

  /// No description provided for @nGradingTitle.
  ///
  /// In en, this message translates to:
  /// **'Grading pending for {cohort}'**
  String nGradingTitle(String cohort);

  /// No description provided for @nGradingBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 student still to evaluate.} other{{count} students still to evaluate.}}'**
  String nGradingBody(int count);

  /// No description provided for @nNewApplicationTitle.
  ///
  /// In en, this message translates to:
  /// **'New application from {name}'**
  String nNewApplicationTitle(String name);

  /// No description provided for @nNewAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'New account: {role}'**
  String nNewAccountTitle(String role);

  /// No description provided for @nNewAccountBody.
  ///
  /// In en, this message translates to:
  /// **'{name} ({email}) was added.'**
  String nNewAccountBody(String name, String email);

  /// No description provided for @loginWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginWelcome;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log in to continue to TNET TRACK'**
  String get loginSubtitle;

  /// No description provided for @loginEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email or phone'**
  String get loginEmailLabel;

  /// No description provided for @loginEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email or phone is required'**
  String get loginEmailRequired;

  /// No description provided for @loginPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// No description provided for @loginPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get loginPasswordRequired;

  /// No description provided for @loginPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get loginPasswordTooShort;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginButton;

  /// No description provided for @loginNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get loginNoAccount;

  /// No description provided for @loginCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get loginCreateAccount;

  /// No description provided for @loginInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid email/phone or password. Please try again.'**
  String get loginInvalid;

  /// No description provided for @loginDeactivated.
  ///
  /// In en, this message translates to:
  /// **'This account has been deactivated. Contact the administrator.'**
  String get loginDeactivated;

  /// No description provided for @loginNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'This account has not been set up yet. Contact the administrator.'**
  String get loginNotSetUp;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
