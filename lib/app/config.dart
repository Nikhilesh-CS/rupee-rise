/// Global configuration constants for RupeeRise.
///
/// The challenge date is defined strictly in India Standard Time (Asia/Kolkata,
/// UTC+05:30, no daylight saving time) so date locking works consistently
/// regardless of the device's configured timezone.
abstract final class AppConfig {
  static const String appName = 'RupeeRise';
  static const String tagline = 'Start at Rs 1. Rise to Rs 66,795.';
  static const String websiteUrl = 'https://rupeerise-2027-app.web.app';
  static const String privacyNote =
      'RupeeRise tracks your savings. Save however you prefer — UPI, bank transfer, or cash.';
  static const String deviceOnlyNote =
      'Saved only on this phone. Never sent to our servers.';

  static const int minDay = 1;
  static const int maxDay = 365;
  static const int totalDays = 365;

  /// Sum of integers 1..365 = 365 * 366 / 2 = 66,795.
  static const int targetTotalInr = (totalDays * (totalDays + 1)) ~/ 2;

  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  /// Single launch date constant: 1 January 2027, 00:00:00 IST (UTC+05:30).
  static final DateTime launchDateIstUtc = DateTime.utc(2026, 12, 31, 18, 30);

  /// Challenge end date (inclusive): 31 December 2027 IST.
  static final DateTime challengeEndIstUtc = DateTime.utc(2027, 12, 31, 18, 30);

  /// Maximum allowed character length for a user's display name in Firestore.
  static const int maxDisplayNameLength = 30;

  /// Default daily reminder time in India Standard Time (8:00 pm IST).
  static const int defaultReminderHourIst = 20;
  static const int defaultReminderMinuteIst = 0;

  /// Optional GitHub repository (`owner/repo`) supplied at build time via
  /// `--dart-define=GITHUB_REPO=owner/repo` for the read-only update check.
  static const String githubRepo = String.fromEnvironment('GITHUB_REPO');

  /// Compile-time Firebase emulator switches (ignored in release builds).
  static const bool useFirebaseEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
  );
  static const String firebaseEmulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );
  static const int firebaseAuthEmulatorPort = int.fromEnvironment(
    'FIREBASE_AUTH_EMULATOR_PORT',
    defaultValue: 9099,
  );
  static const int firebaseFirestoreEmulatorPort = int.fromEnvironment(
    'FIREBASE_FIRESTORE_EMULATOR_PORT',
    defaultValue: 8080,
  );
  static const String firebaseEmulatorProjectId = String.fromEnvironment(
    'FIREBASE_EMULATOR_PROJECT_ID',
    defaultValue: 'demo-rupeerise',
  );
}
