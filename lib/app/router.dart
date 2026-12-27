import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/ui/auth/auth_error_screen.dart';
import 'package:rupee_rise/ui/auth/auth_loading_screen.dart';
import 'package:rupee_rise/ui/auth/sign_in_screen.dart';
import 'package:rupee_rise/ui/common/app_shell.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier();
  ref.listen<AuthGateState>(authGateProvider, (_, _) => refresh.notify());

  final router = GoRouter(
    initialLocation: '/loading',
    refreshListenable: refresh,
    redirect: (context, state) {
      final gate = ref.read(authGateProvider);
      final location = state.matchedLocation;

      final target = switch (gate) {
        AuthGateLoading() => '/loading',
        AuthGateSignedOut() => '/sign-in',
        AuthGateConfigError() => '/auth-error',
        AuthGateMember() => null,
      };

      if (target != null) {
        return location == target ? null : target;
      }

      const authRoutes = {'/loading', '/sign-in', '/auth-error'};
      if (authRoutes.contains(location)) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/loading',
        name: 'loading',
        builder: (context, state) => const AuthLoadingScreen(),
      ),
      GoRoute(
        path: '/sign-in',
        name: 'sign-in',
        builder: (context, state) {
          final gate = ref.watch(authGateProvider);
          final error = gate is AuthGateSignedOut ? gate.errorMessage : null;
          return SignInScreen(errorMessage: error);
        },
      ),
      GoRoute(
        path: '/auth-error',
        name: 'auth-error',
        builder: (context, state) {
          final gate = ref.watch(authGateProvider);
          return switch (gate) {
            AuthGateConfigError(:final message) => AuthErrorScreen(
              title: 'Build setup incomplete',
              message: message,
              showSignOut: false,
            ),
            _ => const AuthLoadingScreen(),
          };
        },
      ),
      GoRoute(
        path: '/',
        name: 'home',
        builder: (context, state) => const AppShell(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});
