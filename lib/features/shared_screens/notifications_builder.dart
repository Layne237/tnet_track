import '../../core/routing/app_router.dart';
import '../../data/models/announcement_model.dart';
import '../../data/models/application_model.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/certificate_model.dart';
import '../../data/models/cohort_model.dart';
import '../../data/models/grade_model.dart';
import '../../data/models/user_account_model.dart';
import '../../shared/models/user_role.dart';

/// Notifications are **derived, not stored**: there is no notification model,
/// push delivery or Cloud Function. Each builder below is a pure function that
/// turns data the app already has into feed items for one role, so the feed is
/// fully testable and can later be replaced by real push without touching
/// the screen.

enum NotificationType { announcement, application, attendance, certificate, grading, account }

/// The categories a role's feed can contain — exactly the toggles Settings
/// shows for that role. Keys in `UserAccountModel.notificationPrefs` are
/// these enum names.
List<NotificationType> notificationCategoriesFor(UserRole role) => switch (role) {
      UserRole.student || UserRole.alumni => const [
          NotificationType.announcement,
          NotificationType.certificate,
          NotificationType.application,
        ],
      UserRole.trainer => const [
          NotificationType.announcement,
          NotificationType.attendance,
          NotificationType.grading,
        ],
      UserRole.staff => const [NotificationType.application, NotificationType.announcement],
      UserRole.superAdmin => const [
          NotificationType.application,
          NotificationType.account,
          NotificationType.announcement,
        ],
      UserRole.prospectiveStudent => const [],
    };

/// Which translatable message a generated item carries, with its values.
/// Announcements are user-written content and have none (shown as typed).
/// [NotificationItem.title]/[NotificationItem.body] hold the English text.
enum NotificationTextKey {
  certificate,
  appApproved,
  appRejected,
  appReview,
  attendanceToday,
  attendanceMissed,
  grading,
  newApplication,
  newAccount,
}

class NotificationText {
  const NotificationText(this.key, [this.args = const {}]);

  final NotificationTextKey key;
  final Map<String, Object?> args;
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.timestamp,
    this.route,
    this.text,
  });

  /// Stable across rebuilds (derived from the source record), so read state
  /// keyed on it survives restarts.
  final String id;
  final NotificationType type;
  final String title;
  final String body;
  final DateTime timestamp;

  /// Location to open when tapped, or null when the role has no screen for
  /// it (the row then shows the full text instead).
  final String? route;

  /// For generated items, what to translate (see [NotificationText]).
  final NotificationText? text;

  @override
  String toString() => 'NotificationItem($id, $title, $timestamp)';
}

/// How far back "recent" items (new accounts, cohorts that just ended) go.
const recentWindow = Duration(days: 14);

List<NotificationItem> _newestFirst(List<NotificationItem> items) =>
    items..sort((a, b) => b.timestamp.compareTo(a.timestamp));

NotificationItem _announcementItem(AnnouncementModel a, {String? route}) => NotificationItem(
      id: 'announcement:${a.id}',
      type: NotificationType.announcement,
      title: a.title,
      body: a.message,
      timestamp: a.postedAt,
      route: route,
    );

String _trainingLabel(Map<String, String> titles, String trainingId) =>
    titles[trainingId] ?? 'a training programme';

// ---------------------------------------------------------------------------
// Student / alumni
// ---------------------------------------------------------------------------

/// - announcements targeting the student's current cohort (Screen 13 rules,
///   [announcementTargetsCohort]);
/// - each unlocked certificate, at its issue date (skipped if undated);
/// - their own application's status change, matched by email (applications
///   carry no uid), once staff reviewed it ([ApplicationModel.reviewedAt]).
List<NotificationItem> buildStudentNotifications({
  required String studentId,
  required String? studentEmail,
  required CohortModel? currentCohort,
  required List<AnnouncementModel> announcements,
  required List<CertificateModel> certificates,
  required List<ApplicationModel> applications,
  Map<String, String> trainingTitles = const {},
}) {
  final items = <NotificationItem>[
    for (final a in announcements)
      if (announcementTargetsCohort(a, cohortId: currentCohort?.id, trainingId: currentCohort?.trainingId))
        _announcementItem(a, route: AppRoutes.studentAnnouncementsPath),
    for (final c in certificates)
      if (c.studentId == studentId && c.isUnlocked && c.dateIssued != null)
        NotificationItem(
          id: 'certificate:${c.id}',
          type: NotificationType.certificate,
          title: 'Your certificate is ready',
          body: 'Your ${_trainingLabel(trainingTitles, c.trainingId)} certificate is available to view and share.',
          timestamp: c.dateIssued!,
          route: AppRoutes.myCertificatePath,
          text: NotificationText(NotificationTextKey.certificate, {'training': trainingTitles[c.trainingId]}),
        ),
  ];

  final email = studentEmail?.trim().toLowerCase();
  if (email != null && email.isNotEmpty) {
    for (final app in applications) {
      if (app.email.trim().toLowerCase() != email) continue;
      if (app.status == ApplicationStatus.submitted || app.reviewedAt == null) continue;
      final key = switch (app.status) {
        ApplicationStatus.approved => NotificationTextKey.appApproved,
        ApplicationStatus.rejected => NotificationTextKey.appRejected,
        _ => NotificationTextKey.appReview,
      };
      final (title, body) = switch (app.status) {
        ApplicationStatus.approved => (
            'Application approved',
            'Your application ${app.referenceCode} was approved. Welcome to THE NET!',
          ),
        ApplicationStatus.rejected => (
            'Application update',
            'Your application ${app.referenceCode} was not accepted this time.',
          ),
        _ => ('Application under review', 'Your application ${app.referenceCode} is being reviewed.'),
      };
      items.add(NotificationItem(
        // Includes the status, so each change is a new, unread item.
        id: 'application:${app.id}:${app.status.name}',
        type: NotificationType.application,
        title: title,
        body: body,
        timestamp: app.reviewedAt!,
        route: AppRoutes.studentHomePath,
        text: NotificationText(key, {'ref': app.referenceCode}),
      ));
    }
  }
  return _newestFirst(items);
}

// ---------------------------------------------------------------------------
// Trainer
// ---------------------------------------------------------------------------

const _weekdayTokens = {
  'mon': DateTime.monday, 'lun': DateTime.monday,
  'tue': DateTime.tuesday, 'mar': DateTime.tuesday,
  'wed': DateTime.wednesday, 'mer': DateTime.wednesday,
  'thu': DateTime.thursday, 'jeu': DateTime.thursday,
  'fri': DateTime.friday, 'ven': DateTime.friday,
  'sat': DateTime.saturday, 'sam': DateTime.saturday,
  'sun': DateTime.sunday, 'dim': DateTime.sunday,
};

/// Weekdays named in a free-text [CohortModel.schedule] such as
/// "Mon/Wed/Fri, 6-9pm" (English or French three-letter prefixes). Empty when
/// nothing recognisable is found — such cohorts get no attendance reminders
/// rather than guessed ones.
Set<int> parseScheduleWeekdays(String? schedule) {
  if (schedule == null) return {};
  final days = <int>{};
  for (final word in RegExp(r'[A-Za-zéû]+').allMatches(schedule.toLowerCase())) {
    final token = word.group(0)!;
    if (token.length < 3) continue;
    final day = _weekdayTokens[token.substring(0, 3)];
    if (day != null) days.add(day);
  }
  return days;
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// - announcements that are broadcasts or target one of their cohorts / its
///   track;
/// - **attendance reminders**: for each of their *active* cohorts, every
///   scheduled session day from Monday of this week through today (within the
///   cohort's dates) with no attendance record for that cohort on that date;
/// - **grading pending**: a cohort of theirs that ended within [recentWindow]
///   with fewer grades than students.
List<NotificationItem> buildTrainerNotifications({
  required String trainerId,
  required List<CohortModel> cohorts,
  required List<AnnouncementModel> announcements,
  required List<AttendanceModel> attendance,
  required List<GradeModel> grades,
  required DateTime now,
}) {
  final mine = cohorts.where((c) => c.trainerIds.contains(trainerId)).toList();
  final items = <NotificationItem>[
    for (final a in announcements)
      if (mine.isEmpty
          ? announcementTargetsCohort(a, cohortId: null, trainingId: null)
          : mine.any((c) => announcementTargetsCohort(a, cohortId: c.id, trainingId: c.trainingId)))
        _announcementItem(a),
  ];

  final today = _day(now);
  final weekStart = today.subtract(Duration(days: today.weekday - DateTime.monday));
  for (final cohort in mine) {
    if (cohort.status != CohortStatus.active) continue;
    final weekdays = parseScheduleWeekdays(cohort.schedule);
    if (weekdays.isEmpty) continue;
    final marked = {
      for (final r in attendance)
        if (r.cohortId == cohort.id) _day(r.sessionDate),
    };
    for (var d = weekStart; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) {
      if (!weekdays.contains(d.weekday)) continue;
      if (d.isBefore(_day(cohort.startDate)) || d.isAfter(_day(cohort.endDate))) continue;
      if (marked.contains(d)) continue;
      final isToday = d == today;
      items.add(NotificationItem(
        id: 'attendance:${cohort.id}:${d.year}-${d.month}-${d.day}',
        type: NotificationType.attendance,
        title: isToday ? 'Mark attendance for ${cohort.name} today' : 'Attendance not marked for ${cohort.name}',
        body: isToday
            ? "Today's session has no attendance record yet."
            : 'No attendance was recorded for the session on ${_weekdayName(d.weekday)}.',
        timestamp: d,
        route: AppRoutes.attendanceMarkingPath(cohort.id),
        text: NotificationText(
          isToday ? NotificationTextKey.attendanceToday : NotificationTextKey.attendanceMissed,
          {'cohort': cohort.name, 'date': d},
        ),
      ));
    }
  }

  for (final cohort in mine) {
    final ended = cohort.status == CohortStatus.completed || cohort.endDate.isBefore(now);
    if (!ended || cohort.studentIds.isEmpty) continue;
    if (now.difference(cohort.endDate) > recentWindow || cohort.endDate.isAfter(now)) continue;
    final graded = grades.where((g) => g.cohortId == cohort.id).map((g) => g.studentId).toSet();
    final pending = cohort.studentIds.where((s) => !graded.contains(s)).length;
    if (pending == 0) continue;
    items.add(NotificationItem(
      id: 'grading:${cohort.id}',
      type: NotificationType.grading,
      title: 'Grading pending for ${cohort.name}',
      body: '$pending student${pending == 1 ? '' : 's'} still to evaluate.',
      timestamp: cohort.endDate,
      route: AppRoutes.gradingEvaluationPath(cohort.id),
      text: NotificationText(NotificationTextKey.grading, {'cohort': cohort.name, 'count': pending}),
    ));
  }
  return _newestFirst(items);
}

String _weekdayName(int weekday) =>
    const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][weekday - 1];

// ---------------------------------------------------------------------------
// Staff / Super Admin
// ---------------------------------------------------------------------------

List<NotificationItem> _newApplicationItems(
  List<ApplicationModel> applications,
  Map<String, String> trainingTitles, {
  String? route,
}) {
  return [
    for (final app in applications)
      if (app.status == ApplicationStatus.submitted)
        NotificationItem(
          id: 'application:${app.id}:submitted',
          type: NotificationType.application,
          title: 'New application from ${app.applicantName}',
          body: '${_trainingLabel(trainingTitles, app.trainingId)} · ${app.referenceCode}',
          timestamp: app.submittedAt,
          route: route,
          text: NotificationText(NotificationTextKey.newApplication, {
            'name': app.applicantName,
            'training': trainingTitles[app.trainingId],
            'ref': app.referenceCode,
          }),
        ),
  ];
}

/// New applications still `submitted` (→ Applications Inbox), plus recent
/// announcements.
List<NotificationItem> buildStaffNotifications({
  required List<ApplicationModel> applications,
  required List<AnnouncementModel> announcements,
  Map<String, String> trainingTitles = const {},
}) {
  return _newestFirst([
    ..._newApplicationItems(applications, trainingTitles, route: AppRoutes.applicationsInboxPath),
    for (final a in announcements) _announcementItem(a),
  ]);
}

/// New applications (no route: the router keeps admins out of `/staff/*`, so
/// the row shows the details), trainer/staff accounts created within
/// [recentWindow] (→ Trainer & Staff Management), plus announcements.
/// Deactivations are skipped: accounts store `isActive` but no timestamp.
List<NotificationItem> buildAdminNotifications({
  required List<ApplicationModel> applications,
  required List<AnnouncementModel> announcements,
  required List<UserAccountModel> accounts,
  required DateTime now,
  Map<String, String> trainingTitles = const {},
}) {
  return _newestFirst([
    ..._newApplicationItems(applications, trainingTitles),
    for (final acc in accounts)
      if (acc.createdAt != null &&
          !acc.createdAt!.isAfter(now) &&
          now.difference(acc.createdAt!) <= recentWindow)
        NotificationItem(
          id: 'account:${acc.uid}',
          type: NotificationType.account,
          title: 'New ${acc.role.name} account',
          body: '${acc.fullName} (${acc.email}) was added.',
          timestamp: acc.createdAt!,
          route: AppRoutes.trainerStaffManagementPath,
          text: NotificationText(NotificationTextKey.newAccount, {
            'role': acc.role,
            'name': acc.fullName,
            'email': acc.email,
          }),
        ),
    for (final a in announcements) _announcementItem(a),
  ]);
}
