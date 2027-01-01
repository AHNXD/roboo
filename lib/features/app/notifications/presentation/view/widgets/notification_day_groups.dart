import '../../../data/models/notification_model.dart';

/// A row of the notifications list: a day heading or a notification.
sealed class NotificationRow {
  const NotificationRow();
}

/// [daysAgo] is 0 for today, 1 for yesterday; [date] is the local day.
final class DayHeading extends NotificationRow {
  final int daysAgo;
  final DateTime date;

  const DayHeading({required this.daysAgo, required this.date});
}

final class NotificationEntry extends NotificationRow {
  final NotificationModel notification;

  const NotificationEntry(this.notification);
}

/// The list (newest first, as the API sends it) with a heading before each new
/// day. Notifications without a date stay under the heading before them, or
/// come first with no heading.
List<NotificationRow> withDayHeadings(
  List<NotificationModel> notifications,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final rows = <NotificationRow>[];
  DateTime? currentDay;

  for (final notification in notifications) {
    final sent = notification.localCreatedAt;
    if (sent != null) {
      final day = DateTime(sent.year, sent.month, sent.day);
      if (day != currentDay) {
        currentDay = day;
        // Calendar days, not 24-hour periods: 23:50 yesterday is "yesterday".
        final daysAgo = DateTime.utc(
          today.year,
          today.month,
          today.day,
        ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
        rows.add(DayHeading(daysAgo: daysAgo, date: day));
      }
    }
    rows.add(NotificationEntry(notification));
  }
  return rows;
}
