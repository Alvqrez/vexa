import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../wallet/domain/models/subcategory.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/subcategories_provider.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../domain/day_groups.dart';
import '../../domain/models/account.dart';
import '../../domain/models/transaction.dart';
import '../../domain/models/transfer_record.dart';
import '../providers/home_provider.dart';
import '../widgets/transaction_item.dart';
import '../widgets/transactions_section.dart' show DayCard;

// ── Sort options ──────────────────────────────────────────────────────────────

enum _SortBy { dateDesc, dateAsc, amountDesc, amountAsc }

extension _SortByX on _SortBy {
  String get label => switch (this) {
    _SortBy.dateDesc => 'Más reciente',
    _SortBy.dateAsc => 'Más antiguo',
    _SortBy.amountDesc => 'Mayor monto',
    _SortBy.amountAsc => 'Menor monto',
  };
  IconData get icon => switch (this) {
    _SortBy.dateDesc => Icons.arrow_downward_rounded,
    _SortBy.dateAsc => Icons.arrow_upward_rounded,
    _SortBy.amountDesc => Icons.trending_down_rounded,
    _SortBy.amountAsc => Icons.trending_up_rounded,
  };
}

// ── Page ──────────────────────────────────────────────────────────────────────

class AllTransactionsPage extends ConsumerStatefulWidget {
  const AllTransactionsPage({super.key, this.typeFilter});

  final TransactionType? typeFilter;

  @override
  ConsumerState<AllTransactionsPage> createState() =>
      _AllTransactionsPageState();
}

class _AllTransactionsPageState extends ConsumerState<AllTransactionsPage>
    with SingleTickerProviderStateMixin {
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();

  String? _catFilter;
  String? _subFilter;
  _SortBy _sort = _SortBy.dateDesc;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() => _query = _searchCtrl.text));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<Transaction> _applyFilters(
    List<Transaction> all,
    List<WalletCategory> walletCats,
  ) {
    var list = all;

    // Type filter from parent
    if (widget.typeFilter != null) {
      list = list.where((t) => t.type == widget.typeFilter).toList();
    }

    // Category filter
    if (_catFilter != null) {
      list = list.where((t) => t.category == _catFilter).toList();
      // Subcategory filter (solo aplica con categoría activa)
      if (_subFilter != null) {
        list = list.where((t) => t.subcategoryId == _subFilter).toList();
      }
    }

    // Search: nombre, nota, categoría, subcategoría, etiquetas y monto
    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      final qAmount = double.tryParse(q.replaceAll(',', '.'));
      final allSubs = ref.read(subcategoriesProvider);
      list = list.where((t) {
        final catName = resolveCategory(
          t.category,
          walletCats,
        ).name.toLowerCase();
        final subName =
            resolveSubcategory(t.subcategoryId, allSubs)?.name.toLowerCase() ??
            '';
        final amountMatch =
            qAmount != null &&
            ((t.amount - qAmount).abs() < 0.005 ||
                t.amount.toStringAsFixed(2).startsWith(q) ||
                t.amount.toStringAsFixed(0) == q);
        return t.merchant.toLowerCase().contains(q) ||
            catName.contains(q) ||
            (subName.isNotEmpty && subName.contains(q)) ||
            t.tags.any((tag) => tag.toLowerCase().contains(q)) ||
            (t.note?.toLowerCase().contains(q) ?? false) ||
            amountMatch;
      }).toList();
    }

    // Sort
    list = List.from(list);
    switch (_sort) {
      case _SortBy.dateDesc:
        list.sort((a, b) => b.date.compareTo(a.date));
      case _SortBy.dateAsc:
        list.sort((a, b) => a.date.compareTo(b.date));
      case _SortBy.amountDesc:
        list.sort((a, b) => b.amount.compareTo(a.amount));
      case _SortBy.amountAsc:
        list.sort((a, b) => a.amount.compareTo(b.amount));
    }

    return list;
  }

  List<TransferRecord> _filterTransfers(
    List<TransferRecord> transfers,
    List<Account> accounts,
  ) {
    if (_query.trim().isEmpty) return transfers;
    final q = _query.toLowerCase();
    return transfers.where((tr) {
      final from =
          accounts
              .where((a) => a.id == tr.fromAccountId)
              .map((a) => a.name)
              .firstOrNull ??
          '';
      final to =
          accounts
              .where((a) => a.id == tr.toAccountId)
              .map((a) => a.name)
              .firstOrNull ??
          '';
      return from.toLowerCase().contains(q) ||
          to.toLowerCase().contains(q) ||
          (tr.note?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  List<Object> _combineAndSort(
    List<Transaction> txns,
    List<TransferRecord> transfers,
  ) {
    final items = <Object>[...txns, ...transfers];
    items.sort((a, b) {
      final da = a is Transaction ? a.date : (a as TransferRecord).date;
      final db = b is Transaction ? b.date : (b as TransferRecord).date;
      return _sort == _SortBy.dateAsc ? da.compareTo(db) : db.compareTo(da);
    });
    return items;
  }

  static DateTime _dateOf(Object item) =>
      item is Transaction ? item.date : (item as TransferRecord).date;

  void _showSortSheet() {
    Haptics.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SortSheet(
        current: _sort,
        onSelect: (s) => setState(() => _sort = s),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final all = ref.watch(transactionsProvider);
    final walletCats = ref.watch(walletCategoriesProvider);
    final accounts = ref.watch(accountsProvider);
    final allTransfers = ref.watch(transferHistoryProvider);
    final currency = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final filtered = _applyFilters(all, walletCats);
    final showTransfers = widget.typeFilter == null && _catFilter == null;
    final filteredTransfers = showTransfers
        ? _filterTransfers(allTransfers, accounts)
        : <TransferRecord>[];
    final byAmount = _sort == _SortBy.amountDesc || _sort == _SortBy.amountAsc;
    // Sorted by amount the day grouping would scatter the order, so the
    // list becomes one card (transfers are left out: they move no money).
    final combined = byAmount
        ? <Object>[...filtered]
        : _combineAndSort(filtered, filteredTransfers);
    final groups = byAmount
        ? const <(DateTime, List<Object>)>[]
        : groupByDayOf<Object>(
            combined,
            _dateOf,
            newestFirst: _sort != _SortBy.dateAsc,
          );
    final income = totalOf(filtered, income: true);
    final expenses = totalOf(filtered, income: false);
    final now = DateTime.now();
    String money(double v, {bool signed = false}) =>
        maskMoney(hide, formatAmount(v, symbol: currency, signed: signed));

    final title = widget.typeFilter == TransactionType.income
        ? 'Ingresos'
        : widget.typeFilter == TransactionType.expense
        ? 'Gastos'
        : 'Movimientos';

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxBackdrop(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                VxPageHeader(
                  title: title,
                  trailing: VxCircleButton(
                    icon: Icons.swap_vert_rounded,
                    label: 'Ordenar: ${_sort.label}',
                    onTap: _showSortSheet,
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _focusNode.unfocus(),
                    behavior: HitTestBehavior.translucent,
                    child: CustomScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenPadding,
                            AppSpacing.sm,
                            AppSpacing.screenPadding,
                            0,
                          ),
                          sliver: SliverList.list(
                            children: [
                              _SearchField(
                                controller: _searchCtrl,
                                focusNode: _focusNode,
                                onClear: () {
                                  _searchCtrl.clear();
                                  _focusNode.unfocus();
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              _TotalsCard(
                                income: money(income, signed: true),
                                expenses: money(-expenses, signed: true),
                                count: filtered.length,
                                showIncome:
                                    widget.typeFilter !=
                                    TransactionType.expense,
                                showExpenses:
                                    widget.typeFilter != TransactionType.income,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: _CategoryChips(
                            categories: walletCats,
                            selected: _catFilter,
                            onSelect: (id) => setState(() {
                              if (_catFilter != id) _subFilter = null;
                              _catFilter = id;
                            }),
                          ),
                        ),
                        if (_catFilter != null)
                          SliverToBoxAdapter(
                            child: _SubcategoryChips(
                              categoryId: _catFilter!,
                              parentColor:
                                  walletCats
                                      .where((x) => x.id == _catFilter)
                                      .firstOrNull
                                      ?.color ??
                                  AppColors.petroleum,
                              selected: _subFilter,
                              onSelect: (id) => setState(() => _subFilter = id),
                            ),
                          ),
                        const SliverToBoxAdapter(
                          child: SizedBox(height: AppSpacing.md),
                        ),
                        if (combined.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _EmptyState(
                              hasQuery: _query.isNotEmpty || _catFilter != null,
                            ),
                          )
                        else if (byAmount)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.screenPadding,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: _ItemsCard(
                                items: combined,
                                accounts: accounts,
                              ),
                            ),
                          )
                        else
                          for (final (day, items) in groups)
                            SliverMainAxisGroup(
                              slivers: [
                                SliverPersistentHeader(
                                  pinned: true,
                                  delegate: _DayHeaderDelegate(
                                    label: dayGroupLabel(day, now),
                                    net: money(
                                      netOf(items.whereType<Transaction>()),
                                      signed: true,
                                    ),
                                    positive:
                                        netOf(items.whereType<Transaction>()) >
                                        0,
                                  ),
                                ),
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.screenPadding,
                                    0,
                                    AppSpacing.screenPadding,
                                    AppSpacing.lg,
                                  ),
                                  sliver: SliverToBoxAdapter(
                                    child: _ItemsCard(
                                      items: items,
                                      accounts: accounts,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        const SliverToBoxAdapter(child: SizedBox(height: 120)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Items card (one day, or the whole list sorted by amount) ─────────────────

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.items, required this.accounts});

  final List<Object> items;
  final List<Account> accounts;

  @override
  Widget build(BuildContext context) {
    return DayCard(
      children: [
        for (int i = 0; i < items.length; i++)
          if (items[i] is Transaction)
            TransactionItem(
              key: ValueKey((items[i] as Transaction).id),
              transaction: items[i] as Transaction,
              isLast: i == items.length - 1,
              showDate: false,
            )
          else
            _TransferRow(
              key: ValueKey((items[i] as TransferRecord).id),
              transfer: items[i] as TransferRecord,
              accounts: accounts,
            ),
      ],
    );
  }
}

// ── Sticky day header ─────────────────────────────────────────────────────────

class _DayHeaderDelegate extends SliverPersistentHeaderDelegate {
  _DayHeaderDelegate({
    required this.label,
    required this.net,
    required this.positive,
  });

  final String label;
  final String net;
  final bool positive;

  static const double _height = 44;

  @override
  double get minExtent => _height;
  @override
  double get maxExtent => _height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final c = context.colors;
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenPadding + 4,
      ),
      // Solid enough to read over the rows scrolling under it.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c.background,
            c.background.withValues(alpha: overlaps ? 0.92 : 0),
          ],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelL.copyWith(
                color: c.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            net,
            style: AppTypography.labelM.copyWith(
              color: positive ? AppColors.positive : c.textTertiary,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_DayHeaderDelegate old) =>
      old.label != label || old.net != net || old.positive != positive;
}

// ── Search field ──────────────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onClear,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      role: VxGlassRole.control,
      radius: AppRadii.pill,
      shadow: false,
      child: SizedBox(
        height: 46,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.search,
          style: AppTypography.bodyM.copyWith(color: c.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Buscar comercio, nota, categoría o monto',
            hintStyle: AppTypography.bodyM.copyWith(color: c.textTertiary),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 20,
              color: c.textTertiary,
            ),
            suffixIcon: controller.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Borrar búsqueda',
                    onPressed: onClear,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: c.textTertiary,
                    ),
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      ),
    );
  }
}

// ── Totals ────────────────────────────────────────────────────────────────────

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({
    required this.income,
    required this.expenses,
    required this.count,
    required this.showIncome,
    required this.showExpenses,
  });

  final String income;
  final String expenses;
  final int count;
  final bool showIncome;
  final bool showExpenses;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget col(String label, String value, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelM.copyWith(color: c.textTertiary),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTypography.headingM.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
    return VxSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showIncome) col('Entró', income, AppColors.positive),
              if (showIncome && showExpenses)
                Container(
                  width: 0.5,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  color: c.glassBorder,
                ),
              if (showExpenses) col('Salió', expenses, c.textPrimary),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            count == 1 ? '1 movimiento' : '$count movimientos',
            style: AppTypography.labelS.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Filter chips ──────────────────────────────────────────────────────────────

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final List<WalletCategory> categories;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenPadding,
        ),
        children: [
          _GlassChip(
            label: 'Todo',
            selected: selected == null,
            color: AppColors.accent,
            onTap: () => onSelect(null),
          ),
          for (final cat in categories) ...[
            const SizedBox(width: AppSpacing.sm),
            _GlassChip(
              label: cat.name,
              icon: cat.icon,
              selected: selected == cat.id,
              color: cat.color,
              onTap: () => onSelect(cat.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubcategoryChips extends ConsumerWidget {
  const _SubcategoryChips({
    required this.categoryId,
    required this.parentColor,
    required this.selected,
    required this.onSelect,
  });

  final String categoryId;
  final Color parentColor;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subs = ref.watch(subcategoriesByCategoryProvider(categoryId));
    if (subs.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenPadding,
          ),
          children: [
            _GlassChip(
              label: 'Todas',
              selected: selected == null,
              color: parentColor,
              onTap: () => onSelect(null),
            ),
            for (final sub in subs) ...[
              const SizedBox(width: AppSpacing.sm),
              _GlassChip(
                label: sub.name,
                selected: selected == sub.id,
                color: sub.effectiveColor(parentColor),
                onTap: () => onSelect(sub.id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxPressable(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      scale: 0.95,
      semanticLabel: label,
      child: VxGlass(
        role: VxGlassRole.control,
        radius: AppRadii.pill,
        shadow: false,
        tint: selected ? color.withValues(alpha: 0.22) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: selected ? color : c.textTertiary),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTypography.labelM.copyWith(
                  color: selected ? c.textPrimary : c.textSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sort sheet ────────────────────────────────────────────────────────────────

class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.current, required this.onSelect});
  final _SortBy current;
  final ValueChanged<_SortBy> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: VxSheetSurface(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: DragHandle()),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  'Ordenar por',
                  style: AppTypography.headingM.copyWith(color: c.textPrimary),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              VxGlass(
                child: Column(
                  children: [
                    for (final s in _SortBy.values) ...[
                      if (s != _SortBy.values.first) const VxRowDivider(),
                      VxPressable(
                        onTap: () {
                          Haptics.selectionClick();
                          onSelect(s);
                          Navigator.pop(context);
                        },
                        scale: 0.99,
                        semanticLabel: s.label,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Icon(s.icon, size: 18, color: c.textSecondary),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  s.label,
                                  style: AppTypography.labelL.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: s == current
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                              if (s == current)
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: AppColors.accent,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasQuery});
  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.huge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VxGlyph(
            hasQuery ? Icons.search_off_rounded : Icons.receipt_long_rounded,
            color: AppColors.accent,
            size: 64,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            hasQuery ? 'Sin resultados' : 'Sin movimientos',
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            hasQuery
                ? 'Prueba con otro término o limpia los filtros.'
                : 'Registra tu primer gasto o ingreso\ncon el botón +.',
            style: AppTypography.bodyM.copyWith(
              color: c.textTertiary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Transfer row ──────────────────────────────────────────────────────────────

class _TransferRow extends ConsumerWidget {
  const _TransferRow({
    super.key,
    required this.transfer,
    required this.accounts,
  });

  final TransferRecord transfer;
  final List<Account> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final currency = ref.watch(currencySymbolProvider);
    final from =
        accounts
            .where((a) => a.id == transfer.fromAccountId)
            .map((a) => a.name)
            .firstOrNull ??
        transfer.fromAccountId;
    final to =
        accounts
            .where((a) => a.id == transfer.toAccountId)
            .map((a) => a.name)
            .firstOrNull ??
        transfer.toAccountId;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 12,
      ),
      child: Row(
        children: [
          const VxGlyph(
            Icons.swap_horiz_rounded,
            color: AppColors.petroleum,
            size: 42,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Transferencia',
                  style: AppTypography.bodyM.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$from → $to',
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            maskMoney(
              ref.watch(hideAmountsProvider),
              formatAmount(transfer.amount, symbol: currency),
            ),
            style: AppTypography.labelL.copyWith(
              color: c.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
