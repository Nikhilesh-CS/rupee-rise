import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/community_streak_notifier.dart';
import 'package:rupee_rise/repository/local_store.dart';
import 'package:rupee_rise/repository/reminder_service.dart';
import 'package:rupee_rise/repository/update_checker.dart';
import 'package:workmanager/workmanager.dart';

const String _updateCheckTaskName = 'rupeerise_update_check';

/// Top-level WorkManager entry point that runs roughly every 12 hours:
/// 1. Checks GitHub Releases (zero user data sent) and notifies once per newer
///    version.
/// 2. If signed in and "Friend streak alerts" is ON, checks visible members
///    (`visible == true`) and celebrates new streak milestones locally.
@pragma('vm:entry-point')
void updateCheckCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != _updateCheckTaskName) {
      return true;
    }

    WidgetsFlutterBinding.ensureInitialized();
    final store = SecureLocalStore();
    final notifications = LocalReminderService();

    // 1. Update check (never depends on Firebase).
    try {
      final checker = GitHubReleaseUpdateChecker();
      final update = await checker.checkForUpdate();
      if (update != null) {
        final lastNotified = await store.readLastNotifiedUpdateVersion();
        if (lastNotified != update.latestVersion &&
            await notifications.areNotificationsEnabled()) {
          await notifications.showUpdateNotification(
            version: update.latestVersion,
          );
          await store.saveLastNotifiedUpdateVersion(update.latestVersion);
        }
      }
    } catch (_) {
      // Never crash or aggressively retry background checks.
    }

    // 2. Community streak milestone check (reads visible == true only).
    try {
      final alertsEnabled = await store.readCommunityAlertsEnabled();
      if (alertsEnabled && await notifications.areNotificationsEnabled()) {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          final snap = await FirebaseFirestore.instance
              .collection('users')
              .where('visible', isEqualTo: true)
              .get();
          final members = snap.docs
              .map((doc) => UserProgress.fromMap(uid: doc.id, data: doc.data()))
              .toList();
          await CommunityStreakNotifier.processMembers(
            visibleMembers: members,
            selfUid: user.uid,
            now: DateTime.now(),
            localStore: store,
            reminderService: notifications,
          );
        }
      }
    } catch (_) {
      // Offline or unauthenticated; next window retries cleanly.
    }

    return true;
  });
}

/// Schedules the periodic background release & community streak check on Android.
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
