import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/money/cash_money.dart';
import '../../../../core/providers/appearance_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../budget/presentation/providers/budget_provider.dart';
import '../../../calendar/presentation/pages/financial_calendar_page.dart';
import '../../../import/presentation/import_page.dart';
import '../../../investments/data/market_data/market_data.dart'
    show QuoteFreshness;
import '../../../investments/presentation/providers/investments_providers.dart';
import '../../../investments/presentation/widgets/investment_widgets.dart'
    show provenanceFor;
import '../../../loans/domain/models/loan.dart';
import '../../../loans/presentation/pages/loans_page.dart';
import '../../../loans/presentation/providers/loans_provider.dart';
import '../../../subscriptions/presentation/pages/subscriptions_page.dart';
import '../../../subscriptions/presentation/providers/subscriptions_provider.dart';
import '../../../wallet/presentation/pages/wallet_categories_page.dart';
import '../../domain/home_overview.dart';
import '../../domain/models/transaction.dart';
import '../pages/all_transactions_page.dart';
import '../pages/customize_home_sheet.dart';
import '../pages/recurring_transactions_page.dart';
import '../providers/home_provider.dart';

// ── Cover ────────────────────────────────────────────────────────────────────

/// Height of the Inicio cover (art or the user's photo).
const double kHomeCoverHeight = 460;

/// Inicio cover: a soft accent light with film grain (default) or the user's
/// own photo, darkened. Fades into the backdrop below ~45%. [scroll] drives a
/// gentle parallax and fade as the page scrolls.
class HomeCover extends ConsumerWidget {
  const HomeCover({super.key, required this.scroll});

  final ValueNotifier<double> scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = ref.watch(homeCoverProvider);
    final dark = context.isDark;
    final Widget art = cover.showsPhoto
        ? Stack(
            fit: StackFit.expand,
            children: [
              Image.file(
                File(cover.photoPath!),
                fit: BoxFit.cover,
                cacheWidth:
                    (MediaQuery.sizeOf(context).width *
                            MediaQuery.devicePixelRatioOf(context))
                        .round(),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: dark ? 0.45 : 0.25),
                      Colors.black.withValues(alpha: dark ? 0.60 : 0.30),
                    ],
                  ),
                ),
              ),
            ],
          )
        : CustomPaint(painter: _CoverLightPainter(dark: dark));

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: kHomeCoverHeight,
      child: IgnorePointer(
        child: ValueListenableBuilder<double>(
          valueListenable: scroll,
          builder: (context, offset, child) {
            final o = offset.clamp(0.0, kHomeCoverHeight);
            return Opacity(
              opacity: (1 - o / kHomeCoverHeight).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, AppMotion.enabled ? -o * 0.45 : -o),
                child: child,
              ),
            );
          },
          child: RepaintBoundary(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.45, 1],
              ).createShader(r),
              child: Stack(
                fit: StackFit.expand,
                children: [art, const VxGrain(opacity: 0.11)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverLightPainter extends CustomPainter {
  _CoverLightPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.16);
    final r = math.max(size.width, size.height) * 0.72;
    final k = dark ? 1.0 : 0.5;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.accent.withValues(alpha: 0.72 * k),
            AppColors.accent.withValues(alpha: 0.22 * k),
            AppColors.accent.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_CoverLightPainter old) => old.dark != dark;
}

// ── Net worth hero ───────────────────────────────────────────────────────────

/// Centered hero: "Patrimonio neto" with privacy eye, rolling amount, this
/// month's net flow, a 30-day balance sparkline and the
/// Cuentas / Inversiones / Deudas breakdown.
class NetWorthHero extends ConsumerWidget {
  const NetWorthHero({super.key});

  Future<void> _toggleHide(WidgetRef ref) async {
    Haptics.selectionClick();
    final v = !ref.read(hideAmountsProvider);
    AppPrivacy.hideAmounts = v;
    ref.read(hideAmountsProvider.notifier).state = v;
    await LocalPrefsService.setBool('settings_hide_amounts', v);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final worth = ref.watch(netWorthProvider);
    final debts = ref.watch(totalBorrowedProvider);
    final hide = ref.watch(hideAmountsProvider);
    final income = ref.watch(monthlyIncomeProvider);
    final expenses = ref.watch(monthlyExpensesProvider);
    final history = ref.watch(balanceHistoryProvider);
    final total = netWorthTotal(
      cash: worth.cash,
      investments: worth.investments,
      debts: debts,
    );
    final net = subtractCash(income, expenses);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: hide ? 'Mostrar montos' : 'Ocultar montos',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _toggleHide(ref),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Patrimonio neto',
                    style: AppTypography.labelL.copyWith(
                      color: c.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    hide
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 16,
                    color: c.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: VxOdometer(total, style: AppTypography.hero),
        ),
        const SizedBox(height: 12),
        if (income != 0 || expenses != 0) _NetPill(net: net),
        const SizedBox(height: 14),
        if (history.length >= 2)
          Semantics(
            label: 'Saldo de tus cuentas, últimos 30 días',
            child: VxSparkline(
              values: [for (final p in history) p.balance],
              height: 64,
            ),
          ),
        const SizedBox(height: 14),
        _Breakdown(worth: worth, debts: debts),
      ],
    );
  }
}

class _NetPill extends ConsumerWidget {
  const _NetPill({required this.net});
  final double net;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = net > 0
        ? AppColors.positive
        : net < 0
        ? AppColors.negative
        : context.colors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VxAmount(
            net,
            signed: true,
            style: AppTypography.labelL.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(' este mes', style: AppTypography.labelL.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _Breakdown extends ConsumerWidget {
  const _Breakdown({required this.worth, required this.debts});
  final NetWorth worth;
  final double debts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final freshness = ref.watch(portfolioProvider).valueOrNull?.worstFreshness;
    DataProvenance? provenance;
    String? provenanceLabel;
    if (worth.investments != null) {
      if (worth.investmentsPartial) {
        provenance = DataProvenance.estimated;
        provenanceLabel = 'Parcial';
      } else if (freshness == QuoteFreshness.stale) {
        provenance = DataProvenance.stale;
      } else if (worth.investmentsEstimated) {
        provenance = DataProvenance.estimated;
      } else {
        provenance = provenanceFor(freshness);
      }
    }
    final label = AppTypography.labelM.copyWith(color: c.textTertiary);
    final value = AppTypography.amountM.copyWith(color: c.textPrimary);

    Widget col(
      String title,
      Widget amount, {
      VoidCallback? onTap,
      Widget? badge,
    }) => Expanded(
      child: VxPressable(
        onTap: onTap,
        haptic: onTap != null,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: label),
                  if (badge != null) ...[const SizedBox(width: 4), badge],
                ],
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: amount),
          ],
        ),
      ),
    );

    final divider = Container(width: 1, height: 30, color: c.ink(0.12));
    return Row(
      children: [
        col(
          'Cuentas',
          VxAmount(worth.cash, style: value),
          onTap: () =>
              ref.read(selectedNavIndexProvider.notifier).state = AppTab.wallet,
        ),
        divider,
        col(
          'Inversiones',
          worth.investments == null
              ? Text('—', style: value.copyWith(color: c.textTertiary))
              : VxAmount(worth.investments!, style: value),
          badge: provenance == null || provenance == DataProvenance.api
              ? null
              : VxProvenanceBadge(provenance, label: provenanceLabel),
          onTap: () => ref.read(selectedNavIndexProvider.notifier).state =
              AppTab.investments,
        ),
        divider,
        col(
          'Deudas',
          debts > 0
              ? VxAmount(-debts, style: value)
              : VxAmount(0, style: value),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const LoansPage())),
        ),
      ],
    );
  }
}

// ── Quick actions ────────────────────────────────────────────────────────────

class HomeQuickActions extends ConsumerWidget {
  const HomeQuickActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Action(
          icon: Icons.add_rounded,
          label: 'Agregar',
          primary: true,
          onTap: () => requestShell(ref, ShellRequest.quickAdd),
        ),
        _Action(
          icon: Icons.swap_horiz_rounded,
          label: 'Transferir',
          onTap: () => requestShell(ref, ShellRequest.transfer),
        ),
        _Action(
          icon: Icons.file_download_outlined,
          label: 'Importar',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ImportPage())),
        ),
        _Action(
          icon: Icons.more_horiz_rounded,
          label: 'Más',
          onTap: () => _showMore(context),
        ),
      ],
    );
  }

  void _showMore(BuildContext context) {
    void push(Widget page) {
      Navigator.of(context).pop();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) {
        final c = ctx.colors;
        final items = <(IconData, String, Color, VoidCallback)>[
          (
            Icons.receipt_long_rounded,
            'Movimientos',
            AppColors.accent,
            () => push(const AllTransactionsPage()),
          ),
          (
            Icons.event_repeat_rounded,
            'Recurrentes',
            AppColors.petroleum,
            () => push(const RecurringTransactionsPage()),
          ),
          (
            Icons.subscriptions_rounded,
            'Suscripciones',
            AppColors.catFood,
            () => push(const SubscriptionsPage()),
          ),
          (
            Icons.handshake_rounded,
            'Préstamos',
            AppColors.catEntertainment,
            () => push(const LoansPage()),
          ),
          (
            Icons.calendar_month_rounded,
            'Calendario',
            AppColors.catTransport,
            () => push(const FinancialCalendarPage()),
          ),
          (
            Icons.category_rounded,
            'Categorías',
            AppColors.catHealth,
            () => push(const WalletCategoriesPage()),
          ),
        ];
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: VxSheetSurface(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: DragHandle()),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Más acciones',
                    style: AppTypography.headingM.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: AppSpacing.lg,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 1.05,
                    children: [
                      for (final (icon, label, color, onTap) in items)
                        _MoreTile(
                          icon: icon,
                          label: label,
                          color: color,
                          onTap: onTap,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  VxPressable(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        useSafeArea: true,
                        builder: (_) => const CustomizeHomeSheet(),
                      );
                    },
                    semanticLabel: 'Personalizar Inicio',
                    child: VxGlass(
                      role: VxGlassRole.control,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      shadow: false,
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.dashboard_customize_rounded,
                              size: 18,
                              color: c.textPrimary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              'Personalizar Inicio',
                              style: AppTypography.labelL.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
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
          ),
        );
      },
    );
  }
}

/// One tile of the "Más acciones" grid: a tinted glass glyph and its name.
class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxPressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          VxGlyph(icon, color: color, size: 56),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.labelM.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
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
    const size = 54.0;
    final circle = primary
        ? Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark ? Colors.white : AppColors.lightTextPrimary,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: 26,
              color: dark ? Colors.black : Colors.white,
            ),
          )
        : VxGlass(
            role: VxGlassRole.control,
            shape: BoxShape.circle,
            shadow: false,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, size: 24, color: c.textPrimary),
            ),
          );
    return VxPressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: label,
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            circle,
            const SizedBox(height: 8),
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

// ── Month card ───────────────────────────────────────────────────────────────

/// Ingresos / Gastos of the month with a pace bar: spending against the
/// budget (or income), with a marker for how far through the month we are.
class MonthPaceCard extends ConsumerWidget {
  const MonthPaceCard({super.key});

  static const _months = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
    'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final income = ref.watch(monthlyIncomeProvider);
    final expenses = ref.watch(monthlyExpensesProvider);
    final budget = ref.watch(totalBudgetLimitProvider);
    final now = DateTime.now();
    final pace = computeMonthPace(
      income: income,
      expenses: expenses,
      budgetLimit: budget,
      now: now,
    );
    final hide = ref.watch(hideAmountsProvider);
    final String sym = ref.watch(currencySymbolProvider);

    Widget figure(
      String label,
      double v,
      Color dot,
      VoidCallback onTap,
    ) => Expanded(
      child: VxPressable(
        onTap: onTap,
        scale: 0.98,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
              ],
            ),
            const SizedBox(height: 4),
            VxAmount(
              v,
              style: AppTypography.headingM.copyWith(color: c.textPrimary),
            ),
          ],
        ),
      ),
    );

    final remaining = pace.remaining;
    final leftText = remaining == null
        ? null
        : remaining >= 0
        ? 'Quedan ${maskMoney(hide, formatAmount(remaining, symbol: sym))} para ${pace.daysLeft} ${pace.daysLeft == 1 ? 'día' : 'días'}'
        : 'Te pasaste por ${maskMoney(hide, formatAmount(-remaining, symbol: sym))}';

    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.lg + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tu ${_months[now.month - 1]}',
                  style: AppTypography.headingM.copyWith(color: c.textPrimary),
                ),
              ),
              if (pace.basis != PaceBasis.none)
                Text(
                  pace.basis == PaceBasis.budget
                      ? 'vs. presupuesto'
                      : 'vs. ingresos',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              figure(
                'Ingresos',
                income,
                AppColors.positive,
                () => _openTx(context, income: true),
              ),
              figure(
                'Gastos',
                expenses,
                AppColors.negative,
                () => _openTx(context, income: false),
              ),
            ],
          ),
          if (pace.fraction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            VxPaceBar(fraction: pace.fraction!, marker: pace.dayFraction),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Hoy: ${(pace.dayFraction * 100).round()}% del mes',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
                const Spacer(),
                if (leftText != null)
                  Flexible(
                    child: Text(
                      leftText,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelM.copyWith(
                        color: remaining! < 0
                            ? AppColors.negative
                            : c.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _openTx(BuildContext context, {required bool income}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AllTransactionsPage(
          typeFilter: income ? TransactionType.income : TransactionType.expense,
        ),
      ),
    );
  }
}

// ── Próximos 7 días ──────────────────────────────────────────────────────────

final upcomingItemsProvider = Provider.autoDispose<List<UpcomingItem>>((ref) {
  final now = DateTime.now();
  final subs = ref.watch(activeSubscriptionsProvider);
  final loans = ref.watch(activeLoansProvider);
  final recurring = ref.watch(recurringListProvider);
  return upcomingWithin([
    for (final s in subs)
      UpcomingItem(
        kind: UpcomingKind.subscription,
        title: s.name,
        date: s.nextBillingDate,
        amount: s.amount,
        isIncome: false,
      ),
    for (final r in recurring)
      if (r.isActive)
        UpcomingItem(
          kind: UpcomingKind.recurring,
          title: r.merchant,
          date: r.nextDate,
          amount: r.amount,
          isIncome: r.type == 'income',
        ),
    for (final l in loans)
      if (l.dueDate != null)
        UpcomingItem(
          kind: l.type == LoanType.borrowedByMe
              ? UpcomingKind.loanPayment
              : UpcomingKind.loanCollection,
          title: l.name,
          date: l.dueDate!,
          amount: l.remainingAmount,
          isIncome: l.type == LoanType.lentByMe,
        ),
  ], now: now);
});

class UpcomingSection extends ConsumerWidget {
  const UpcomingSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final items = ref.watch(upcomingItemsProvider);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        VxSectionHeader(
          title: 'Próximos 7 días',
          actionLabel: 'Calendario',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const FinancialCalendarPage()),
          ),
        ),
        VxSurface(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    'Nada programado esta semana.',
                    style: AppTypography.bodyS.copyWith(color: c.textTertiary),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < items.length && i < 5; i++) ...[
                      if (i > 0) Divider(height: 1, color: c.ink(0.08)),
                      _UpcomingRow(item: items[i], now: now),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.item, required this.now});
  final UpcomingItem item;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, kind) = switch (item.kind) {
      UpcomingKind.subscription => (
        Icons.subscriptions_outlined,
        'Suscripción',
      ),
      UpcomingKind.recurring => (Icons.event_repeat_outlined, 'Recurrente'),
      UpcomingKind.loanPayment => (
        Icons.handshake_outlined,
        'Pago de préstamo',
      ),
      UpcomingKind.loanCollection => (
        Icons.handshake_outlined,
        'Cobro de préstamo',
      ),
    };
    final day = relativeDayLabel(item.date, now);
    return VxListRow(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: c.ink(0.07),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              day
                  .split(' ')
                  .first
                  .substring(0, math.min(3, day.split(' ').first.length))
                  .toUpperCase(),
              style: AppTypography.labelS.copyWith(
                color: AppColors.accent,
                fontSize: 9,
                letterSpacing: 0.4,
              ),
            ),
            Text(
              '${item.date.day}',
              style: AppTypography.headingS.copyWith(
                color: c.textPrimary,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
      title: item.title,
      subtitle: '$kind · $day',
      trailing: VxAmount(
        item.isIncome ? item.amount : -item.amount,
        signed: item.isIncome,
        style: AppTypography.amountM.copyWith(
          color: item.isIncome ? AppColors.positive : c.textPrimary,
        ),
      ),
    );
  }
}
