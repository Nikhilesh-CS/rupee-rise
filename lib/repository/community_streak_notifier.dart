import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/local_store.dart';
import 'package:rupee_rise/repository/reminder_service.dart';

/// Compares visible members' active streaks against locally cached milestones
/// and fires celebration + 5-day #1 leaderboard spotlight notifications
/// without Cloud Functions or FCM.
///
/// On first run (`readNotifiedStreaks() == null`), seeds baseline milestones
/// and digest timestamp silently so users are never spammed when enabling alerts.
abstract final class CommunityStreakNotifier {
  static const Duration leaderboardDigestInterval = Duration(days: 5);

  static Future<int> processMembers({
    required List<UserProgress> visibleMembers,
    required String? selfUid,
    required DateTime now,
    required LocalStore localStore,
    required ReminderService reminderService,
  }) async {
    final enabled = await localStore.readCommunityAlertsEnabled();
    if (!enabled) {
      return 0;
    }

    final allowed = await reminderService.areNotificationsEnabled();
    if (!allowed) {
      return 0;
    }

    final nowUtc = now.toUtc();
    final previous = await localStore.readNotifiedStreaks();
    final updated = <String, int>{};
    var sent = 0;

    // First run: record current milestones silently without spamming alerts.
    if (previous == null) {
      for (final member in visibleMembers) {
        if (member.uid == selfUid) {
          continue;
        }
        final hit = ChallengeMath.highestCrossedMilestone(
          member.currentStreak(now),
        );
        if (hit != null) {
          updated[member.uid] = hit;
        }
      }
      await localStore.saveNotifiedStreaks(updated);
    } else {
      updated.addAll(previous);
      for (final member in visibleMembers) {
        if (member.uid == selfUid) {
          continue;
        }
        final hit = ChallengeMath.highestCrossedMilestone(
          member.currentStreak(now),
        );
        if (hit == null) {
          continue;
        }
        final last = previous[member.uid] ?? 0;
        if (hit > last) {
          await reminderService.showCommunityStreakNotification(
            memberId: member.uid,
            memberName: member.name,
            milestone: hit,
          );
          updated[member.uid] = hit;
          sent++;
        }
      }
      if (sent > 0) {
        await localStore.saveNotifiedStreaks(updated);
      }
    }

    // 5-day #1 leaderboard spotlight with a rotating motivation quote.
    if (ChallengeMath.isLaunched(now) && visibleMembers.isNotEmpty) {
      final lastDigest = await localStore.readLastLeaderboardDigestUtc();
      if (lastDigest == null) {
        await localStore.saveLastLeaderboardDigestUtc(nowUtc);
      } else if (nowUtc.difference(lastDigest) >= leaderboardDigestInterval) {
        final ranked = List<UserProgress>.of(visibleMembers)
          ..sort((a, b) {
            final byStreak = b
                .currentStreak(now)
                .compareTo(a.currentStreak(now));
            if (byStreak != 0) {
              return byStreak;
            }
            final byBest = b.longestStreak.compareTo(a.longestStreak);
            if (byBest != 0) {
              return byBest;
            }
            final byTotal = b.totalSaved.compareTo(a.totalSaved);
            if (byTotal != 0) {
              return byTotal;
            }
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        final leader = ranked.first;
        await reminderService.showLeaderboardSpotlightNotification(
          leaderName: leader.name,
          leaderStreak: leader.currentStreak(now),
          leaderTotal: leader.totalSaved,
          now: now,
        );
        await localStore.saveLastLeaderboardDigestUtc(nowUtc);
        sent++;
      }
    }

    return sent;
  }
}
