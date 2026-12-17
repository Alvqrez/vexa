import '../../../core/money/decimal.dart';

/// Decimal separator convention of a column.
enum DecimalStyle {
  /// 1,234.56 (México, EE. UU.)
  dot,

  /// 1.234,56 (Argentina, Brasil, Europa)
  comma,
}

/// Day/month order of a date column.
enum DateOrder { dmy, mdy, ymd }

final _maxUnits = BigInt.from(9000000000000000);

final _amountJunk = RegExp(
  r'[\s$€£¥]|MXN|USD|ARS|BRL|COP|CLP|EUR',
  caseSensitive: false,
);

/// Guesses the decimal style of an amount column from its values.
/// Ambiguous columns (e.g. only "1,234") default to [DecimalStyle.dot].
DecimalStyle detectDecimalStyle(Iterable<String> values) {
  var dot = 0, comma = 0;
  final dotDec = RegExp(r'\d\.\d{1,2}$');
  final commaDec = RegExp(r'\d,\d{1,2}$');
  for (final raw in values) {
    final v = raw
        .replaceAll(_amountJunk, '')
        .replaceAll(RegExp(r'[()\-+]'), '');
    if (v.isEmpty) continue;
    final hasDot = v.contains('.'), hasComma = v.contains(',');
    if (hasDot && hasComma) {
      v.lastIndexOf(',') > v.lastIndexOf('.') ? comma++ : dot++;
    } else if (commaDec.hasMatch(v)) {
      comma++;
    } else if (dotDec.hasMatch(v)) {
      dot++;
    }
  }
  return comma > dot ? DecimalStyle.comma : DecimalStyle.dot;
}

/// Parses a money cell to integer minor units at [scale] decimals, exactly.
/// Accepts currency symbols/codes, thousands separators, leading/trailing
/// minus, "+", and accounting parentheses "(12.50)". Returns null for empty
/// or non-numeric cells (never 0 — R10). Values with more decimals than
/// [scale] are rejected rather than silently rounded.
int? parseAmountMinor(
  String raw, {
  DecimalStyle style = DecimalStyle.dot,
  int scale = 2,
}) {
  var s = raw.trim().replaceAll(_amountJunk, '');
  if (s.isEmpty || s == '-' || s == '—') return null;
  var negative = false;
  if (s.startsWith('(') && s.endsWith(')')) {
    negative = true;
    s = s.substring(1, s.length - 1);
  }
  if (s.endsWith('-')) {
    negative = !negative;
    s = s.substring(0, s.length - 1);
  }
  if (s.startsWith('-')) {
    negative = !negative;
    s = s.substring(1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }
  if (style == DecimalStyle.comma) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else {
    s = s.replaceAll(',', '');
  }
  if (!RegExp(r'^(\d+\.?\d*|\.\d+)$').hasMatch(s)) return null;
  final BigInt big;
  try {
    big = parseScaledDecimal(s, scale);
  } on FormatException {
    return null; // more decimals than the currency allows
  }
  // Same ceiling as the cash layer (kMaxCashCents): absurd values are
  // invalid input, not something to wrap or clamp.
  if (big > _maxUnits) return null;
  final units = big.toInt();
  return negative ? -units : units;
}

final _isoLike = RegExp(r'^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}');
final _dateParts = RegExp(
  r'^(\d{1,4})[/\-.](\d{1,2})[/\-.](\d{1,4})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?',
);

/// Guesses the date order of a column. ISO-like values → ymd; a first part
/// > 12 → dmy; a second part > 12 → mdy; otherwise dmy (es-MX default).
DateOrder detectDateOrder(Iterable<String> values) {
  var dmy = 0, mdy = 0, ymd = 0;
  for (final raw in values) {
    final m = _dateParts.firstMatch(raw.trim());
    if (m == null) continue;
    final a = m.group(1)!, b = int.parse(m.group(2)!);
    if (a.length == 4) {
      ymd++;
    } else if (int.parse(a) > 12) {
      dmy++;
    } else if (b > 12) {
      mdy++;
    }
  }
  if (ymd >= dmy && ymd >= mdy && ymd > 0) return DateOrder.ymd;
  return mdy > dmy ? DateOrder.mdy : DateOrder.dmy;
}

/// Parses a date cell. ISO 8601 with offset is converted to local time;
/// dates without time are placed at 12:00 local (away from DST/midnight
/// edges, matching the rest of the app). Returns null when invalid
/// (e.g. 31/02/2026), never a guessed date.
DateTime? parseDateCell(String raw, {DateOrder order = DateOrder.dmy}) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  if (_isoLike.hasMatch(s)) {
    final d = DateTime.tryParse(s);
    if (d != null) return d.isUtc ? d.toLocal() : d;
  }
  final m = _dateParts.firstMatch(s);
  if (m == null) return null;
  final p1 = int.parse(m.group(1)!), p2 = int.parse(m.group(2)!);
  final p3 = int.parse(m.group(3)!);
  int y, mo, d;
  if (m.group(1)!.length == 4) {
    y = p1;
    mo = p2;
    d = p3;
  } else {
    y = p3;
    switch (order) {
      case DateOrder.mdy:
        mo = p1;
        d = p2;
      case DateOrder.dmy:
      case DateOrder.ymd:
        d = p1;
        mo = p2;
    }
  }
  if (y < 100) y += 2000;
  if (mo < 1 || mo > 12 || d < 1 || d > 31 || y < 1990 || y > 2100) return null;
  final hasTime = m.group(4) != null;
  final h = hasTime ? int.parse(m.group(4)!) : 12;
  final mi = hasTime ? int.parse(m.group(5)!) : 0;
  final se = m.group(6) == null ? 0 : int.parse(m.group(6)!);
  if (h > 23 || mi > 59 || se > 59) return null;
  final dt = DateTime(y, mo, d, h, mi, se);
  if (dt.month != mo || dt.day != d) return null; // 31/02 → rejected
  return dt;
}

/// Parses a quantity cell to units at [scale]; null if invalid or with more
/// decimals than [scale].
int? parseQuantityUnits(
  String raw,
  int scale, {
  DecimalStyle style = DecimalStyle.dot,
}) {
  final v = parseAmountMinor(raw, style: style, scale: scale);
  return v;
}

/// Max number of decimals present in a numeric column (for inferring the
/// quantity scale of new assets). Capped at [cap].
int maxDecimals(
  Iterable<String> values, {
  DecimalStyle style = DecimalStyle.dot,
  int cap = 8,
}) {
  final sep = style == DecimalStyle.dot ? '.' : ',';
  var best = 0;
  for (final v in values) {
    final t = v.trim();
    final i = t.lastIndexOf(sep);
    if (i < 0) continue;
    final digits = t.substring(i + 1).replaceAll(RegExp(r'0+$'), '');
    if (RegExp(r'^\d*$').hasMatch(digits) && digits.length > best) {
      best = digits.length;
    }
  }
  return best > cap ? cap : best;
}

/// Removes control characters and collapses whitespace; truncates to [max].
String cleanText(String raw, {int max = 140}) {
  final t = raw
      .replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return t.length <= max ? t : '${t.substring(0, max - 1)}…';
}

/// Lower-case, accent-free, single-spaced text for matching.
String normalizeForMatch(String raw) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const to = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final ch in raw.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}
