import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rupee_rise/model/auth_state.dart';

/// Checks whether the signed-in user belongs to the invite-only `members` set.
///
/// Firestore rules deny all client reads on `members/{uid}`, so membership is
/// inferred by reading `users/{uid}`:
/// - Read succeeds (even when `exists == false`) -> user is a member.
/// - `permission-denied` -> user is not listed in `members/{uid}`.
/// - `unavailable` / network failure -> offline retry state (never mislabels an
///   offline member as unauthorized).
abstract interface class MembershipRepository {
  Future<MembershipCheckResult> checkMembership(String uid);
}

class FirestoreMembershipRepository implements MembershipRepository {
  FirestoreMembershipRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<MembershipCheckResult> checkMembership(String uid) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.serverAndCache));
      return MembershipAllowed(fromCache: snapshot.metadata.isFromCache);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return const MembershipDenied();
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return const MembershipCheckError(MembershipFailure.offline);
      }
      return const MembershipCheckError(MembershipFailure.unavailable);
    } catch (_) {
      return const MembershipCheckError(MembershipFailure.unavailable);
    }
  }
}
