import 'package:flutter/widgets.dart';
import 'package:rupee_rise/repository/local_store.dart';
import 'package:rupee_rise/repository/reminder_service.dart';
import 'package:rupee_rise/repository/update_checker.dart';
import 'package:workmanager/workmanager.dart';

const String _updateCheckTaskName = 'rupeerise_update_check';

/// Top-level WorkManager entry point that checks GitHub Releases roughly every
/// 12 hours (zero user data sent) and shows a local system notification once
/// per newer version if notifications are enabled on the device.
@pragma('vm:entry-point')
void updateCheckCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != _updateCheckTaskName) {
      return true;
    }

    try {
      WidgetsFlutterBinding.ensureInitialized();
      final checker = GitHubReleaseUpdateChecker();
      final update = await checker.checkForUpdate();
      if (update == null) {
        return true;
      }

      final store = SecureLocalStore();
      final lastNotified = await store.readLastNotifiedUpdateVersion();
      if (lastNotified == update.latestVersion) {
        return true;
      }

      final notifications = LocalReminderService();
      final allowed = await notifications.areNotificationsEnabled();
      if (!allowed) {
        return true;
      }

      await notifications.showUpdateNotification(version: update.latestVersion);
      await store.saveLastNotifiedUpdateVersion(update.latestVersion);
      return true;
    } catch (_) {
      // Never crash or aggressively retry background update checks.
      return true;
    }
  });
}

/// Schedules the periodic, zero-server, zero-tracking release check on Android.
abstract final class UpdateBackgroundScheduler {
  static Future<void> initializeAndRegister() async {
    try {
      await Workmanager().initialize(updateCheckCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        _updateCheckTaskName,
        _updateCheckTaskName,
        frequency: const Duration(hours: 12),
        existingWorkPolicy: ExistingWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (_) {
      // Safely ignore on unsupported test/desktop environments.
    }
  }
}
