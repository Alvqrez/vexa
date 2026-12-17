import 'package:flutter/material.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../../shared/widgets/numeric_keypad.dart';
import '../../domain/models/recurring_transaction.dart';
import '../../domain/models/transaction.dart';
import '../../domain/models/account.dart';
import '../../domain/recurring_summary.dart';
import '../../../../core/utils/due_label.dart';
import 'package:intl/intl.dart';
import '../providers/home_provider.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';

// ── Provider ──────────────────────────────────────────────────────────────────

final recurringListProvider =
    StateNotifierProvider<_RecurringListNotifier, List<RecurringTransaction>>(
      (ref) => _RecurringListNotifier(),
    );

class _RecurringListNotifier extends StateNotifier<List<RecurringTransaction>> {
  _RecurringListNotifier() : super(const []) {
    _load();
  }

  Future<void> _load() async {
    state = await RecurringTransaction.loadAll();
  }

  Future<void> add(RecurringTransaction r) async {
    state = [r, ...state];
    await RecurringTransaction.saveAll(state);
  }

  Future<void> remove(String id) async {
    state = state.where((r) => r.id != id).toList();
    await RecurringTransaction.saveAll(state);
  }

  Future<void> update(RecurringTransaction r) async {
    state = state.map((x) => x.id == r.id ? r : x).toList();
    await RecurringTransaction.saveAll(state);
  }

  Future<void> refresh() async => state = await RecurringTransaction.loadAll();
}

// ── Page ──────────────────────────────────────────────────────────────────────

class RecurringTransactionsPage extends ConsumerWidget {
  const RecurringTransactionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final items = ref.watch(recurringListProvider);
    final accounts = ref.watch(accountsProvider);

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: Column(
              children: [
                VxPageHeader(
                  title: 'Recurrentes',
                  trailing: VxCircleButton(
                    icon: Icons.add_rounded,
                    label: 'Nueva recurrente',
                    onTap: () => _showRecurringForm(context, ref, accounts),
                  ),
                ),
                Expanded(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      AppSpacing.xxxl,
                    ),
                    children: [
                      if (items.isEmpty)
                        VxEmptyState(
                          icon: Icons.event_repeat_rounded,
                          color: AppColors.petroleum,
                          title: 'Sin recurrentes',
                          message:
                              'Tu renta, tu sueldo o el transporte diario: se registran solos cuando abres la app.',
                          actionLabel: 'Agregar recurrente',
                          onAction: () =>
                              _showRecurringForm(context, ref, accounts),
                        )
                      else ...[
                        _RecurringSummary(items: items),
                        const SizedBox(height: AppSpacing.xl),
                        _RecurringLists(items: items),
                      ],
                    ],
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

void _showRecurringForm(
  BuildContext context,
  WidgetRef ref,
  List<Account> accounts, {
  RecurringTransaction? existing,
}) {
  Haptics.lightImpact();
  // Read now: the caller (e.g. the detail sheet) may be gone when it closes.
  final notifier = ref.read(recurringListProvider.notifier);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => _RecurringFormSheet(accounts: accounts, existing: existing),
  ).then((_) => notifier.refresh());
}

/// "semanal × 2 (L-M-X)".
String _recurringFreqLabel(RecurringTransaction item) {
  const names = ['', 'L', 'M', 'X', 'J', 'V', 'S', 'D'];
  final f = item.frequency.label;
  final t = item.timesPerOccurrence;
  final d = item.weekDays;
  final daysLabel = d != null && d.isNotEmpty
      ? ' (${d.map((x) => (x >= 1 && x <= 7) ? names[x] : '?').join('-')})'
      : '';
  return '$f${t > 1 ? ' × $t' : ''}$daysLabel';
}

// ── Summary ───────────────────────────────────────────────────────────────────

class _RecurringSummary extends ConsumerWidget {
  const _RecurringSummary({required this.items});
  final List<RecurringTransaction> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final totals = recurringMonthlyTotals(items);
    final active = items.where((r) => r.isActive).length;
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));

    return VxSummaryCard(
      eyebrow: 'Neto al mes',
      amount: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: VxAmount(
              totals.net,
              colorBySign: true,
              style: AppTypography.hero.copyWith(fontSize: 40, height: 1.05),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const VxProvenanceBadge(DataProvenance.estimated),
        ],
      ),
      caption:
          '$active ${active == 1 ? 'regla activa' : 'reglas activas'} · se registran al abrir la app',
      stats: [
        VxSummaryStat(
          'Entra',
          money(totals.income),
          color: totals.income > 0 ? AppColors.positive : null,
        ),
        VxSummaryStat(
          'Sale',
          money(totals.expense),
          color: totals.expense > 0 ? AppColors.negative : null,
        ),
      ],
      footer: Text(
        'Promedio mensual según la frecuencia de cada regla; los meses no tienen los mismos días.',
        style: AppTypography.labelS.copyWith(color: c.textTertiary),
      ),
    );
  }
}

// ── Lists ─────────────────────────────────────────────────────────────────────

class _RecurringLists extends StatelessWidget {
  const _RecurringLists({required this.items});
  final List<RecurringTransaction> items;

  @override
  Widget build(BuildContext context) {
    final groups = groupRecurring(items, DateTime.now());
    final sections = <Widget>[
      if (groups.soon.isNotEmpty)
        _RecurringGroup(title: 'Próximos 7 días', items: groups.soon),
      if (groups.later.isNotEmpty)
        _RecurringGroup(title: 'Más adelante', items: groups.later),
      if (groups.paused.isNotEmpty)
        _RecurringGroup(title: 'En pausa', items: groups.paused),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xl),
          sections[i],
        ],
      ],
    );
  }
}

class _RecurringGroup extends ConsumerWidget {
  const _RecurringGroup({required this.title, required this.items});
  final String title;
  final List<RecurringTransaction> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final cats = ref.watch(walletCategoriesProvider);
    final accounts = ref.watch(accountsProvider);
    final now = DateTime.now();
    return VxSettingsSection(
      title: title,
      trailingTitle: '${items.length}',
      dividerIndent: kVxItemDividerIndent,
      children: [
        for (final r in items)
          Builder(
            builder: (context) {
              final cat = resolveCategory(r.category, cats);
              final isIncome = r.type == TransactionType.income.name;
              final account = accounts
                  .where((a) => a.id == r.accountId)
                  .firstOrNull;
              return VxItemRow(
                icon: cat.icon,
                color: cat.color,
                title: r.merchant,
                subtitle: [
                  r.isActive ? dueLabel(r.nextDate, now) : 'En pausa',
                  _recurringFreqLabel(r),
                  if (account != null) account.name,
                ].join(' · '),
                amount: maskMoney(
                  hide,
                  formatAmount(
                    isIncome ? r.amount : -r.amount,
                    symbol: sym,
                    signed: true,
                  ),
                ),
                amountColor: isIncome ? AppColors.positive : null,
                dimmed: !r.isActive,
                onTap: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  useSafeArea: true,
                  builder: (_) => _RecurringDetailSheet(itemId: r.id),
                ),
              );
            },
          ),
      ],
    );
  }
}

// ── Detail sheet ──────────────────────────────────────────────────────────────

class _RecurringDetailSheet extends ConsumerWidget {
  const _RecurringDetailSheet({required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final item = ref
        .watch(recurringListProvider)
        .where((x) => x.id == itemId)
        .firstOrNull;
    if (item == null) return const SizedBox.shrink();
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final cats = ref.watch(walletCategoriesProvider);
    final accounts = ref.watch(accountsProvider);
    final cat = resolveCategory(item.category, cats);
    final account = accounts.where((a) => a.id == item.accountId).firstOrNull;
    final isIncome = item.type == TransactionType.income.name;
    String money(double v, {bool signed = false}) =>
        maskMoney(hide, formatAmount(v, symbol: sym, signed: signed));

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: VxSheetSurface(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: DragHandle()),
                const SizedBox(height: AppSpacing.lg),
                Center(child: VxGlyph(cat.icon, color: cat.color, size: 72)),
                const SizedBox(height: AppSpacing.md),
                Text(
                  item.merchant,
                  textAlign: TextAlign.center,
                  style: AppTypography.headingM.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  money(isIncome ? item.amount : -item.amount, signed: true),
                  textAlign: TextAlign.center,
                  style: AppTypography.headingL.copyWith(
                    color: isIncome ? AppColors.positive : c.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '≈ ${money(recurringMonthlyAmount(item))} al mes',
                  textAlign: TextAlign.center,
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
                const SizedBox(height: AppSpacing.xl),
                VxGlass(
                  child: Column(
                    children: [
                      VxInfoRow(
                        label: 'Frecuencia',
                        value: _recurringFreqLabel(item),
                      ),
                      const VxRowDivider(),
                      VxInfoRow(
                        label: item.isActive ? 'Próxima' : 'Estado',
                        value: item.isActive
                            ? '${DateFormat("d 'de' MMMM yyyy", 'es').format(item.nextDate)} · ${dueLabel(item.nextDate, DateTime.now())}'
                            : 'En pausa',
                      ),
                      const VxRowDivider(),
                      VxInfoRow(label: 'Categoría', value: cat.name),
                      if (account != null) ...[
                        const VxRowDivider(),
                        VxInfoRow(label: 'Cuenta', value: account.name),
                      ],
                      if (item.note != null &&
                          item.note!.trim().isNotEmpty) ...[
                        const VxRowDivider(),
                        VxInfoRow(
                          label: 'Nota',
                          value: item.note!,
                          multiline: true,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                VxSettingsSection(
                  children: [
                    VxSettingsRow(
                      icon: Icons.edit_rounded,
                      label: 'Editar recurrente',
                      color: AppColors.petroleum,
                      onTap: () {
                        Navigator.of(context).pop();
                        _showRecurringForm(
                          context,
                          ref,
                          accounts,
                          existing: item,
                        );
                      },
                    ),
                    VxSettingsRow(
                      icon: Icons.delete_outline_rounded,
                      label: 'Eliminar recurrente',
                      color: AppColors.negative,
                      destructive: true,
                      onTap: () {
                        final notifier = ref.read(
                          recurringListProvider.notifier,
                        );
                        Navigator.of(context).pop();
                        notifier.remove(item.id);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Form sheet (create / edit) ────────────────────────────────────────────────

class _RecurringFormSheet extends ConsumerStatefulWidget {
  const _RecurringFormSheet({required this.accounts, this.existing});
  final List<Account> accounts;
  final RecurringTransaction? existing;

  @override
  ConsumerState<_RecurringFormSheet> createState() =>
      _RecurringFormSheetState();
}

class _RecurringFormSheetState extends ConsumerState<_RecurringFormSheet> {
  late final TextEditingController _nameCtrl;
  late final ValueNotifier<String> _amountNotifier;
  late TransactionType _type;
  late WalletCategory _cat;
  late RecurrenceFrequency _freq;
  late int _times;
  late final Set<int> _weekDays;
  String? _accountId;
  bool _nameError = false;
  bool _isSubmitting = false;

  static const _dayLabels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  static const _dayNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.merchant ?? '');
    _amountNotifier = ValueNotifier<String>(
      e != null ? e.amount.toStringAsFixed(2) : '',
    );
    _type = e != null
        ? TransactionType.values.firstWhere(
            (t) => t.name == e.type,
            orElse: () => TransactionType.expense,
          )
        : TransactionType.expense;
    final cats = ref.read(walletCategoriesProvider);
    _cat = e != null
        ? resolveCategory(e.category, cats)
        : cats.firstWhere(
            (c) => c.type == WalletCategoryType.expense,
            orElse: () => cats.first,
          );
    _freq = e?.frequency ?? RecurrenceFrequency.daily;
    _times = e?.timesPerOccurrence ?? 1;
    _weekDays = e?.weekDays != null
        ? Set<int>.from(e!.weekDays!)
        : {1, 2, 3, 4, 5};
    _accountId =
        e?.accountId ??
        (widget.accounts.isNotEmpty ? widget.accounts.first.id : null);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountNotifier.dispose();
    super.dispose();
  }

  Color get _typeColor =>
      _type == TransactionType.income ? AppColors.positive : AppColors.negative;

  Future<void> _pickCategory(List<WalletCategory> cats) async {
    final id = await showVxOptions<String>(
      context,
      title: 'Categoría',
      selected: _cat.id,
      options: [
        for (final cat in cats)
          VxOption(cat.id, cat.name, icon: cat.icon, color: cat.color),
      ],
    );
    if (id == null || !mounted) return;
    setState(() => _cat = cats.firstWhere((x) => x.id == id));
  }

  Future<void> _pickFrequency() async {
    final f = await showVxOptions<RecurrenceFrequency>(
      context,
      title: 'Frecuencia',
      selected: _freq,
      options: [
        for (final f in RecurrenceFrequency.values)
          VxOption(f, f.label, icon: Icons.repeat_rounded),
      ],
    );
    if (f != null && mounted) setState(() => _freq = f);
  }

  Future<void> _pickAccount() async {
    final id = await showVxOptions<String>(
      context,
      title: 'Cuenta',
      selected: _accountId,
      options: [
        for (final a in widget.accounts)
          VxOption(a.id, a.name, icon: a.icon.iconData, color: a.color),
      ],
    );
    if (id != null && mounted) setState(() => _accountId = id);
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final name = _nameCtrl.text.trim();
    final amount = double.tryParse(_amountNotifier.value.replaceAll(',', '.'));
    final nameInvalid = name.isEmpty;
    final amountInvalid = amount == null || amount <= 0;
    if (nameInvalid || amountInvalid) {
      Haptics.heavyImpact();
      setState(() => _nameError = nameInvalid);
      if (mounted) {
        await showVxCannot(
          context,
          title: nameInvalid ? 'Falta el concepto' : 'Falta el monto',
          message: nameInvalid
              ? 'Escribe qué es este movimiento (ej. Gimnasio).'
              : 'Escribe un monto mayor a cero.',
        );
      }
      return;
    }
    setState(() {
      _isSubmitting = true;
      _nameError = false;
    });
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      List<int>? weekDaysValue;
      if (_freq == RecurrenceFrequency.weekly ||
          _freq == RecurrenceFrequency.daily) {
        if (_weekDays.isNotEmpty) {
          final sorted = _weekDays.toList()..sort();
          weekDaysValue = sorted;
        }
      }
      final r = RecurringTransaction(
        id: widget.existing?.id ?? generateId(),
        merchant: name,
        amount: amount,
        type: _type.name,
        category: _cat.id,
        accountId: _accountId,
        frequency: _freq,
        nextDate: widget.existing?.nextDate ?? today,
        timesPerOccurrence: _times,
        weekDays: weekDaysValue,
      );
      if (widget.existing != null) {
        await ref.read(recurringListProvider.notifier).update(r);
      } else {
        await ref.read(recurringListProvider.notifier).add(r);
      }
      Haptics.mediumImpact();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showDays =
        _freq == RecurrenceFrequency.daily ||
        _freq == RecurrenceFrequency.weekly;
    final isEdit = widget.existing != null;
    final c = context.colors;
    final cats = ref.watch(walletCategoriesProvider);
    final currency = ref.watch(currencySymbolProvider);
    final account = widget.accounts
        .where((a) => a.id == _accountId)
        .firstOrNull;

    return VxFormSheet(
      title: isEdit ? 'Editar recurrente' : 'Nueva recurrente',
      help: const VxHelp(
        'Movimientos recurrentes',
        'Cada vez que llega la fecha, Vexa registra el movimiento por ti. Si '
            'la app estuvo cerrada, registra los pendientes con su fecha '
            'real. Puedes pausarlo o borrarlo cuando quieras.',
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenPadding,
        ),
        child: ValueListenableBuilder<String>(
          valueListenable: _amountNotifier,
          builder: (_, raw, _) => NumericKeypad(
            value: raw,
            onValueChanged: (v) => _amountNotifier.value = v,
            confirmColor: AppColors.accent,
            onConfirm: _submit,
            keyHeight: 44,
            confirmHeight: 48,
          ),
        ),
      ),
      children: [
        VxSegmented<TransactionType>(
          segments: const [
            (TransactionType.expense, 'Gasto'),
            (TransactionType.income, 'Ingreso'),
          ],
          selected: _type,
          onChanged: (t) => setState(() => _type = t),
        ),
        ValueListenableBuilder<String>(
          valueListenable: _amountNotifier,
          builder: (_, raw, _) => VxAmountHero(
            raw: raw,
            currency: currency,
            label: _type == TransactionType.income
                ? 'Entra cada vez'
                : 'Sale cada vez',
            color: raw.isEmpty ? null : _typeColor,
          ),
        ),
        VxFormSection(
          dividerIndent: kVxItemDividerIndent - 8,
          children: [
            VxFormTextRow(
              label: 'Concepto',
              controller: _nameCtrl,
              hint: 'ej. Transporte, Gimnasio…',
              errorText: _nameError ? 'Ingresa un concepto.' : null,
              leading: VxGlyph(_cat.icon, color: _cat.color, size: 32),
            ),
            VxSettingsRow(
              icon: Icons.repeat_rounded,
              color: AppColors.accent,
              label: 'Frecuencia',
              value: _freq.label,
              onTap: _pickFrequency,
            ),
          ],
        ),
        if (showDays)
          VxFormSection(
            title: 'Repetición',
            help: const VxHelp(
              'Repetición',
              'Movimientos por fecha: cuántos registra Vexa cada vez que toca '
                  '(por ejemplo, 2 pasajes de transporte al día).\n\n'
                  'Días: en qué días de la semana aplica. Sin días marcados, '
                  'se repite según la frecuencia.',
            ),
            children: [
              VxSettingsRow(
                icon: Icons.exposure_plus_1_rounded,
                color: AppColors.petroleum,
                label: 'Movimientos por fecha',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VxCircleButton(
                      icon: Icons.remove_rounded,
                      label: 'Menos',
                      size: 32,
                      onTap: () {
                        if (_times > 1) setState(() => _times--);
                      },
                    ),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '$_times',
                        textAlign: TextAlign.center,
                        style: AppTypography.headingS.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    VxCircleButton(
                      icon: Icons.add_rounded,
                      label: 'Más',
                      size: 32,
                      onTap: () => setState(() => _times++),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: List.generate(7, (i) {
                    final day = i + 1;
                    final sel = _weekDays.contains(day);
                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: sel,
                        label: _dayNames[i],
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: () {
                            Haptics.selectionClick();
                            setState(() {
                              if (sel) {
                                _weekDays.remove(day);
                              } else {
                                _weekDays.add(day);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: AppMotion.enabled
                                ? const Duration(milliseconds: 160)
                                : Duration.zero,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            height: 38,
                            decoration: BoxDecoration(
                              color: sel ? AppColors.accent : c.ink(0.06),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                _dayLabels[i],
                                style: AppTypography.labelM.copyWith(
                                  color: sel ? Colors.white : c.textSecondary,
                                  fontWeight: sel
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        VxMoreOptions(
          summary: widget.accounts.isNotEmpty
              ? '${_cat.name} · ${account?.name ?? 'Sin cuenta'}'
              : _cat.name,
          label: 'Categoría y cuenta',
          children: [
            VxFormSection(
              dividerIndent: kVxItemDividerIndent - 8,
              children: [
                VxSettingsRow(
                  icon: _cat.icon,
                  color: _cat.color,
                  label: 'Categoría',
                  value: _cat.name,
                  onTap: () => _pickCategory(cats),
                ),
                if (widget.accounts.isNotEmpty)
                  VxSettingsRow(
                    icon:
                        account?.icon.iconData ??
                        Icons.account_balance_wallet_rounded,
                    color: account?.color ?? c.textTertiary,
                    label: 'Cuenta',
                    value: account?.name ?? 'Sin cuenta',
                    onTap: _pickAccount,
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
