import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/models/financial_goal.dart';
import '../../../../core/providers/isar_provider.dart';
import '../../../../core/data/isar_service.dart';
import '../../../../core/money/cash_money.dart';
import 'goal_contributions_provider.dart';

// ── Isar converters ───────────────────────────────────────────────────────────

IsarFinancialGoal _goalToIsar(FinancialGoal g) {
  final current = toCents(g.current);
  final target = toCents(g.target);
  return IsarFinancialGoal()
    ..goalId = g.id
    ..title = g.title
    ..iconCodePoint = g.icon.codePoint
    ..colorValue = g.color.toARGB32()
    ..current = fromCents(current)
    ..currentCents = current
    ..target = fromCents(target)
    ..targetCents = target
    ..deadline = g.deadline
    ..completed = g.isCompleted
    ..note = normalizeGoalNote(g.note);
}

FinancialGoal _isarToGoal(IsarFinancialGoal ig) => FinancialGoal(
  id: ig.goalId,
  title: ig.title,
  icon: IconData(ig.iconCodePoint, fontFamily: 'MaterialIcons'),
  color: Color(ig.colorValue),
  current: fromCents(ig.currentCents ?? toCentsLenient(ig.current)),
  target: fromCents(ig.targetCents ?? toCentsLenient(ig.target)),
  deadline: ig.deadline,
  completed: ig.completed,
  note: normalizeGoalNote(ig.note),
);

// ── Notifier ──────────────────────────────────────────────────────────────────

class GoalsNotifier extends StateNotifier<List<FinancialGoal>> {
  GoalsNotifier(this._isar, {this.contributions}) : super(const []) {
    _load();
  }

  final Isar _isar;

  /// Contribution history (optional so tests can build a bare notifier).
  final GoalContributionsNotifier? contributions;
  bool _isLoaded = false;

  Future<void> _load() async {
    if (_isLoaded) return;
    _isLoaded = true;
    final records = await _isar.isarFinancialGoals.where().findAll();
    if (records.isNotEmpty) {
      state = records.map(_isarToGoal).toList();
    }
  }

  Future<void> _persistAll() => _isar.writeTxn(() async {
    await _isar.isarFinancialGoals.clear();
    await _isar.isarFinancialGoals.putAll(state.map(_goalToIsar).toList());
  });

  Future<void> add(FinancialGoal input) async {
    final goal = input.copyWith(
      current: roundCash(input.current),
      target: roundCash(input.target),
    );
    _isLoaded = true;
    state = [...state, goal];
    await _isar.writeTxn(() => _isar.isarFinancialGoals.put(_goalToIsar(goal)));
  }

  Future<void> addProgress(String id, double amount) async {
    _isLoaded = true;
    final before = state.where((g) => g.id == id).firstOrNull?.current;
    state = state.map((g) {
      if (g.id != id) return g;
      final sum = addCash(g.current, amount);
      final newCurrent = sum < 0 ? 0.0 : (sum > g.target ? g.target : sum);
      return g.copyWith(current: newCurrent, completed: newCurrent >= g.target);
    }).toList();
    await _persistAll();
    // Log what was actually applied (the goal is capped at its target).
    final after = state.where((g) => g.id == id).firstOrNull?.current;
    if (before != null && after != null) {
      final applied = subtractCash(after, before);
      if (applied != 0) {
        await contributions?.record(id, applied, DateTime.now());
      }
    }
  }

  Future<void> update(FinancialGoal input) async {
    final updated = input.copyWith(
      current: roundCash(input.current),
      target: roundCash(input.target),
    );
    _isLoaded = true;
    state = [
      for (final g in state)
        if (g.id == updated.id) updated else g,
    ];
    await _persistAll();
  }

  Future<void> remove(String id) async {
    _isLoaded = true;
    state = state.where((g) => g.id != id).toList();
    await _isar.writeTxn(() => _isar.isarFinancialGoals.deleteByGoalId(id));
    await contributions?.removeGoal(id);
  }

  Future<void> reset() async {
    _isLoaded = true;
    state = const [];
    await _isar.writeTxn(() => _isar.isarFinancialGoals.clear());
    await contributions?.clear();
  }

  /// Datos de ejemplo (solo debug).
  Future<void> seed() async {
    if (kReleaseMode) return;
    _isLoaded = true;
    final now = DateTime.now();
    DateTime inMonths(int m) => DateTime(now.year, now.month + m, 1);
    state = [
      FinancialGoal(
        id: 'seed_goal_1',
        title: 'Fondo de emergencia',
        icon: Icons.shield_outlined,
        color: AppColors.emerald,
        current: 1800,
        target: 6000,
        deadline: inMonths(8),
      ),
      FinancialGoal(
        id: 'seed_goal_2',
        title: 'Vacaciones',
        icon: Icons.beach_access_outlined,
        color: AppColors.warning,
        current: 650,
        target: 1500,
        deadline: inMonths(4),
      ),
      FinancialGoal(
        id: 'seed_goal_3',
        title: 'Laptop nueva',
        icon: Icons.laptop_mac_rounded,
        color: AppColors.petroleum,
        current: 1200,
        target: 1200,
        deadline: inMonths(1),
        completed: true,
      ),
    ];
    await _persistAll();
  }
}

final goalsProvider = StateNotifierProvider<GoalsNotifier, List<FinancialGoal>>(
  (ref) => GoalsNotifier(
    ref.watch(isarProvider),
    contributions: ref.read(goalContributionsProvider.notifier),
  ),
);

final activeGoalsProvider = Provider<List<FinancialGoal>>((ref) {
  return ref.watch(goalsProvider).where((g) => !g.isCompleted).toList();
});

final completedGoalsProvider = Provider<List<FinancialGoal>>((ref) {
  return ref.watch(goalsProvider).where((g) => g.isCompleted).toList();
});

final totalSavedProvider = Provider<double>((ref) {
  return sumCash(ref.watch(goalsProvider).map((g) => g.current));
});

// How much of total savings goals is covered by current balance
final goalsProgressSummaryProvider =
    Provider<(int active, int completed, double totalSaved)>((ref) {
      final goals = ref.watch(goalsProvider);
      final active = goals.where((g) => !g.isCompleted).length;
      final completed = goals.where((g) => g.isCompleted).length;
      final totalSaved = sumCash(goals.map((g) => g.current));
      return (active, completed, totalSaved);
    });
