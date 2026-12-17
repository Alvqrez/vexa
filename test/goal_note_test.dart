import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:vexa_finance/core/data/isar/isar_financial_goal.dart';
import 'package:vexa_finance/features/goals/domain/models/financial_goal.dart';
import 'package:vexa_finance/features/goals/presentation/providers/goals_provider.dart';

import 'helpers/test_isar.dart';

FinancialGoal _goal({String? note}) => FinancialGoal(
  id: 'g1',
  title: 'Viaje',
  icon: Icons.flight_outlined,
  color: const Color(0xFF123456),
  current: 250.55,
  target: 1500.5,
  deadline: DateTime(2027, 6, 1),
  note: note,
);

void main() {
  group('normalizeGoalNote', () {
    test('trims and treats blank as no note', () {
      expect(normalizeGoalNote(null), isNull);
      expect(normalizeGoalNote('   \n '), isNull);
      expect(normalizeGoalNote('  Para julio  '), 'Para julio');
    });
  });

  group('copyWith note', () {
    test('keeps, replaces and clears', () {
      final g = _goal(note: 'a');
      expect(g.copyWith(title: 'x').note, 'a');
      expect(g.copyWith(note: 'b').note, 'b');
      expect(g.copyWith(clearNote: true).note, isNull);
    });
  });

  group('goal note persistence (real Isar)', () {
    late Isar isar;
    setUp(() async => isar = await openTestIsar());
    tearDown(() => closeTestIsar(isar));

    test('a note survives reopening, and clearing it persists', () async {
      final n1 = GoalsNotifier(isar);
      await n1.add(_goal(note: '  Ahorro para julio  '));

      final n2 = GoalsNotifier(isar);
      await waitFor(() => n2.state.isNotEmpty);
      final loaded = n2.state.single;
      expect(loaded.note, 'Ahorro para julio');
      // Nothing else about the goal changed on the round trip.
      expect(loaded.current, 250.55);
      expect(loaded.target, 1500.5);
      expect(loaded.color.toARGB32(), 0xFF123456);

      await n2.update(loaded.copyWith(clearNote: true));
      final n3 = GoalsNotifier(isar);
      await waitFor(() => n3.state.isNotEmpty);
      expect(n3.state.single.note, isNull);
    });

    test('rows written before the note field open with no note', () async {
      await isar.writeTxn(
        () => isar.isarFinancialGoals.put(
          IsarFinancialGoal()
            ..goalId = 'old'
            ..title = 'Fondo'
            ..iconCodePoint = Icons.savings_outlined.codePoint
            ..colorValue = 0xFF00897B
            ..current = 10
            ..target = 100
            ..currentCents = 1000
            ..targetCents = 10000
            ..deadline = DateTime(2027)
            ..completed = false,
        ),
      );
      final n = GoalsNotifier(isar);
      await waitFor(() => n.state.isNotEmpty);
      expect(n.state.single.note, isNull);
      expect(n.state.single.target, 100);
    });
  });
}
