import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/features/import/data/document_picker.dart';
import 'package:vexa_finance/features/import/presentation/import_page.dart';
import 'package:vexa_finance/features/shell/presentation/pages/main_shell.dart';

import '../helpers/app_harness.dart';

const _bank = '''Fecha;Concepto;Cargo;Abono
01/03/2026;Supermercado;1.234,56;
02/03/2026;Nómina;;15.000,00
03/03/2026;Transferencia SPEI enviada;2.000,00;
31/02/2026;Fecha imposible;10,00;
04/03/2026;Café;45,5;
''';

Future<void> _openImport(WidgetTester tester, AppHarness h) async {
  Navigator.of(tester.element(find.byType(MainShell)))
      .push(MaterialPageRoute(builder: (_) => const ImportPage()));
  await h.settle(tester);
}

void main() {
  tearDownAll(AppHarness.closeAll);

  testWidgets('pick → configure → review → import → undo, balances exact',
      (tester) async {
    final h = await AppHarness.start(tester, overrides: [
      documentPickerProvider.overrideWithValue(() async => PickedDocument(
          name: 'banco.csv', bytes: Uint8List.fromList(utf8.encode(_bank)))),
    ]);
    await _openImport(tester, h);
    expect(find.text('Trae tus movimientos desde un CSV'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pick-file')));
    await h.settle(tester);
    expect(find.text('Configurar importación'), findsOneWidget);
    expect(find.textContaining('5 filas'), findsOneWidget);
    // Live sample (bottom of the form) uses the detected comma decimals.
    await tester.scrollUntilVisible(find.text('Supermercado'), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.textContaining('Gasto'), findsWidgets);

    await tester.tap(find.byKey(const Key('to-review')));
    await h.settle(tester);
    expect(find.text('3 de 5 filas se importarán'), findsOneWidget);
    // The step bar takes some height: rows below the fold are built lazily.
    await tester.scrollUntilVisible(find.textContaining('Fecha inválida'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.textContaining('Fecha inválida'), findsWidgets);

    await tester.tap(find.byKey(const Key('import-run')));
    await h.settle(tester);
    expect(find.text('Confirmar importación'), findsOneWidget);
    await tester.tap(find.byKey(const Key('import-confirm')));
    await h.pumpUntil(tester, () => find.byKey(const Key('done-title')).evaluate().isNotEmpty);
    expect(find.text('3 movimientos importados'), findsOneWidget);

    double wallet() => h.container
        .read(accountsProvider)
        .firstWhere((a) => a.id == 'wallet_default')
        .balance;
    expect(wallet(), 15000.00 - 1234.56 - 45.50);
    expect(h.container.read(transactionsProvider).length, 3);

    await tester.tap(find.byKey(const Key('done-undo')));
    await h.settle(tester);
    await tester.tap(find.byKey(const Key('undo-confirm')));
    await h.pumpUntil(tester, () => find.text('Importación deshecha').evaluate().isNotEmpty);
    expect(wallet(), 0);
    expect(h.container.read(transactionsProvider), isEmpty);
    expect(tester.takeException(), isNull);
    expect(AppHarness.overflowingFlexes(tester), isEmpty);
    await h.dispose(tester);
  });

  testWidgets('a non-CSV file shows a clear error and stays on start',
      (tester) async {
    final h = await AppHarness.start(tester, overrides: [
      documentPickerProvider.overrideWithValue(() async => PickedDocument(
          name: 'estado.xlsx', bytes: Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0, 0]))),
    ]);
    await _openImport(tester, h);
    await tester.tap(find.byKey(const Key('pick-file')));
    await h.settle(tester);
    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.textContaining('binario'), findsOneWidget);
    expect(find.text('Trae tus movimientos desde un CSV'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('picker failure (e.g. too large) is reported, not swallowed',
      (tester) async {
    final h = await AppHarness.start(tester, overrides: [
      documentPickerProvider.overrideWithValue(() async =>
          throw const DocumentPickException('El archivo supera 5 MB.')),
    ]);
    await _openImport(tester, h);
    await tester.tap(find.byKey(const Key('pick-file')));
    await h.settle(tester);
    expect(find.text('El archivo supera 5 MB.'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('paste flow with a transfer: excluded unless reclassified',
      (tester) async {
    final h = await AppHarness.start(tester, theme: ThemeMode.light);
    await _openImport(tester, h);
    await tester.tap(find.byKey(const Key('paste-csv')));
    await h.settle(tester);
    await tester.enterText(find.byKey(const Key('paste-field')),
        'Fecha,Concepto,Monto\n01/03/2026,Transferencia,-500.00\n02/03/2026,Renta,-8500.00');
    await tester.tap(find.byKey(const Key('paste-confirm')));
    await h.settle(tester);
    await tester.tap(find.byKey(const Key('to-review')));
    await h.settle(tester);
    expect(find.text('1 de 2 filas se importarán'), findsOneWidget);

    // Reclassify the transfer as an expense via its detail sheet.
    await tester.tap(find.byKey(const Key('record-2')));
    await h.settle(tester);
    expect(find.text('Fila original'), findsOneWidget);
    await tester.tap(find.byKey(const Key('change-kind')));
    await h.settle(tester);
    await tester.tap(find.text('Gasto').last);
    await h.settle(tester);
    expect(find.text('2 de 2 filas se importarán'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.dispose(tester);
  });
}
