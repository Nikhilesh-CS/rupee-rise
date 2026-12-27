import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/challenge.dart';

/// Represents a member's `users/{uid}` document in Cloud Firestore.
///
/// The total saved amount is never stored in Firestore; it is always derived
/// from [days]. Bank and payment details never enter this model.
@immutable
class UserProgress {
  const UserProgress({
    required this.uid,
    required this.name,
    required this.visible,
    required this.days,
    this.updatedAt,
    this.fromCache = false,
    this.hasPendingWrites = false,
  });

  final String uid;
  final String name;
  final bool visible;

  /// Sorted, unique day integers in `1..365`.
  final List<int> days;
  final DateTime? updatedAt;
  final bool fromCache;
  final bool hasPendingWrites;

  int get totalSaved => ChallengeMath.totalSaved(days);
  int get remainingAmount => ChallengeMath.remainingAmount(days);
  int get completedCount => days.length;
  double get progressFraction => ChallengeMath.progressFraction(days);
  int get longestStreak => ChallengeMath.longestStreak(days);
  int currentStreak(DateTime now) => ChallengeMath.currentStreak(days, now);

  bool isDayPaid(int day) => days.contains(day);

  /// Sanitizes a display name to satisfy Firestore rules (trimmed, 1–30 chars).
  static String? validateAndNormalizeName(String raw) {
    final normalized = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty ||
        normalized.length > AppConfig.maxDisplayNameLength) {
      return null;
    }
    return normalized;
  }

  /// Safe fallback display name derived from a Google profile name.
  static String fallbackName(String raw) {
    final normalized = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) {
      return 'Member';
    }
    if (normalized.length <= AppConfig.maxDisplayNameLength) {
      return normalized;
    }
    return normalized.substring(0, AppConfig.maxDisplayNameLength).trim();
  }

  /// Parses raw Firestore document fields safely without throwing on bad entries.
  factory UserProgress.fromMap({
    required String uid,
    required Map<String, Object?> data,
    bool fromCache = false,
    bool hasPendingWrites = false,
  }) {
    final rawName = data['name'];
    final name = rawName is String ? fallbackName(rawName) : 'Member';

    final rawVisible = data['visible'];
    final visible = rawVisible is bool ? rawVisible : false;

    final rawDays = data['days'];
    final parsedDays = <int>[];
    if (rawDays is Iterable<Object?>) {
      for (final item in rawDays) {
        if (item is int) {
          parsedDays.add(item);
        }
      }
    }

    final rawUpdated = data['updatedAt'];
    final DateTime? updatedAt = switch (rawUpdated) {
      final Timestamp ts => ts.toDate().toUtc(),
      final DateTime dt => dt.toUtc(),
      _ => null,
    };

    return UserProgress(
      uid: uid,
      name: name,
      visible: visible,
      days: List<int>.unmodifiable(ChallengeMath.normalizeDays(parsedDays)),
      updatedAt: updatedAt,
      fromCache: fromCache,
      hasPendingWrites: hasPendingWrites,
    );
  }

  /// Returns a JSON-encodable map for the user's Profile data export.
  /// Intentionally excludes emails and any bank or payment details.
  Map<String, Object?> toExportJson() {
    return {
      'app': AppConfig.appName,
      'challengeYear': 2027,
      'name': name,
      'visible': visible,
      'days': days,
      'completedCount': completedCount,
      'totalSavedInr': totalSaved,
      'remainingInr': remainingAmount,
      'updatedAt': updatedAt?.toIso8601String(),
      'note':
          'RupeeRise stores only your display name, sharing switch, and ticked days online. '
          'RupeeRise never asks for or stores bank or payment details.',
    };
  }

  UserProgress copyWith({
    String? name,
    bool? visible,
    List<int>? days,
    DateTime? updatedAt,
    bool? fromCache,
    bool? hasPendingWrites,
  }) {
    return UserProgress(
      uid: uid,
      name: name ?? this.name,
      visible: visible ?? this.visible,
      days: days != null
          ? List<int>.unmodifiable(ChallengeMath.normalizeDays(days))
          : this.days,
      updatedAt: updatedAt ?? this.updatedAt,
      fromCache: fromCache ?? this.fromCache,
      hasPendingWrites: hasPendingWrites ?? this.hasPendingWrites,
    );
  }
}
