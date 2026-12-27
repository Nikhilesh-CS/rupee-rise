import 'package:flutter/foundation.dart';

/// Minimal authenticated identity used by RupeeRise.
///
/// Only non-sensitive profile basics needed for the display name and document
/// ownership are carried here; email addresses are never written to Firestore.
@immutable
class AuthUser {
  const AuthUser({required this.uid, required this.displayName});

  final String uid;
  final String displayName;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AuthUser &&
            other.uid == uid &&
            other.displayName == displayName;
  }

  @override
  int get hashCode => Object.hash(uid, displayName);
}

enum AuthFailure { cancelled, offline, unavailable }

class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;
}

/// Top-level authentication state machine (open Google Sign-In).
sealed class AuthGateState {
  const AuthGateState();
}

final class AuthGateLoading extends AuthGateState {
  const AuthGateLoading();
}

final class AuthGateConfigError extends AuthGateState {
  const AuthGateConfigError(this.message);

  final String message;
}

final class AuthGateSignedOut extends AuthGateState {
  const AuthGateSignedOut({this.errorMessage});

  final String? errorMessage;
}

final class AuthGateMember extends AuthGateState {
  const AuthGateMember(this.user, {this.fromCache = false});

  final AuthUser user;
  final bool fromCache;
}
