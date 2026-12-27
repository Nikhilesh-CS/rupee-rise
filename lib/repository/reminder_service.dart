import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Pair of title and body copy for a local notification.
typedef NotificationCopy = ({String title, String body});

/// Pure scheduling helpers and witty, realistic saving copy for RupeeRise.
abstract final class ReminderMath {
  static const int scheduledDaysAhead = 14;

  static const List<NotificationCopy> _dailyTemplates = [
    (
      title: 'Chai break? Quick 10-second move',
      body: 'Day {day} is just {rs}. Save it first, sip stress-free after.',
    ),
    (
      title: 'Your cart can wait',
      body:
          'Skip the "add Rs 99 for free delivery" trap. Put {rs} aside for Day {day}.',
    ),
    (
      title: 'Plot twist for your wallet',
      body:
          'Future-you called — Day {day} ({rs}) keeps your streak looking sharp.',
    ),
    (
      title: 'Pay-yourself-first rule',
      body:
          'Save tip: move {rs} BEFORE scrolling shopping apps tonight (Day {day}).',
    ),
    (
      title: 'Cold coffee vs streak',
      body: 'Swap one tiny impulse spend this week. Day {day} is only {rs}.',
    ),
    (
      title: 'Separate jar trick',
      body:
          'Save tip: keep savings in a separate account or envelope so you never spend it. Day {day}: {rs}.',
    ),
    (
      title: 'Small money, quiet flex',
      body:
          'Friends brag about flash sales. You are quietly rising to Rs 66,795. Day {day} is {rs}.',
    ),
    (
      title: 'The 24-hour rule',
      body:
          'Want to buy something random? Sleep on it 24 hours. Meanwhile tick Day {day} ({rs}).',
    ),
    (
      title: 'Zero drama, one tick',
      body:
          'No fancy spreadsheet needed today — just {rs} tucked away for Day {day}.',
    ),
    (
      title: 'Midnight checkout detector',
      body:
          'Before opening shopping apps late tonight, lock in Day {day} ({rs}).',
    ),
    (
      title: 'Round-down habit',
      body:
          'Save tip: drop spare change from today\'s spends straight into your savings. Day {day}: {rs}.',
    ),
    (
      title: 'Your streak misses you',
      body: 'One quick tap and {rs} moved. Day {day} keeps the chain unbroken.',
    ),
    (
      title: 'Food delivery plot twist',
      body:
          'Cook one meal or skip the extra add-on today. That easily covers Day {day} ({rs}).',
    ),
    (
      title: 'Automate your willpower',
      body:
          'Save tip: pick one fixed time daily to save — habits beat motivation. Day {day} is {rs}.',
    ),
    (
      title: 'Future-you says thanks',
      body: 'December 31 you is going to love this move. Day {day} is {rs}.',
    ),
    (
      title: 'Subscription audit reminder',
      body:
          'Save tip: cancel one app subscription you barely use — it pays for weeks of RupeeRise. Day {day}: {rs}.',
    ),
    (
      title: 'Less scroll, more stash',
      body: 'Two reels = 30 seconds. Tick Day {day} ({rs}) in 10.',
    ),
    (
      title: 'Grocery list rule',
      body:
          'Save tip: never shop hungry without a list. Put the extra {rs} into Day {day} instead.',
    ),
    (
      title: 'Steady beats fast',
      body:
          'Even the smallest day counts when you show up. Ready for Day {day} ({rs})?',
    ),
    (
      title: 'Treat your savings like a bill',
      body:
          'Rent gets paid. Wi-Fi gets paid. Pay yourself {rs} for Day {day} too.',
    ),
    (
      title: 'Check the leaderboard',
      body:
          'Someone in the circle is protecting their streak today. Lock in Day {day} ({rs}).',
    ),
    (
      title: 'Weekend budget check',
      body:
          'Have fun, just save first: Day {day} is {rs} before weekend plans begin.',
    ),
    (
      title: 'UPI autopay reality check',
      body:
          'Save tip: glance at your bank statement once a month for sneaky fees. Today: Day {day} ({rs}).',
    ),
    (
      title: 'Cashback hack',
      body:
          'Save tip: move every cashback or refund straight to your savings jar. Day {day}: {rs}.',
    ),
    (
      title: 'Boring advice that works',
      body:
          'Track small leaks, protect your streak. Day {day} is just {rs} away.',
    ),
    (
      title: 'No-spend mini challenge',
      body:
          'Can you skip one non-essential purchase today? Day {day} ({rs}) makes it count.',
    ),
    (
      title: '1% richer than yesterday',
      body: 'Consistency compounds faster than luck. Save {rs} for Day {day}.',
    ),
    (
      title: 'Still on your phone?',
      body: 'Perfect timing. Put {rs} aside and tick Day {day} before bed.',
    ),
  ];

  /// Returns the next scheduled IST instant (in UTC) for the daily reminder.
  /// Never returns a time before 1 January 2027 (launch day) in IST.
  static DateTime nextReminderInstantUtc({
    required DateTime now,
    required int hourIst,
    required int minuteIst,
  }) {
    final safeHour = hourIst.clamp(0, 23);
    final safeMinute = minuteIst.clamp(0, 59);
    final nowIstWall = now.toUtc().add(AppConfig.istOffset);

    var candidateIstWall = DateTime.utc(
      nowIstWall.year,
      nowIstWall.month,
      nowIstWall.day,
      safeHour,
      safeMinute,
    );

    final launchIstWall = DateTime.utc(2027, 1, 1, safeHour, safeMinute);
    if (candidateIstWall.isBefore(launchIstWall)) {
      candidateIstWall = launchIstWall;
    } else if (!candidateIstWall.isAfter(nowIstWall)) {
      candidateIstWall = candidateIstWall.add(const Duration(days: 1));
    }

    return candidateIstWall.subtract(AppConfig.istOffset);
  }

  /// Chooses the suggested unpaid day for the reminder notification text.
  static int? suggestedDay({
    required DateTime now,
    required Iterable<int> paidDays,
  }) {
    final paidSet = ChallengeMath.normalizeDays(paidDays).toSet();
    final todayDay = ChallengeMath.challengeDayForDate(now);
    if (todayDay != null && !paidSet.contains(todayDay)) {
      return todayDay;
    }
    for (var d = AppConfig.minDay; d <= AppConfig.maxDay; d++) {
      if (!paidSet.contains(d)) {
        return d;
      }
    }
    return null;
  }

  /// Builds a rotating witty daily notification copy with a practical saving tip.
  static NotificationCopy buildDailyNotification({
    required DateTime now,
    required Iterable<int> paidDays,
    int rotationOffset = 0,
  }) {
    final day = suggestedDay(now: now, paidDays: paidDays);
    if (day == null) {
      return (
        title: 'All 365 days complete!',
        body: 'You actually did it — Rs 66,795 saved. Take a bow.',
      );
    }
    final index = (day + rotationOffset).abs() % _dailyTemplates.length;
    final template = _dailyTemplates[index];
    final rs = 'Rs $day';
    return (
      title: template.title,
      body: template.body.replaceAll('{day}', '$day').replaceAll('{rs}', rs),
    );
  }

  /// Formats the 5-day #1 leaderboard spotlight notification with a rotating
  /// motivation quote to spark new streaks.
  static const List<String> _streakQuotes = [
    'Small deposits beat big plans. Start your streak today!',
    'Don\'t break the chain — even Day 1 counts.',
    'Consistency quietly beats luck every single month.',
    'Show up once a day; Rs 66,795 takes care of itself.',
    'Your future self is cheering for today\'s tick.',
    'You don\'t need more income to start — just one habit.',
    'Two days in a row is a start. Ten is momentum.',
    'Champions aren\'t rich overnight — they just stop skipping days.',
    'Let the leaderboard motivate you, not stress you. Tick one day!',
    'Every unbroken streak started with someone tapping Day 1.',
    'Skip one impulse spend, climb one rank higher.',
    'Save first, spend the rest. Your streak is your proof.',
  ];

  static NotificationCopy buildLeaderboardSpotlightNotification({
    required String leaderName,
    required int leaderStreak,
    required int leaderTotal,
    required DateTime now,
  }) {
    final safeName = leaderName.trim().isEmpty
        ? 'Top saver'
        : leaderName.trim();
    final istDate = ChallengeMath.toIstDate(now);
    final quoteIndex =
        (istDate.difference(DateTime.utc(2027, 1, 1)).inDays).abs() %
        _streakQuotes.length;
    final quote = _streakQuotes[quoteIndex];
    final title = leaderStreak > 0
        ? '#1 on the board: $safeName ($leaderStreak-day streak)'
        : '#1 on the board: $safeName (${formatRupees(leaderTotal)})';
    return (title: title, body: quote);
  }

  /// Formats the community celebration alert when another member crosses a
  /// streak milestone (`2, 3, 5, 7, 10, 14, ...`).
  static NotificationCopy buildCommunityStreakNotification({
    required String memberName,
    required int milestone,
  }) {
    final safeName = memberName.trim().isEmpty ? 'A member' : memberName.trim();
    return switch (milestone) {
      2 => (
        title: '$safeName is warming up!',
        body: '2-day streak going strong. Ready to match them?',
      ),
      3 => (
        title: '$safeName hit a 3-day streak!',
        body: 'Three in a row — consistency looks good. Your turn?',
      ),
      5 => (
        title: '$safeName is on a 5-day streak!',
        body: 'Five straight days saved. Keep your own chain alive today.',
      ),
      7 => (
        title: '$safeName saved 7 days straight!',
        body: 'A full week unbroken. Check the leaderboard!',
      ),
      10 => (
        title: '$safeName unlocked a 10-day streak!',
        body: 'Double digits! Don\'t let them leave you behind.',
      ),
      14 => (
        title: 'Two-week streak for $safeName!',
        body: '14 consecutive days saved. Serious discipline.',
      ),
      30 => (
        title: '$safeName hit a 30-day streak!',
        body: 'A full month of rising. Who\'s next on the board?',
      ),
      365 => (
        title: '$safeName completed all 365 days!',
        body: 'Legend status — Rs 66,795 saved!',
      ),
      _ => (
        title: '$safeName is on a $milestone-day streak!',
        body: 'Keep your own streak rising today.',
      ),
    };
  }
}

/// Manages device-only local daily reminders, community streak alerts, and
/// update notifications without exact-alarm permissions.
abstract interface class ReminderService {
  Future<bool> requestPermission();
  Future<bool> areNotificationsEnabled();
  Future<void> syncSchedule({
    required ReminderSettings settings,
    required Iterable<int> paidDays,
    required DateTime now,
  });
  Future<void> showUpdateNotification({required String version});
  Future<void> showCommunityStreakNotification({
    required String memberId,
    required String memberName,
    required int milestone,
  });
  Future<void> showLeaderboardSpotlightNotification({
    required String leaderName,
    required int leaderStreak,
    required int leaderTotal,
    required DateTime now,
  });
  Future<void> cancelAll();
}

class LocalReminderService implements ReminderService {
  LocalReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _dailyBaseNotificationId = 202710;
  static const int _updateNotificationId = 202702;
  static const int _leaderboardNotificationId = 202703;
  static const int _communityBaseNotificationId = 202800;

  static const String _reminderChannelId = 'rupeerise_daily_reminder';
  static const String _reminderChannelName = 'Daily Savings Reminder';
  static const String _reminderChannelDescription =
      'Optional daily saving nudges and tips for your RupeeRise 2027 challenge.';

  static const String _updateChannelId = 'rupeerise_updates';
  static const String _updateChannelName = 'App Updates';
  static const String _updateChannelDescription =
      'Alerts you when a new version of RupeeRise is ready to install.';

  static const String _communityChannelId = 'rupeerise_community';
  static const String _communityChannelName = 'Community Streak Alerts';
  static const String _communityChannelDescription =
      'Celebrates when friends on the leaderboard hit saving streaks.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) {
      return;
    }
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    await _ensureInitialized();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      return false;
    }
    return (await android.requestNotificationsPermission()) ?? false;
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    await _ensureInitialized();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      return false;
    }
    return (await android.areNotificationsEnabled()) ?? false;
  }

  @override
  Future<void> syncSchedule({
    required ReminderSettings settings,
    required Iterable<int> paidDays,
    required DateTime now,
  }) async {
    await _ensureInitialized();
    // Always clear previous rotating queue so messages stay fresh.
    for (var i = 0; i < ReminderMath.scheduledDaysAhead; i++) {
      await _plugin.cancel(_dailyBaseNotificationId + i);
    }
    if (!settings.enabled || !ChallengeMath.isLaunched(now)) {
      return;
    }

    final firstUtc = ReminderMath.nextReminderInstantUtc(
      now: now,
      hourIst: settings.hourIst,
      minuteIst: settings.minuteIst,
    );
    final istLocation = tz.getLocation('Asia/Kolkata');

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        _reminderChannelName,
        channelDescription: _reminderChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    final paidSet = ChallengeMath.normalizeDays(paidDays).toSet();
    final simulatedPaid = <int>{...paidSet};

    for (var i = 0; i < ReminderMath.scheduledDaysAhead; i++) {
      final slotUtc = firstUtc.add(Duration(days: i));
      final scheduled = tz.TZDateTime.from(slotUtc, istLocation);
      final slotDay = ChallengeMath.challengeDayForDate(slotUtc);
      final copy = ReminderMath.buildDailyNotification(
        now: slotUtc,
        paidDays: simulatedPaid,
        rotationOffset: i,
      );
      await _plugin.zonedSchedule(
        _dailyBaseNotificationId + i,
        copy.title,
        copy.body,
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      if (slotDay != null) {
        // Assume each previous prompt gets picked up so future days rotate naturally.
        simulatedPaid.add(slotDay);
      }
    }
  }

  @override
  Future<void> showUpdateNotification({required String version}) async {
    await _ensureInitialized();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _updateChannelId,
        _updateChannelName,
        channelDescription: _updateChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    await _plugin.show(
      _updateNotificationId,
      'RupeeRise update available',
      'Version $version is ready. Tap to open RupeeRise and update.',
      details,
    );
  }

  @override
  Future<void> showCommunityStreakNotification({
    required String memberId,
    required String memberName,
    required int milestone,
  }) async {
    await _ensureInitialized();
    final copy = ReminderMath.buildCommunityStreakNotification(
      memberName: memberName,
      milestone: milestone,
    );
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _communityChannelId,
        _communityChannelName,
        channelDescription: _communityChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    final stableHash = memberId.codeUnits.fold<int>(
      0,
      (acc, unit) => ((acc * 31) + unit) & 0x7fffffff,
    );
    final id = _communityBaseNotificationId + (stableHash % 5000);
    await _plugin.show(id, copy.title, copy.body, details);
  }

  @override
  Future<void> showLeaderboardSpotlightNotification({
    required String leaderName,
    required int leaderStreak,
    required int leaderTotal,
    required DateTime now,
  }) async {
    await _ensureInitialized();
    final copy = ReminderMath.buildLeaderboardSpotlightNotification(
      leaderName: leaderName,
      leaderStreak: leaderStreak,
      leaderTotal: leaderTotal,
      now: now,
    );
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _communityChannelId,
        _communityChannelName,
        channelDescription: _communityChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    await _plugin.show(
      _leaderboardNotificationId,
      copy.title,
      copy.body,
      details,
    );
  }

  @override
  Future<void> cancelAll() async {
    await _ensureInitialized();
    for (var i = 0; i < ReminderMath.scheduledDaysAhead; i++) {
      await _plugin.cancel(_dailyBaseNotificationId + i);
    }
  }
}
