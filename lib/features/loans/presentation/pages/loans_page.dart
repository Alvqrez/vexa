import 'package:vexa_finance/shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_dialogs.dart';
import '../../../home/presentation/widgets/funds_guard.dart';
import '../../../../shared/design_system/vx_forms.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../home/domain/models/account.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../shared/widgets/numeric_keypad.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../domain/models/loan.dart';
import '../../domain/loan_list.dart';
import '../../../../core/utils/due_label.dart';
import '../../../../core/money/cash_money.dart';
import '../providers/loans_provider.dart';

// ── Page ──────────────────────────────────────────────────────────────────────

class LoansPage extends StatefulWidget {
  const LoansPage({super.key});

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;
  static const _sectionCount = 5;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..revealForward();
    _checkOnboarding();
  }

  Future<void> _checkOnboarding() async {
    final seen = await LocalPrefsService.getBool('loans_onboarding_seen');
    if (!seen && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showDialog(
          context: context,
          barrierColor: Colors.black.withValues(alpha: 0.7),
          builder: (_) => const _LoansOnboardingDialog(),
        );
        LocalPrefsService.setBool('loans_onboarding_seen', true);
      });
    }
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
        position: Tween<Offset>(begin: const Offset(0, 0.10), end: Offset.zero)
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _LoanFormSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: Column(
              children: [
                _reveal(
                  0,
                  VxPageHeader(
                    title: 'Préstamos',
                    trailing: VxCircleButton(
                      icon: Icons.add_rounded,
                      label: 'Nuevo préstamo',
                      onTap: () {
                        Haptics.selectionClick();
                        _showAddSheet();
                      },
                    ),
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
                      _reveal(1, const _LoansSummary()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(2, _LoansLists(onAdd: _showAddSheet)),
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

Color _dueColor(BuildContext context, Loan l) {
  if (l.isSettled || l.dueDate == null) return context.colors.textTertiary;
  final days = calendarDaysBetween(DateTime.now(), l.dueDate!);
  if (days < 0) return AppColors.negative;
  if (days <= 7) return AppColors.warning;
  return context.colors.textTertiary;
}

/// Red when overdue, amber within a week, otherwise null (default colour).
Color? _urgentDueColor(Loan l) {
  if (l.isSettled || l.dueDate == null) return null;
  final days = calendarDaysBetween(DateTime.now(), l.dueDate!);
  if (days < 0) return AppColors.negative;
  if (days <= 7) return AppColors.warning;
  return null;
}

void _openLoan(BuildContext context, Loan l) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => _LoanDetailSheet(loanId: l.id),
  );
}

// ── Summary ───────────────────────────────────────────────────────────────────

class _LoansSummary extends ConsumerWidget {
  const _LoansSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final totalLent = ref.watch(totalLentProvider);
    final totalBorrowed = ref.watch(totalBorrowedProvider);
    final active = ref.watch(activeLoansProvider);
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final net = subtractCash(totalLent, totalBorrowed);
    final next = nextDueLoan(active);
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));

    return VxSummaryCard(
      eyebrow: 'Balance neto',
      amount: VxAmount(
        net,
        colorBySign: true,
        style: AppTypography.hero.copyWith(fontSize: 40, height: 1.05),
      ),
      caption: active.isEmpty
          ? 'Sin préstamos activos'
          : net > 0
          ? 'A tu favor'
          : net < 0
          ? 'Debes más de lo que te deben'
          : 'Estás a mano',
      stats: [
        VxSummaryStat(
          'Me deben',
          money(totalLent),
          color: totalLent > 0 ? AppColors.positive : null,
        ),
        VxSummaryStat(
          'Debo',
          money(totalBorrowed),
          color: totalBorrowed > 0 ? AppColors.negative : null,
        ),
      ],
      footer: next == null
          ? null
          : Row(
              children: [
                VxGlyph(next.icon, color: next.color, size: 30),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Próximo vencimiento · ',
                          style: TextStyle(color: c.textTertiary),
                        ),
                        TextSpan(
                          text: next.name,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelM,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  dueLabel(next.dueDate!, DateTime.now()),
                  style: AppTypography.labelM.copyWith(
                    color: _dueColor(context, next),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
    );
  }
}

// ── Lists ─────────────────────────────────────────────────────────────────────

class _LoansLists extends ConsumerWidget {
  const _LoansLists({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lent = ref.watch(lentByMeProvider);
    final borrowed = ref.watch(borrowedByMeProvider);
    final settled = ref.watch(settledLoansProvider);
    if (lent.isEmpty && borrowed.isEmpty && settled.isEmpty) {
      return VxEmptyState(
        icon: Icons.handshake_rounded,
        color: AppColors.petroleum,
        title: 'Sin préstamos',
        message:
            'Anota lo que prestas o lo que te prestan y lleva la cuenta de cada pago.',
        actionLabel: 'Agregar préstamo',
        onAction: onAdd,
      );
    }
    final sections = <Widget>[
      if (lent.isNotEmpty)
        _LoansGroup(title: 'Me deben', loans: sortLoansForList(lent)),
      if (borrowed.isNotEmpty)
        _LoansGroup(title: 'Debo', loans: sortLoansForList(borrowed)),
      if (settled.isNotEmpty) _LoansGroup(title: 'Saldados', loans: settled),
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

class _LoansGroup extends ConsumerWidget {
  const _LoansGroup({required this.title, required this.loans});
  final String title;
  final List<Loan> loans;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final now = DateTime.now();
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));
    return VxSettingsSection(
      title: title,
      trailingTitle: '${loans.length}',
      dividerIndent: kVxItemDividerIndent,
      children: [
        for (final l in loans)
          VxItemRow(
            icon: l.icon,
            color: l.color,
            title: l.name,
            subtitle: l.isSettled
                ? 'Saldado · ${l.type.label}'
                : [
                    loanDueText(l, now) ?? l.type.label,
                    if (l.paidAmount > 0)
                      '${(l.progressFraction * 100).round()}% pagado',
                  ].join(' · '),
            subtitleColor: l.isSettled ? null : _dueColor(context, l),
            amount: money(l.isSettled ? l.amount : l.remainingAmount),
            amountColor: l.type == LoanType.lentByMe
                ? AppColors.positive
                : AppColors.negative,
            caption: l.isSettled ? null : 'de ${money(l.amount)}',
            dimmed: l.isSettled,
            onTap: () => _openLoan(context, l),
          ),
      ],
    );
  }
}

// ── Detail sheet ──────────────────────────────────────────────────────────────

class _LoanDetailSheet extends ConsumerWidget {
  const _LoanDetailSheet({required this.loanId});
  final String loanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = ref.watch(loansProvider).where((x) => x.id == loanId).firstOrNull;
    if (l == null) return const SizedBox.shrink();
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final account = l.accountId == null
        ? null
        : ref
              .watch(accountsProvider)
              .where((a) => a.id == l.accountId)
              .firstOrNull;
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));
    final accent = l.type == LoanType.lentByMe
        ? AppColors.positive
        : AppColors.negative;
    final dateFmt = DateFormat("d 'de' MMMM yyyy", 'es');

    void edit() {
      Navigator.pop(context);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _LoanFormSheet(existing: l),
      );
    }

    void pay() {
      Navigator.pop(context);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _PaymentSheet(loan: l),
      );
    }

    Future<void> delete() async {
      final messenger = ScaffoldMessenger.of(context);
      final notifier = ref.read(loansProvider.notifier);
      Navigator.pop(context);
      await notifier.delete(l.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '"${l.name}" eliminado',
            style: AppTypography.labelM.copyWith(color: c.textPrimary),
          ),
          backgroundColor: c.card,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
        ),
      );
    }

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
                Center(
                  child: VxGlyph(
                    l.icon,
                    color: l.isSettled ? c.textTertiary : l.color,
                    size: 72,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  l.name,
                  textAlign: TextAlign.center,
                  style: AppTypography.headingM.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  l.isSettled ? 'Saldado · ${l.type.label}' : l.type.label,
                  textAlign: TextAlign.center,
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  money(l.remainingAmount),
                  textAlign: TextAlign.center,
                  style: AppTypography.hero.copyWith(
                    fontSize: 40,
                    color: l.isSettled ? c.textSecondary : accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'pendiente de ${money(l.amount)}',
                  textAlign: TextAlign.center,
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: l.progressFraction,
                      minHeight: 6,
                      backgroundColor: c.ink(0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${money(l.paidAmount)} pagado · ${(l.progressFraction * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
                const SizedBox(height: AppSpacing.xl),
                VxGlass(
                  child: Column(
                    children: [
                      VxInfoRow(label: 'Fecha', value: dateFmt.format(l.date)),
                      if (l.dueDate != null) ...[
                        const VxRowDivider(),
                        VxInfoRow(
                          label: 'Vence',
                          value: dateFmt.format(l.dueDate!),
                          valueColor: _urgentDueColor(l),
                        ),
                      ],
                      if (account != null) ...[
                        const VxRowDivider(),
                        VxInfoRow(label: 'Cuenta', value: account.name),
                      ],
                      if (l.note != null && l.note!.trim().isNotEmpty) ...[
                        const VxRowDivider(),
                        VxInfoRow(
                          label: 'Nota',
                          value: l.note!,
                          multiline: true,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                VxSettingsSection(
                  children: [
                    if (!l.isSettled)
                      VxSettingsRow(
                        icon: Icons.payments_rounded,
                        label: l.type.actionLabel,
                        color: AppColors.emerald,
                        onTap: pay,
                      ),
                    VxSettingsRow(
                      icon: Icons.edit_rounded,
                      label: 'Editar préstamo',
                      color: AppColors.petroleum,
                      onTap: edit,
                    ),
                    VxSettingsRow(
                      icon: Icons.delete_outline_rounded,
                      label: 'Eliminar préstamo',
                      color: AppColors.negative,
                      destructive: true,
                      onTap: delete,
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

// ── Payment sheet ─────────────────────────────────────────────────────────────

class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({required this.loan});
  final Loan loan;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  final _amountCtrl = TextEditingController();
  String? _accountId;

  @override
  void initState() {
    super.initState();
    _accountId = widget.loan.accountId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      await showVxCannot(
        context,
        title: 'Falta el monto',
        message: 'Escribe cuánto se abonó.',
      );
      return;
    }
    final clamped = roundCash(amount.clamp(0.0, widget.loan.remainingAmount));
    // Paying a debt takes money out of the chosen (or the loan's) account.
    if (widget.loan.type == LoanType.borrowedByMe) {
      final accId = _accountId ?? widget.loan.accountId;
      final account = ref
          .read(accountsProvider)
          .where((a) => a.id == accId)
          .firstOrNull;
      if (account != null &&
          !await ensureFunds(
            context,
            ref,
            account: account,
            outflow: clamped,
            action: 'abonar',
          )) {
        return;
      }
      if (!mounted) return;
    }
    await ref
        .read(loansProvider.notifier)
        .addPayment(widget.loan.id, clamped, accountId: _accountId);
    Haptics.mediumImpact();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _pickAccount() async {
    final id = await _pickLoanAccount(context, ref, _accountId);
    if (id != null && mounted) {
      setState(() => _accountId = id == _kNoAccount ? null : id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = widget.loan;
    final currency = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final accounts = ref.watch(accountsProvider);
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    // addPayment falls back to the loan's own account when none is picked.
    final effective =
        account ??
        accounts.where((a) => a.id == widget.loan.accountId).firstOrNull;
    final remaining = maskMoney(
      hide,
      formatAmount(l.remainingAmount, symbol: currency),
    );

    return VxFormSheet(
      title: l.type.actionLabel,
      subtitle: '${l.name} · pendiente $remaining',
      primaryLabel: 'Confirmar abono',
      onPrimary: _submit,
      children: [
        VxAmountInput(
          controller: _amountCtrl,
          currency: currency,
          label: 'Monto abonado',
          autofocus: true,
        ),
        Center(
          child: TextButton(
            onPressed: () {
              Haptics.selectionClick();
              _amountCtrl.text = l.remainingAmount.toStringAsFixed(2);
            },
            child: Text(
              'Saldar completo ($remaining)',
              style: AppTypography.labelM.copyWith(
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        VxFormSection(
          footer: effective == null
              ? 'Sin cuenta: el abono solo se anota en el préstamo.'
              : 'Se registra como ${l.type == LoanType.lentByMe ? 'ingreso' : 'gasto'} en ${effective.name}.',
          children: [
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
    );
  }
}

const _kNoAccount = '__none__';

/// Shared account picker of the loan sheets; resolves to an account id,
/// [_kNoAccount] for "Sin cuenta", or null when dismissed.
Future<String?> _pickLoanAccount(
  BuildContext context,
  WidgetRef ref,
  String? selected,
) {
  final accounts = ref.read(accountsProvider);
  return showVxOptions<String>(
    context,
    title: 'Cuenta',
    selected: selected ?? _kNoAccount,
    options: [
      VxOption(
        _kNoAccount,
        'Sin cuenta',
        icon: Icons.block_rounded,
        color: context.colors.textTertiary,
      ),
      for (final a in accounts)
        VxOption(a.id, a.name, icon: a.icon.iconData, color: a.color),
    ],
  );
}

// ── Loan form sheet (add/edit) ────────────────────────────────────────────────

class _LoanFormSheet extends ConsumerStatefulWidget {
  const _LoanFormSheet({this.existing});
  final Loan? existing;

  @override
  ConsumerState<_LoanFormSheet> createState() => _LoanFormSheetState();
}

class _LoanFormSheetState extends ConsumerState<_LoanFormSheet> {
  late final TextEditingController _nameCtrl;
  late final ValueNotifier<String> _amountNotifier;
  late LoanType _type;
  late IconData _icon;
  late Color _color;
  DateTime? _dueDate;
  String? _accountId;

  static const _iconOptions = [
    Icons.person_rounded,
    Icons.people_rounded,
    Icons.handshake_rounded,
    Icons.family_restroom_rounded,
    Icons.work_rounded,
    Icons.school_rounded,
    Icons.favorite_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.attach_money_rounded,
    Icons.currency_exchange_rounded,
  ];

  static final _colorOptions = [
    AppColors.emerald,
    AppColors.petroleum,
    AppColors.positive,
    AppColors.negative,
    AppColors.warning,
    Color(0xFFE91E63),
    AppColors.catFood,
    AppColors.catShopping,
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _amountNotifier = ValueNotifier<String>(
      e != null ? e.amount.toStringAsFixed(2) : '',
    );
    _type = e?.type ?? LoanType.lentByMe;
    _icon = e?.icon ?? _iconOptions.first;
    _color = e?.color ?? _colorOptions.first;
    _dueDate = e?.dueDate;
    _accountId = e?.accountId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountNotifier.dispose();
    super.dispose();
  }

  static const _months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  String _formatDate(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final amount = double.tryParse(_amountNotifier.value);
    if (amount == null || amount <= 0) {
      await showVxCannot(
        context,
        title: 'Falta el monto',
        message: 'Escribe cuánto se prestó.',
      );
      return;
    }
    if (name.isEmpty) {
      await showVxCannot(
        context,
        title: 'Falta la persona',
        message: 'Escribe a quién le prestaste o quién te prestó.',
      );
      return;
    }
    // Lending from an account takes the money out of it.
    if (widget.existing == null && _type == LoanType.lentByMe) {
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
            action: 'prestar',
          )) {
        return;
      }
      if (!mounted) return;
    }

    if (widget.existing != null) {
      await ref
          .read(loansProvider.notifier)
          .update(
            widget.existing!.copyWith(
              name: name,
              amount: amount,
              type: _type,
              icon: _icon,
              color: _color,
              accountId: _accountId,
              dueDate: _dueDate,
              clearDueDate: _dueDate == null,
            ),
          );
    } else {
      await ref
          .read(loansProvider.notifier)
          .add(
            Loan(
              id: generateId(),
              name: name,
              amount: amount,
              paidAmount: 0,
              type: _type,
              date: DateTime.now(),
              icon: _icon,
              color: _color,
              accountId: _accountId,
              dueDate: _dueDate,
            ),
          );
    }

    Haptics.mediumImpact();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _pickDueDate() async {
    Haptics.selectionClick();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _pickAccount() async {
    final id = await _pickLoanAccount(context, ref, _accountId);
    if (id != null && mounted) {
      setState(() => _accountId = id == _kNoAccount ? null : id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isEdit = widget.existing != null;
    final currency = ref.watch(currencySymbolProvider);
    final accounts = ref.watch(accountsProvider);
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    final icons = [if (!_iconOptions.contains(_icon)) _icon, ..._iconOptions];
    final colors = [
      if (!_colorOptions.any((x) => x.toARGB32() == _color.toARGB32())) _color,
      ..._colorOptions,
    ];

    return VxFormSheet(
      title: isEdit ? 'Editar préstamo' : 'Nuevo préstamo',
      help: const VxHelp(
        'Cómo funcionan',
        'Presté: si eliges una cuenta, el monto sale de ella. Cuando te '
            'abonan o saldan, el dinero regresa.\n\n'
            'Me prestaron: si eliges una cuenta, el monto entra a ella. Cuando '
            'abonas o saldas, sale de ella.\n\n'
            'Sin cuenta, el préstamo solo se anota y no mueve ningún saldo.',
      ),
      footer: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenPadding,
        ),
        child: ValueListenableBuilder<String>(
          valueListenable: _amountNotifier,
          builder: (_, amountStr, _) => NumericKeypad(
            value: amountStr,
            onValueChanged: (v) => _amountNotifier.value = v,
            onConfirm: _submit,
            confirmColor: AppColors.accent,
            currencySymbol: currency,
            keyHeight: 44,
            confirmHeight: 48,
          ),
        ),
      ),
      children: [
        VxSegmented<LoanType>(
          segments: [for (final t in LoanType.values) (t, t.label)],
          selected: _type,
          onChanged: (t) => setState(() => _type = t),
        ),
        ValueListenableBuilder<String>(
          valueListenable: _amountNotifier,
          builder: (_, amountStr, _) => VxAmountHero(
            raw: amountStr,
            currency: currency,
            label: _type == LoanType.lentByMe ? 'Presté' : 'Me prestaron',
          ),
        ),
        VxFormSection(
          dividerIndent: kVxItemDividerIndent - 8,
          children: [
            VxFormTextRow(
              label: 'Persona',
              controller: _nameCtrl,
              hint: 'ej. Juan, María…',
              textCapitalization: TextCapitalization.words,
              leading: VxGlyph(_icon, color: _color, size: 32),
            ),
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
        VxMoreOptions(
          initiallyExpanded: isEdit && _dueDate != null,
          summary: _dueDate != null
              ? 'Vence ${_formatDate(_dueDate!)} · ícono y color'
              : 'Fecha límite, ícono y color',
          children: [
            VxFormSection(
              dividerIndent: kVxItemDividerIndent - 8,
              children: [
                VxSettingsRow(
                  icon: Icons.calendar_today_rounded,
                  color: AppColors.warning,
                  label: 'Fecha límite',
                  value: _dueDate != null
                      ? _formatDate(_dueDate!)
                      : 'Sin fecha',
                  onTap: _pickDueDate,
                  trailing: _dueDate == null
                      ? null
                      : IconButton(
                          tooltip: 'Quitar fecha',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _dueDate = null),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: c.textTertiary,
                          ),
                        ),
                ),
              ],
            ),
            VxFormSection(
              title: 'Ícono',
              children: [
                VxIconChoices(
                  icons: icons,
                  selected: _icon,
                  color: _color,
                  onChanged: (ic) => setState(() => _icon = ic),
                ),
              ],
            ),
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

// ── Compact chip para la fila de metadatos ────────────────────────────────────

// ── Onboarding dialog ─────────────────────────────────────────────────────────

class _LoansOnboardingDialog extends StatelessWidget {
  const _LoansOnboardingDialog();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: VxGlass(
        radius: AppSpacing.cardRadiusL,
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.petroleum.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(
                  color: AppColors.petroleum.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.handshake_rounded,
                size: 28,
                color: AppColors.petroleum,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Cómo funcionan los préstamos',
              style: AppTypography.headingS.copyWith(color: c.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            _OnboardingRow(
              icon: Icons.arrow_upward_rounded,
              color: AppColors.positive,
              title: 'Yo presté',
              description:
                  'Al registrarlo se descuenta de tu cuenta. Al abonar o saldar, el dinero regresa.',
            ),
            const SizedBox(height: AppSpacing.lg),
            _OnboardingRow(
              icon: Icons.arrow_downward_rounded,
              color: AppColors.negative,
              title: 'Pedí prestado',
              description:
                  'Al registrarlo el dinero entra a tu cuenta. Al abonar o saldar, se descuenta.',
            ),
            const SizedBox(height: AppSpacing.lg),
            _OnboardingRow(
              icon: Icons.payments_rounded,
              color: AppColors.petroleum,
              title: 'Abonos parciales',
              description:
                  'Puedes registrar pagos parciales; la barra de progreso muestra cuánto falta.',
            ),
            const SizedBox(height: AppSpacing.xxl),
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: () {
                  Haptics.mediumImpact();
                  Navigator.pop(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.petroleum, AppColors.petroleumLight],
                    ),
                    borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.petroleum.withValues(alpha: 0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Text(
                    'Entendido',
                    style: AppTypography.labelL.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingRow extends StatelessWidget {
  const _OnboardingRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VxGlyph(icon, color: color, size: 36),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.labelL.copyWith(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: AppTypography.labelM.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Account picker widget ─────────────────────────────────────────────────────
