import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/model/user_progress.dart';

void main() {
  group('UserProgress', () {
    test('derives totals from deduplicated valid days', () {
      final progress = UserProgress.fromMap(
        uid: 'alice',
        data: {
          'name': '  Alice   Sharma  ',
          'visible': true,
          'days': const [250, 2, 1, 2, 0, 366, 'bad'],
          'updatedAt': Timestamp.fromDate(DateTime.utc(2027, 1, 2, 10, 0)),
        },
      );

      expect(progress.uid, 'alice');
      expect(progress.name, 'Alice Sharma');
      expect(progress.visible, isTrue);
      expect(progress.days, [1, 2, 250]);
      expect(progress.completedCount, 3);
      expect(progress.totalSaved, 253);
      expect(progress.remainingAmount, 66542);
      expect(progress.isDayPaid(250), isTrue);
      expect(progress.isDayPaid(3), isFalse);
      expect(progress.updatedAt, DateTime.utc(2027, 1, 2, 10, 0));
    });

    test('undoing day 250 updates derived total to Rs 3', () {
      final initial = UserProgress.fromMap(
        uid: 'alice',
        data: const {
          'name': 'Alice',
          'visible': false,
          'days': [1, 2, 250],
        },
      );
      final updated = initial.copyWith(days: const [1, 2]);
      expect(initial.totalSaved, 253);
      expect(updated.totalSaved, 3);
    });

    test('defaults malformed fields safely', () {
      final progress = UserProgress.fromMap(
        uid: 'bob',
        data: const {'name': '   ', 'visible': 'yes', 'days': 'not-a-list'},
      );
      expect(progress.name, 'Member');
      expect(progress.visible, isFalse);
      expect(progress.days, isEmpty);
      expect(progress.totalSaved, 0);
      expect(progress.remainingAmount, 66795);
    });

    test('validates display names matching Firestore rules', () {
      expect(UserProgress.validateAndNormalizeName(''), isNull);
      expect(UserProgress.validateAndNormalizeName('   '), isNull);
      expect(UserProgress.validateAndNormalizeName('A' * 31), isNull);
      expect(UserProgress.validateAndNormalizeName('A' * 30), 'A' * 30);
      expect(UserProgress.validateAndNormalizeName('  Rohan  V  '), 'Rohan V');
    });

    test('JSON export includes tracker fields and excludes sensitive keys', () {
      final progress = UserProgress(
        uid: 'alice',
        name: 'Alice',
        visible: false,
        days: const [1, 2, 250],
        updatedAt: DateTime.utc(2027, 1, 5, 12, 0),
      );

      final exported = progress.toExportJson();
      expect(exported['name'], 'Alice');
      expect(exported['days'], [1, 2, 250]);
      expect(exported['totalSavedInr'], 253);
      expect(exported['remainingInr'], 66542);
      expect(exported.containsKey('upiId'), isFalse);
      expect(exported.containsKey('email'), isFalse);
    });
  });
}
