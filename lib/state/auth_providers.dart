import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/repository/auth_repository.dart';

/// Optional startup configuration failure set by `main.dart` when Firebase
/// could not be initialized (for example, missing `google-services.json`).
final firebaseConfigErrorProvider = Provider<String?>((ref) => null);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository();
});

final authGateProvider = NotifierProvider<AuthGateController, AuthGateState>(
  AuthGateController.new,
);

final signInBusyProvider = StateProvider<bool>((ref) => false);

/// Drives open Google Sign-In: any signed-in user enters their own private
/// tracker immediately with sharing OFF by default.
class AuthGateController extends Notifier<AuthGateState> {
  StreamSubscription<AuthUser?>? _authSub;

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
      return AuthGateMember(initialUser);
    }

    return const AuthGateLoading();
  }

  void _onAuthUserChanged(AuthUser? user) {
    if (user == null) {
      state = const AuthGateSignedOut();
      return;
    }
    state = AuthGateMember(user);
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
      state = AuthGateMember(user);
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
    await ref.read(authRepositoryProvider).signOut();
    state = const AuthGateSignedOut();
  }
}
