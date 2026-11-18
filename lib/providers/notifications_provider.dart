import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../data/models/training_model.dart';
import '../features/shared_screens/notifications_builder.dart';
import '../shared/models/user_role.dart';
import 'admin_provider.dart' show allGradesProvider, currentUserAccountProvider, trainerStaffAccountsProvider;
import 'auth_provider.dart';
import 'staff_provider.dart' show applicationsInboxProvider, recentAnnouncementsProvider;
import 'student_provider.dart';
import 'trainer_provider.dart' show myCohortsAttendanceProvider, myCohortsProvider;

/// The derived feed for the signed-in user, plus how each source fared.
class NotificationFeed {
  const NotificationFeed({
    required this.items,
    this.isLoading = false,
    this.failedSources = const [],
    this.totalSources = 0,
  });

  static const empty = NotificationFeed(items: []);

  final List<NotificationItem> items;

  /// True only while no source has produced anything yet.
  final bool isLoading;

  /// Names of sources that errored; their items are simply missing while the
  /// rest still show.
  final List<String> failedSources;
  final int totalSources;

  bool get allFailed => totalSources > 0 && failedSources.length == totalSources;

  NotificationFeed withItems(List<NotificationItem> newItems) => NotificationFeed(
        items: newItems,
        isLoading: isLoading,
        failedSources: failedSources,
        totalSources: totalSources,
      );
}

/// Collects named sources, tolerating any one of them failing or loading.
class _Sources {
  final _failed = <String>[];
  var _pending = 0;
  var _loaded = 0;
  var _total = 0;

  /// The source's value, or [fallback] when it's loading or failed.
  T take<T>(String name, AsyncValue<T> value, T fallback) {
    _total++;
    if (value.hasValue) {
      _loaded++;
      return value.requireValue;
    }
    if (value.hasError) {
      _failed.add(name);
    } else {
      _pending++;
    }
    return fallback;
  }

  NotificationFeed feed(List<NotificationItem> items) => NotificationFeed(
        items: items,
        isLoading: _loaded == 0 && _pending > 0,
        failedSources: List.unmodifiable(_failed),
        totalSources: _total,
      );
}

/// Every notification for the signed-in user's role, newest first, before
/// Settings preferences are applied. Reuses the existing per-role providers
/// and hands plain lists to the pure builders in `notifications_builder.dart`.
final unfilteredNotificationFeedProvider = Provider<NotificationFeed>((ref) {
  final user = ref.watch(authStateChangesProvider).valueOrNull;
  final roleAsync = ref.watch(currentUserRoleProvider);
  if (user == null) return NotificationFeed.empty;
  if (!roleAsync.hasValue) {
    return roleAsync.hasError
        ? const NotificationFeed(items: [], failedSources: ['role'], totalSources: 1)
        : const NotificationFeed(items: [], isLoading: true);
  }

  final titles = <String, String>{
    for (final t in ref.watch(allTrainingsForStaffProvider).valueOrNull ?? const <TrainingModel>[])
      t.id: t.title,
  };
  final s = _Sources();

  switch (roleAsync.requireValue) {
    case null:
      return NotificationFeed.empty;
    case UserRole.student:
    case UserRole.alumni:
      final student = ref.watch(currentStudentProvider).valueOrNull;
      return s.feed(buildStudentNotifications(
        studentId: user.uid,
        studentEmail: student?.email ?? user.email,
        currentCohort: ref.watch(currentCohortProvider).valueOrNull,
        announcements: s.take('announcements', ref.watch(recentAnnouncementsProvider), const []),
        certificates: s.take('certificates', ref.watch(myCertificatesProvider), const []),
        applications: s.take('applications', ref.watch(myApplicationsProvider), const []),
        trainingTitles: titles,
      ));
    case UserRole.trainer:
      return s.feed(buildTrainerNotifications(
        trainerId: user.uid,
        cohorts: s.take('cohorts', ref.watch(myCohortsProvider), const []),
        announcements: s.take('announcements', ref.watch(recentAnnouncementsProvider), const []),
        attendance: s.take('attendance', ref.watch(myCohortsAttendanceProvider), const []),
        grades: s.take('grades', ref.watch(allGradesProvider), const []),
        now: DateTime.now(),
      ));
    case UserRole.staff:
      return s.feed(buildStaffNotifications(
        applications: s.take('applications', ref.watch(applicationsInboxProvider), const []),
        announcements: s.take('announcements', ref.watch(recentAnnouncementsProvider), const []),
        trainingTitles: titles,
      ));
    case UserRole.superAdmin:
      return s.feed(buildAdminNotifications(
        applications: s.take('applications', ref.watch(applicationsInboxProvider), const []),
        announcements: s.take('announcements', ref.watch(recentAnnouncementsProvider), const []),
        accounts: s.take('accounts', ref.watch(trainerStaffAccountsProvider), const []),
        now: DateTime.now(),
        trainingTitles: titles,
      ));
    case UserRole.prospectiveStudent:
      return NotificationFeed.empty;
  }
});

/// The feed the screen and the bell show: [unfilteredNotificationFeedProvider]
/// minus every category switched off in Settings
/// (`UserAccountModel.notificationPrefs`, missing = on). If the account doc
/// can't be read, nothing is hidden. Real push delivery would honour the same
/// map.
final notificationFeedProvider = Provider<NotificationFeed>((ref) {
  final feed = ref.watch(unfilteredNotificationFeedProvider);
  final account = ref.watch(currentUserAccountProvider).valueOrNull;
  if (account == null || account.notificationPrefs.isEmpty) return feed;
  return feed.withItems([
    for (final item in feed.items)
      if (account.isNotificationCategoryOn(item.type.name)) item,
  ]);
});

// ---------------------------------------------------------------------------
// Read / unread
//
// PER-DEVICE, PER-USER: there is no server-side notification store, so read
// state lives in SharedPreferences on this device, keyed by uid. Reading on
// one phone does not mark items read on another. Replace with a server-side
// store if real push notifications are added.
// ---------------------------------------------------------------------------

class NotificationReadState {
  const NotificationReadState({this.readIds = const {}, this.lastSeen, this.loaded = false});

  /// Items opened individually.
  final Set<String> readIds;

  /// "Mark all as read" time: anything at or before it counts as read.
  final DateTime? lastSeen;

  /// False until storage has been read; the badge stays hidden meanwhile so
  /// it doesn't flash a stale count.
  final bool loaded;

  bool isUnread(NotificationItem item) =>
      !readIds.contains(item.id) && (lastSeen == null || item.timestamp.isAfter(lastSeen!));
}

class NotificationReadController extends StateNotifier<NotificationReadState> {
  NotificationReadController(this._uid) : super(const NotificationReadState()) {
    if (_uid != null) _load();
  }

  final String? _uid;

  String get _idsKey => '${AppConstants.notificationReadIdsPrefKey}_$_uid';
  String get _seenKey => '${AppConstants.notificationLastSeenPrefKey}_$_uid';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seenMs = prefs.getInt(_seenKey);
      if (!mounted) return;
      state = NotificationReadState(
        readIds: (prefs.getStringList(_idsKey) ?? const []).toSet(),
        lastSeen: seenMs == null ? null : DateTime.fromMillisecondsSinceEpoch(seenMs),
        loaded: true,
      );
    } catch (_) {
      // Storage unavailable (e.g. private browsing): start empty, stay usable.
      if (mounted) state = const NotificationReadState(loaded: true);
    }
  }

  Future<void> markRead(String id) async {
    if (_uid == null || state.readIds.contains(id)) return;
    state = NotificationReadState(readIds: {...state.readIds, id}, lastSeen: state.lastSeen, loaded: true);
    await _save();
  }

  /// Marks everything up to now as read. Ids read individually are dropped:
  /// the timestamp covers them, so the stored set doesn't grow forever.
  Future<void> markAllRead() async {
    if (_uid == null) return;
    state = NotificationReadState(lastSeen: DateTime.now(), loaded: true);
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_idsKey, state.readIds.toList());
      if (state.lastSeen != null) {
        await prefs.setInt(_seenKey, state.lastSeen!.millisecondsSinceEpoch);
      }
    } catch (_) {
      // Best effort: the in-memory state still applies for this session.
    }
  }
}

final notificationReadStateProvider =
    StateNotifierProvider<NotificationReadController, NotificationReadState>((ref) {
  return NotificationReadController(ref.watch(authStateChangesProvider).valueOrNull?.uid);
});

/// Unread count for the bell badge — the same feed and read state the screen
/// uses, so they can't disagree.
final unreadNotificationCountProvider = Provider<int>((ref) {
  final read = ref.watch(notificationReadStateProvider);
  if (!read.loaded) return 0;
  return ref.watch(notificationFeedProvider).items.where(read.isUnread).length;
});
