import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_finance/features/home/presentation/providers/home_provider.dart';
import 'package:vexa_finance/shared/navigation/app_tabs.dart';

import '../helpers/app_harness.dart';

void main() {
  tearDownAll(AppHarness.closeAll);

  testWidgets('a transfer larger than the balance is blocked with a reason', (
    tester,
  ) async {
    final h = await AppHarness.start(tester);
    final accounts = h.container.read(accountsProvider);
    expect(accounts.length, greaterThanOrEqualTo(2));
    final before = {for (final a in accounts) a.id: a.balance};
    final from = accounts.first;
    final over = from.balance + 200;

    h.container.read(shellRequestProvider.notifier).state = (
      ShellRequest.transfer,
      1,
    );
    await h.settle(tester);
    expect(find.text('Confirmar transferencia'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      over.toStringAsFixed(0),
    );
    await tester.tap(find.text('Confirmar transferencia'));
    await h.settle(tester);

    expect(find.text('Saldo insuficiente'), findsOneWidget);
    expect(find.textContaining('No puedes transferir'), findsOneWidget);
    expect(find.text('Te faltan'), findsOneWidget);

    await tester.tap(find.text('Entendido'));
    await h.settle(tester);
    expect(find.text('Saldo insuficiente'), findsNothing);

    // Nothing moved.
    for (final a in h.container.read(accountsProvider)) {
      expect(a.balance, before[a.id], reason: a.name);
    }
    await h.dispose(tester);
  });
}
