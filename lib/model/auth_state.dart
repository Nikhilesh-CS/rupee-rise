import 'package:flutter/foundation.dart';

/// Minimal authenticated identity used by RupeeRise.
///
/// Only non-sensitive profile basics needed for the member gate and display
/// name are carried here; email addresses are never written to Firestore.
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

enum MembershipFailure { offline, unavailable }

enum AuthFailure { cancelled, offline, unavailable }

class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;
}

sealed class MembershipCheckResult {
  const MembershipCheckResult();
}

final class MembershipAllowed extends MembershipCheckResult {
  const MembershipAllowed({required this.fromCache});

  final bool fromCache;
}

final class MembershipDenied extends MembershipCheckResult {
  const MembershipDenied();
}

final class MembershipCheckError extends MembershipCheckResult {
  const MembershipCheckError(this.failure);

  final MembershipFailure failure;
}

/// Top-level authentication and invite-only member gate state.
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

final class AuthGateCheckingMember extends AuthGateState {
  const AuthGateCheckingMember(this.user);

  final AuthUser user;
}

final class AuthGateNotMember extends AuthGateState {
  const AuthGateNotMember(this.user);

  final AuthUser user;
}

final class AuthGateMember extends AuthGateState {
  const AuthGateMember(this.user, {this.fromCache = false});

  final AuthUser user;
  final bool fromCache;
}

final class AuthGateMemberError extends AuthGateState {
  const AuthGateMemberError({required this.user, required this.failure});

  final AuthUser user;
  final MembershipFailure failure;
}
