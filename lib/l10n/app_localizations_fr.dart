// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get cancel => 'Annuler';

  @override
  String get close => 'Fermer';

  @override
  String get retry => 'Réessayer';

  @override
  String get somethingWentWrong => 'Une erreur s\'est produite';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsAccount => 'Compte';

  @override
  String get settingsEmail => 'E-mail';

  @override
  String get settingsPhone => 'Téléphone';

  @override
  String get settingsEditProfile => 'Modifier le profil';

  @override
  String get settingsManagedByAdmin =>
      'Les informations de votre compte sont gérées par l\'administrateur.';

  @override
  String get settingsChangePassword => 'Changer le mot de passe';

  @override
  String settingsChangePasswordBody(String email) {
    return 'Nous enverrons un lien de réinitialisation du mot de passe à $email.';
  }

  @override
  String get settingsSendLink => 'Envoyer le lien';

  @override
  String settingsResetSent(String email) {
    return 'Lien de réinitialisation envoyé à $email.';
  }

  @override
  String get settingsResetFailed =>
      'Impossible d\'envoyer le lien. Veuillez réessayer.';

  @override
  String settingsResetNotFound(String email) {
    return 'Aucun compte n\'a été trouvé pour $email.';
  }

  @override
  String get settingsResetTooManyRequests =>
      'Trop de demandes de réinitialisation. Veuillez patienter puis réessayer.';

  @override
  String get settingsProfileLoadError => 'Impossible de charger votre compte.';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsNotificationsHint =>
      'Choisissez ce qui apparaît dans vos notifications et sur la cloche.';

  @override
  String get settingsPrefSaveFailed =>
      'Impossible d\'enregistrer votre préférence. Veuillez réessayer.';

  @override
  String get prefAnnouncement => 'Annonces';

  @override
  String get prefApplication => 'Mises à jour des candidatures';

  @override
  String get prefAttendance => 'Rappels de présence';

  @override
  String get prefCertificate => 'Certificat';

  @override
  String get prefGrading => 'Rappels d\'évaluation';

  @override
  String get prefAccount => 'Nouveaux comptes';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFrench => 'Français';

  @override
  String get settingsAbout => 'À propos';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutBuiltFor => 'Conçu pour THE NET, Douala';

  @override
  String get logout => 'Se déconnecter';

  @override
  String get logoutConfirmTitle => 'Se déconnecter ?';

  @override
  String get logoutConfirmBody =>
      'Vous devrez vous reconnecter pour utiliser TNET TRACK sur cet appareil.';

  @override
  String get roleStudent => 'Apprenant';

  @override
  String get roleAlumni => 'Ancien apprenant';

  @override
  String get roleTrainer => 'Formateur';

  @override
  String get roleStaff => 'Personnel';

  @override
  String get roleSuperAdmin => 'Super administrateur';

  @override
  String get roleProspectiveStudent => 'Futur apprenant';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsMarkAllRead => 'Tout marquer comme lu';

  @override
  String get notificationsToday => 'Aujourd\'hui';

  @override
  String get notificationsEarlier => 'Plus tôt';

  @override
  String get notificationsEmptyTitle => 'Vous êtes à jour';

  @override
  String get notificationsEmptyMessage =>
      'Les nouvelles annonces et mises à jour apparaîtront ici.';

  @override
  String get notificationsLoadError =>
      'Impossible de charger vos notifications. Veuillez réessayer plus tard.';

  @override
  String get notificationsPartialFailure =>
      'Certaines notifications n\'ont pas pu être chargées pour le moment.';

  @override
  String get notificationsNothingElse => 'Rien d\'autre à afficher.';

  @override
  String get notificationsUnread => 'Non lu';

  @override
  String get notificationsBellTooltip => 'Notifications';

  @override
  String notificationsBellTooltipUnread(int count) {
    return 'Notifications, $count non lues';
  }

  @override
  String get timeJustNow => 'À l\'instant';

  @override
  String timeMinutesAgo(int n) {
    return 'il y a $n min';
  }

  @override
  String timeHoursAgo(int n) {
    return 'il y a $n h';
  }

  @override
  String get timeYesterday => 'Hier';

  @override
  String timeDaysAgo(int n) {
    return 'il y a $n jours';
  }

  @override
  String get nTrainingFallback => 'une formation';

  @override
  String get nCertificateTitle => 'Votre certificat est prêt';

  @override
  String nCertificateBody(String training) {
    return 'Votre certificat « $training » est disponible : vous pouvez le consulter et le partager.';
  }

  @override
  String get nAppApprovedTitle => 'Candidature acceptée';

  @override
  String nAppApprovedBody(String ref) {
    return 'Votre candidature $ref a été acceptée. Bienvenue à THE NET !';
  }

  @override
  String get nAppRejectedTitle => 'Mise à jour de votre candidature';

  @override
  String nAppRejectedBody(String ref) {
    return 'Votre candidature $ref n\'a pas été retenue cette fois-ci.';
  }

  @override
  String get nAppReviewTitle => 'Candidature en cours d\'examen';

  @override
  String nAppReviewBody(String ref) {
    return 'Votre candidature $ref est en cours d\'examen.';
  }

  @override
  String nAttendanceTodayTitle(String cohort) {
    return 'Faites l\'appel pour $cohort aujourd\'hui';
  }

  @override
  String get nAttendanceTodayBody =>
      'La séance d\'aujourd\'hui n\'a pas encore de présences enregistrées.';

  @override
  String nAttendanceMissedTitle(String cohort) {
    return 'Présences non enregistrées pour $cohort';
  }

  @override
  String nAttendanceMissedBody(String day) {
    return 'Aucune présence n\'a été enregistrée pour la séance du $day.';
  }

  @override
  String nGradingTitle(String cohort) {
    return 'Évaluations en attente pour $cohort';
  }

  @override
  String nGradingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count apprenants restent à évaluer.',
      one: '1 apprenant reste à évaluer.',
    );
    return '$_temp0';
  }

  @override
  String nNewApplicationTitle(String name) {
    return 'Nouvelle candidature de $name';
  }

  @override
  String nNewAccountTitle(String role) {
    return 'Nouveau compte : $role';
  }

  @override
  String nNewAccountBody(String name, String email) {
    return '$name ($email) a été ajouté(e).';
  }

  @override
  String get loginWelcome => 'Bon retour';

  @override
  String get loginSubtitle => 'Connectez-vous pour continuer sur TNET TRACK';

  @override
  String get loginEmailLabel => 'E-mail ou téléphone';

  @override
  String get loginEmailRequired => 'L\'e-mail ou le téléphone est requis';

  @override
  String get loginPasswordLabel => 'Mot de passe';

  @override
  String get loginPasswordRequired => 'Le mot de passe est requis';

  @override
  String get loginPasswordTooShort =>
      'Le mot de passe doit contenir au moins 8 caractères';

  @override
  String get loginButton => 'Se connecter';

  @override
  String get loginNoAccount => 'Vous n\'avez pas de compte ?';

  @override
  String get loginCreateAccount => 'Créer un compte';

  @override
  String get loginInvalid =>
      'E-mail/téléphone ou mot de passe invalide. Veuillez réessayer.';

  @override
  String get loginDeactivated =>
      'Ce compte a été désactivé. Contactez l\'administrateur.';

  @override
  String get loginNotSetUp =>
      'Ce compte n\'est pas encore configuré. Contactez l\'administrateur.';
}
