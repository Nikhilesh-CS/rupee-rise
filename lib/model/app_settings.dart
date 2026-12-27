import 'package:flutter/foundation.dart';
import 'package:rupee_rise/app/config.dart';

/// Device-only UPI settings saved in `flutter_secure_storage` (never synced).
@immutable
class UpiSettings {
  const UpiSettings({
    this.upiId,
    this.accountName = '',
    this.setupCompleted = false,
  });

  final String? upiId;
  final String accountName;
  final bool setupCompleted;

  bool get hasUpiId => upiId != null && upiId!.isNotEmpty;

  UpiSettings copyWith({
    String? upiId,
    bool clearUpiId = false,
    String? accountName,
    bool? setupCompleted,
  }) {
    return UpiSettings(
      upiId: clearUpiId ? null : (upiId ?? this.upiId),
      accountName: accountName ?? this.accountName,
      setupCompleted: setupCompleted ?? this.setupCompleted,
    );
  }
}

/// Device-only daily local notification preference (India Standard Time).
@immutable
class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.hourIst = AppConfig.defaultReminderHourIst,
    this.minuteIst = AppConfig.defaultReminderMinuteIst,
  });

  final bool enabled;
  final int hourIst;
  final int minuteIst;

  String get formattedTime {
    final h12 = hourIst % 12 == 0 ? 12 : hourIst % 12;
    final period = hourIst < 12 ? 'AM' : 'PM';
    final mm = minuteIst.toString().padLeft(2, '0');
    return '$h12:$mm $period IST';
  }

  ReminderSettings copyWith({bool? enabled, int? hourIst, int? minuteIst}) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      hourIst: hourIst ?? this.hourIst,
      minuteIst: minuteIst ?? this.minuteIst,
    );
  }
}

/// Result of comparing the installed version against the latest GitHub Release.
@immutable
class UpdateInfo {
  const UpdateInfo({
    required this.latestVersion,
    required this.releaseUrl,
    this.apkDownloadUrl,
    this.sha256,
  });

  final String latestVersion;
  final Uri releaseUrl;
  final Uri? apkDownloadUrl;
  final String? sha256;

  /// True only when both a direct GitHub Release APK URL and a verified 64-hex
  /// SHA-256 digest are present.
  bool get canDirectInstall =>
      apkDownloadUrl != null &&
      sha256 != null &&
      RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256!);
}

/// Returns true if [latest] (e.g. `v1.2.0` or `1.2.0`) is strictly newer than
/// [current] (e.g. `1.0.0` or `1.0.0+1`).
bool isNewerSemver(String current, String latest) {
  List<int>? parse(String raw) {
    final cleaned = raw
        .trim()
        .replaceFirst(RegExp(r'^v', caseSensitive: false), '')
        .split('+')
        .first
        .split('-')
        .first;
    final parts = cleaned.split('.');
    if (parts.length < 2 || parts.length > 3) {
      return null;
    }
    final numbers = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null || value < 0) {
        return null;
      }
      numbers.add(value);
    }
    while (numbers.length < 3) {
      numbers.add(0);
    }
    return numbers;
  }

  final cur = parse(current);
  final lat = parse(latest);
  if (cur == null || lat == null) {
    return false;
  }
  for (var i = 0; i < 3; i++) {
    if (lat[i] != cur[i]) {
      return lat[i] > cur[i];
    }
  }
  return false;
}
