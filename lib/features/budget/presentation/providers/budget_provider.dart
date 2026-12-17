import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../../core/providers/isar_provider.dart';
import '../../../../core/data/isar_service.dart';
import '../../../../core/money/cash_money.dart';

// ── Isar converters ───────────────────────────────────────────────────────────

IsarBudgetItem _budgetToIsar(BudgetItem b) {
  final cents = toCents(b.limit);
  return IsarBudgetItem()
    ..budgetId = b.id
    ..name = b.name
    ..iconCodePoint = b.icon.codePoint
    ..colorValue = b.color.toARGB32()
    ..limit = fromCents(cents)
    ..limitCents = cents
    ..categoryStr = b.category;
}

BudgetItem _isarToBudget(IsarBudgetItem ib) => BudgetItem(
  id: ib.budgetId,
  name: ib.name,
  icon: IconData(ib.iconCodePoint, fontFamily: 'MaterialIcons'),
  color: Color(ib.colorValue),
  limit: fromCents(ib.limitCents ?? toCentsLenient(ib.limit)),
  category: ib.categoryStr,
);

// ── Budget item model ─────────────────────────────────────────────────────────

class BudgetItem {
  const BudgetItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.category,
    required this.limit,
  });

  final String id;
  final String name;
  final IconData icon;
  final Color color;

  /// If non-null, spent amount is drawn from matching transactions (WalletCategory ID).
  final String? category;
  final double limit;

  BudgetItem copyWith({
    String? name,
    IconData? icon,
    Color? color,
    String? category,
    bool clearCategory = false,
    double? limit,
  }) => BudgetItem(
    id: id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    color: color ?? this.color,
    category: clearCategory ? null : (category ?? this.category),
    limit: limit ?? this.limit,
  );
}

// ── Budget item with real spent amount ────────────────────────────────────────

class BudgetItemWithSpent {
  const BudgetItemWithSpent({required this.item, required this.spent});

  final BudgetItem item;
  final double spent;

  double get ratio {
    if (item.limit <= 0) return 0.0; // Protect against zero/negative limits
    return (cashRatio(spent, item.limit) ?? 0.0).clamp(0.0, 1.0);
  }

  /// Exact in cents (was a raw double subtraction: 200 − 150.10 gave
  /// 49.900000000000006).
  double get remaining {
    if (item.limit <= 0) return 0.0;
    final r = subtractCash(item.limit, spent);
    return r < 0 ? 0.0 : r;
  }

  bool get isWarning => item.limit > 0 && ratio >= 0.80;
  bool get isOver => item.limit > 0 && spent > item.limit;
}

// ── Notifier ──────────────────────────────────────────────────────────────────

class BudgetNotifier extends StateNotifier<List<BudgetItem>> {
  BudgetNotifier(this._isar) : super(const []) {
    _load();
  }

  final Isar _isar;
  bool _isLoaded = false;

  Future<void> _load() async {
    if (_isLoaded) return;
    _isLoaded = true;
    final records = await _isar.isarBudgetItems.where().findAll();
    if (records.isNotEmpty) {
      state = records.map(_isarToBudget).toList();
    }
  }

  Future<void> _persistAll() => _isar.writeTxn(() async {
    await _isar.isarBudgetItems.clear();
    await _isar.isarBudgetItems.putAll(state.map(_budgetToIsar).toList());
  });

  Future<void> add(BudgetItem input) async {
    final item = input.copyWith(limit: roundCash(input.limit));
    _isLoaded = true;
    state = [...state, item];
    await _isar.writeTxn(() => _isar.isarBudgetItems.put(_budgetToIsar(item)));
  }

  Future<void> update(BudgetItem input) async {
    final item = input.copyWith(limit: roundCash(input.limit));
    _isLoaded = true;
    state = [
      for (final b in state)
        if (b.id == item.id) item else b,
    ];
    await _persistAll();
  }

  Future<void> updateLimit(String id, double newLimit) async {
    _isLoaded = true;
    state = [
      for (final b in state)
        if (b.id == id) b.copyWith(limit: roundCash(newLimit)) else b,
    ];
    await _persistAll();
  }

  Future<void> delete(String id) async {
    _isLoaded = true;
    state = state.where((b) => b.id != id).toList();
    await _isar.writeTxn(() => _isar.isarBudgetItems.deleteByBudgetId(id));
  }

  Future<void> clearCategory(String categoryId) async {
    _isLoaded = true;
    if (!state.any((b) => b.category == categoryId)) return;
    state = [
      for (final b in state)
        if (b.category == categoryId) b.copyWith(clearCategory: true) else b,
    ];
    await _persistAll();
  }

  Future<void> reset() async {
    _isLoaded = true;
    state = const [];
    await _isar.writeTxn(() => _isar.isarBudgetItems.clear());
  }

  /// Datos de ejemplo (solo debug).
  Future<void> seed() async {
    if (kReleaseMode) return;
    _isLoaded = true;
    state = const [
      BudgetItem(
        id: 'seed_bud_1',
        name: 'Comida',
        icon: Icons.restaurant_rounded,
        color: AppColors.catFood,
        category: 'wc1',
        limit: 400,
      ),
      BudgetItem(
        id: 'seed_bud_2',
        name: 'Transporte',
        icon: Icons.directions_bus_rounded,
        color: AppColors.catTransport,
        category: 'wc2',
        limit: 150,
      ),
      BudgetItem(
        id: 'seed_bud_3',
        name: 'Compras',
        icon: Icons.shopping_bag_rounded,
        color: AppColors.catShopping,
        category: 'wc3',
        limit: 200,
      ),
      BudgetItem(
        id: 'seed_bud_4',
        name: 'Ocio',
        icon: Icons.celebration_rounded,
        color: AppColors.catEntertainment,
        category: 'wc4',
        limit: 120,
      ),
    ];
    await _persistAll();
  }
}

final budgetProvider = StateNotifierProvider<BudgetNotifier, List<BudgetItem>>(
  (ref) => BudgetNotifier(ref.watch(isarProvider)),
);

// ── Budget items with real spent amounts from transactions ────────────────────

final budgetWithSpentProvider = Provider<List<BudgetItemWithSpent>>((ref) {
  final items = ref.watch(budgetProvider);
  final breakdown = ref.watch(categoryBreakdownProvider);
  return items.map((item) {
    final spent = item.category != null
        ? (breakdown[item.category] ?? 0.0)
        : 0.0;
    return BudgetItemWithSpent(item: item, spent: spent);
  }).toList();
});

/// Total budget limit across all categories.
final totalBudgetLimitProvider = Provider<double>((ref) {
  return sumCash(
    ref.watch(budgetProvider).where((b) => b.limit > 0).map((b) => b.limit),
  );
});

/// Total spent this month across all budget categories.
final totalBudgetSpentProvider = Provider<double>((ref) {
  return sumCash(ref.watch(budgetWithSpentProvider).map((b) => b.spent));
});

/// Accurate spending ratio: total monthly expenses / total budget limit.
final budgetSpendingRatioProvider = Provider<double>((ref) {
  final expenses = ref.watch(monthlyExpensesProvider);
  final totalLimit = ref.watch(totalBudgetLimitProvider);
  if (totalLimit <= 0) return 0;
  return (expenses / totalLimit).clamp(0.0, 1.0);
});
