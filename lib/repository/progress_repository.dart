import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/model/user_progress.dart';

class ProgressValidationException implements Exception {
  const ProgressValidationException(this.message);

  final String message;
}

/// Repository for `users/{uid}` tracker documents.
///
/// Offline ticks use `FieldValue.arrayUnion` / `FieldValue.arrayRemove` so
/// concurrent offline edits merge safely without overwriting other days.
/// Client deletes are intentionally not supported (denied by Firestore rules).
abstract interface class ProgressRepository {
  Stream<UserProgress?> watchMyProgress(String uid);
  Future<void> ensureProfileExists({required String uid, required String name});
  Future<void> addDay({required String uid, required int day});
  Future<void> removeDay({required String uid, required int day});
  Future<void> updateName({required String uid, required String name});
  Future<void> updateVisibility({required String uid, required bool visible});
  Future<void> clearMyData({required String uid});
  Stream<List<UserProgress>> watchVisibleMembers();
}

class FirestoreProgressRepository implements ProgressRepository {
  FirestoreProgressRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  @override
  Stream<UserProgress?> watchMyProgress(String uid) {
    return _userDoc(uid).snapshots(includeMetadataChanges: true).map((
      snapshot,
    ) {
      if (!snapshot.exists) {
        return null;
      }
      final data = snapshot.data();
      if (data == null) {
        return null;
      }
      return UserProgress.fromMap(
        uid: snapshot.id,
        data: data.cast<String, Object?>(),
        fromCache: snapshot.metadata.isFromCache,
        hasPendingWrites: snapshot.metadata.hasPendingWrites,
      );
    });
  }

  @override
  Future<void> ensureProfileExists({
    required String uid,
    required String name,
  }) async {
    final docRef = _userDoc(uid);
    final existing = await docRef.get(
      const GetOptions(source: Source.serverAndCache),
    );
    if (existing.exists) {
      return;
    }
    // Never initialize with an empty days list solely from a cache miss;
    // confirm against the server so existing cloud progress cannot be wiped.
    if (existing.metadata.isFromCache) {
      final serverExisting = await docRef.get(
        const GetOptions(source: Source.server),
      );
      if (serverExisting.exists) {
        return;
      }
    }

    final safeName = UserProgress.fallbackName(name);
    final payload = <String, Object?>{
      'name': safeName,
      'visible': false,
      'days': const <int>[],
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      // Atomically create the user's tracker and increment the public counter
      // by +1. Firestore rules permit this update only on initial creation.
      final batch = _firestore.batch();
      batch.set(docRef, payload);
      batch.update(_firestore.collection('stats').doc('public'), {
        'memberCount': FieldValue.increment(1),
      });
      await batch.commit();
    } catch (_) {
      // Re-verify on the server before falling back to a standalone create,
      // so a transient batch failure never overwrites an existing document.
      final serverCheck = await docRef.get(
        const GetOptions(source: Source.server),
      );
      if (!serverCheck.exists) {
        await docRef.set(payload);
      }
    }
  }

  @override
  Future<void> addDay({required String uid, required int day}) async {
    if (!ChallengeMath.isValidDay(day)) {
      throw const ProgressValidationException('Day must be between 1 and 365.');
    }
    await _userDoc(uid).update({
      'days': FieldValue.arrayUnion([day]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> removeDay({required String uid, required int day}) async {
    if (!ChallengeMath.isValidDay(day)) {
      throw const ProgressValidationException('Day must be between 1 and 365.');
    }
    await _userDoc(uid).update({
      'days': FieldValue.arrayRemove([day]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updateName({required String uid, required String name}) async {
    final validName = UserProgress.validateAndNormalizeName(name);
    if (validName == null) {
      throw const ProgressValidationException(
        'Name must be between 1 and 30 characters.',
      );
    }
    await _userDoc(
      uid,
    ).update({'name': validName, 'updatedAt': FieldValue.serverTimestamp()});
  }

  @override
  Future<void> updateVisibility({
    required String uid,
    required bool visible,
  }) async {
    await _userDoc(
      uid,
    ).update({'visible': visible, 'updatedAt': FieldValue.serverTimestamp()});
  }

  @override
  Future<void> clearMyData({required String uid}) async {
    // Firestore rules deny client deletes; clearing resets all progress fields
    // and hides the profile. Full doc removal is owner-only in Firebase Console.
    await _userDoc(uid).update({
      'days': const <int>[],
      'visible': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<List<UserProgress>> watchVisibleMembers() {
    return _firestore
        .collection('users')
        .where('visible', isEqualTo: true)
        .snapshots(includeMetadataChanges: true)
        .map((querySnap) {
          final members = querySnap.docs
              .map(
                (doc) => UserProgress.fromMap(
                  uid: doc.id,
                  data: doc.data().cast<String, Object?>(),
                  fromCache: doc.metadata.isFromCache,
                  hasPendingWrites: doc.metadata.hasPendingWrites,
                ),
              )
              .toList();
          members.sort((a, b) {
            final byTotal = b.totalSaved.compareTo(a.totalSaved);
            if (byTotal != 0) {
              return byTotal;
            }
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
          return members;
        });
  }
}
