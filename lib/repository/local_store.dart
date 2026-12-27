import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/challenge.dart';

/// Encrypted device-only storage for UPI details, pending payment recovery,
/// update notification dedupe, and local reminder preferences.
abstract interface class LocalStore {
  Future<UpiSettings> readUpiSettings();
  Future<void> saveUpiSettings({
    required String upiId,
    required String accountName,
  });
  Future<void> markUpiSetupDone();
  Future<int?> readPendingPaymentDay();
  Future<void> setPendingPaymentDay(int day);
  Future<void> clearPendingPaymentDay();
  Future<ReminderSettings> readReminderSettings();
  Future<void> saveReminderSettings(ReminderSettings settings);
  Future<String?> readLastNotifiedUpdateVersion();
  Future<void> saveLastNotifiedUpdateVersion(String version);
  Future<void> wipeAll();
}

class SecureLocalStore implements LocalStore {
  SecureLocalStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  static const String _keyUpiId = 'upi_id';
  static const String _keyAccountName = 'upi_account_name';
  static const String _keySetupDone = 'upi_setup_done';
  static const String _keyPendingDay = 'pending_payment_day';
  static const String _keyReminderEnabled = 'reminder_enabled';
  static const String _keyReminderHour = 'reminder_hour_ist';
  static const String _keyReminderMinute = 'reminder_minute_ist';
  static const String _keyLastNotifiedVersion = 'last_notified_update_version';

  final FlutterSecureStorage _storage;

  @override
  Future<UpiSettings> readUpiSettings() async {
    final upiId = await _storage.read(key: _keyUpiId);
    final accountName = await _storage.read(key: _keyAccountName) ?? '';
    final setupDone = (await _storage.read(key: _keySetupDone)) == 'true';
    return UpiSettings(
      upiId: (upiId != null && upiId.isNotEmpty) ? upiId : null,
      accountName: accountName,
      setupCompleted: setupDone,
    );
  }

  @override
  Future<void> saveUpiSettings({
    required String upiId,
    required String accountName,
  }) async {
    await _storage.write(key: _keyUpiId, value: upiId);
    await _storage.write(key: _keyAccountName, value: accountName);
    await _storage.write(key: _keySetupDone, value: 'true');
  }

  @override
  Future<void> markUpiSetupDone() async {
    await _storage.write(key: _keySetupDone, value: 'true');
  }

  @override
  Future<int?> readPendingPaymentDay() async {
    final raw = await _storage.read(key: _keyPendingDay);
    if (raw == null) {
      return null;
    }
    final parsed = int.tryParse(raw);
    if (parsed == null || !ChallengeMath.isValidDay(parsed)) {
      await _storage.delete(key: _keyPendingDay);
      return null;
    }
    return parsed;
  }

  @override
  Future<void> setPendingPaymentDay(int day) async {
    if (!ChallengeMath.isValidDay(day)) {
      return;
    }
    await _storage.write(key: _keyPendingDay, value: day.toString());
  }

  @override
  Future<void> clearPendingPaymentDay() async {
    await _storage.delete(key: _keyPendingDay);
  }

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
  Future<String?> readLastNotifiedUpdateVersion() {
    return _storage.read(key: _keyLastNotifiedVersion);
  }

  @override
  Future<void> saveLastNotifiedUpdateVersion(String version) {
    return _storage.write(key: _keyLastNotifiedVersion, value: version);
  }

  @override
  Future<void> wipeAll() => _storage.deleteAll();
}
