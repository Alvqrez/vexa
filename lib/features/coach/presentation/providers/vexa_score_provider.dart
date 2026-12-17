import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../domain/models/vexa_score.dart';
import '../../domain/vexa_score_calculator.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../budget/presentation/providers/budget_provider.dart';

/// Calcula el Vexa Score con reglas y estadísticas locales.
/// La metodología vive en [computeVexaScore] (función pura, con tests).
final vexaScoreProvider = Provider<VexaScore>((ref) {
  return computeVexaScore(
    income: ref.watch(monthlyIncomeProvider),
    expenses: ref.watch(monthlyExpensesProvider),
    savings: ref.watch(monthlySavingsProvider),
    transactions: ref.watch(transactionsProvider),
    budgets: [
      for (final b in ref.watch(budgetWithSpentProvider))
        (spent: b.spent, limit: b.item.limit),
    ],
    now: DateTime.now(),
  );
});

String _weekKey(DateTime d) {
  // Lunes de la semana como clave estable
  final monday = d.subtract(Duration(days: d.weekday - 1));
  return '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
}

/// Diferencia del score contra la semana pasada. Persiste el valor semanal
/// en LocalPrefs y devuelve null si todavía no hay historial comparable.
final vexaScoreDeltaProvider = FutureProvider<double?>((ref) async {
  final score = ref.watch(vexaScoreProvider).score;
  const storageKey = 'vexa_score_history';

  Map<String, dynamic> history = {};
  try {
    final raw = await LocalPrefsService.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) history = decoded;
    }
  } catch (e) {
    debugPrint('vexaScoreDeltaProvider: error reading history: $e');
  }

  final now = DateTime.now();
  final thisWeek = _weekKey(now);
  final lastWeek = _weekKey(now.subtract(const Duration(days: 7)));
  final prevValue = (history[lastWeek] as num?)?.toDouble();

  final roundedScore = double.parse(score.toStringAsFixed(1));
  final alreadyStored = (history[thisWeek] as num?)?.toDouble();

  // Only persist when the score actually changed — avoids a disk write on every rebuild.
  if (alreadyStored != roundedScore) {
    history[thisWeek] = roundedScore;

    // Conservar solo las últimas 26 semanas
    if (history.length > 26) {
      final keys = history.keys.toList()..sort();
      while (keys.length > 26) {
        history.remove(keys.removeAt(0));
      }
    }

    try {
      await LocalPrefsService.setString(storageKey, jsonEncode(history));
    } catch (e) {
      debugPrint('vexaScoreDeltaProvider: error saving history: $e');
    }
  }

  return prevValue == null ? null : score - prevValue;
});
