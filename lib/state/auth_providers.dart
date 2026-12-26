import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/repository/auth_repository.dart';
import 'package:rupee_rise/repository/membership_repository.dart';

/// Optional startup configuration failure set by `main.dart` when Firebase
/// could not be initialized (for example, missing `google-services.json`).
final firebaseConfigErrorProvider = Provider<String?>((ref) => null);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository();
});

final membershipRepositoryProvider = Provider<MembershipRepository>((ref) {
  return FirestoreMembershipRepository();
});

final authGateProvider = NotifierProvider<AuthGateController, AuthGateState>(
  AuthGateController.new,
);

final signInBusyProvider = StateProvider<bool>((ref) => false);

/// Drives the authentication and invite-only member gate state machine.
class AuthGateController extends Notifier<AuthGateState> {
  StreamSubscription<AuthUser?>? _authSub;
  int _checkGeneration = 0;

  @override
  AuthGateState build() {
    final configError = ref.watch(firebaseConfigErrorProvider);
    if (configError != null) {
      return AuthGateConfigError(configError);
    }

    final authRepo = ref.watch(authRepositoryProvider);
    _authSub?.cancel();
    _authSub = authRepo.authStateChanges().listen(
      _onAuthUserChanged,
      onError: (_) {
        state = const AuthGateSignedOut(
          errorMessage: 'Unable to verify your sign-in session.',
        );
      },
    );
    ref.onDispose(() {
      _authSub?.cancel();
    });

    final initialUser = authRepo.currentUser;
    if (initialUser != null) {
      // Check membership immediately after the initial frame state is set.
      unawaited(Future<void>.microtask(() => _verifyMembership(initialUser)));
      return AuthGateCheckingMember(initialUser);
    }

    return const AuthGateLoading();
  }

  void _onAuthUserChanged(AuthUser? user) {
    if (user == null) {
      _checkGeneration++;
      state = const AuthGateSignedOut();
      return;
    }
    unawaited(_verifyMembership(user));
  }

  Future<void> _verifyMembership(AuthUser user) async {
    final generation = ++_checkGeneration;
    state = AuthGateCheckingMember(user);

    final result = await ref
        .read(membershipRepositoryProvider)
        .checkMembership(user.uid);
    if (generation != _checkGeneration) {
      return;
    }

    state = switch (result) {
      MembershipAllowed(:final fromCache) => AuthGateMember(
        user,
        fromCache: fromCache,
      ),
      MembershipDenied() => AuthGateNotMember(user),
      MembershipCheckError(:final failure) => AuthGateMemberError(
        user: user,
        failure: failure,
      ),
    };
  }

  /// Re-checks membership for the currently signed-in user (for example after
  /// the owner adds `members/{uid}` in the Firebase Console).
  Future<void> recheckMembership() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      state = const AuthGateSignedOut();
      return;
    }
    await _verifyMembership(user);
  }

  Future<void> signInWithGoogle() async {
    final busyNotifier = ref.read(signInBusyProvider.notifier);
    if (busyNotifier.state) {
      return;
    }
    busyNotifier.state = true;
    try {
      final user = await ref.read(authRepositoryProvider).signInWithGoogle();
      if (user == null) {
        // User dismissed the Google chooser; stay calmly on Sign in.
        state = const AuthGateSignedOut();
        return;
      }
      await _verifyMembership(user);
    } on AuthException catch (e) {
      state = AuthGateSignedOut(
        errorMessage: switch (e.failure) {
          AuthFailure.cancelled => null,
          AuthFailure.offline =>
            'No internet connection. Connect and try signing in again.',
          AuthFailure.unavailable =>
            'Google sign-in could not be completed. Please try again.',
        },
      );
    } catch (_) {
      state = const AuthGateSignedOut(
        errorMessage:
            'Google sign-in could not be completed. Please try again.',
      );
    } finally {
      busyNotifier.state = false;
    }
  }

  Future<void> signOut() async {
    _checkGeneration++;
    await ref.read(authRepositoryProvider).signOut();
    state = const AuthGateSignedOut();
  }
}
