import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/app/notifications/data/models/notification_model.dart';
import 'package:roboo/features/app/notifications/presentation/view/widgets/notification_day_groups.dart';

NotificationModel _sent(int id, DateTime? at) => NotificationModel(
  id: id,
  title: 't$id',
  isRead: false,
  createdAt: at?.toIso8601String(),
);

void main() {
  final now = DateTime(2027, 1, 1, 9, 30);

  test('a heading before each new day: today, yesterday, then dates', () {
    final rows = withDayHeadings([
      _sent(1, DateTime(2027, 1, 1, 9)),
      _sent(2, DateTime(2027, 1, 1, 0, 5)),
      _sent(3, DateTime(2026, 12, 31, 23, 50)),
      _sent(4, DateTime(2026, 12, 27, 12)),
    ], now);

    String describe(NotificationRow row) => switch (row) {
      DayHeading(:final daysAgo) => 'day$daysAgo',
      NotificationEntry(:final notification) => 'n${notification.id}',
    };
    expect(rows.map(describe), [
      'day0', 'n1', 'n2', //
      'day1', 'n3',
      'day5', 'n4',
    ]);
  });

  test('a notification without a date stays with the one before it', () {
    final rows = withDayHeadings([
      _sent(1, null),
      _sent(2, DateTime(2027, 1, 1, 8)),
      _sent(3, null),
    ], now);

    expect(rows.first, isA<NotificationEntry>());
    expect(rows[1], isA<DayHeading>());
    expect(rows.whereType<DayHeading>(), hasLength(1));
    expect(rows.last, isA<NotificationEntry>());
  });

  test('the time is shown as hh:mm', () {
    expect(_sent(1, DateTime(2027, 1, 1, 7, 5)).displayTime, '07:05');
    expect(_sent(2, null).displayTime, '');
  });
}
