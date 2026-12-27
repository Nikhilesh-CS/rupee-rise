import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/repository/apk_updater.dart';
import 'package:rupee_rise/repository/local_store.dart';
import 'package:rupee_rise/repository/reminder_service.dart';
import 'package:rupee_rise/repository/update_checker.dart';
import 'package:rupee_rise/repository/upi_launcher.dart';

/// Injectable clock so launch-date locking can be tested deterministically.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final localStoreProvider = Provider<LocalStore>((ref) => SecureLocalStore());

final externalLauncherProvider = Provider<ExternalLauncher>(
  (ref) => const UrlLauncherExternalLauncher(),
);

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => LocalReminderService(),
);

final updateCheckerProvider = Provider<UpdateChecker>(
  (ref) => GitHubReleaseUpdateChecker(),
);

final apkDownloaderProvider = Provider<ApkDownloader>(
  (ref) => HttpApkDownloader(),
);

final apkInstallerProvider = Provider<ApkInstaller>(
  (ref) => const MethodChannelApkInstaller(),
);

/// Device-only UPI ID and setup completion state.
final upiSettingsProvider =
    AsyncNotifierProvider<UpiSettingsController, UpiSettings>(
      UpiSettingsController.new,
    );

class UpiSettingsController extends AsyncNotifier<UpiSettings> {
  @override
  Future<UpiSettings> build() {
    return ref.watch(localStoreProvider).readUpiSettings();
  }

  Future<void> save({
    required String upiId,
    required String accountName,
  }) async {
    final store = ref.read(localStoreProvider);
    await store.saveUpiSettings(upiId: upiId, accountName: accountName);
    state = AsyncData(
      UpiSettings(upiId: upiId, accountName: accountName, setupCompleted: true),
    );
  }

  Future<void> skipSetup() async {
    await ref.read(localStoreProvider).markUpiSetupDone();
    final current = state.valueOrNull ?? const UpiSettings();
    state = AsyncData(current.copyWith(setupCompleted: true));
  }

  Future<void> reset() async {
    state = const AsyncData(UpiSettings());
  }
}

/// Persisted pending payment day so a killed app asks again on next launch.
final pendingPaymentDayProvider =
    AsyncNotifierProvider<PendingPaymentController, int?>(
      PendingPaymentController.new,
    );

class PendingPaymentController extends AsyncNotifier<int?> {
  @override
  Future<int?> build() {
    return ref.watch(localStoreProvider).readPendingPaymentDay();
  }

  Future<void> setPending(int day) async {
    await ref.read(localStoreProvider).setPendingPaymentDay(day);
    state = AsyncData(day);
  }

  Future<void> clear() async {
    await ref.read(localStoreProvider).clearPendingPaymentDay();
    state = const AsyncData(null);
  }
}

/// Device-only daily reminder preferences.
final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsController, ReminderSettings>(
      ReminderSettingsController.new,
    );

class ReminderSettingsController extends AsyncNotifier<ReminderSettings> {
  @override
  Future<ReminderSettings> build() {
    return ref.watch(localStoreProvider).readReminderSettings();
  }

  Future<void> saveSettings(
    ReminderSettings settings,
    Iterable<int> paidDays,
  ) async {
    await ref.read(localStoreProvider).saveReminderSettings(settings);
    state = AsyncData(settings);
    final now = ref.read(clockProvider)();
    await ref
        .read(reminderServiceProvider)
        .syncSchedule(settings: settings, paidDays: paidDays, now: now);
  }

  Future<void> reset() async {
    await ref.read(reminderServiceProvider).cancelAll();
    state = const AsyncData(ReminderSettings());
  }
}

/// Non-blocking update check against the latest GitHub Release.
final updateInfoProvider = FutureProvider<UpdateInfo?>((ref) {
  return ref.watch(updateCheckerProvider).checkForUpdate();
});

final updateBannerDismissedProvider = StateProvider<bool>((ref) => false);

/// State of the in-app 1-tap APK downloader and Android installer handoff.
@immutable
sealed class UpdateInstallState {
  const UpdateInstallState();
}

final class UpdateInstallIdle extends UpdateInstallState {
  const UpdateInstallIdle();
}

final class UpdateInstallDownloading extends UpdateInstallState {
  const UpdateInstallDownloading(this.progress);

  final double progress;
}

final class UpdateInstallNeedsPermission extends UpdateInstallState {
  const UpdateInstallNeedsPermission(this.filePath);

  final String filePath;
}

final class UpdateInstallReady extends UpdateInstallState {
  const UpdateInstallReady(this.filePath);

  final String filePath;
}

final class UpdateInstallError extends UpdateInstallState {
  const UpdateInstallError(this.message);

  final String message;
}

final updateInstallProvider =
    NotifierProvider<UpdateInstallController, UpdateInstallState>(
      UpdateInstallController.new,
    );

class UpdateInstallController extends Notifier<UpdateInstallState> {
  String? _downloadedPath;

  @override
  UpdateInstallState build() => const UpdateInstallIdle();

  Future<void> startUpdate(UpdateInfo update) async {
    if (state is UpdateInstallDownloading) {
      return;
    }

    // If an older GitHub release lacked a direct APK URL or SHA-256 digest,
    // safely fall back to opening the release page externally.
    if (!update.canDirectInstall) {
      await ref
          .read(externalLauncherProvider)
          .launchHttpsUri(update.releaseUrl);
      return;
    }

    state = const UpdateInstallDownloading(0);
    try {
      final path = await ref
          .read(apkDownloaderProvider)
          .downloadAndVerify(
            update: update,
            onProgress: (progress) {
              state = UpdateInstallDownloading(progress);
            },
          );
      _downloadedPath = path;
      await _launchInstallerOrAskPermission(path);
    } on ApkUpdateException catch (e) {
      state = UpdateInstallError(e.message);
    } catch (_) {
      state = const UpdateInstallError(
        'Could not download the update right now. Try again.',
      );
    }
  }

  Future<void> requestPermissionAndInstall() async {
    final path = _downloadedPath;
    if (path == null) {
      state = const UpdateInstallIdle();
      return;
    }
    final installer = ref.read(apkInstallerProvider);
    final allowed = await installer.canInstallPackages();
    if (!allowed) {
      await installer.openInstallPermissionSettings();
      state = UpdateInstallReady(path);
      return;
    }
    await _launchInstallerOrAskPermission(path);
  }

  Future<void> retryInstall() async {
    final path = _downloadedPath;
    if (path == null) {
      state = const UpdateInstallIdle();
      return;
    }
    await _launchInstallerOrAskPermission(path);
  }

  Future<void> _launchInstallerOrAskPermission(String path) async {
    final installer = ref.read(apkInstallerProvider);
    final allowed = await installer.canInstallPackages();
    if (!allowed) {
      state = UpdateInstallNeedsPermission(path);
      return;
    }
    try {
      await installer.installApk(path);
      state = UpdateInstallReady(path);
    } on ApkUpdateException catch (e) {
      state = UpdateInstallError(e.message);
    }
  }
}

/// Controls whether the ~2s cold-start intro animation has finished this session.
final introCompletedProvider = StateProvider<bool>((ref) => false);

/// Current bottom tab index inside the authenticated app shell.
final shellTabIndexProvider = StateProvider<int>((ref) => 0);
