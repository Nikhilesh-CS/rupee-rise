import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/progress_repository.dart';
import 'package:rupee_rise/state/auth_providers.dart';

final progressRepositoryProvider = Provider<ProgressRepository>((ref) {
  return FirestoreProgressRepository();
});

/// Watches the signed-in member's own `users/{uid}` tracker document.
final myProgressProvider = StreamProvider<UserProgress?>((ref) {
  final gate = ref.watch(authGateProvider);
  if (gate is! AuthGateMember) {
    return Stream<UserProgress?>.value(null);
  }
  return ref.watch(progressRepositoryProvider).watchMyProgress(gate.user.uid);
});

/// Watches all members who turned "Show my progress" ON (`visible == true`).
final visibleMembersProvider = StreamProvider<List<UserProgress>>((ref) {
  final gate = ref.watch(authGateProvider);
  if (gate is! AuthGateMember) {
    return Stream<List<UserProgress>>.value(const <UserProgress>[]);
  }
  return ref.watch(progressRepositoryProvider).watchVisibleMembers();
});
