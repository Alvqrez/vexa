/// Exact decimal helpers shared by the cash ledger and the investment domain.
/// Pure Dart, no Flutter imports. Tested in test/core/money_decimal_test.dart
/// and test/investments/money_test.dart.
library;

/// Integer division of [numerator] by [denominator] rounding half to even
/// (banker's rounding) — unbiased over many operations.
BigInt divRoundHalfEven(BigInt numerator, BigInt denominator) {
  if (denominator == BigInt.zero) {
    throw ArgumentError('Division by zero');
  }
  var n = numerator;
  var d = denominator;
  if (d.isNegative) {
    n = -n;
    d = -d;
  }
  final q = n ~/ d; // truncates toward zero
  final r = n.remainder(d); // same sign as n
  final twiceR = r.abs() * BigInt.two;
  if (twiceR < d) return q;
  final step = n.isNegative ? -BigInt.one : BigInt.one;
  if (twiceR > d) return q + step;
  // Exactly half: round to even.
  return q.isEven ? q : q + step;
}

BigInt pow10(int e) => BigInt.from(10).pow(e);

/// Parses a plain decimal string ("1234.5", "-0.00012") into an integer scaled
/// by 10^[scale]. Rejects more fractional digits than [scale] unless
/// [roundExcess] is true (then rounds half-even).
BigInt parseScaledDecimal(String input, int scale, {bool roundExcess = false}) {
  final s = input.trim().replaceAll(',', '');
  final match = RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?$').firstMatch(s);
  if (s.isEmpty ||
      match == null ||
      (match[2]!.isEmpty && (match[3] ?? '').isEmpty)) {
    throw FormatException('Not a decimal number', input);
  }
  final negative = match[1] == '-';
  final intDigits = match[2]!.isEmpty ? '0' : match[2]!;
  var frac = match[3] ?? '';
  BigInt value;
  if (frac.length <= scale) {
    frac = frac.padRight(scale, '0');
    value = BigInt.parse(intDigits + frac);
  } else {
    if (!roundExcess) {
      throw FormatException('More than $scale decimal places', input);
    }
    final full = BigInt.parse(intDigits + frac);
    value = divRoundHalfEven(full, pow10(frac.length - scale));
  }
  return negative ? -value : value;
}

/// Shortest decimal string for a finite double without exponent notation.
String doubleToPlainString(double v) {
  final s = v.toString();
  if (!s.contains('e') && !s.contains('E')) return s;
  // Expand exponent form (e.g. 1e-7, 1.5e+21).
  final parts = s.toLowerCase().split('e');
  final exp = int.parse(parts[1]);
  var mantissa = parts[0];
  final negative = mantissa.startsWith('-');
  if (negative) mantissa = mantissa.substring(1);
  final dot = mantissa.indexOf('.');
  final digits = mantissa.replaceAll('.', '');
  final pointPos = (dot == -1 ? mantissa.length : dot) + exp;
  String out;
  if (pointPos <= 0) {
    out = '0.${'0' * (-pointPos)}$digits';
  } else if (pointPos >= digits.length) {
    out = digits + '0' * (pointPos - digits.length);
  } else {
    out = '${digits.substring(0, pointPos)}.${digits.substring(pointPos)}';
  }
  return negative ? '-$out' : out;
}
