import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/ui/common/formatters.dart';

void main() {
  group('ChallengeMath', () {
    test('target total for days 1..365 equals 66,795', () {
      final allDays = List<int>.generate(365, (i) => i + 1);
      expect(AppConfig.targetTotalInr, 66795);
      expect(ChallengeMath.totalSaved(allDays), 66795);
      expect(ChallengeMath.remainingAmount(allDays), 0);
      expect(ChallengeMath.completedCount(allDays), 365);
      expect(ChallengeMath.progressFraction(allDays), 1.0);
    });

    test('sums unique valid days and ignores duplicates/out-of-range', () {
      expect(ChallengeMath.totalSaved([1, 2, 250]), 253);
      expect(ChallengeMath.totalSaved([1, 2]), 3);
      expect(ChallengeMath.totalSaved([0, 1, 1, 2, 366, -5]), 3);
      expect(ChallengeMath.remainingAmount([1, 2, 250]), 66542);
    });

    test('evaluates launch date strictly in IST (UTC+05:30)', () {
      // 2026-12-31 18:29:59 UTC == 2026-12-31 23:59:59 IST (not launched yet)
      final oneSecondBefore = DateTime.utc(2026, 12, 31, 18, 29, 59);
      expect(ChallengeMath.isLaunched(oneSecondBefore), isFalse);
      expect(ChallengeMath.daysUntilLaunch(oneSecondBefore), 1);

      // 2026-12-31 18:30:00 UTC == 2027-01-01 00:00:00 IST (launched)
      final exactLaunch = DateTime.utc(2026, 12, 31, 18, 30, 0);
      expect(ChallengeMath.isLaunched(exactLaunch), isTrue);
      expect(ChallengeMath.daysUntilLaunch(exactLaunch), 0);
      expect(ChallengeMath.challengeDayForDate(exactLaunch), 1);

      // 2027-12-31 10:00:00 IST == day 365
      final lastDay = DateTime.utc(2027, 12, 31, 4, 30, 0);
      expect(ChallengeMath.challengeDayForDate(lastDay), 365);
    });
  });

  group('formatIndianNumber', () {
    test('formats values with Indian comma grouping', () {
      expect(formatIndianNumber(0), '0');
      expect(formatIndianNumber(253), '253');
      expect(formatIndianNumber(1000), '1,000');
      expect(formatIndianNumber(66795), '66,795');
      expect(formatIndianNumber(100000), '1,00,000');
      expect(formatIndianNumber(1234567), '12,34,567');
      expect(formatRupees(66795), 'Rs 66,795');
    });
  });
}
