import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/investments/presentation/utils/decimal_input.dart';

void main() {
  test('plain and symbol-decorated input', () {
    expect(normalizeDecimalInput('1234.56'), '1234.56');
    expect(normalizeDecimalInput(r' $ 1 234.5 '), '1234.5');
    expect(normalizeDecimalInput('MXN 10'), '10');
    expect(normalizeDecimalInput('0.00012 BTC', isQuantity: true), '0.00012');
  });

  test('both separators: the last one is the decimal', () {
    expect(normalizeDecimalInput('1,234.56'), '1234.56');
    expect(normalizeDecimalInput('1.234,56'), '1234.56');
    expect(normalizeDecimalInput('1.234.567,8'), '1234567.8');
  });

  test('a single comma: decimal for money with 1–2 digits, else thousands',
      () {
    expect(normalizeDecimalInput('12,5'), '12.5');
    expect(normalizeDecimalInput('12,50'), '12.50');
    expect(normalizeDecimalInput('1,234'), '1234');
  });

  test('a single comma is always decimal for quantities', () {
    expect(normalizeDecimalInput('0,0005', isQuantity: true), '0.0005');
    expect(normalizeDecimalInput('1,234', isQuantity: true), '1.234');
  });

  test('repeated separators are thousands', () {
    expect(normalizeDecimalInput('1,234,567'), '1234567');
    expect(normalizeDecimalInput('1.234.567'), '1234567');
  });

  test('rejects non-numbers', () {
    for (final bad in ['', '   ', 'abc', '1.2.3,4,5', '--1', '1e5', '.', '12a']) {
      expect(normalizeDecimalInput(bad), isNull, reason: bad);
    }
  });

  test('keeps a sign so the caller can reject negatives explicitly', () {
    expect(normalizeDecimalInput('-5'), '-5');
  });
}
