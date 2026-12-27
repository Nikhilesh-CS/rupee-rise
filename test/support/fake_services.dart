import 'dart:async';
import 'dart:typed_data';

import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/apk_updater.dart';
import 'package:rupee_rise/repository/banner_sharer.dart';
import 'package:rupee_rise/repository/external_launcher.dart';
import 'package:rupee_rise/repository/local_store.dart';
import 'package:rupee_rise/repository/progress_repository.dart';
import 'package:rupee_rise/repository/reminder_service.dart';
import 'package:rupee_rise/repository/update_checker.dart';

class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({
    UserProgress? initialProgress,
    List<UserProgress>? initialVisibleMembers,
  }) : _current = initialProgress,
       _visibleMembers = initialVisibleMembers ?? const [];

  final _myController = StreamController<UserProgress?>.broadcast();
  final _membersController = StreamController<List<UserProgress>>.broadcast();
  UserProgress? _current;
  List<UserProgress> _visibleMembers;
  bool clearCalled = false;

  UserProgress? get current => _current;

  void _emitCurrent() => _myController.add(_current);

  @override
  Stream<UserProgress?> watchMyProgress(String uid) async* {
    yield _current;
    yield* _myController.stream;
  }

  @override
  Future<void> ensureProfileExists({
    required String uid,
    required String name,
  }) async {
    _current ??= UserProgress(
      uid: uid,
      name: UserProgress.fallbackName(name),
      visible: false,
      days: const [],
    );
    _emitCurrent();
  }

  @override
  Future<void> addDay({required String uid, required int day}) async {
    final existing =
        _current ??
        UserProgress(uid: uid, name: 'Member', visible: false, days: const []);
    _current = existing.copyWith(days: {...existing.days, day}.toList());
    _emitCurrent();
  }

  @override
  Future<void> removeDay({required String uid, required int day}) async {
    final existing = _current;
    if (existing == null) return;
    _current = existing.copyWith(
      days: existing.days.where((d) => d != day).toList(),
    );
    _emitCurrent();
  }

  @override
  Future<void> updateName({required String uid, required String name}) async {
    final existing = _current;
    if (existing == null) return;
    _current = existing.copyWith(name: name);
    _emitCurrent();
  }

  @override
  Future<void> updateVisibility({
    required String uid,
    required bool visible,
  }) async {
    final existing = _current;
    if (existing == null) return;
    _current = existing.copyWith(visible: visible);
    _emitCurrent();
  }

  @override
  Future<void> clearMyData({required String uid}) async {
    clearCalled = true;
    final existing = _current;
    if (existing != null) {
      _current = existing.copyWith(days: const [], visible: false);
      _emitCurrent();
    }
  }

  @override
  Stream<List<UserProgress>> watchVisibleMembers() async* {
    yield _visibleMembers;
    yield* _membersController.stream;
  }

  void setVisibleMembers(List<UserProgress> members) {
    _visibleMembers = members;
    _membersController.add(members);
  }

  Future<void> dispose() async {
    await _myController.close();
    await _membersController.close();
  }
}

class FakeLocalStore implements LocalStore {
  FakeLocalStore({
    ReminderSettings? reminderSettings,
    bool communityAlertsEnabled = false,
    Map<String, int>? notifiedStreaks,
    DateTime? lastLeaderboardDigestUtc,
  }) : _reminder = reminderSettings ?? const ReminderSettings(),
       _communityAlerts = communityAlertsEnabled,
       _notifiedStreaks = notifiedStreaks == null
           ? null
           : Map<String, int>.of(notifiedStreaks),
       _lastDigestUtc = lastLeaderboardDigestUtc;

  ReminderSettings _reminder;
  bool _communityAlerts;
  Map<String, int>? _notifiedStreaks;
  DateTime? _lastDigestUtc;
  String? _lastNotifiedVersion;
  bool wiped = false;
  bool clearedLegacy = false;

  @override
  Future<ReminderSettings> readReminderSettings() async => _reminder;

  @override
  Future<void> saveReminderSettings(ReminderSettings settings) async =>
      _reminder = settings;

  @override
  Future<bool> readCommunityAlertsEnabled() async => _communityAlerts;

  @override
  Future<void> saveCommunityAlertsEnabled(bool enabled) async =>
      _communityAlerts = enabled;

  @override
  Future<Map<String, int>?> readNotifiedStreaks() async =>
      _notifiedStreaks == null ? null : Map<String, int>.of(_notifiedStreaks!);

  @override
  Future<void> saveNotifiedStreaks(Map<String, int> streaks) async =>
      _notifiedStreaks = Map<String, int>.of(streaks);

  @override
  Future<DateTime?> readLastLeaderboardDigestUtc() async => _lastDigestUtc;

  @override
  Future<void> saveLastLeaderboardDigestUtc(DateTime instantUtc) async =>
      _lastDigestUtc = instantUtc.toUtc();

  @override
  Future<String?> readLastNotifiedUpdateVersion() async => _lastNotifiedVersion;

  @override
  Future<void> saveLastNotifiedUpdateVersion(String version) async =>
      _lastNotifiedVersion = version;

  @override
  Future<void> clearLegacyPaymentData() async {
    clearedLegacy = true;
  }

  @override
  Future<void> wipeAll() async {
    wiped = true;
    _reminder = const ReminderSettings();
    _communityAlerts = false;
    _notifiedStreaks = null;
    _lastDigestUtc = null;
    _lastNotifiedVersion = null;
  }
}

class FakeExternalLauncher implements ExternalLauncher {
  final List<Uri> launchedHttpsUris = [];

  @override
  Future<ExternalLaunchOutcome> launchHttpsUri(Uri uri) async {
    launchedHttpsUris.add(uri);
    return ExternalLaunchOutcome.launched;
  }
}

class FakeReminderService implements ReminderService {
  FakeReminderService({
    this.grantPermission = true,
    this.notificationsEnabled = true,
  });

  bool grantPermission;
  bool notificationsEnabled;
  bool cancelled = false;
  int syncCalls = 0;
  final List<String> updateNotifications = [];
  final List<({String memberId, String memberName, int milestone})>
  communityNotifications = [];
  final List<({String leaderName, int leaderStreak, int leaderTotal})>
  spotlightNotifications = [];

  @override
  Future<bool> requestPermission() async => grantPermission;

  @override
  Future<bool> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<void> syncSchedule({
    required ReminderSettings settings,
    required Iterable<int> paidDays,
    required DateTime now,
  }) async {
    syncCalls++;
  }

  @override
  Future<void> showUpdateNotification({required String version}) async {
    updateNotifications.add(version);
  }

  @override
  Future<void> showCommunityStreakNotification({
    required String memberId,
    required String memberName,
    required int milestone,
  }) async {
    communityNotifications.add((
      memberId: memberId,
      memberName: memberName,
      milestone: milestone,
    ));
  }

  @override
  Future<void> showLeaderboardSpotlightNotification({
    required String leaderName,
    required int leaderStreak,
    required int leaderTotal,
    required DateTime now,
  }) async {
    spotlightNotifications.add((
      leaderName: leaderName,
      leaderStreak: leaderStreak,
      leaderTotal: leaderTotal,
    ));
  }

  @override
  Future<void> cancelAll() async {
    cancelled = true;
  }
}

class FakeApkDownloader implements ApkDownloader {
  FakeApkDownloader({this.resultPath = '/cache/updates/RupeeRise-update.apk'});

  String resultPath;
  int calls = 0;

  @override
  Future<String> downloadAndVerify({
    required UpdateInfo update,
    required void Function(double progress) onProgress,
  }) async {
    calls++;
    onProgress(0.5);
    onProgress(1.0);
    return resultPath;
  }
}

class FakeApkInstaller implements ApkInstaller {
  FakeApkInstaller({this.canInstall = true});

  bool canInstall;
  final List<String> installedPaths = [];
  int openedSettings = 0;

  @override
  Future<bool> canInstallPackages() async => canInstall;

  @override
  Future<void> openInstallPermissionSettings() async {
    openedSettings++;
  }

  @override
  Future<void> installApk(String filePath) async {
    installedPaths.add(filePath);
  }
}

class FakeBannerSharer implements BannerSharer {
  final List<({Uint8List bytes, String caption})> shared = [];

  @override
  Future<bool> sharePng({
    required Uint8List bytes,
    required String caption,
  }) async {
    shared.add((bytes: bytes, caption: caption));
    return true;
  }
}

class FakeUpdateChecker implements UpdateChecker {
  FakeUpdateChecker({this.update});

  UpdateInfo? update;

  @override
  Future<UpdateInfo?> checkForUpdate() async => update;
}
