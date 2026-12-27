import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';

/// Encrypted device-only storage for local reminder preferences, update
/// notification deduplication, and community streak alert state.
/// Never stores bank or payment details.
abstract interface class LocalStore {
  Future<ReminderSettings> readReminderSettings();
  Future<void> saveReminderSettings(ReminderSettings settings);
  Future<bool> readCommunityAlertsEnabled();
  Future<void> saveCommunityAlertsEnabled(bool enabled);
  Future<Map<String, int>?> readNotifiedStreaks();
  Future<void> saveNotifiedStreaks(Map<String, int> streaks);
  Future<DateTime?> readLastLeaderboardDigestUtc();
  Future<void> saveLastLeaderboardDigestUtc(DateTime instantUtc);
  Future<String?> readLastNotifiedUpdateVersion();
  Future<void> saveLastNotifiedUpdateVersion(String version);
  Future<void> clearLegacyPaymentData();
  Future<void> wipeAll();
}

class SecureLocalStore implements LocalStore {
  SecureLocalStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  static const String _keyReminderEnabled = 'reminder_enabled';
  static const String _keyReminderHour = 'reminder_hour_ist';
  static const String _keyReminderMinute = 'reminder_minute_ist';
  static const String _keyCommunityAlerts = 'community_streak_alerts_enabled';
  static const String _keyNotifiedStreaks = 'community_notified_streaks';
  static const String _keyLastLeaderboardDigest =
      'community_leaderboard_digest_utc';
  static const String _keyLastNotifiedVersion = 'last_notified_update_version';

  // Legacy keys from v1.0.0–v1.0.3 removed after UPI tracking was retired.
  static const List<String> _legacyKeys = [
    'upi_id',
    'upi_account_name',
    'upi_setup_done',
    'pending_payment_day',
  ];

  final FlutterSecureStorage _storage;

  @override
  Future<ReminderSettings> readReminderSettings() async {
    final enabled = (await _storage.read(key: _keyReminderEnabled)) == 'true';
    final rawHour = await _storage.read(key: _keyReminderHour);
    final rawMinute = await _storage.read(key: _keyReminderMinute);
    final hour =
        int.tryParse(rawHour ?? '') ?? AppConfig.defaultReminderHourIst;
    final minute =
        int.tryParse(rawMinute ?? '') ?? AppConfig.defaultReminderMinuteIst;
    return ReminderSettings(
      enabled: enabled,
      hourIst: hour.clamp(0, 23),
      minuteIst: minute.clamp(0, 59),
    );
  }

  @override
  Future<void> saveReminderSettings(ReminderSettings settings) async {
    await _storage.write(
      key: _keyReminderEnabled,
      value: settings.enabled ? 'true' : 'false',
    );
    await _storage.write(
      key: _keyReminderHour,
      value: settings.hourIst.clamp(0, 23).toString(),
    );
    await _storage.write(
      key: _keyReminderMinute,
      value: settings.minuteIst.clamp(0, 59).toString(),
    );
  }

  @override
  Future<bool> readCommunityAlertsEnabled() async {
    return (await _storage.read(key: _keyCommunityAlerts)) == 'true';
  }

  @override
  Future<void> saveCommunityAlertsEnabled(bool enabled) {
    return _storage.write(
      key: _keyCommunityAlerts,
      value: enabled ? 'true' : 'false',
    );
  }

  @override
  Future<Map<String, int>?> readNotifiedStreaks() async {
    final raw = await _storage.read(key: _keyNotifiedStreaks);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final result = <String, int>{};
      for (final entry in decoded.entries) {
        if (entry.key is String && entry.value is int) {
          result[entry.key as String] = entry.value as int;
        }
      }
      return result;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveNotifiedStreaks(Map<String, int> streaks) {
    return _storage.write(key: _keyNotifiedStreaks, value: jsonEncode(streaks));
  }

  @override
  Future<DateTime?> readLastLeaderboardDigestUtc() async {
    final raw = await _storage.read(key: _keyLastLeaderboardDigest);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  @override
  Future<void> saveLastLeaderboardDigestUtc(DateTime instantUtc) {
    return _storage.write(
      key: _keyLastLeaderboardDigest,
      value: instantUtc.toUtc().toIso8601String(),
    );
  }

  @override
  Future<String?> readLastNotifiedUpdateVersion() {
    return _storage.read(key: _keyLastNotifiedVersion);
  }

  @override
  Future<void> saveLastNotifiedUpdateVersion(String version) {
    return _storage.write(key: _keyLastNotifiedVersion, value: version);
  }

  @override
  Future<void> clearLegacyPaymentData() async {
    for (final key in _legacyKeys) {
      await _storage.delete(key: key);
    }
  }

  @override
  Future<void> wipeAll() => _storage.deleteAll();
}
