import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/state/auth_providers.dart';

import '../support/fake_auth.dart';

void main() {
  const sampleUser = AuthUser(uid: 'uid-alice-123', displayName: 'Alice');

  test('reports config error without touching repositories', () {
    final container = ProviderContainer(
      overrides: [
        firebaseConfigErrorProvider.overrideWithValue('Missing config'),
      ],
    );
    addTearDown(container.dispose);

    final state = container.read(authGateProvider);
    expect(state, isA<AuthGateConfigError>());
    expect((state as AuthGateConfigError).message, 'Missing config');
  });

  test('transitions to signedOut when auth stream emits null', () async {
    final authRepo = FakeAuthRepository();
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(const MembershipDenied());

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        membershipRepositoryProvider.overrideWithValue(membershipRepo),
      ],
    );
    addTearDown(container.dispose);

    container.read(authGateProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authGateProvider), isA<AuthGateSignedOut>());
    expect(membershipRepo.checkedUids, isEmpty);
  });

  test(
    'keeps user on sign-in calmly when Google chooser is cancelled',
    () async {
      final authRepo = FakeAuthRepository(signInHandler: () async => null);
      addTearDown(authRepo.dispose);
      final membershipRepo = FakeMembershipRepository(const MembershipDenied());

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          membershipRepositoryProvider.overrideWithValue(membershipRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authGateProvider.notifier).signInWithGoogle();
      final state = container.read(authGateProvider);
      expect(state, isA<AuthGateSignedOut>());
      expect((state as AuthGateSignedOut).errorMessage, isNull);
    },
  );

  test('surfaces non-member gate then allows entry after recheck', () async {
    final authRepo = FakeAuthRepository(initialUser: sampleUser);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(const MembershipDenied());

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        membershipRepositoryProvider.overrideWithValue(membershipRepo),
      ],
    );
    addTearDown(container.dispose);

    container.read(authGateProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authGateProvider), isA<AuthGateNotMember>());
    expect(membershipRepo.checkedUids, contains('uid-alice-123'));

    // Simulate owner adding members/uid-alice-123 in Firebase Console.
    membershipRepo.nextResult = const MembershipAllowed(fromCache: false);
    await container.read(authGateProvider.notifier).recheckMembership();

    final state = container.read(authGateProvider);
    expect(state, isA<AuthGateMember>());
    expect((state as AuthGateMember).user, sampleUser);
  });

  test(
    'offline membership failure does not mislabel user as non-member',
    () async {
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);
      final membershipRepo = FakeMembershipRepository(
        const MembershipCheckError(MembershipFailure.offline),
      );

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          membershipRepositoryProvider.overrideWithValue(membershipRepo),
        ],
      );
      addTearDown(container.dispose);

      container.read(authGateProvider);
      await Future<void>.delayed(Duration.zero);

      final state = container.read(authGateProvider);
      expect(state, isA<AuthGateMemberError>());
      expect((state as AuthGateMemberError).failure, MembershipFailure.offline);
    },
  );

  test('signOut clears member session and calls repository', () async {
    final authRepo = FakeAuthRepository(initialUser: sampleUser);
    addTearDown(authRepo.dispose);
    final membershipRepo = FakeMembershipRepository(
      const MembershipAllowed(fromCache: false),
    );

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        membershipRepositoryProvider.overrideWithValue(membershipRepo),
      ],
    );
    addTearDown(container.dispose);

    container.read(authGateProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(authGateProvider), isA<AuthGateMember>());

    await container.read(authGateProvider.notifier).signOut();
    expect(authRepo.signOutCalls, 1);
    expect(container.read(authGateProvider), isA<AuthGateSignedOut>());
  });
}
