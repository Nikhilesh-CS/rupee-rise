import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/community_streak_notifier.dart';

import '../support/fake_services.dart';

void main() {
  group('ChallengeMath streaks', () {
    test('computes longest consecutive streak accurately', () {
      expect(ChallengeMath.longestStreak(const []), 0);
      expect(ChallengeMath.longestStreak(const [7]), 1);
      expect(ChallengeMath.longestStreak(const [1, 2, 3, 10, 11]), 3);
      expect(ChallengeMath.longestStreak(const [5, 3, 4, 4, 2, 1]), 5);
    });

    test('computes active streak ending today or yesterday in IST', () {
      // 5 Jan 2027 10:00 UTC = 5 Jan 2027 15:30 IST (day 5)
      final day5 = DateTime.utc(2027, 1, 5, 10, 0);
      expect(ChallengeMath.currentStreak(const [1, 2, 3, 4, 5], day5), 5);
      // Yesterday grace: hasn't saved day 5 yet, keeps 4-day streak alive.
      expect(ChallengeMath.currentStreak(const [1, 2, 3, 4], day5), 4);
      // Broken streak: missed day 4 and day 5.
      expect(ChallengeMath.currentStreak(const [1, 2, 3], day5), 0);
      // Pre-launch always reports 0 active streak.
      expect(
        ChallengeMath.currentStreak(const [
          1,
          2,
          3,
        ], DateTime.utc(2026, 12, 27, 10, 0)),
        0,
      );
    });

    test('maps streak lengths to highest celebration milestone', () {
      expect(ChallengeMath.highestCrossedMilestone(0), isNull);
      expect(ChallengeMath.highestCrossedMilestone(1), isNull);
      expect(ChallengeMath.highestCrossedMilestone(2), 2);
      expect(ChallengeMath.highestCrossedMilestone(3), 3);
      expect(ChallengeMath.highestCrossedMilestone(4), 3);
      expect(ChallengeMath.highestCrossedMilestone(10), 10);
      expect(ChallengeMath.highestCrossedMilestone(12), 10);
      expect(ChallengeMath.highestCrossedMilestone(365), 365);
    });
  });

  group('CommunityStreakNotifier', () {
    final day10 = DateTime.utc(2027, 1, 10, 10, 0); // Day 10 IST

    test(
      'seeds baseline silently on first run and alerts on new milestones',
      () async {
        final store = FakeLocalStore(communityAlertsEnabled: true);
        final reminders = FakeReminderService(notificationsEnabled: true);

        final firstMembers = [
          const UserProgress(
            uid: 'self',
            name: 'Me',
            visible: true,
            days: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
          ),
          const UserProgress(
            uid: 'alice',
            name: 'Alice',
            visible: true,
            days: [9, 10],
          ),
        ];

        // First run: silent seed (0 alerts sent).
        final seededCount = await CommunityStreakNotifier.processMembers(
          visibleMembers: firstMembers,
          selfUid: 'self',
          now: day10,
          localStore: store,
          reminderService: reminders,
        );
        expect(seededCount, 0);
        expect(reminders.communityNotifications, isEmpty);

        // Next update: Alice crosses 3-day streak; Bob crosses 10-day streak; self ignored.
        final updatedMembers = [
          ...firstMembers.take(1),
          const UserProgress(
            uid: 'alice',
            name: 'Alice',
            visible: true,
            days: [8, 9, 10],
          ),
          const UserProgress(
            uid: 'bob',
            name: 'Bob',
            visible: true,
            days: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
          ),
        ];

        final sent = await CommunityStreakNotifier.processMembers(
          visibleMembers: updatedMembers,
          selfUid: 'self',
          now: day10,
          localStore: store,
          reminderService: reminders,
        );
        expect(sent, 2);
        expect(reminders.communityNotifications.map((n) => n.memberName), [
          'Alice',
          'Bob',
        ]);
        expect(reminders.communityNotifications.map((n) => n.milestone), [
          3,
          10,
        ]);

        // Repeating same snapshot sends zero duplicates.
        final repeat = await CommunityStreakNotifier.processMembers(
          visibleMembers: updatedMembers,
          selfUid: 'self',
          now: day10,
          localStore: store,
          reminderService: reminders,
        );
        expect(repeat, 0);
        expect(reminders.communityNotifications, hasLength(2));
      },
    );

    test('does nothing when friend streak alerts toggle is OFF', () async {
      final store = FakeLocalStore(communityAlertsEnabled: false);
      final reminders = FakeReminderService(notificationsEnabled: true);

      final sent = await CommunityStreakNotifier.processMembers(
        visibleMembers: const [
          UserProgress(
            uid: 'alice',
            name: 'Alice',
            visible: true,
            days: [8, 9, 10],
          ),
        ],
        selfUid: 'self',
        now: day10,
        localStore: store,
        reminderService: reminders,
      );
      expect(sent, 0);
      expect(reminders.communityNotifications, isEmpty);
    });

    test(
      'fires 5-day #1 leaderboard spotlight and throttles repeats',
      () async {
        final store = FakeLocalStore(
          communityAlertsEnabled: true,
          notifiedStreaks: {'alice': 5, 'bob': 14},
          lastLeaderboardDigestUtc: DateTime.utc(2027, 1, 10, 10, 0),
        );
        final reminders = FakeReminderService(notificationsEnabled: true);
        const members = [
          UserProgress(
            uid: 'alice',
            name: 'Alice',
            visible: true,
            days: [10, 11, 12, 13, 14],
          ),
          UserProgress(
            uid: 'bob',
            name: 'Bob',
            visible: true,
            days: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14],
          ),
        ];

        // After 4 days: no spotlight yet.
        final tooEarly = await CommunityStreakNotifier.processMembers(
          visibleMembers: members,
          selfUid: 'self',
          now: DateTime.utc(2027, 1, 14, 10, 0),
          localStore: store,
          reminderService: reminders,
        );
        expect(reminders.spotlightNotifications, isEmpty);
        expect(tooEarly, 0);

        // Day 5 (15 Jan 2027): fires #1 spotlight for Bob (14-day streak).
        final day15 = DateTime.utc(2027, 1, 15, 10, 0);
        await CommunityStreakNotifier.processMembers(
          visibleMembers: members,
          selfUid: 'self',
          now: day15,
          localStore: store,
          reminderService: reminders,
        );
        expect(reminders.spotlightNotifications, hasLength(1));
        expect(reminders.spotlightNotifications.single.leaderName, 'Bob');
        expect(reminders.spotlightNotifications.single.leaderStreak, 14);

        // Immediate re-check does not spam.
        await CommunityStreakNotifier.processMembers(
          visibleMembers: members,
          selfUid: 'self',
          now: day15.add(const Duration(hours: 2)),
          localStore: store,
          reminderService: reminders,
        );
        expect(reminders.spotlightNotifications, hasLength(1));
      },
    );
  });
}
