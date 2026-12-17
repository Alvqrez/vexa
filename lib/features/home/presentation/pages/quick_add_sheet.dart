import 'dart:math' as math;
import '../../../../shared/design_system/vx_dialogs.dart';
import '../widgets/funds_guard.dart';
import '../../../../core/money/cash_money.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_curves.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/amount_formatter.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../../shared/widgets/numeric_keypad.dart';
import '../../../gamification/presentation/providers/gamification_provider.dart';
import '../../../wallet/domain/models/subcategory.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/subcategories_provider.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../wallet/presentation/widgets/subcategory_form_sheet.dart';
import '../../domain/models/account.dart';
import '../../domain/models/transaction.dart';
import '../../domain/quick_add_logic.dart';
import '../providers/home_provider.dart';
import 'category_picker_sheet.dart';

/// What the quick-add page returns when it closes.
sealed class QuickAddOutcome {
  const QuickAddOutcome();
}

/// The movement was saved.
class QuickAddSaved extends QuickAddOutcome {
  const QuickAddSaved();
}

/// Registro rápido, full screen (Apple Cash style): a large amount in the
/// middle, a borderless keypad, and the category and account as chips.
/// Date is today, the account is the last one used, the type is expense.
/// Saving without a category opens the full category picker first.
class QuickAddPage extends ConsumerStatefulWidget {
  const QuickAddPage({
    super.key,
    this.initialType = TransactionType.expense,
    this.initialAccountId,
    this.onTransfer,
    this.onGoal,
    this.onSubscription,
    this.onMoreDetails,
  });

  final TransactionType initialType;
  final String? initialAccountId;

  /// Secondary flows; the shell injects them and runs them after this page
  /// closes.
  final VoidCallback? onTransfer;
  final VoidCallback? onGoal;
  final VoidCallback? onSubscription;

  /// Opens the full form with the current state.
  final void Function(
    TransactionType type,
    String amount,
    String? categoryId,
    String? subcategoryId,
  )?
  onMoreDetails;

  /// Slides up from the bottom and fades in.
  static Route<QuickAddOutcome> route({
    TransactionType initialType = TransactionType.expense,
    String? initialAccountId,
    VoidCallback? onTransfer,
    VoidCallback? onGoal,
    VoidCallback? onSubscription,
    void Function(TransactionType, String, String?, String?)? onMoreDetails,
  }) {
    final animate = AppMotion.enabled;
    return PageRouteBuilder<QuickAddOutcome>(
      fullscreenDialog: true,
      opaque: true,
      transitionDuration: animate
          ? const Duration(milliseconds: 420)
          : Duration.zero,
      reverseTransitionDuration: animate
          ? const Duration(milliseconds: 280)
          : Duration.zero,
      pageBuilder: (_, _, _) => QuickAddPage(
        initialType: initialType,
        initialAccountId: initialAccountId,
        onTransfer: onTransfer,
        onGoal: onGoal,
        onSubscription: onSubscription,
        onMoreDetails: onMoreDetails,
      ),
      transitionsBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: AppCurves.spring,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  ConsumerState<QuickAddPage> createState() => _QuickAddPageState();
}

class _QuickAddPageState extends ConsumerState<QuickAddPage>
    with SingleTickerProviderStateMixin {
  late TransactionType _type;
  final _amount = ValueNotifier<String>('');
  String? _categoryId;
  String? _subcategoryId;
  String? _accountId;
  bool _isSubmitting = false;

  /// Horizontal shake of the amount when it is missing.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final accounts = ref.read(accountsProvider);
    final candidate = widget.initialAccountId;
    _accountId = candidate != null && accounts.any((a) => a.id == candidate)
        ? candidate
        : accounts.firstOrNull?.id;
  }

  @override
  void dispose() {
    _amount.dispose();
    _shake.dispose();
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  List<WalletCategory> _categoriesFor(TransactionType type) {
    final catType = type == TransactionType.income
        ? WalletCategoryType.income
        : WalletCategoryType.expense;
    final cats =
        ref
            .read(walletCategoriesProvider)
            .where((c) => c.type == catType)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    // Most used in the last 90 days first.
    final since = DateTime.now().subtract(const Duration(days: 90));
    final uses = ref
        .read(transactionsProvider)
        .where((t) => t.type == type && t.date.isAfter(since))
        .map((t) => t.category);
    final order = orderByUse([for (final c in cats) c.id], uses);
    final byId = {for (final c in cats) c.id: c};
    return [for (final id in order) byId[id]!];
  }

  WalletCategory? get _selectedCategory {
    final id = _categoryId;
    if (id == null) return null;
    return ref
        .read(walletCategoriesProvider)
        .where((c) => c.id == id)
        .firstOrNull;
  }

  void _switchType(TransactionType type) {
    if (_type == type) return;
    Haptics.selectionClick();
    setState(() {
      _type = type;
      _categoryId = null;
      _subcategoryId = null;
    });
  }

  void _selectCategory(WalletCategory cat, [Subcategory? sub]) {
    Haptics.selectionClick();
    setState(() {
      if (_categoryId != cat.id) _subcategoryId = null;
      _categoryId = cat.id;
      if (sub != null) _subcategoryId = sub.id;
    });
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<CategorySelection?> _openAllCategories() {
    Haptics.selectionClick();
    return showModalBottomSheet<CategorySelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      enableDrag: false,
      builder: (_) => CategoryPickerSheet(
        initialType: _type,
        selectedCategoryId: _categoryId,
        selectedSubcategoryId: _subcategoryId,
      ),
    );
  }

  Future<void> _pickFromAll() async {
    final result = await _openAllCategories();
    if (result == null || !mounted) return;
    setState(() {
      _type = result.category.type == WalletCategoryType.income
          ? TransactionType.income
          : TransactionType.expense;
      _categoryId = result.category.id;
      _subcategoryId = result.subcategory?.id;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final amountStr = _amount.value;
    final amount = double.tryParse(amountStr);
    if (amount == null || amount <= 0) {
      Haptics.heavyImpact();
      if (AppMotion.enabled) _shake.forward(from: 0);
      await showVxCannot(
        context,
        title: 'Falta el monto',
        message: 'Escribe un monto mayor a cero.',
      );
      return;
    }
    if (_selectedCategory == null) {
      await _pickFromAll();
      if (!mounted || _selectedCategory == null) return;
    }
    final cat = _selectedCategory!;
    if (_type == TransactionType.expense && _accountId != null) {
      final account = ref
          .read(accountsProvider)
          .where((a) => a.id == _accountId)
          .firstOrNull;
      if (account != null &&
          !await ensureFunds(
            context,
            ref,
            account: account,
            outflow: roundCash(amount),
            action: 'registrar un gasto de',
          )) {
        return;
      }
      if (!mounted) return;
    }

    _isSubmitting = true;
    try {
      final navigator = Navigator.of(context);
      final sub = resolveSubcategory(
        _subcategoryId,
        ref.read(subcategoriesProvider),
      );
      final validSub = sub != null && sub.categoryId == cat.id ? sub : null;

      final transaction = Transaction(
        id: generateId(),
        merchant: validSub?.name ?? cat.name,
        amount: amount,
        type: _type,
        category: cat.id,
        subcategoryId: validSub?.id,
        date: DateTime.now(),
        accountId: _accountId,
      );
      await ref.read(transactionsProvider.notifier).add(transaction);
      await ref.read(streakProvider.notifier).recordTransaction();
      if (_accountId != null) {
        await LocalPrefsService.setString('last_account_id', _accountId!);
      }

      Haptics.mediumImpact();
      if (!mounted) return;
      ref.read(newTransactionIdsProvider.notifier).state = {transaction.id};
      navigator.pop(const QuickAddSaved());
      ref.read(fabPulseProvider.notifier).state++;
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _closeThen(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  Future<void> _openMore() async {
    Haptics.selectionClick();
    final c = context.colors;
    final options = <(IconData, String, VoidCallback)>[
      if (widget.onTransfer != null)
        (
          Icons.compare_arrows_rounded,
          'Transferencia entre cuentas',
          widget.onTransfer!,
        ),
      if (widget.onGoal != null)
        (Icons.flag_rounded, 'Nueva meta', widget.onGoal!),
      if (widget.onSubscription != null)
        (Icons.autorenew_rounded, 'Nueva suscripción', widget.onSubscription!),
      if (widget.onMoreDetails != null)
        (
          Icons.tune_rounded,
          'Más detalles (fecha, nota, cuenta)',
          () => widget.onMoreDetails!(
            _type,
            _amount.value,
            _categoryId,
            _subcategoryId,
          ),
        ),
    ];
    final picked = await showModalBottomSheet<VoidCallback>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _Sheet(
        title: 'Más opciones',
        children: [
          for (final (icon, label, action) in options)
            _SheetRow(
              leading: VxGlyph(icon, color: c.textSecondary, size: 34),
              label: label,
              onTap: () => Navigator.of(sheetCtx).pop(action),
            ),
        ],
      ),
    );
    if (picked != null && mounted) _closeThen(picked);
  }

  Future<void> _openAccountPicker() async {
    Haptics.selectionClick();
    final accounts = ref.read(accountsProvider);
    final c = context.colors;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _Sheet(
        title: 'Cuenta',
        children: [
          for (final a in accounts)
            _SheetRow(
              leading: VxGlyph(a.icon.iconData, color: a.color, size: 34),
              label: a.name,
              trailing: a.id == _accountId
                  ? Icon(
                      Icons.check_circle_rounded,
                      size: 20,
                      color: AppColors.accent,
                    )
                  : Icon(Icons.circle_outlined, size: 20, color: c.ink(0.2)),
              onTap: () => Navigator.of(sheetCtx).pop(a.id),
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      Haptics.selectionClick();
      setState(() => _accountId = picked);
    }
  }

  /// Long press on a category chip: pick a subcategory or create one.
  Future<void> _openSubcategories(WalletCategory cat) async {
    Haptics.mediumImpact();
    final subs = ref.read(subcategoriesByCategoryProvider(cat.id));
    final selected = await showModalBottomSheet<Object?>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _Sheet(
        title: cat.name,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenPadding,
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _CategoryChip(
                  icon: cat.icon,
                  label: 'Sin subcategoría',
                  color: cat.color,
                  selected: _categoryId == cat.id && _subcategoryId == null,
                  onTap: () => Navigator.of(sheetCtx).pop('none'),
                ),
                for (final s in subs)
                  _CategoryChip(
                    icon: s.icon,
                    label: s.name,
                    color: s.effectiveColor(cat.color),
                    selected: _subcategoryId == s.id,
                    onTap: () => Navigator.of(sheetCtx).pop(s),
                  ),
                _CategoryChip(
                  icon: Icons.add_rounded,
                  label: 'Nueva',
                  color: cat.color,
                  selected: false,
                  onTap: () => Navigator.of(sheetCtx).pop('create'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (selected == 'none') {
      setState(() {
        _categoryId = cat.id;
        _subcategoryId = null;
      });
    } else if (selected == 'create') {
      final created = await SubcategoryFormSheet.show(context, category: cat);
      if (created != null && mounted) _selectCategory(cat, created);
    } else if (selected is Subcategory) {
      _selectCategory(cat, selected);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final currency = ref.watch(currencySymbolProvider);
    final accounts = ref.watch(accountsProvider);
    ref.watch(walletCategoriesProvider);
    final cats = _categoriesFor(_type);
    final selected = _selectedCategory;
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    final activeSub = selected == null
        ? null
        : resolveSubcategory(_subcategoryId, ref.watch(subcategoriesProvider));
    final subLabel = activeSub != null && activeSub.categoryId == selected?.id
        ? activeSub.name
        : null;
    final keyHeight = MediaQuery.sizeOf(context).height < 720 ? 52.0 : 60.0;

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxBackdrop(anchor: VxAuroraAnchor.center),
          SafeArea(
            child: Column(
              children: [
                // ── Top bar ──────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.sm,
                    AppSpacing.screenPadding,
                    0,
                  ),
                  child: Row(
                    children: [
                      _CircleButton(
                        icon: Icons.close_rounded,
                        label: 'Cerrar',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(
                        child: Center(
                          child: SizedBox(
                            width: 200,
                            child: VxSegmented<TransactionType>(
                              segments: const [
                                (TransactionType.expense, 'Gasto'),
                                (TransactionType.income, 'Ingreso'),
                              ],
                              selected: _type,
                              onChanged: _switchType,
                            ),
                          ),
                        ),
                      ),
                      _CircleButton(
                        icon: Icons.more_horiz_rounded,
                        label: 'Más opciones',
                        onTap: _openMore,
                      ),
                    ],
                  ),
                ),

                // ── Amount ──────────────────────────────────────────────
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenPadding,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CategoryCaption(
                          category: selected,
                          subLabel: subLabel,
                          type: _type,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AnimatedBuilder(
                          animation: _shake,
                          builder: (_, child) => Transform.translate(
                            offset: Offset(
                              math.sin(_shake.value * math.pi * 6) *
                                  10 *
                                  (1 - _shake.value),
                              0,
                            ),
                            child: child,
                          ),
                          child: ValueListenableBuilder<String>(
                            valueListenable: _amount,
                            builder: (_, raw, _) =>
                                _AmountDisplay(raw: raw, currency: currency),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _AccountPill(
                          name: account?.name ?? 'Sin cuenta',
                          icon:
                              account?.icon.iconData ??
                              Icons.account_balance_wallet_rounded,
                          color: account?.color ?? c.textTertiary,
                          onTap: _openAccountPicker,
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Categories ──────────────────────────────────────────
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenPadding,
                    ),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      for (final cat in cats.take(10)) ...[
                        _CategoryChip(
                          icon: cat.icon,
                          label: cat.name,
                          color: cat.color,
                          selected: cat.id == _categoryId,
                          onTap: () => _selectCategory(cat),
                          onLongPress: () => _openSubcategories(cat),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      _CategoryChip(
                        icon: Icons.grid_view_rounded,
                        label: 'Todas',
                        color: c.textSecondary,
                        selected: false,
                        onTap: _pickFromAll,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ── Keypad + save ───────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding,
                  ),
                  child: ValueListenableBuilder<String>(
                    valueListenable: _amount,
                    builder: (_, raw, _) => NumericKeypad(
                      value: raw,
                      onValueChanged: (v) => _amount.value = v,
                      onConfirm: _submit,
                      currencySymbol: currency,
                      keyHeight: keyHeight,
                      confirmHeight: 54,
                      plain: true,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pieces ────────────────────────────────────────────────────────────────────

class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({required this.raw, required this.currency});

  final String raw;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final split = splitAmount(raw);
    final empty = raw.isEmpty;
    final main = empty ? c.ink(0.35) : c.textPrimary;
    return Semantics(
      label: 'Monto $currency${split.integer}${split.decimal}',
      child: SizedBox(
        height: 84,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                currency,
                style: AppTypography.hero.copyWith(
                  fontSize: 44,
                  color: c.textSecondary,
                  height: 1,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                split.integer,
                style: AppTypography.hero.copyWith(
                  fontSize: 76,
                  color: main,
                  height: 1,
                ),
              ),
              Text(
                split.decimal,
                style: AppTypography.hero.copyWith(
                  fontSize: 56,
                  color: empty ? c.ink(0.25) : c.cents,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryCaption extends StatelessWidget {
  const _CategoryCaption({
    required this.category,
    required this.subLabel,
    required this.type,
  });

  final WalletCategory? category;
  final String? subLabel;
  final TransactionType type;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cat = category;
    final dur = AppMotion.enabled
        ? const Duration(milliseconds: 240)
        : Duration.zero;
    return AnimatedSwitcher(
      duration: dur,
      child: cat == null
          ? Text(
              type == TransactionType.expense ? 'Nuevo gasto' : 'Nuevo ingreso',
              key: const ValueKey('none'),
              style: AppTypography.labelL.copyWith(color: c.textTertiary),
            )
          : Row(
              key: ValueKey('${cat.id}-$subLabel'),
              mainAxisSize: MainAxisSize.min,
              children: [
                VxGlyph(cat.icon, color: cat.color, size: 28),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    subLabel == null ? cat.name : '${cat.name} · $subLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelL.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _AccountPill extends StatelessWidget {
  const _AccountPill({
    required this.name,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxPressable(
      onTap: onTap,
      semanticLabel: 'Cuenta: $name',
      child: VxGlass(
        role: VxGlassRole.control,
        radius: 20,
        shadow: false,
        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              name,
              style: AppTypography.labelM.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more_rounded, size: 16, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dur = AppMotion.enabled
        ? const Duration(milliseconds: 180)
        : Duration.zero;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: dur,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.18) : c.ink(0.07),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.55) : c.ink(0.10),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: selected ? color : c.textSecondary),
              const SizedBox(width: 6),
              ExcludeSemantics(
                child: Text(
                  label,
                  style: AppTypography.labelM.copyWith(
                    color: selected ? c.textPrimary : c.textSecondary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return VxPressable(
      onTap: onTap,
      semanticLabel: label,
      child: VxGlass(
        role: VxGlassRole.control,
        shape: BoxShape.circle,
        shadow: false,
        child: SizedBox.square(
          dimension: 44,
          child: Icon(icon, size: 22, color: context.colors.textPrimary),
        ),
      ),
    );
  }
}

/// Glass bottom sheet with a title and rows.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: VxSheetSurface(
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const DragHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    4,
                    AppSpacing.screenPadding,
                    AppSpacing.md,
                  ),
                  child: Text(
                    title,
                    style: AppTypography.headingM.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: children,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.leading,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  final Widget leading;
  final String label;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenPadding,
          vertical: 10,
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyL.copyWith(color: c.textPrimary),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
