import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/upi_link.dart';
import 'package:rupee_rise/repository/reminder_service.dart';

void main() {
  group('UpiLink', () {
    test(
      'validates legitimate UPI IDs and rejects malformed/injection inputs',
      () {
        expect(UpiLink.isValidUpiId('9876543210@jio'), isTrue);
        expect(UpiLink.isValidUpiId('name.one@okhdfcbank'), isTrue);
        expect(UpiLink.isValidUpiId('savings_27@ybl'), isTrue);

        expect(UpiLink.isValidUpiId(''), isFalse);
        expect(UpiLink.isValidUpiId('not-a-upi-id'), isFalse);
        expect(UpiLink.isValidUpiId('a@b'), isFalse);
        expect(UpiLink.isValidUpiId('bad id@jio'), isFalse);
        expect(UpiLink.isValidUpiId('9876543210@jio&am=1'), isFalse);
        expect(UpiLink.isValidUpiId('a..b@okaxis'), isFalse);
        expect(UpiLink.isValidUpiId('.start@okaxis'), isFalse);
      },
    );

    test('builds URL-encoded upi://pay link with two-decimal INR amount', () {
      final uri = UpiLink.buildPayUri(
        upiId: '9876543210@jio',
        accountName: 'Aarav Savings',
        day: 125,
      );

      expect(uri.scheme, 'upi');
      expect(uri.host, 'pay');
      expect(uri.queryParameters['pa'], '9876543210@jio');
      expect(uri.queryParameters['pn'], 'Aarav Savings');
      expect(uri.queryParameters['am'], '125.00');
      expect(uri.queryParameters['cu'], 'INR');
      expect(uri.queryParameters['tn'], 'RupeeRise day 125');
      expect(uri.toString(), contains('tn=RupeeRise+day+125'));
    });

    test('rejects invalid day or invalid UPI ID when building URI', () {
      expect(
        () => UpiLink.buildPayUri(
          upiId: 'bad@jio&cu=USD',
          accountName: 'Test',
          day: 10,
        ),
        throwsArgumentError,
      );
      expect(
        () => UpiLink.buildPayUri(
          upiId: '9876543210@jio',
          accountName: 'Test',
          day: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => UpiLink.buildPayUri(
          upiId: '9876543210@jio',
          accountName: 'Test',
          day: 366,
        ),
        throwsArgumentError,
      );
    });
  });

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

    test('builds reminder copy with today or next unpaid day', () {
      // 5 May 2027 IST = day 125
      final day125 = DateTime.utc(2027, 5, 5, 4, 0);
      expect(
        ReminderMath.buildMessage(now: day125, paidDays: const [1, 2]),
        'Day 125 is Rs 125. Ready to rise?',
      );
      final allPaid = List<int>.generate(365, (i) => i + 1);
      expect(
        ReminderMath.buildMessage(now: day125, paidDays: allPaid),
        contains('66,795'),
      );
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
