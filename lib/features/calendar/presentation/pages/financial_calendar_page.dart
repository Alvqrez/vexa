import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../gamification/domain/streak_calendar.dart';
import '../../../home/domain/day_groups.dart';
import '../../../home/domain/models/recurring_transaction.dart';
import '../../../home/domain/models/transaction.dart';
import '../../../home/presentation/pages/recurring_transactions_page.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../home/presentation/widgets/transaction_item.dart';
import '../../../home/presentation/widgets/transactions_section.dart'
    show DayCard;
import '../../../loans/domain/models/loan.dart';
import '../../../loans/presentation/pages/loans_page.dart';
import '../../../loans/presentation/providers/loans_provider.dart';
import '../../../subscriptions/domain/models/subscription.dart';
import '../../../subscriptions/presentation/pages/subscriptions_page.dart';
import '../../../subscriptions/presentation/providers/subscriptions_provider.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../domain/scheduled_events.dart';

/// Calendario financiero: a glass month grid (dots for income, expenses and
/// scheduled charges) with the selected day's agenda below.
class FinancialCalendarPage extends ConsumerStatefulWidget {
  const FinancialCalendarPage({super.key});

  @override
  ConsumerState<FinancialCalendarPage> createState() =>
      _FinancialCalendarPageState();
}

class _FinancialCalendarPageState extends ConsumerState<FinancialCalendarPage> {
  late DateTime _month;
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
  }

  void _shiftMonth(int delta) {
    Haptics.selectionClick();
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      final now = DateTime.now();
      // Keep the agenda on today when coming back to the current month,
      // otherwise on the 1st of the shown month.
      _selected = (_month.year == now.year && _month.month == now.month)
          ? DateTime(now.year, now.month, now.day)
          : DateTime(_month.year, _month.month, 1);
    });
  }

  void _goToday() {
    Haptics.selectionClick();
    final now = DateTime.now();
    setState(() {
      _month = DateTime(now.year, now.month);
      _selected = DateTime(now.year, now.month, now.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final transactions = ref.watch(transactionsProvider);
    final scheduled = scheduledEventsInMonth(
      year: _month.year,
      month: _month.month,
      subscriptions: ref.watch(activeSubscriptionsProvider),
      recurring: ref.watch(recurringListProvider),
      loans: ref.watch(activeLoansProvider),
    );

    final dayMap = <int, List<Transaction>>{};
    for (final t in transactions) {
      if (t.date.year == _month.year && t.date.month == _month.month) {
        dayMap.putIfAbsent(t.date.day, () => []).add(t);
      }
    }
    final monthTxns = dayMap.values.expand((l) => l).toList();
    final dayTxns = [...(dayMap[_selected.day] ?? const <Transaction>[])]
      ..sort((a, b) => b.date.compareTo(a.date));
    final dayEvents = scheduled[_selected.day] ?? const <ScheduledEvent>[];

    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                VxPageHeader(
                  title: 'Calendario',
                  trailing: VxCircleButton(
                    icon: Icons.today_rounded,
                    label: 'Hoy',
                    onTap: _goToday,
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      120,
                    ),
                    children: [
                      _MonthCard(
                        month: _month,
                        selected: _selected,
                        dayMap: dayMap,
                        scheduled: scheduled,
                        onPrev: () => _shiftMonth(-1),
                        onNext: () => _shiftMonth(1),
                        onSelect: (d) {
                          Haptics.selectionClick();
                          setState(() => _selected = d);
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _MonthTotals(transactions: monthTxns),
                      const SizedBox(height: AppSpacing.xl),
                      _Agenda(
                        day: _selected,
                        transactions: dayTxns,
                        events: dayEvents,
                      ),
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

// ── Month card ────────────────────────────────────────────────────────────────

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.month,
    required this.selected,
    required this.dayMap,
    required this.scheduled,
    required this.onPrev,
    required this.onNext,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime selected;
  final Map<int, List<Transaction>> dayMap;
  final Map<int, List<ScheduledEvent>> scheduled;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onSelect;

  static const _weekdays = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final raw = DateFormat('MMMM yyyy', 'es').format(month);
    final label = raw[0].toUpperCase() + raw.substring(1);
    final cells = monthGrid(month.year, month.month);
    final now = DateTime.now();

    return VxGlass(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200) onNext();
          if (v > 200) onPrev();
        },
        child: Column(
          children: [
            Row(
              children: [
                VxCircleButton(
                  icon: Icons.chevron_left_rounded,
                  label: 'Mes anterior',
                  size: 36,
                  onTap: onPrev,
                ),
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppTypography.headingS.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                ),
                VxCircleButton(
                  icon: Icons.chevron_right_rounded,
                  label: 'Mes siguiente',
                  size: 36,
                  onTap: onNext,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (final d in _weekdays)
                  Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: AppTypography.labelS.copyWith(
                          color: c.textTertiary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            AnimatedSwitcher(
              duration: AppMotion.enabled
                  ? const Duration(milliseconds: 220)
                  : Duration.zero,
              child: Column(
                key: ValueKey('${month.year}-${month.month}'),
                children: [
                  for (var row = 0; row < cells.length ~/ 7; row++)
                    Row(
                      children: [
                        for (var col = 0; col < 7; col++)
                          Expanded(child: _cell(cells[row * 7 + col], now)),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Legend(color: AppColors.positive, label: 'Ingreso'),
                const SizedBox(width: AppSpacing.lg),
                _Legend(color: AppColors.negative, label: 'Gasto'),
                const SizedBox(width: AppSpacing.lg),
                _Legend(color: AppColors.warning, label: 'Programado'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(int? day, DateTime now) {
    if (day == null) return const SizedBox(height: 48);
    final date = DateTime(month.year, month.month, day);
    final txns = dayMap[day] ?? const <Transaction>[];
    return _DayCell(
      day: day,
      hasIncome: txns.any((t) => t.isIncome),
      hasExpense: txns.any((t) => !t.isIncome),
      hasScheduled: (scheduled[day] ?? const []).isNotEmpty,
      isSelected:
          selected.year == date.year &&
          selected.month == date.month &&
          selected.day == day,
      isToday:
          now.year == date.year && now.month == date.month && now.day == day,
      onTap: () => onSelect(date),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.hasIncome,
    required this.hasExpense,
    required this.hasScheduled,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final int day;
  final bool hasIncome;
  final bool hasExpense;
  final bool hasScheduled;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Día $day',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.enabled
                    ? const Duration(milliseconds: 180)
                    : Duration.zero,
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isSelected
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.accent, AppColors.petroleum],
                        )
                      : null,
                  border: !isSelected && isToday
                      ? Border.all(color: AppColors.accent, width: 1.4)
                      : null,
                ),
                child: Text(
                  '$day',
                  style: AppTypography.labelM.copyWith(
                    color: isSelected
                        ? Colors.white
                        : isToday
                        ? c.textPrimary
                        : c.textSecondary,
                    fontWeight: isSelected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 4,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasIncome) const _Dot(color: AppColors.positive),
                    if (hasExpense) const _Dot(color: AppColors.negative),
                    if (hasScheduled) const _Dot(color: AppColors.warning),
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

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 4,
      height: 4,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Dot(color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTypography.labelS.copyWith(
            color: context.colors.textTertiary,
          ),
        ),
      ],
    );
  }
}

// ── Month totals ──────────────────────────────────────────────────────────────

class _MonthTotals extends ConsumerWidget {
  const _MonthTotals({required this.transactions});
  final List<Transaction> transactions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final income = totalOf(transactions, income: true);
    final expense = totalOf(transactions, income: false);
    final net = netOf(transactions);
    String money(double v, {bool signed = false}) =>
        maskMoney(hide, formatAmount(v, symbol: sym, signed: signed));

    Widget stat(String label, String value, Color? color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelS.copyWith(color: c.textTertiary),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelL.copyWith(
              color: color ?? c.textPrimary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );

    return VxGlass(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          stat('Entró', money(income), income > 0 ? AppColors.positive : null),
          stat('Salió', money(expense), null),
          stat(
            'Neto del mes',
            money(net, signed: true),
            net > 0
                ? AppColors.positive
                : net < 0
                ? AppColors.negative
                : null,
          ),
        ],
      ),
    );
  }
}

// ── Agenda ────────────────────────────────────────────────────────────────────

class _Agenda extends ConsumerWidget {
  const _Agenda({
    required this.day,
    required this.transactions,
    required this.events,
  });

  final DateTime day;
  final List<Transaction> transactions;
  final List<ScheduledEvent> events;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final cats = ref.watch(walletCategoriesProvider);
    final net = netOf(transactions);

    String money(double v) =>
        maskMoney(hide, formatAmount(v, symbol: sym, signed: true));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xs,
            right: AppSpacing.xs,
            bottom: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  dayGroupLabel(day, DateTime.now()),
                  style: AppTypography.headingS.copyWith(color: c.textPrimary),
                ),
              ),
              if (transactions.isNotEmpty)
                Text(
                  money(net),
                  style: AppTypography.labelL.copyWith(
                    color: net > 0 ? AppColors.positive : c.textTertiary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
        if (events.isEmpty && transactions.isEmpty)
          VxGlass(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            child: Row(
              children: [
                VxGlyph(
                  Icons.event_available_rounded,
                  color: c.textTertiary,
                  size: 40,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Nada registrado ni programado este día.',
                    style: AppTypography.bodyM.copyWith(color: c.textTertiary),
                  ),
                ),
              ],
            ),
          ),
        if (events.isNotEmpty) ...[
          VxSettingsSection(
            title: 'Programado',
            dividerIndent: kVxItemDividerIndent,
            footer:
                'Calculado con tus suscripciones, recurrentes y préstamos; aún no son movimientos.',
            children: [
              for (final e in events) _eventRow(context, e, cats, money),
            ],
          ),
          if (transactions.isNotEmpty) const SizedBox(height: AppSpacing.xl),
        ],
        if (transactions.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.lg,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              'Movimientos',
              style: AppTypography.labelM.copyWith(
                color: c.textTertiary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          DayCard(
            children: [
              for (var i = 0; i < transactions.length; i++)
                TransactionItem(
                  transaction: transactions[i],
                  isLast: i == transactions.length - 1,
                  enableSwipe: false,
                  showDate: false,
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _eventRow(
    BuildContext context,
    ScheduledEvent e,
    List<WalletCategory> cats,
    String Function(double) money,
  ) {
    final (
      IconData icon,
      Color color,
      String kind,
      Widget page,
    ) = switch (e.source) {
      Subscription s => (
        s.icon,
        s.color,
        'Suscripción · ${s.frequency.label}',
        const SubscriptionsPage(),
      ),
      RecurringTransaction r => (
        resolveCategory(r.category, cats).icon,
        resolveCategory(r.category, cats).color,
        'Recurrente · ${r.frequency.label}',
        const RecurringTransactionsPage(),
      ),
      Loan l => (
        l.icon,
        l.color,
        l.type == LoanType.lentByMe ? 'Vence · te deben' : 'Vence · debes',
        const LoansPage(),
      ),
      _ => (
        Icons.event_rounded,
        AppColors.warning,
        'Programado',
        const SubscriptionsPage(),
      ),
    };
    return VxItemRow(
      icon: icon,
      color: color,
      title: e.title,
      subtitle: kind,
      amount: money(e.isIncome ? e.amount : -e.amount),
      amountColor: e.isIncome ? AppColors.positive : null,
      caption: e.count > 1 ? '× ${e.count}' : null,
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
    );
  }
}
