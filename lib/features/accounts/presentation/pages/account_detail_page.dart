import 'package:flutter/material.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../home/domain/models/transaction.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../home/domain/models/account.dart';
import '../../../home/presentation/widgets/transaction_item.dart';
import '../../../home/presentation/pages/add_transaction_page.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../home/domain/models/transfer_record.dart';
import '../../../import/domain/import_models.dart' show ImportTargetKind;
import '../../../import/presentation/import_page.dart';
import '../../../home/domain/ledger_math.dart' show sumIncomeExpense;
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import '../../../../core/money/cash_money.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../widgets/account_card.dart';
import '../../domain/account_breakdown.dart';
import '../../../home/domain/day_groups.dart';
import '../../../home/presentation/widgets/transactions_section.dart'
    show DayCard, DayHeader;

/// This month's income / expenses of one account (exact, via ledger math).
final _accountMonthProvider =
    Provider.family<({double income, double expenses}), String>((ref, id) {
      final now = DateTime.now();
      return sumIncomeExpense(
        ref
            .watch(transactionsProvider)
            .where(
              (t) =>
                  t.accountId == id &&
                  t.date.year == now.year &&
                  t.date.month == now.month,
            ),
      );
    });

enum _TxFilter { all, expenses, income, transfers }

class AccountDetailPage extends ConsumerStatefulWidget {
  const AccountDetailPage({super.key, required this.accountId});

  final String accountId;

  @override
  ConsumerState<AccountDetailPage> createState() => _AccountDetailPageState();
}

class _AccountDetailPageState extends ConsumerState<AccountDetailPage> {
  _TxFilter _filter = _TxFilter.all;

  String get accountId => widget.accountId;

  Future<void> _confirmDelete(BuildContext context, Account account) async {
    final ok = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: 'Eliminar cuenta',
      message:
          '¿Eliminar "${account.name}"? Se borrarán también todas sus '
          'transacciones. Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar',
    );
    if (!ok) return;
    await ref.read(accountsProvider.notifier).deleteAccount(accountId);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(accountStatsProvider(accountId));
    final month = ref.watch(_accountMonthProvider(accountId));
    final currency = ref.watch(currencySymbolProvider);
    final allTransfers = ref.watch(transferHistoryProvider);
    final transfers =
        allTransfers
            .where(
              (r) => r.fromAccountId == accountId || r.toAccountId == accountId,
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final txs = switch (_filter) {
      _TxFilter.all => stats.transactions,
      _TxFilter.expenses =>
        stats.transactions.where((t) => !t.isIncome).toList(),
      _TxFilter.income => stats.transactions.where((t) => t.isIncome).toList(),
      _TxFilter.transfers => const <Transaction>[],
    };

    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      VxPageHeader(
                        title: stats.account.name,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        trailing: VxCircleButton(
                          icon: Icons.delete_outline_rounded,
                          label: 'Eliminar cuenta',
                          color: AppColors.negative,
                          onTap: () => _confirmDelete(context, stats.account),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // The card continues the Wallet stack's Hero flight.
                      Hero(
                        tag: accountHeroTag(accountId),
                        child: Material(
                          type: MaterialType.transparency,
                          child: AccountCard(account: stats.account),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Actions
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _CircleAction(
                            icon: Icons.add_rounded,
                            label: 'Agregar',
                            primary: true,
                            onTap: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              useSafeArea: true,
                              builder: (_) => AddTransactionSheet(
                                defaultAccountId: accountId,
                              ),
                            ),
                          ),
                          _CircleAction(
                            icon: Icons.swap_horiz_rounded,
                            label: 'Transferir',
                            onTap: () =>
                                requestShell(ref, ShellRequest.transfer),
                          ),
                          _CircleAction(
                            key: const Key('account-import'),
                            icon: Icons.file_download_outlined,
                            label: 'Importar',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ImportPage(
                                  initialTarget: ImportTargetKind.cash,
                                  initialAccountId: stats.account.id,
                                ),
                              ),
                            ),
                          ),
                          _CircleAction(
                            icon: Icons.tune_rounded,
                            label: 'Ajustar',
                            onTap: () => showVxSheet(
                              context,
                              (_) => _CorrectionSheet(account: stats.account),
                            ),
                          ),
                          _CircleAction(
                            icon: Icons.edit_outlined,
                            label: 'Editar',
                            onTap: () => showVxSheet(
                              context,
                              (_) => _EditAccountSheet(account: stats.account),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // This month: in / out
                      _MonthFlow(
                        income: month.income,
                        expenses: month.expenses,
                      ),
                      const SizedBox(height: 28),

                      // Category breakdown
                      if (stats.transactions.any((t) => !t.isIncome)) ...[
                        const VxSectionHeader(title: 'En qué se va'),
                        _CategoryBreakdown(transactions: stats.transactions),
                        const SizedBox(height: 28),
                      ],

                      const VxSectionHeader(title: 'Movimientos'),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          children: [
                            for (final (f, label) in const [
                              (_TxFilter.all, 'Todo'),
                              (_TxFilter.expenses, 'Gastos'),
                              (_TxFilter.income, 'Ingresos'),
                              (_TxFilter.transfers, 'Transferencias'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _FilterChip(
                                  label: label,
                                  selected: _filter == f,
                                  onTap: () => setState(() => _filter = f),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      if (_filter == _TxFilter.transfers) ...[
                        if (transfers.isEmpty)
                          _EmptyState(
                            accountName: stats.account.name,
                            text: 'Sin transferencias en ${stats.account.name}',
                          )
                        else
                          for (final (day, items)
                              in groupByDayOf<TransferRecord>(
                                transfers,
                                (r) => r.date,
                              )) ...[
                            DayHeader(
                              label: dayGroupLabel(day, DateTime.now()),
                              net: transferNetFor(items, accountId),
                              currency: currency,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            DayCard(
                              children: [
                                for (final r in items)
                                  _TransferRow(
                                    record: r,
                                    accountId: accountId,
                                    accounts: ref.read(accountsProvider),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                      ] else if (txs.isEmpty)
                        _EmptyState(accountName: stats.account.name)
                      else
                        for (final g in groupByDay(txs)) ...[
                          DayHeader(
                            label: dayGroupLabel(g.day, DateTime.now()),
                            net: g.net,
                            currency: currency,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          DayCard(
                            children: [
                              for (var i = 0; i < g.items.length; i++)
                                TransactionItem(
                                  key: ValueKey(g.items[i].id),
                                  transaction: g.items[i],
                                  isLast: i == g.items.length - 1,
                                  showDate: false,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],

                      SizedBox(
                        height: 40 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                    ]),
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

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = context.isDark;
    return VxPressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: label,
      child: SizedBox(
        width: 62,
        child: Column(
          children: [
            primary
                ? Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dark ? Colors.white : AppColors.lightTextPrimary,
                    ),
                    child: Icon(
                      icon,
                      color: dark ? Colors.black : Colors.white,
                      size: 24,
                    ),
                  )
                : VxGlass(
                    role: VxGlassRole.control,
                    shape: BoxShape.circle,
                    shadow: false,
                    child: SizedBox.square(
                      dimension: 50,
                      child: Icon(icon, color: c.textPrimary, size: 22),
                    ),
                  ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelM.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthFlow extends StatelessWidget {
  const _MonthFlow({required this.income, required this.expenses});
  final double income;
  final double expenses;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final max = income > expenses ? income : expenses;
    Widget bar(String label, double v, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: AppTypography.labelL.copyWith(color: c.textSecondary),
              ),
              const Spacer(),
              VxAmount(
                v,
                style: AppTypography.amountM.copyWith(color: c.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          VxPaceBar(fraction: max <= 0 ? 0 : v / max, color: color, height: 8),
        ],
      ),
    );
    return VxSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Este mes',
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          bar('Entradas', income, AppColors.positive),
          bar('Salidas', expenses, AppColors.negative),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = context.isDark;
    return VxPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.enabled
            ? const Duration(milliseconds: 200)
            : Duration.zero,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? (dark ? Colors.white : AppColors.lightTextPrimary)
              : c.ink(0.07),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected ? Colors.transparent : c.ink(0.10),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: AppTypography.labelL.copyWith(
            color: selected
                ? (dark ? Colors.black : Colors.white)
                : c.textSecondary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _CategoryBreakdown extends ConsumerWidget {
  const _CategoryBreakdown({required this.transactions});
  final List<Transaction> transactions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final walletCats = ref.watch(walletCategoriesProvider);
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final rows = expensesByCategory(transactions);
    if (rows.isEmpty) return const SizedBox.shrink();

    return VxGlass(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          for (final r in rows)
            Builder(
              builder: (context) {
                final cat = resolveCategory(r.category, walletCats);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Row(
                    children: [
                      VxGlyph(cat.icon, color: cat.color, size: 34),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    cat.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelL.copyWith(
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(r.share * 100).round()}%',
                                  style: AppTypography.labelS.copyWith(
                                    color: c.textTertiary,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  maskMoney(
                                    hide,
                                    formatAmount(r.amount, symbol: sym),
                                  ),
                                  style: AppTypography.labelL.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            VxPaceBar(
                              fraction: r.share,
                              color: cat.color,
                              height: 5,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.accountName, this.text});
  final String accountName;
  final String? text;

  @override
  Widget build(BuildContext context) {
    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        children: [
          VxGlyph(
            Icons.receipt_long_rounded,
            color: context.colors.textTertiary,
            size: 48,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            text ?? 'Sin movimientos en $accountName',
            style: AppTypography.bodyM.copyWith(
              color: context.colors.textTertiary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Edit account sheet ────────────────────────────────────────────────────────

const _kAccountColors = [
  Color(0xFF1565C0),
  Color(0xFF607D8B),
  Color(0xFF00D68F),
  Color(0xFFFF6B35),
  Color(0xFFE91E63),
  Color(0xFF00BCD4),
  Color(0xFFFF9800),
  Color(0xFF4CAF50),
  Color(0xFF795548),
  Color(0xFFF44336),
];

class _EditAccountSheet extends ConsumerStatefulWidget {
  const _EditAccountSheet({required this.account});
  final Account account;

  @override
  ConsumerState<_EditAccountSheet> createState() => _EditAccountSheetState();
}

class _EditAccountSheetState extends ConsumerState<_EditAccountSheet> {
  late final TextEditingController _nameCtrl;
  late AccountIcon _icon;

  /// The account's own colour is kept even when it is not one of the
  /// swatches (before, saving silently replaced it with the first swatch).
  late Color _color;
  late bool _isSavings;

  static const _icons = AccountIcon.values;
  static const _iconLabels = [
    'Banco',
    'Tarjeta',
    'Cartera',
    'Ahorros',
    'Inversión',
    'Efectivo',
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.account.name);
    _icon = widget.account.icon;
    _isSavings = widget.account.isSavings;
    _color = widget.account.color;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Haptics.heavyImpact();
      return;
    }
    final updated = widget.account.copyWith(
      name: name,
      icon: _icon,
      color: _color,
      isSavings: _isSavings,
    );
    ref.read(accountsProvider.notifier).updateAccount(updated);
    Haptics.mediumImpact();
    Navigator.of(context).pop();
  }

  Future<void> _pickType() async {
    final picked = await showVxOptions<AccountIcon>(
      context,
      title: 'Tipo',
      selected: _icon,
      options: [
        for (var i = 0; i < _icons.length; i++)
          VxOption(
            _icons[i],
            _iconLabels[i],
            icon: _icons[i].iconData,
            color: _color,
          ),
      ],
    );
    if (picked != null && mounted) setState(() => _icon = picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = [
      if (!_kAccountColors.any((x) => x.toARGB32() == _color.toARGB32()))
        _color,
      ..._kAccountColors,
    ];
    return VxFormSheet(
      title: 'Editar cuenta',
      primaryLabel: 'Guardar cambios',
      onPrimary: _save,
      children: [
        Center(child: VxGlyph(_icon.iconData, color: _color, size: 64)),
        const SizedBox(height: AppSpacing.sm),
        VxFormSection(
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _nameCtrl,
              hint: 'Ej. BBVA, Efectivo…',
            ),
            VxSettingsRow(
              icon: _icon.iconData,
              color: _color,
              label: 'Tipo',
              value: _iconLabels[_icons.indexOf(_icon)],
              onTap: _pickType,
            ),
          ],
        ),
        VxFormSection(
          help: const VxHelp(
            'Cuenta de ahorro',
            'Lo que transfieres a una cuenta de ahorro suma al ahorro del '
                'mes; lo que sacas de ella, resta. Además, los cobros '
                'automáticos de suscripciones no usan esta cuenta.',
          ),
          children: [
            VxFormSwitchRow(
              icon: Icons.savings_outlined,
              label: 'Cuenta de ahorro',
              value: _isSavings,
              onChanged: (v) => setState(() => _isSavings = v),
            ),
          ],
        ),
        VxMoreOptions(
          label: 'Personalizar',
          summary: 'Color de la tarjeta',
          children: [
            VxFormSection(
              title: 'Color',
              children: [
                VxColorChoices(
                  colors: colors,
                  selected: _color,
                  onChanged: (col) => setState(() => _color = col),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

// ── Correction sheet ──────────────────────────────────────────────────────────

class _CorrectionSheet extends ConsumerStatefulWidget {
  const _CorrectionSheet({required this.account});

  final Account account;

  @override
  ConsumerState<_CorrectionSheet> createState() => _CorrectionSheetState();
}

class _CorrectionSheetState extends ConsumerState<_CorrectionSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final parsed = double.tryParse(_ctrl.text.replaceAll(',', '.'));
    if (parsed == null) {
      Haptics.heavyImpact();
      return;
    }
    final newBalance = roundCash(parsed);

    final diff = subtractCash(newBalance, widget.account.balance);
    if (diff == 0) {
      Navigator.of(context).pop();
      return;
    }

    final tx = Transaction(
      id: generateId(),
      merchant: 'Corrección de saldo',
      amount: diff.abs(),
      type: diff > 0 ? TransactionType.income : TransactionType.expense,
      category: 'wc6',
      date: DateTime.now(),
      accountId: widget.account.id,
      note: 'Ajuste manual de saldo',
    );

    await ref.read(transactionsProvider.notifier).add(tx);
    await ref
        .read(accountsProvider.notifier)
        .correctBalance(widget.account.id, newBalance);

    Haptics.mediumImpact();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    return VxFormSheet(
      title: 'Corrección de saldo',
      subtitle: widget.account.name,
      help: const VxHelp(
        'Corrección de saldo',
        'Úsala cuando el saldo real de tu cuenta no coincide con el de Vexa. '
            'Escribe el saldo real: la diferencia se registra como un '
            'movimiento "Corrección de saldo" para que tu historial cuadre.',
      ),
      primaryLabel: 'Aplicar corrección',
      onPrimary: _submit,
      children: [
        VxAmountInput(
          controller: _ctrl,
          currency: sym,
          label: 'Saldo real',
          autofocus: true,
          signed: true,
        ),
        VxFormSection(
          children: [
            VxInfoRow(
              label: 'Saldo actual',
              value: maskMoney(
                hide,
                formatAmount(widget.account.balance, symbol: sym),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Transfer row ──────────────────────────────────────────────────────────────

class _TransferRow extends ConsumerWidget {
  const _TransferRow({
    required this.record,
    required this.accountId,
    required this.accounts,
  });

  final TransferRecord record;
  final String accountId;
  final List<Account> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final isOutgoing = record.fromAccountId == accountId;
    final otherAccountId = isOutgoing
        ? record.toAccountId
        : record.fromAccountId;
    final otherAccount = accounts
        .where((a) => a.id == otherAccountId)
        .firstOrNull;
    final other = otherAccount?.name ?? 'Cuenta desconocida';
    final hh = record.date.hour.toString().padLeft(2, '0');
    final mm = record.date.minute.toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 12,
      ),
      child: Row(
        children: [
          VxGlyph(
            isOutgoing
                ? Icons.arrow_outward_rounded
                : Icons.arrow_downward_rounded,
            color: AppColors.petroleum,
            size: 42,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOutgoing ? 'Enviada a $other' : 'Recibida de $other',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelL.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Transferencia · $hh:$mm',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
          Text(
            maskMoney(
              hide,
              formatAmount(
                isOutgoing ? -record.amount : record.amount,
                symbol: sym,
                signed: true,
              ),
            ),
            style: AppTypography.amountM.copyWith(
              color: isOutgoing ? c.textPrimary : AppColors.positive,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
