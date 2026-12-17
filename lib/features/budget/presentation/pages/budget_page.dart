import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../core/money/cash_money.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../providers/budget_provider.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';

// ── Page ──────────────────────────────────────────────────────────────────────

class BudgetPage extends ConsumerStatefulWidget {
  const BudgetPage({super.key});

  @override
  ConsumerState<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends ConsumerState<BudgetPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;
  static const _sectionCount = 4;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..revealForward();
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, Widget child) {
    final start = i / _sectionCount * 0.55;
    final end = (start + 0.55).clamp(0.0, 1.0);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _stagger,
        curve: Interval(start, end, curve: AppCurves.gentle),
      ),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: _stagger,
                curve: Interval(start, end, curve: AppCurves.spring),
              ),
            ),
        child: child,
      ),
    );
  }

  void _showAddSheet() {
    final existingCategoryIds = ref
        .read(budgetProvider)
        .where((b) => b.category != null)
        .map((b) => b.category!)
        .toSet();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryPickerSheet(
        existingCategoryIds: existingCategoryIds,
        onSave: (item) async {
          await ref.read(budgetProvider.notifier).add(item);
        },
      ),
    );
  }

  void _showEditLimitSheet(BudgetItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditLimitSheet(
        item: item,
        onSave: (limit) async {
          await ref.read(budgetProvider.notifier).updateLimit(item.id, limit);
        },
        onDelete: () async {
          await ref.read(budgetProvider.notifier).delete(item.id);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(budgetWithSpentProvider);
    final currency = ref.watch(currencySymbolProvider);

    return Stack(
      children: [
        const _BudgetBg(),
        SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: AppSpacing.lg),
                    _reveal(0, _BudgetOverviewCard(currency: currency)),
                    const SizedBox(height: AppSpacing.xxl),
                    _reveal(
                      1,
                      _BudgetCategoryList(
                        items: items,
                        currency: currency,
                        onTap: (item) => _showEditLimitSheet(item),
                        onAdd: _showAddSheet,
                      ),
                    ),
                    const NavBarClearance(extra: AppSpacing.xxxl),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Background ────────────────────────────────────────────────────────────────

class _BudgetBg extends StatelessWidget {
  const _BudgetBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}

// ── Overview card ─────────────────────────────────────────────────────────────

class _BudgetOverviewCard extends ConsumerStatefulWidget {
  const _BudgetOverviewCard({required this.currency});
  final String currency;

  @override
  ConsumerState<_BudgetOverviewCard> createState() =>
      _BudgetOverviewCardState();
}

class _BudgetOverviewCardState extends ConsumerState<_BudgetOverviewCard> {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final spent = ref.watch(totalBudgetSpentProvider);
    final limit = ref.watch(totalBudgetLimitProvider);
    final ratio = limit > 0
        ? (cashRatio(spent, limit) ?? 0.0).clamp(0.0, 1.0)
        : 0.0;
    final remaining = subtractCash(limit, spent);
    final over = remaining < 0;
    final now = DateTime.now();
    final daysLeft = DateTime(
      now.year,
      now.month + 1,
      1,
    ).difference(now).inDays.clamp(0, 31);
    final month = DateFormat('MMMM', 'es').format(now);
    final ringColor = ratio >= 1.0
        ? AppColors.negative
        : ratio >= 0.8
        ? AppColors.warning
        : AppColors.accent;

    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  over ? 'Te pasaste en $month' : 'Te quedan en $month',
                  style: AppTypography.labelM.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: VxOdometer(
                    remaining.abs(),
                    symbol: widget.currency,
                    style: AppTypography.displayL.copyWith(
                      color: over ? AppColors.negative : c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  limit > 0
                      ? 'de ${pmask(formatAmount(limit, symbol: widget.currency))} · '
                            '$daysLeft ${daysLeft == 1 ? 'día' : 'días'} restantes'
                      : 'Agrega un presupuesto para empezar',
                  style: AppTypography.bodyS.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          VxRing(
            fraction: ratio,
            size: 84,
            stroke: 9,
            color: ringColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${(ratio * 100).round()}%',
                  style: AppTypography.headingS.copyWith(color: c.textPrimary),
                ),
                Text(
                  'usado',
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Category list ─────────────────────────────────────────────────────────────

class _BudgetCategoryList extends StatelessWidget {
  const _BudgetCategoryList({
    required this.items,
    required this.currency,
    required this.onTap,
    required this.onAdd,
  });

  final List<BudgetItemWithSpent> items;
  final String currency;
  final ValueChanged<BudgetItem> onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      for (final item in items)
        _BudgetCategoryCard(
          item: item,
          currency: currency,
          onTap: () => onTap(item.item),
        ),
      _AddBudgetButton(onTap: onAdd),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VxSectionHeader(
          title: 'Por categoría',
          subtitle: items.isEmpty
              ? 'Ponle un límite a lo que más gastas'
              : '${items.length} ${items.length == 1 ? 'presupuesto' : 'presupuestos'} este mes',
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - AppSpacing.md) / 2;
            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [for (final t in tiles) SizedBox(width: w, child: t)],
            );
          },
        ),
      ],
    );
  }
}

/// A budget as a grid tile: a progress ring with the category icon, the
/// name, and what is left (or how much it went over).
class _BudgetCategoryCard extends StatelessWidget {
  const _BudgetCategoryCard({
    required this.item,
    required this.currency,
    required this.onTap,
  });
  final BudgetItemWithSpent item;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasLimit = item.item.limit > 0;
    final color = item.isOver
        ? AppColors.negative
        : item.isWarning
        ? AppColors.warning
        : item.item.color;
    final overBy = item.isOver
        ? subtractCash(item.spent, item.item.limit)
        : 0.0;
    final pct = hasLimit
        ? ((cashRatio(item.spent, item.item.limit) ?? 0) * 100).round()
        : 0;

    return VxSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VxRing(
                fraction: hasLimit ? item.ratio : 0,
                size: 58,
                stroke: 6,
                color: color,
                child: Icon(item.item.icon, size: 22, color: item.item.color),
              ),
              const Spacer(),
              if (hasLimit)
                Text(
                  '$pct%',
                  style: AppTypography.labelL.copyWith(
                    color: item.isOver || item.isWarning
                        ? color
                        : c.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            item.item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            !hasLimit
                ? '${pmask(formatAmount(item.spent, symbol: currency))} gastado'
                : item.isOver
                ? 'Te pasaste ${pmask(formatAmount(overBy, symbol: currency))}'
                : '${pmask(formatAmount(item.remaining, symbol: currency))} restantes',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyS.copyWith(
              color: item.isOver ? AppColors.negative : c.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Edit limit sheet ─────────────────────────────────────────────────────────

class _EditLimitSheet extends ConsumerStatefulWidget {
  const _EditLimitSheet({
    required this.item,
    required this.onSave,
    required this.onDelete,
  });
  final BudgetItem item;
  final Future<void> Function(double) onSave;
  final Future<void> Function() onDelete;

  @override
  ConsumerState<_EditLimitSheet> createState() => _EditLimitSheetState();
}

class _EditLimitSheetState extends ConsumerState<_EditLimitSheet> {
  late final TextEditingController _limitCtrl;
  final FocusNode _focusNode = FocusNode();
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _limitCtrl = TextEditingController(
      text: widget.item.limit > 0 ? widget.item.limit.toStringAsFixed(0) : '',
    );
    _expanded = widget.item.limit > 0;
  }

  @override
  void dispose() {
    _limitCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final limit = _expanded
        ? (double.tryParse(_limitCtrl.text.replaceAll(',', '.')) ?? 0.0)
        : 0.0;
    await widget.onSave(limit);
    Haptics.mediumImpact();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return VxFormSheet(
      title: item.name,
      subtitle: 'Presupuesto',
      primaryLabel: 'Guardar',
      onPrimary: _submit,
      footer: TextButton(
        onPressed: () {
          Haptics.heavyImpact();
          widget.onDelete();
          Navigator.of(context).pop();
        },
        child: Text(
          'Eliminar del presupuesto',
          style: AppTypography.labelL.copyWith(
            color: AppColors.negative,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      children: [
        Center(child: VxGlyph(item.icon, color: item.color, size: 64)),
        AnimatedSize(
          duration: AppMotion.enabled
              ? const Duration(milliseconds: 200)
              : Duration.zero,
          curve: Curves.easeOut,
          child: _expanded
              ? VxAmountInput(
                  controller: _limitCtrl,
                  focusNode: _focusNode,
                  currency: ref.watch(currencySymbolProvider),
                  label: 'Límite mensual',
                  autofocus: widget.item.limit == 0,
                )
              : const SizedBox(width: double.infinity, height: AppSpacing.md),
        ),
        VxFormSection(
          footer: _expanded
              ? 'Con las alertas de presupuesto activadas, Vexa te avisa al llegar al 80 %.'
              : 'Sin límite: la categoría solo muestra lo que llevas gastado.',
          children: [
            VxFormSwitchRow(
              icon: Icons.speed_rounded,
              label: 'Presupuesto mensual',
              value: _expanded,
              onChanged: (v) {
                setState(() => _expanded = v);
                if (v) Future.microtask(() => _focusNode.requestFocus());
              },
            ),
          ],
        ),
      ],
    );
  }
}

// ── Add budget button ─────────────────────────────────────────────────────────

/// The last grid tile: same shape as a budget, with a "+" in the ring.
class _AddBudgetButton extends StatelessWidget {
  const _AddBudgetButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.ink(0.18), width: 1.5),
            ),
            child: Icon(Icons.add_rounded, size: 26, color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Nuevo',
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'presupuesto',
            style: AppTypography.bodyS.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Category picker sheet ─────────────────────────────────────────────────────

class _CategoryPickerSheet extends ConsumerStatefulWidget {
  const _CategoryPickerSheet({
    required this.onSave,
    required this.existingCategoryIds,
  });
  final Future<void> Function(BudgetItem) onSave;
  final Set<String> existingCategoryIds;

  @override
  ConsumerState<_CategoryPickerSheet> createState() =>
      _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends ConsumerState<_CategoryPickerSheet>
    with SingleTickerProviderStateMixin {
  WalletCategory? _selected;
  final _limitCtrl = TextEditingController();
  bool _limitExpanded = false;
  late AnimationController _scaleCtrl;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.97,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _limitCtrl.dispose();
    _scaleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cat = _selected;
    if (cat == null) return;
    final limit = _limitExpanded
        ? (double.tryParse(_limitCtrl.text.replaceAll(',', '.')) ?? 0.0)
        : 0.0;
    await widget.onSave(
      BudgetItem(
        id: generateId(),
        name: cat.name,
        icon: cat.icon,
        color: cat.color,
        category: cat.id,
        limit: limit,
      ),
    );
    Haptics.mediumImpact();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final categories = ref.watch(walletCategoriesProvider);

    final expense =
        categories
            .where((cat) => cat.type == WalletCategoryType.expense)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final income =
        categories
            .where((cat) => cat.type == WalletCategoryType.income)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final all = [...expense, ...income];

    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.cardRadiusL),
        ),
        color: c.surface,
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.textTertiary.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                8,
                AppSpacing.screenPadding,
                0,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 30),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: c.glassMedium,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Seleccionar categoría',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                12,
                AppSpacing.screenPadding,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category list
                  ...all.map((cat) {
                    final alreadyAdded = widget.existingCategoryIds.contains(
                      cat.id,
                    );
                    final isSelected = _selected?.id == cat.id;
                    return GestureDetector(
                      onTap: alreadyAdded
                          ? null
                          : () {
                              Haptics.selectionClick();
                              setState(() {
                                _selected = isSelected ? null : cat;
                                if (!isSelected) _limitExpanded = false;
                              });
                            },
                      child: Opacity(
                        opacity: alreadyAdded ? 0.38 : 1.0,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.md,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? cat.color.withValues(alpha: 0.1)
                                : c.card,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.cardRadius,
                            ),
                            border: Border.all(
                              color: isSelected
                                  ? cat.color.withValues(alpha: 0.4)
                                  : c.glassBorder,
                              width: isSelected ? 1.5 : 0.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              VxGlyph(cat.icon, color: cat.color, size: 34),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.name,
                                      style: AppTypography.labelL.copyWith(
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      alreadyAdded
                                          ? 'Ya en presupuesto'
                                          : cat.type.label,
                                      style: AppTypography.labelS.copyWith(
                                        color: c.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: cat.color,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: AppSpacing.sm),
                  // Limit field — only visible when a category is selected
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: _selected == null
                        ? const SizedBox.shrink()
                        : _limitExpanded
                        ? VxGlass(
                            radius: AppSpacing.cardRadius,
                            shadow: false,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Icon(
                                    Icons.attach_money_rounded,
                                    size: 15,
                                    color: c.textTertiary,
                                  ),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _limitCtrl,
                                    autofocus: true,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'ej. 200',
                                      hintStyle: TextStyle(
                                        fontSize: 14,
                                        color: c.textTertiary,
                                      ),
                                      border: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 12,
                                          ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _limitExpanded = false),
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 15,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : GestureDetector(
                            onTap: () => setState(() => _limitExpanded = true),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 13,
                                    color: c.textTertiary,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '+ Límite mensual',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  // Save button — disabled until a category is picked
                  ScaleTransition(
                    scale: _scaleCtrl,
                    child: GestureDetector(
                      onTapDown: _selected != null
                          ? (_) => _scaleCtrl.reverse()
                          : null,
                      onTapUp: _selected != null
                          ? (_) {
                              _scaleCtrl.forward();
                              _submit();
                            }
                          : null,
                      onTapCancel: _selected != null
                          ? () => _scaleCtrl.forward()
                          : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 46,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: _selected != null
                              ? LinearGradient(
                                  colors: [
                                    AppColors.emerald,
                                    AppColors.emeraldDim,
                                  ],
                                )
                              : null,
                          color: _selected == null ? c.glass : null,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.cardRadius,
                          ),
                          border: _selected == null
                              ? Border.all(color: c.glassBorder, width: 0.5)
                              : null,
                          boxShadow: _selected != null
                              ? [
                                  BoxShadow(
                                    color: AppColors.emerald.withValues(
                                      alpha: 0.28,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 5),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              color: _selected != null
                                  ? Colors.white
                                  : c.textTertiary,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Guardar',
                              style: TextStyle(
                                color: _selected != null
                                    ? Colors.white
                                    : c.textTertiary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
