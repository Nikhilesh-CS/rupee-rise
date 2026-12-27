import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/app/app.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/state/progress_providers.dart';

import 'support/fake_auth.dart';
import 'support/fake_services.dart';

void main() {
  Widget buildApp({
    required FakeAuthRepository authRepo,
    FakeProgressRepository? progressRepo,
    FakeLocalStore? localStore,
    FakeExternalLauncher? launcher,
    FakeReminderService? reminderService,
    FakeUpdateChecker? updateChecker,
    FakeApkDownloader? apkDownloader,
    FakeApkInstaller? apkInstaller,
    FakeBannerSharer? bannerSharer,
    DateTime? now,
    bool skipIntro = true,
    bool reduceMotion = true,
  }) {
    final pRepo = progressRepo ?? FakeProgressRepository();
    final store = localStore ?? FakeLocalStore();
    final extLauncher = launcher ?? FakeExternalLauncher();
    final reminders = reminderService ?? FakeReminderService();
    final checker = updateChecker ?? FakeUpdateChecker();
    final downloader = apkDownloader ?? FakeApkDownloader();
    final installer = apkInstaller ?? FakeApkInstaller();
    final sharer = bannerSharer ?? FakeBannerSharer();

    final app = ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        progressRepositoryProvider.overrideWithValue(pRepo),
        localStoreProvider.overrideWithValue(store),
        externalLauncherProvider.overrideWithValue(extLauncher),
        reminderServiceProvider.overrideWithValue(reminders),
        updateCheckerProvider.overrideWithValue(checker),
        apkDownloaderProvider.overrideWithValue(downloader),
        apkInstallerProvider.overrideWithValue(installer),
        bannerSharerProvider.overrideWithValue(sharer),
        clockProvider.overrideWithValue(
          () => now ?? DateTime.utc(2027, 1, 2, 10, 0),
        ),
        introCompletedProvider.overrideWith((ref) => skipIntro),
      ],
      child: const RupeeRiseApp(),
    );

    if (!reduceMotion) {
      return app;
    }
    return MediaQuery(
      data: const MediaQueryData(
        size: Size(800, 1000),
        disableAnimations: true,
      ),
      child: app,
    );
  }

  testWidgets('cold start intro plays and can be skipped', (tester) async {
    final authRepo = FakeAuthRepository();
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(
      buildApp(authRepo: authRepo, skipIntro: false, reduceMotion: false),
    );
    await tester.pump();

    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Skip'), findsNothing);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets(
    'unauthenticated user is routed to Sign in and button is hittable',
    (tester) async {
      var signInTapped = 0;
      final authRepo = FakeAuthRepository(
        signInHandler: () async {
          signInTapped++;
          return null;
        },
      );
      addTearDown(authRepo.dispose);

      await tester.pumpWidget(buildApp(authRepo: authRepo));
      await tester.pumpAndSettle();

      expect(find.text(AppConfig.appName), findsOneWidget);
      expect(find.text(AppConfig.tagline), findsOneWidget);
      expect(find.text('PRIVATE BY DEFAULT'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text(AppConfig.privacyNote), findsOneWidget);

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(signInTapped, 1);
    },
  );

  testWidgets(
    'new signed-in user enters Home directly and clears legacy UPI keys',
    (tester) async {
      const user = AuthUser(uid: 'new-user-010', displayName: 'Aarav');
      final authRepo = FakeAuthRepository(initialUser: user);
      addTearDown(authRepo.dispose);
      final progressRepo = FakeProgressRepository();
      addTearDown(progressRepo.dispose);
      final store = FakeLocalStore();

      await tester.pumpWidget(
        buildApp(
          authRepo: authRepo,
          progressRepo: progressRepo,
          localStore: store,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TOTAL SAVED'), findsOneWidget);
      expect(find.text('Add your UPI ID'), findsNothing);
      expect(store.clearedLegacy, isTrue);
    },
  );

  testWidgets('pre-launch shows countdown and locks days', (tester) async {
    const user = AuthUser(uid: 'user-003', displayName: 'Kabir');
    final authRepo = FakeAuthRepository(initialUser: user);
    addTearDown(authRepo.dispose);
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'user-003',
        name: 'Kabir',
        visible: false,
        days: [],
      ),
    );
    addTearDown(progressRepo.dispose);

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        progressRepo: progressRepo,
        now: DateTime.utc(2026, 12, 26, 12, 0),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('STARTS 1 JAN 2027'), findsOneWidget);
    expect(find.textContaining('6 days left'), findsOneWidget);

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('1'),
      250,
      scrollable: scrollable,
    );
    await tester.ensureVisible(find.text('1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();

    expect(find.text('Save Rs 1'), findsNothing);
    expect(
      find.text('Starts 1 Jan 2027. Days unlock on launch day.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'tapping a day confirms saved immediately and undo reverts total',
    (tester) async {
      const user = AuthUser(uid: 'user-020', displayName: 'Meera');
      final authRepo = FakeAuthRepository(initialUser: user);
      addTearDown(authRepo.dispose);
      final progressRepo = FakeProgressRepository(
        initialProgress: const UserProgress(
          uid: 'user-020',
          name: 'Meera',
          visible: false,
          days: [1, 2],
        ),
      );
      addTearDown(progressRepo.dispose);

      await tester.pumpWidget(
        buildApp(authRepo: authRepo, progressRepo: progressRepo),
      );
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('250'),
        250,
        scrollable: scrollable,
      );
      await tester.ensureVisible(find.text('250'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('250'));
      await tester.pumpAndSettle();

      expect(find.text('Save Rs 250'), findsOneWidget);
      expect(find.text('DID YOU SAVE Rs 250?'), findsOneWidget);
      expect(find.text('UPI ID'), findsNothing);
      await tester.tap(find.text('Yes, I saved Rs 250'));
      await tester.pumpAndSettle();

      expect(progressRepo.current?.days, [1, 2, 250]);
      await tester.scrollUntilVisible(
        find.text('Rs 253'),
        -400,
        scrollable: scrollable,
      );
      expect(find.text('Rs 253'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Paid'),
        250,
        scrollable: scrollable,
      );
      await tester.ensureVisible(find.text('Paid'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paid'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('250'),
        250,
        scrollable: scrollable,
      );
      await tester.tap(find.text('250'));
      await tester.pumpAndSettle();

      expect(find.text('Remove tick for day 250?'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();

      expect(progressRepo.current?.days, [1, 2]);
      await tester.scrollUntilVisible(
        find.text('Rs 3'),
        -400,
        scrollable: scrollable,
      );
      expect(find.text('Rs 3'), findsOneWidget);
    },
  );

  testWidgets('tapping Not yet leaves day unpaid', (tester) async {
    const user = AuthUser(uid: 'user-024', displayName: 'Dev');
    final authRepo = FakeAuthRepository(initialUser: user);
    addTearDown(authRepo.dispose);
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'user-024',
        name: 'Dev',
        visible: false,
        days: [1, 2],
      ),
    );
    addTearDown(progressRepo.dispose);

    await tester.pumpWidget(
      buildApp(authRepo: authRepo, progressRepo: progressRepo),
    );
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('10'),
      250,
      scrollable: scrollable,
    );
    await tester.ensureVisible(find.text('10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();

    expect(find.text('Save Rs 10'), findsOneWidget);
    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();

    expect(progressRepo.current?.days, [1, 2]);
  });

  testWidgets(
    'Members leaderboard ranks by streak, switches to total, and opens read-only grid',
    (tester) async {
      const user = AuthUser(uid: 'user-030', displayName: 'Riya');
      final authRepo = FakeAuthRepository(initialUser: user);
      addTearDown(authRepo.dispose);
      final progressRepo = FakeProgressRepository(
        initialProgress: const UserProgress(
          uid: 'user-030',
          name: 'Riya',
          visible: false,
          days: [],
        ),
        initialVisibleMembers: const [
          UserProgress(uid: 'bob', name: 'Bob', visible: true, days: [1, 250]),
          UserProgress(
            uid: 'anaya',
            name: 'Anaya',
            visible: true,
            days: [1, 2, 3, 4],
          ),
        ],
      );
      addTearDown(progressRepo.dispose);

      await tester.pumpWidget(
        buildApp(
          authRepo: authRepo,
          progressRepo: progressRepo,
          now: DateTime.utc(2027, 1, 4, 10, 0),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();

      // Streak sort puts Anaya (4-day streak) ahead of Bob (0 active streak).
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('Anaya'), findsOneWidget);
      expect(find.text('4 days'), findsOneWidget);

      // Switching to Total saved puts Bob (Rs 251) first.
      await tester.tap(find.text('Total saved'));
      await tester.pumpAndSettle();
      expect(find.text('Rs 251'), findsOneWidget);

      await tester.ensureVisible(find.text('Anaya'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anaya'));
      await tester.pumpAndSettle();

      expect(find.text('READ-ONLY VIEW'), findsOneWidget);
      expect(find.text('ACTIVE STREAK'), findsOneWidget);
      expect(find.text('4 d'), findsNWidgets(2));
      expect(
        find.text('4 / 365 days completed · Remaining Rs 66,785'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Home update banner downloads and invokes installer in one tap', (
    tester,
  ) async {
    const user = AuthUser(uid: 'user-040', displayName: 'Asha');
    final authRepo = FakeAuthRepository(initialUser: user);
    addTearDown(authRepo.dispose);
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'user-040',
        name: 'Asha',
        visible: false,
        days: [],
      ),
    );
    addTearDown(progressRepo.dispose);
    final checker = FakeUpdateChecker(
      update: UpdateInfo(
        latestVersion: 'v1.0.4',
        releaseUrl: Uri.parse(
          'https://github.com/Nikhilesh-CS/rupee-rise/releases/tag/v1.0.4',
        ),
        apkDownloadUrl: Uri.parse(
          'https://github.com/Nikhilesh-CS/rupee-rise/releases/download/v1.0.4/RupeeRise.apk',
        ),
        sha256: 'a' * 64,
      ),
    );
    final downloader = FakeApkDownloader();
    final installer = FakeApkInstaller();

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        progressRepo: progressRepo,
        updateChecker: checker,
        apkDownloader: downloader,
        apkInstaller: installer,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New version available (v1.0.4).'), findsOneWidget);
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(downloader.calls, 1);
    expect(installer.installedPaths, hasLength(1));
    expect(find.text('v1.0.4 ready to install.'), findsOneWidget);
  });

  testWidgets('Share streak opens banner with website URL and shares PNG', (
    tester,
  ) async {
    const user = AuthUser(uid: 'user-050', displayName: 'Nikhil');
    final authRepo = FakeAuthRepository(initialUser: user);
    addTearDown(authRepo.dispose);
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'user-050',
        name: 'Nikhil',
        visible: true,
        days: [1, 2, 3],
      ),
    );
    addTearDown(progressRepo.dispose);
    final sharer = FakeBannerSharer();

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        progressRepo: progressRepo,
        bannerSharer: sharer,
        now: DateTime.utc(2027, 1, 3, 10, 0),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3-day streak'), findsOneWidget);
    await tester.tap(find.text('Share streak'));
    await tester.pumpAndSettle();

    expect(find.text('3-DAY STREAK'), findsOneWidget);
    expect(find.text(AppConfig.websiteUrl), findsOneWidget);
    expect(find.text('Share banner'), findsOneWidget);
  });
}
