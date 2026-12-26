import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/app/app.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/upi_launcher.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/state/progress_providers.dart';

import 'support/fake_auth.dart';
import 'support/fake_services.dart';

void main() {
  Widget buildApp({
    required FakeAuthRepository authRepo,
    required FakeMembershipRepository membershipRepo,
    FakeProgressRepository? progressRepo,
    FakeLocalStore? localStore,
    FakeExternalLauncher? launcher,
    FakeReminderService? reminderService,
    FakeUpdateChecker? updateChecker,
    DateTime? now,
    bool skipIntro = true,
    bool reduceMotion = true,
  }) {
    final pRepo = progressRepo ?? FakeProgressRepository();
    final store = localStore ?? FakeLocalStore();
    final extLauncher = launcher ?? FakeExternalLauncher();
    final reminders = reminderService ?? FakeReminderService();
    final checker = updateChecker ?? FakeUpdateChecker();

    final app = ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        membershipRepositoryProvider.overrideWithValue(membershipRepo),
        progressRepositoryProvider.overrideWithValue(pRepo),
        localStoreProvider.overrideWithValue(store),
        externalLauncherProvider.overrideWithValue(extLauncher),
        reminderServiceProvider.overrideWithValue(reminders),
        updateCheckerProvider.overrideWithValue(checker),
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
    final membershipRepo = FakeMembershipRepository(const MembershipDenied());

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        skipIntro: false,
        reduceMotion: false,
      ),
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
      final membershipRepo = FakeMembershipRepository(const MembershipDenied());

      await tester.pumpWidget(
        buildApp(authRepo: authRepo, membershipRepo: membershipRepo),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppConfig.appName), findsOneWidget);
      expect(find.text(AppConfig.tagline), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text(AppConfig.privacyNote), findsOneWidget);

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(signInTapped, 1);
    },
  );

  testWidgets('non-member sees Ask the owner to add you with copy button', (
    tester,
  ) async {
    const outsider = AuthUser(uid: 'outsider-uid-987', displayName: 'Bob');
    final authRepo = FakeAuthRepository(initialUser: outsider);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(const MembershipDenied());

    await tester.pumpWidget(
      buildApp(authRepo: authRepo, membershipRepo: membershipRepo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ask the owner to add you'), findsOneWidget);
    expect(find.text('outsider-uid-987'), findsOneWidget);
    expect(find.text('Copy user ID'), findsOneWidget);
  });

  testWidgets('offline check failure routes to retry screen', (tester) async {
    const member = AuthUser(uid: 'member-uid-002', displayName: 'Priya');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipCheckError(MembershipFailure.offline),
    );

    await tester.pumpWidget(
      buildApp(authRepo: authRepo, membershipRepo: membershipRepo),
    );
    await tester.pumpAndSettle();

    expect(find.text('You appear to be offline'), findsOneWidget);
    expect(find.text('Ask the owner to add you'), findsNothing);
  });

  testWidgets('member without UPI setup sees skippable one-time setup screen', (
    tester,
  ) async {
    const member = AuthUser(uid: 'member-uid-010', displayName: 'Aarav');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );
    final progressRepo = FakeProgressRepository();
    addTearDown(progressRepo.dispose);

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        progressRepo: progressRepo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add your UPI ID'), findsOneWidget);
    expect(find.text(AppConfig.deviceOnlyNote), findsNWidgets(2));

    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    expect(find.text('TOTAL SAVED'), findsOneWidget);
  });

  testWidgets('pre-launch shows countdown and locks days', (tester) async {
    const member = AuthUser(uid: 'member-uid-003', displayName: 'Kabir');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'member-uid-003',
        name: 'Kabir',
        visible: false,
        days: [],
      ),
    );
    addTearDown(progressRepo.dispose);
    final store = FakeLocalStore(
      upiSettings: const UpiSettings(
        upiId: '9876543210@jio',
        accountName: 'Kabir',
        setupCompleted: true,
      ),
    );

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        progressRepo: progressRepo,
        localStore: store,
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

    expect(find.text('Pay Rs 1 to your savings UPI?'), findsNothing);
    expect(
      find.text('Starts 1 Jan 2027. Days unlock on launch day.'),
      findsOneWidget,
    );
  });

  testWidgets('pending payment recovers: Yes ticks and undo reverts total', (
    tester,
  ) async {
    const member = AuthUser(uid: 'member-uid-020', displayName: 'Meera');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'member-uid-020',
        name: 'Meera',
        visible: false,
        days: [1, 2],
      ),
    );
    addTearDown(progressRepo.dispose);
    final store = FakeLocalStore(
      upiSettings: const UpiSettings(
        upiId: '9876543210@jio',
        accountName: 'Meera',
        setupCompleted: true,
      ),
      pendingPaymentDay: 250,
    );

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        progressRepo: progressRepo,
        localStore: store,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Did the payment of Rs 250 go through?'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();

    expect(find.text('Rs 253'), findsOneWidget);
    expect(await store.readPendingPaymentDay(), isNull);

    // Filter to Paid and undo day 250 -> Rs 3
    final scrollable = find.byType(Scrollable).first;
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

    await tester.drag(scrollable, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Rs 3'), findsOneWidget);
  });

  testWidgets('pending payment recovers: No leaves day unpaid', (tester) async {
    const member = AuthUser(uid: 'member-uid-022', displayName: 'Nikhil');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'member-uid-022',
        name: 'Nikhil',
        visible: false,
        days: [1, 2],
      ),
    );
    addTearDown(progressRepo.dispose);
    final store = FakeLocalStore(
      upiSettings: const UpiSettings(
        upiId: '9876543210@jio',
        accountName: 'Nikhil',
        setupCompleted: true,
      ),
      pendingPaymentDay: 125,
    );

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        progressRepo: progressRepo,
        localStore: store,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Did the payment of Rs 125 go through?'), findsOneWidget);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();

    expect(find.text('Rs 3'), findsOneWidget);
    expect(progressRepo.current?.days, [1, 2]);
    expect(await store.readPendingPaymentDay(), isNull);
  });

  testWidgets('no UPI app installed shows copy fallback dialog', (
    tester,
  ) async {
    const member = AuthUser(uid: 'member-uid-021', displayName: 'Dev');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'member-uid-021',
        name: 'Dev',
        visible: false,
        days: [],
      ),
    );
    addTearDown(progressRepo.dispose);
    final store = FakeLocalStore(
      upiSettings: const UpiSettings(
        upiId: '9876543210@jio',
        accountName: 'Dev',
        setupCompleted: true,
      ),
    );
    final launcher = FakeExternalLauncher(
      upiOutcome: ExternalLaunchOutcome.unavailable,
    );

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        progressRepo: progressRepo,
        localStore: store,
        launcher: launcher,
      ),
    );
    await tester.pumpAndSettle();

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

    expect(find.text('Pay Rs 1 to your savings UPI?'), findsOneWidget);
    await tester.tap(find.text('Pay Rs 1'));
    await tester.pumpAndSettle();

    expect(find.text('No UPI app found'), findsOneWidget);
    expect(find.text('9876543210@jio'), findsOneWidget);
    expect(launcher.launchedUpiUris, hasLength(1));
    expect(launcher.launchedUpiUris.first.queryParameters['am'], '1.00');
  });

  testWidgets('Members tab displays visible members and opens read-only grid', (
    tester,
  ) async {
    const member = AuthUser(uid: 'member-uid-030', displayName: 'Riya');
    final authRepo = FakeAuthRepository(initialUser: member);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );
    final progressRepo = FakeProgressRepository(
      initialProgress: const UserProgress(
        uid: 'member-uid-030',
        name: 'Riya',
        visible: false,
        days: [],
      ),
      initialVisibleMembers: const [
        UserProgress(uid: 'bob', name: 'Bob', visible: true, days: [1, 2, 250]),
      ],
    );
    addTearDown(progressRepo.dispose);
    final store = FakeLocalStore(
      upiSettings: const UpiSettings(
        upiId: '9876543210@jio',
        accountName: 'Riya',
        setupCompleted: true,
      ),
    );

    await tester.pumpWidget(
      buildApp(
        authRepo: authRepo,
        membershipRepo: membershipRepo,
        progressRepo: progressRepo,
        localStore: store,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();

    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Rs 253'), findsOneWidget);

    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();

    expect(find.text('READ-ONLY VIEW'), findsOneWidget);
    expect(
      find.text('3 / 365 days completed · Remaining Rs 66,542'),
      findsOneWidget,
    );
  });
}
