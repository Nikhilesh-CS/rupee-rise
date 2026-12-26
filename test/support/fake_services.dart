import 'dart:async';

import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/local_store.dart';
import 'package:rupee_rise/repository/progress_repository.dart';
import 'package:rupee_rise/repository/reminder_service.dart';
import 'package:rupee_rise/repository/update_checker.dart';
import 'package:rupee_rise/repository/upi_launcher.dart';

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
    UpiSettings? upiSettings,
    int? pendingPaymentDay,
    ReminderSettings? reminderSettings,
  }) : _upi = upiSettings ?? const UpiSettings(),
       _pendingDay = pendingPaymentDay,
       _reminder = reminderSettings ?? const ReminderSettings();

  UpiSettings _upi;
  int? _pendingDay;
  ReminderSettings _reminder;
  bool wiped = false;

  @override
  Future<UpiSettings> readUpiSettings() async => _upi;

  @override
  Future<void> saveUpiSettings({
    required String upiId,
    required String accountName,
  }) async {
    _upi = UpiSettings(
      upiId: upiId,
      accountName: accountName,
      setupCompleted: true,
    );
  }

  @override
  Future<void> markUpiSetupDone() async {
    _upi = _upi.copyWith(setupCompleted: true);
  }

  @override
  Future<int?> readPendingPaymentDay() async => _pendingDay;

  @override
  Future<void> setPendingPaymentDay(int day) async => _pendingDay = day;

  @override
  Future<void> clearPendingPaymentDay() async => _pendingDay = null;

  @override
  Future<ReminderSettings> readReminderSettings() async => _reminder;

  @override
  Future<void> saveReminderSettings(ReminderSettings settings) async =>
      _reminder = settings;

  @override
  Future<void> wipeAll() async {
    wiped = true;
    _upi = const UpiSettings();
    _pendingDay = null;
    _reminder = const ReminderSettings();
  }
}

class FakeExternalLauncher implements ExternalLauncher {
  FakeExternalLauncher({this.upiOutcome = ExternalLaunchOutcome.launched});

  ExternalLaunchOutcome upiOutcome;
  final List<Uri> launchedUpiUris = [];
  final List<Uri> launchedHttpsUris = [];

  @override
  Future<ExternalLaunchOutcome> launchUpiUri(Uri uri) async {
    launchedUpiUris.add(uri);
    return upiOutcome;
  }

  @override
  Future<ExternalLaunchOutcome> launchHttpsUri(Uri uri) async {
    launchedHttpsUris.add(uri);
    return ExternalLaunchOutcome.launched;
  }
}

class FakeReminderService implements ReminderService {
  FakeReminderService({this.grantPermission = true});

  bool grantPermission;
  bool cancelled = false;
  int syncCalls = 0;

  @override
  Future<bool> requestPermission() async => grantPermission;

  @override
  Future<void> syncSchedule({
    required ReminderSettings settings,
    required Iterable<int> paidDays,
    required DateTime now,
  }) async {
    syncCalls++;
  }

  @override
  Future<void> cancelAll() async {
    cancelled = true;
  }
}

class FakeUpdateChecker implements UpdateChecker {
  FakeUpdateChecker({this.update});

  UpdateInfo? update;

  @override
  Future<UpdateInfo?> checkForUpdate() async => update;
}
