import 'package:intl/intl.dart';

/// Short, human-friendly age of [time] relative to [now] (defaults to the
/// current time): "Just now", "5m ago", "2h ago", "Yesterday", "3 days ago",
/// then an absolute date (e.g. "Sep 3, 2026") once it's a week or more old.
/// Kept as a plain function so any screen can reuse it without a package.
String relativeTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);

  if (diff.inMinutes < 1) return 'Just now'; // also covers slightly-future clock skew
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';

  final days = DateTime(current.year, current.month, current.day)
      .difference(DateTime(time.year, time.month, time.day))
      .inDays;
  if (days <= 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  return DateFormat.yMMMd().format(time);
}
