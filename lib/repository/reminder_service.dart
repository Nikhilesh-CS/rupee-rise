import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Pure scheduling helpers for the daily IST savings reminder.
abstract final class ReminderMath {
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

  /// Formats the daily reminder message, e.g. `"Day 125 is Rs 125. Ready to rise?"`.
  static String buildMessage({
    required DateTime now,
    required Iterable<int> paidDays,
  }) {
    final day = suggestedDay(now: now, paidDays: paidDays);
    if (day == null) {
      return 'All 365 days complete! You rose to Rs 66,795.';
    }
    return 'Day $day is Rs $day. Ready to rise?';
  }
}

/// Manages device-only local daily reminders and update notifications
/// without exact-alarm permissions.
abstract interface class ReminderService {
  Future<bool> requestPermission();
  Future<bool> areNotificationsEnabled();
  Future<void> syncSchedule({
    required ReminderSettings settings,
    required Iterable<int> paidDays,
    required DateTime now,
  });
  Future<void> showUpdateNotification({required String version});
  Future<void> cancelAll();
}

class LocalReminderService implements ReminderService {
  LocalReminderService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _dailyNotificationId = 202701;
  static const int _updateNotificationId = 202702;

  static const String _reminderChannelId = 'rupeerise_daily_reminder';
  static const String _reminderChannelName = 'Daily Savings Reminder';
  static const String _reminderChannelDescription =
      'Optional daily reminder for your RupeeRise 2027 savings challenge.';

  static const String _updateChannelId = 'rupeerise_updates';
  static const String _updateChannelName = 'App Updates';
  static const String _updateChannelDescription =
      'Alerts you when a new version of RupeeRise is ready to install.';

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
    if (!settings.enabled || !ChallengeMath.isLaunched(now)) {
      await _plugin.cancel(_dailyNotificationId);
      return;
    }

    final nextUtc = ReminderMath.nextReminderInstantUtc(
      now: now,
      hourIst: settings.hourIst,
      minuteIst: settings.minuteIst,
    );
    final istLocation = tz.getLocation('Asia/Kolkata');
    final scheduled = tz.TZDateTime.from(nextUtc, istLocation);
    final message = ReminderMath.buildMessage(now: now, paidDays: paidDays);

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        _reminderChannelName,
        channelDescription: _reminderChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    await _plugin.zonedSchedule(
      _dailyNotificationId,
      AppConfig.appName,
      message,
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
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
  Future<void> cancelAll() async {
    await _ensureInitialized();
    await _plugin.cancel(_dailyNotificationId);
  }
}
