import 'dart:async';

import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/repository/auth_repository.dart';
import 'package:rupee_rise/repository/membership_repository.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.initialUser, this.signInHandler});

  final _controller = StreamController<AuthUser?>.broadcast();
  final Future<AuthUser?> Function()? signInHandler;
  AuthUser? initialUser;
  int signOutCalls = 0;

  void emit(AuthUser? user) {
    initialUser = user;
    _controller.add(user);
  }

  @override
  AuthUser? get currentUser => initialUser;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield initialUser;
    yield* _controller.stream;
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    final handler = signInHandler;
    if (handler != null) {
      final result = await handler();
      if (result != null) {
        emit(result);
      }
      return result;
    }
    return null;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }

  Future<void> dispose() => _controller.close();
}

class FakeMembershipRepository implements MembershipRepository {
  FakeMembershipRepository(this.nextResult);

  MembershipCheckResult nextResult;
  final List<String> checkedUids = [];

  @override
  Future<MembershipCheckResult> checkMembership(String uid) async {
    checkedUids.add(uid);
    return nextResult;
  }
}
