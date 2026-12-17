import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/import/domain/csv_parser.dart';
import 'package:vexa_finance/features/import/domain/import_engine.dart';
import 'package:vexa_finance/features/import/domain/import_formats.dart';
import 'package:vexa_finance/features/import/domain/import_models.dart';
import 'package:vexa_finance/features/import/domain/value_parsers.dart';

/// Synthetic file with the column names documented by Mercado Pago for the
/// released-money report (values invented; this is NOT a real statement).
const mpReleased = '''DATE,SOURCE_ID,EXTERNAL_REFERENCE,RECORD_TYPE,DESCRIPTION,NET_CREDIT_AMOUNT,NET_DEBIT_AMOUNT,GROSS_AMOUNT
2026-03-01T00:00:00.000-06:00,,,initial_available_balance,,1000.00,0.00,
2026-03-02T10:15:00.000-06:00,111,ORD-1,release,payment,348.50,0.00,360.00
2026-03-03T09:00:00.000-06:00,112,ORD-2,release,payment,0.29,0.00,0.30
2026-03-04T12:00:00.000-06:00,111,ORD-1,release,refund,0.00,100.10,
2026-03-05T18:30:00.000-06:00,113,,release,payout,0.00,500.00,
2026-03-06T08:00:00.000-06:00,114,,release,reserve_for_dispute,0.00,50.00,
2026-03-07T08:00:00.000-06:00,115,,release,something_new,12.00,0.00,
2026-03-07T23:59:59.000-06:00,,,total,,1360.79,650.10,
''';

const bankSemicolon = '''Estado de cuenta;Cuenta 1234
Fecha;Concepto;Cargo;Abono;Saldo
01/03/2026;"Supermercado ""La Esquina""";1.234,56;;8.765,44
02/03/2026;Nómina;;15.000,00;23.765,44
03/03/2026;Transferencia SPEI enviada;2.000,00;;21.765,44
31/02/2026;Fecha imposible;10,00;;21.755,44
04/03/2026;Café;45,5;;21.709,94
''';

const brokerage = '''Fecha,Tipo,Emisora,Títulos,Precio,Importe,Comisión,Folio
2026-01-02,Depósito,,,,"50,000.00",,F1
2026-01-03,Compra,AMXB,100,18.00,"1,800.00",15.00,F2
2026-01-04,Compra,VOO *,0.5,9000.00,"4,500.00",10.00,F3
2026-01-10,Venta,AMXB,30,20.00,600.00,6.00,F4
2026-01-15,Dividendo,AMXB,,,25.40,,F5
2026-01-20,Retiro,,,,"1,000.00",,F6
2026-01-20,Retiro,,,,"1,000.00",,F6
2026-01-21,Movimiento raro,,,,10.00,,F7
''';

void main() {
  group('CSV parser (RFC 4180)', () {
    test('quotes, escaped quotes, embedded delimiters and newlines', () {
      const text = 'a,b,c\r\n"x, y","he said ""hi""","line1\nline2"\r\n1,2,3';
      final t = parseCsv(text);
      expect(t.headers, ['a', 'b', 'c']);
      expect(t.rows[0], ['x, y', 'he said "hi"', 'line1\nline2']);
      expect(t.rows[1], ['1', '2', '3']);
      expect(t.lineOf, [2, 4]);
    });

    test('detects ; and tab delimiters', () {
      expect(detectDelimiter('a;b;c\n1;2;3\n4;5;6'), ';');
      expect(detectDelimiter('a\tb\tc\n1\t2\t3'), '\t');
      expect(detectDelimiter(bankSemicolon), ';');
    });

    test('skips a preamble before the header and keeps it', () {
      final t = parseCsv(bankSemicolon);
      expect(t.headers, ['Fecha', 'Concepto', 'Cargo', 'Abono', 'Saldo']);
      expect(t.preamble.single.first, 'Estado de cuenta');
      expect(t.rows.length, 5);
      expect(t.rows[0][1], 'Supermercado "La Esquina"');
    });

    test('ragged rows are padded, duplicated headers disambiguated', () {
      final t = parseCsv('x,x,y\n1,2\n1,2,3,4\n5,6,7');
      expect(t.headers, ['x', 'x (2)', 'y']);
      expect(t.rows[0], ['1', '2', '']);
      expect(t.rows[1], ['1', '2', '3']);
      expect(t.raggedRows, 2);
    });

    test('unterminated quote is a located error', () {
      expect(
          () => parseCsv('a,b\n1,"oops\n2,3', delimiter: ','),
          throwsA(isA<CsvFormatException>()
              .having((e) => e.line, 'line', 2)));
    });

    test('empty or single-column input is rejected', () {
      expect(() => parseCsv(''), throwsA(isA<CsvFormatException>()));
      expect(() => parseCsv('just text\nmore text'),
          throwsA(isA<CsvFormatException>()));
    });

    test('decoding: BOM stripped, Latin-1 fallback, binary rejected', () {
      final bom = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('á,b\n1,2')]);
      expect(decodeCsvBytes(bom), 'á,b\n1,2');
      final latin = Uint8List.fromList(latin1.encode('Nómina,b\n1,2'));
      expect(decodeCsvBytes(latin), 'Nómina,b\n1,2');
      expect(() => decodeCsvBytes(Uint8List.fromList([0x50, 0x4B, 0, 4])),
          throwsA(isA<CsvFormatException>()));
      expect(() => decodeCsvBytes(Uint8List(CsvLimits.maxBytes + 1)),
          throwsA(isA<CsvFormatException>()));
    });

    test('row limit is enforced', () {
      final big = StringBuffer('a,b\n');
      for (var i = 0; i <= CsvLimits.maxRows; i++) {
        big.write('$i,1\n');
      }
      expect(() => parseCsv(big.toString()), throwsA(isA<CsvFormatException>()));
    });
  });

  group('amount parsing is exact (minor units)', () {
    final cases = <(String, DecimalStyle, int?)>[
      ('0.01', DecimalStyle.dot, 1),
      ('0.10', DecimalStyle.dot, 10),
      ('0.29', DecimalStyle.dot, 29),
      ('1,234.56', DecimalStyle.dot, 123456),
      (r'$1,234.56 MXN', DecimalStyle.dot, 123456),
      ('1.234,56', DecimalStyle.comma, 123456),
      ('45,5', DecimalStyle.comma, 4550),
      ('-12.50', DecimalStyle.dot, -1250),
      ('12.50-', DecimalStyle.dot, -1250),
      ('(12.50)', DecimalStyle.dot, -1250),
      ('+7', DecimalStyle.dot, 700),
      ('89,999,999,999,999.99', DecimalStyle.dot, 8999999999999999),
      ('90,000,000,000,000.01', DecimalStyle.dot, null), // above kMaxCashCents
      ('', DecimalStyle.dot, null),
      ('—', DecimalStyle.dot, null),
      ('abc', DecimalStyle.dot, null),
      ('1.2.3', DecimalStyle.dot, null),
      ('0.001', DecimalStyle.dot, null), // more decimals than cents: rejected, not rounded
      ('99999999999999999', DecimalStyle.dot, null), // beyond the cash ceiling
    ];
    for (final (raw, style, expected) in cases) {
      test('"$raw" ($style) → $expected', () {
        expect(parseAmountMinor(raw, style: style), expected);
      });
    }

    test('JPY scale 0 and BTC scale 8', () {
      expect(parseAmountMinor('1,500', scale: 0), 1500);
      expect(parseAmountMinor('0.00012345', scale: 8), 12345);
    });

    test('detectDecimalStyle', () {
      expect(detectDecimalStyle(['1.234,56', '45,5', '10,00']), DecimalStyle.comma);
      expect(detectDecimalStyle(['1,234.56', '45.50']), DecimalStyle.dot);
      expect(detectDecimalStyle(['1,234']), DecimalStyle.dot);
    });
  });

  group('date parsing', () {
    test('formats and orders', () {
      expect(parseDateCell('15/03/2026'), DateTime(2026, 3, 15, 12));
      expect(parseDateCell('03/15/2026', order: DateOrder.mdy), DateTime(2026, 3, 15, 12));
      expect(parseDateCell('2026-03-15'), DateTime(2026, 3, 15, 12));
      expect(parseDateCell('15-03-26'), DateTime(2026, 3, 15, 12));
      expect(parseDateCell('15/03/2026 08:30'), DateTime(2026, 3, 15, 8, 30));
      final iso = parseDateCell('2026-03-02T10:15:00.000-06:00')!;
      expect(iso.toUtc(), DateTime.utc(2026, 3, 2, 16, 15));
    });

    test('impossible dates are rejected, not shifted', () {
      expect(parseDateCell('31/02/2026'), isNull);
      expect(parseDateCell('00/01/2026'), isNull);
      expect(parseDateCell('12/13/2026', order: DateOrder.dmy), isNull);
      expect(parseDateCell('ayer'), isNull);
      expect(parseDateCell('15/03/1890'), isNull);
    });

    test('detectDateOrder', () {
      expect(detectDateOrder(['01/02/2026', '25/02/2026']), DateOrder.dmy);
      expect(detectDateOrder(['02/25/2026']), DateOrder.mdy);
      expect(detectDateOrder(['2026-02-25']), DateOrder.ymd);
      expect(detectDateOrder(['01/02/2026']), DateOrder.dmy);
    });
  });

  group('classification', () {
    test('explicit types', () {
      expect(classifyKind('Compra', '', 100).kind, ImportKind.purchase);
      expect(classifyKind('Dividendo', '', 100).kind, ImportKind.dividend);
      expect(classifyKind('Comisión', '', -5).kind, ImportKind.fee);
      expect(classifyKind('Depósito', '', 10).kind, ImportKind.deposit);
      expect(classifyKind('Retiro', '', 10).kind, ImportKind.withdrawal);
      expect(classifyKind('Rendimiento', '', 10).kind, ImportKind.yieldReturn);
      expect(classifyKind('Interés', '', 10).kind, ImportKind.interest);
      expect(classifyKind('Ajuste', '', 10).kind, ImportKind.adjustment);
      expect(classifyKind('Devolución', '', 10).kind, ImportKind.refund);
      expect(classifyKind('Compra', '', 1).guessed, isFalse);
    });

    test('transfers use the sign', () {
      expect(classifyKind(null, 'SPEI', 500).kind, ImportKind.transferIn);
      expect(classifyKind(null, 'Transferencia', -500).kind, ImportKind.transferOut);
    });

    test('fallback by sign is marked as guessed', () {
      final c = classifyKind(null, 'Oxxo', -4500);
      expect(c.kind, ImportKind.expense);
      expect(c.guessed, isTrue);
    });

    test('word boundaries: "precompra" is not a purchase keyword', () {
      expect(classifyKind(null, 'precompra boletos', -10).kind, ImportKind.expense);
    });
  });

  group('Mercado Pago released-money format', () {
    final table = parseCsv(mpReleased);
    const format = MercadoPagoReleaseFormat();

    test('is detected with certainty and its mapping is fixed', () {
      expect(rankFormats(table.headers).first.$1, isA<MercadoPagoReleaseFormat>());
      expect(format.score(table.headers), 1);
      expect(format.mappingEditable, isFalse);
      expect(format.sourceUrl, contains('mercadopago'));
    });

    test('rows are interpreted per documentation', () {
      final p = buildPreview(
          table: table,
          format: format,
          mapping: format.proposeMapping(table),
          target: ImportTargetKind.cash);
      final r = p.records;
      expect(r[0].kind, ImportKind.summary);
      expect(r[0].include, isFalse);
      expect(r[1].kind, ImportKind.income);
      expect(r[1].amountMinor, 34850);
      expect(r[1].description, 'Mercado Pago · Cobro #111');
      expect(r[2].amountMinor, 29);
      expect(r[3].kind, ImportKind.refund);
      expect(r[3].amountMinor, -10010);
      expect(r[3].include, isTrue);
      // A payout is money moved to the user's bank: never an expense.
      expect(r[4].kind, ImportKind.transferOut);
      expect(r[4].include, isFalse);
      // Funds held for a dispute are not spent money.
      expect(r[5].kind, ImportKind.adjustment);
      expect(r[5].include, isFalse);
      // Unknown description: classified by sign, flagged.
      expect(r[6].kind, ImportKind.income);
      expect(r[6].kindGuessed, isTrue);
      expect(r[6].issues.any((i) => i.message.contains('no reconocido')), isTrue);
      expect(r[7].kind, ImportKind.summary);

      // Included: 348.50 + 0.29 + 12.00 − 100.10 = 260.69
      expect(p.includedCount, 4);
      expect(p.inflowMinor, 36079);
      expect(p.outflowMinor, -10010);
      expect(p.netMinor, 26069);
    });

    test('refund of the same order is not a duplicate of the payment', () {
      final p = buildPreview(
          table: table,
          format: format,
          mapping: format.proposeMapping(table),
          target: ImportTargetKind.cash);
      expect(p.records[1].reference, isNot(p.records[3].reference));
      expect(p.duplicateCount, 0);
    });

    test('previously imported references are excluded', () {
      final first = buildPreview(
          table: table,
          format: format,
          mapping: format.proposeMapping(table),
          target: ImportTargetKind.cash);
      final refs = first.included.map((r) => r.reference!).toSet();
      final again = buildPreview(
          table: table,
          format: format,
          mapping: format.proposeMapping(table),
          target: ImportTargetKind.cash,
          context: ImportContext(knownReferences: refs));
      expect(again.includedCount, 0);
      expect(again.records[1].duplicate, DuplicateStatus.previousImport);
      expect(canInclude(again.records[1], ImportTargetKind.cash), isFalse);
    });
  });

  group('generic bank statement (semicolon, comma decimals, cargo/abono)', () {
    final table = parseCsv(bankSemicolon);
    final format = rankFormats(table.headers).first.$1;
    final mapping = format.proposeMapping(table);

    test('mapping proposal', () {
      expect(format, isA<GenericCashFormat>());
      expect(mapping.date, 'Fecha');
      expect(mapping.description, 'Concepto');
      expect(mapping.debit, 'Cargo');
      expect(mapping.credit, 'Abono');
      expect(mapping.amount, isNull);
      expect(mapping.decimalStyle, DecimalStyle.comma);
      expect(mapping.dateOrder, DateOrder.dmy);
    });

    test('records', () {
      final p = buildPreview(
          table: table, format: format, mapping: mapping, target: ImportTargetKind.cash);
      final r = p.records;
      expect(r[0].amountMinor, -123456);
      expect(r[0].kind, ImportKind.expense);
      expect(r[0].description, 'Supermercado "La Esquina"');
      expect(r[1].amountMinor, 1500000);
      expect(r[1].kind, ImportKind.income);
      expect(r[2].kind, ImportKind.transferOut);
      expect(r[2].include, isFalse, reason: 'transfers are not expenses');
      expect(r[3].hasErrors, isTrue, reason: '31/02 is not a date');
      expect(r[3].include, isFalse);
      expect(r[4].amountMinor, -4550);
      expect(r[0].line, 3);
      expect(r[0].raw['Saldo'], '8.765,44', reason: 'original cells kept');
      expect(p.netMinor, 1500000 - 123456 - 4550);
    });

    test('possible duplicates of existing movements are excluded by default',
        () {
      final p = buildPreview(
        table: table,
        format: format,
        mapping: mapping,
        target: ImportTargetKind.cash,
        context: ImportContext(existingFingerprints: {
          movementFingerprint(DateTime(2026, 3, 4), -4550),
        }),
      );
      final cafe = p.records[4];
      expect(cafe.duplicate, DuplicateStatus.possibleExisting);
      expect(cafe.include, isFalse);
      // …but the user may include it.
      expect(canInclude(cafe, ImportTargetKind.cash), isTrue);
      expect(setIncluded(p, 4, true).records[4].include, isTrue);
    });

    test('user can reclassify a transfer as an expense', () {
      final p = buildPreview(
          table: table, format: format, mapping: mapping, target: ImportTargetKind.cash);
      final changed = changeKind(p, 2, ImportKind.expense);
      expect(changed.records[2].include, isTrue);
      expect(changed.records[2].amountMinor, -200000);
      expect(changed.netMinor, p.netMinor - 200000);
    });

    test('single amount column with inverted sign convention', () {
      final t = parseCsv('Fecha,Concepto,Monto\n01/03/2026,Renta,8500.00\n02/03/2026,Pago recibido,-1000');
      final f = rankFormats(t.headers).first.$1;
      final m = f.proposeMapping(t).copyWith(positiveIsInflow: false);
      final p = buildPreview(table: t, format: f, mapping: m, target: ImportTargetKind.cash);
      expect(p.records[0].amountMinor, -850000);
      expect(p.records[1].amountMinor, 100000);
    });
  });

  group('generic brokerage → investment account', () {
    final table = parseCsv(brokerage);
    final format = rankFormats(table.headers).first.$1;
    final mapping = format.proposeMapping(table);

    test('detected and mapped', () {
      expect(format, isA<GenericBrokerageFormat>());
      expect(mapping.symbol, 'Emisora');
      expect(mapping.quantity, 'Títulos');
      expect(mapping.amount, 'Importe');
      expect(mapping.fee, 'Comisión');
      expect(mapping.type, 'Tipo');
      expect(mapping.reference, 'Folio');
      expect(mapping.dateOrder, DateOrder.ymd);
    });

    test('kinds, directions, duplicates', () {
      final p = buildPreview(
          table: table,
          format: format,
          mapping: mapping,
          target: ImportTargetKind.investment);
      final r = p.records;
      expect(r[0].kind, ImportKind.deposit);
      expect(r[0].amountMinor, 5000000);
      expect(r[1].kind, ImportKind.purchase);
      expect(r[1].amountMinor, -180000);
      expect(r[1].symbol, 'AMXB');
      expect(r[1].quantityText, '100');
      expect(r[1].feeMinor, 1500);
      expect(r[2].symbol, 'VOO *');
      expect(r[3].kind, ImportKind.sale);
      expect(r[3].amountMinor, 60000);
      expect(r[4].kind, ImportKind.dividend);
      expect(r[5].kind, ImportKind.withdrawal);
      expect(r[5].amountMinor, -100000);
      expect(r[6].duplicate, DuplicateStatus.inFile);
      expect(r[6].include, isFalse);
      expect(r[7].kindGuessed, isTrue);
      expect(r[7].include, isFalse,
          reason: 'income is not an investment-account movement');
      expect(p.includedCount, 6);
    });

    test('the same file into Cartera: deposits/withdrawals are transfers', () {
      final p = buildPreview(
          table: table, format: format, mapping: mapping, target: ImportTargetKind.cash);
      expect(p.records[0].include, isFalse);
      expect(p.records[5].include, isFalse);
    });

    test('missing symbol / quantity on a trade is an error', () {
      final t = parseCsv('Fecha,Tipo,Emisora,Títulos,Importe\n2026-01-03,Compra,,,100');
      final f = const GenericBrokerageFormat();
      final p = buildPreview(
          table: t, format: f, mapping: f.proposeMapping(t), target: ImportTargetKind.investment);
      expect(p.records.single.hasErrors, isTrue);
    });
  });

  test('repeated add/subtract of imported cents is exact', () {
    // 1,000 rows of 0.10 in and 0.10 out must net exactly 0.
    final b = StringBuffer('Fecha,Concepto,Monto\n');
    for (var i = 0; i < 1000; i++) {
      b.write('01/03/2026,a$i,0.10\n01/03/2026,b$i,-0.10\n');
    }
    final t = parseCsv(b.toString());
    final f = const GenericCashFormat();
    final p = buildPreview(
        table: t, format: f, mapping: f.proposeMapping(t), target: ImportTargetKind.cash);
    expect(p.includedCount, 2000);
    expect(p.inflowMinor, 10000);
    expect(p.netMinor, 0);
  });
}
