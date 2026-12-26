import 'package:rupee_rise/model/challenge.dart';

/// Strict validation and deep-link construction for `upi://pay` intents.
///
/// Security rules:
/// - Validate the UPI ID format before building any URI.
/// - URL-encode every query parameter explicitly.
/// - Never log UPI IDs, amounts, or built URIs.
abstract final class UpiLink {
  /// Standard NPCI VPA format: `handle@psp`, e.g. `9876543210@jio` or `name.1@okhdfcbank`.
  static final RegExp _upiIdPattern = RegExp(
    r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,64}$',
  );

  static String normalizeUpiId(String raw) => raw.trim().toLowerCase();

  static bool isValidUpiId(String raw) {
    final normalized = normalizeUpiId(raw);
    if (normalized.isEmpty || normalized.length > 321) {
      return false;
    }
    if (normalized.contains('..') ||
        normalized.startsWith('.') ||
        normalized.endsWith('.')) {
      return false;
    }
    return _upiIdPattern.hasMatch(normalized);
  }

  /// Builds a fully URL-encoded `upi://pay` URI for day [day] (`1..365`).
  ///
  /// Throws [ArgumentError] if [upiId] or [day] is invalid.
  static Uri buildPayUri({
    required String upiId,
    required String accountName,
    required int day,
  }) {
    final normalizedId = normalizeUpiId(upiId);
    if (!isValidUpiId(normalizedId)) {
      throw ArgumentError.value('invalid', 'upiId', 'Invalid UPI ID format.');
    }
    if (!ChallengeMath.isValidDay(day)) {
      throw ArgumentError.value(day, 'day', 'Day must be between 1 and 365.');
    }

    final cleanName = accountName.replaceAll(RegExp(r'\s+'), ' ').trim();
    final safeName = cleanName.isEmpty ? 'RupeeRise Savings' : cleanName;
    final amount = '$day.00';
    final note = 'RupeeRise day $day';

    final params = <String, String>{
      'pa': normalizedId,
      'pn': safeName,
      'am': amount,
      'cu': 'INR',
      'tn': note,
    };

    final query = params.entries
        .map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(entry.value)}',
        )
        .join('&');

    return Uri.parse('upi://pay?$query');
  }

  static String formatAmountWithDecimals(int day) => '$day.00';
}
