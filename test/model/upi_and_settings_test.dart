import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/repository/reminder_service.dart';

void main() {
  group('ReminderMath', () {
    test('never schedules before 1 Jan 2027 IST', () {
      // 26 Dec 2026 12:00 UTC (17:30 IST) -> 1 Jan 2027 20:00 IST == 1 Jan 2027 14:30 UTC
      final preLaunch = DateTime.utc(2026, 12, 26, 12, 0);
      final nextUtc = ReminderMath.nextReminderInstantUtc(
        now: preLaunch,
        hourIst: 20,
        minuteIst: 0,
      );
      expect(nextUtc, DateTime.utc(2027, 1, 1, 14, 30));
    });

    test('schedules same day before time and next day after time in IST', () {
      // 10 Jan 2027 10:00 UTC = 15:30 IST -> same day 20:00 IST (14:30 UTC)
      final before8Pm = DateTime.utc(2027, 1, 10, 10, 0);
      expect(
        ReminderMath.nextReminderInstantUtc(
          now: before8Pm,
          hourIst: 20,
          minuteIst: 0,
        ),
        DateTime.utc(2027, 1, 10, 14, 30),
      );

      // 10 Jan 2027 15:00 UTC = 20:30 IST -> next day 20:00 IST (11 Jan 14:30 UTC)
      final after8Pm = DateTime.utc(2027, 1, 10, 15, 0);
      expect(
        ReminderMath.nextReminderInstantUtc(
          now: after8Pm,
          hourIst: 20,
          minuteIst: 0,
        ),
        DateTime.utc(2027, 1, 11, 14, 30),
      );
    });

    test('builds rotating realistic daily saving notifications', () {
      // 5 May 2027 IST = day 125
      final day125 = DateTime.utc(2027, 5, 5, 4, 0);
      final first = ReminderMath.buildDailyNotification(
        now: day125,
        paidDays: const [1, 2],
      );
      final next = ReminderMath.buildDailyNotification(
        now: day125,
        paidDays: const [1, 2],
        rotationOffset: 1,
      );
      expect(first.title, isNotEmpty);
      expect(first.body, contains('Day 125'));
      expect(first.body, contains('Rs 125'));
      expect(next.title, isNot(first.title));

      final allPaid = List<int>.generate(365, (i) => i + 1);
      final done = ReminderMath.buildDailyNotification(
        now: day125,
        paidDays: allPaid,
      );
      expect(done.body, contains('66,795'));
    });

    test('builds milestone copy for community streak alerts', () {
      final alert3 = ReminderMath.buildCommunityStreakNotification(
        memberName: 'Aarav',
        milestone: 3,
      );
      expect(alert3.title, contains('Aarav'));
      expect(alert3.title, contains('3-day streak'));

      final alert10 = ReminderMath.buildCommunityStreakNotification(
        memberName: 'Meera',
        milestone: 10,
      );
      expect(alert10.title, contains('10-day streak'));
    });
  });

  group('isNewerSemver', () {
    test('compares release tags accurately', () {
      expect(isNewerSemver('1.0.0', 'v1.0.1'), isTrue);
      expect(isNewerSemver('1.0.0+1', 'v1.1.0'), isTrue);
      expect(isNewerSemver('1.2.0', 'v1.2.0'), isFalse);
      expect(isNewerSemver('2.0.0', 'v1.9.9'), isFalse);
      expect(isNewerSemver('1.0.0', 'invalid'), isFalse);
    });
  });
}
