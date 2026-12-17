/// Normalises a user-typed number to a plain "1234.56" string for exact
/// parsing (see `Money.parse` / `Quantity.parse`). Returns null if the input
/// is not a number.
///
/// Rules (es-MX users type both conventions):
/// * Currency symbols and spaces are ignored.
/// * Both ',' and '.' present → the LAST one is the decimal separator.
/// * Only ',' present, once:
///     - money: decimal if followed by 1–2 digits ("12,5" → 12.5),
///       thousands otherwise ("1,234" → 1234);
///     - quantity: always decimal ("0,0005" → 0.0005).
/// * Several ',' and no '.' → thousands separators.
/// * Several '.' and no ',' → thousands separators ("1.234.567").
String? normalizeDecimalInput(String raw, {bool isQuantity = false}) {
  var s = raw.trim().replaceAll(
    RegExp(r'[\s$€£¥]|MXN|USD|BTC', caseSensitive: false),
    '',
  );
  if (s.isEmpty) return null;
  final commas = ','.allMatches(s).length;
  final dots = '.'.allMatches(s).length;

  if (commas > 0 && dots > 0) {
    final decimalIsComma = s.lastIndexOf(',') > s.lastIndexOf('.');
    s = decimalIsComma
        ? s.replaceAll('.', '').replaceAll(',', '.')
        : s.replaceAll(',', '');
  } else if (commas == 1) {
    final after = s.length - s.indexOf(',') - 1;
    final decimal = isQuantity || (after >= 1 && after <= 2);
    s = decimal ? s.replaceAll(',', '.') : s.replaceAll(',', '');
  } else if (commas > 1) {
    s = s.replaceAll(',', '');
  } else if (dots > 1) {
    s = s.replaceAll('.', '');
  }

  return RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)$').hasMatch(s) ? s : null;
}
