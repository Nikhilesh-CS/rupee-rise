/// Formats whole rupee amounts using the Indian numbering system
/// (for example: `0` -> `0`, `253` -> `253`, `66795` -> `66,795`,
/// `100000` -> `1,00,000`).
String formatIndianNumber(int value) {
  final isNegative = value < 0;
  final digits = value.abs().toString();
  if (digits.length <= 3) {
    return isNegative ? '-$digits' : digits;
  }

  final lastThree = digits.substring(digits.length - 3);
  var remaining = digits.substring(0, digits.length - 3);
  final groups = <String>[];

  while (remaining.length > 2) {
    groups.insert(0, remaining.substring(remaining.length - 2));
    remaining = remaining.substring(0, remaining.length - 2);
  }
  if (remaining.isNotEmpty) {
    groups.insert(0, remaining);
  }

  final formatted = '${groups.join(',')},$lastThree';
  return isNegative ? '-$formatted' : formatted;
}

String formatRupees(int value) => 'Rs ${formatIndianNumber(value)}';
