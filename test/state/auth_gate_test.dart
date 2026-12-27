import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/state/auth_providers.dart';

import '../support/fake_auth.dart';

void main() {
  const sampleUser = AuthUser(uid: 'uid-alice-123', displayName: 'Alice');

  test('reports config error without touching auth repository', () {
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

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
    );
    addTearDown(container.dispose);

    container.read(authGateProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authGateProvider), isA<AuthGateSignedOut>());
  });

  test(
    'keeps user on sign-in calmly when Google chooser is cancelled',
    () async {
      final authRepo = FakeAuthRepository(signInHandler: () async => null);
      addTearDown(authRepo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
      );
      addTearDown(container.dispose);

      await container.read(authGateProvider.notifier).signInWithGoogle();
      final state = container.read(authGateProvider);
      expect(state, isA<AuthGateSignedOut>());
      expect((state as AuthGateSignedOut).errorMessage, isNull);
    },
  );

  test('admits any signed-in Google user immediately', () async {
    final authRepo = FakeAuthRepository(initialUser: sampleUser);
    addTearDown(authRepo.dispose);

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
    );
    addTearDown(container.dispose);

    final state = container.read(authGateProvider);
    expect(state, isA<AuthGateMember>());
    expect((state as AuthGateMember).user, sampleUser);
  });

  test('signOut clears session and calls repository', () async {
    final authRepo = FakeAuthRepository(initialUser: sampleUser);
    addTearDown(authRepo.dispose);

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
    );
    addTearDown(container.dispose);

    expect(container.read(authGateProvider), isA<AuthGateMember>());

    await container.read(authGateProvider.notifier).signOut();
    expect(authRepo.signOutCalls, 1);
    expect(container.read(authGateProvider), isA<AuthGateSignedOut>());
  });
}
