import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/widgets/animated_number.dart';
import '../../../../core/providers/settings_provider.dart';
import '../providers/home_provider.dart';
import '../../domain/models/transaction.dart';
import '../pages/all_transactions_page.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../investments/data/market_data/market_data.dart'
    show QuoteFreshness;
import '../../../investments/presentation/providers/investments_providers.dart';
import '../../../investments/presentation/widgets/investment_widgets.dart'
    show provenanceFor;

// ── Total balance / net worth ─────────────────────────────────────────────────

/// Home hero. Shows cash balance; once the user has investment accounts it
/// becomes net worth (cash + investments) with the breakdown and the
/// provenance of the investment figure underneath, so an estimated or
/// partially-priced portfolio is never presented as an exact number.
class SummaryBalanceCard extends ConsumerWidget {
  const SummaryBalanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final worth = ref.watch(netWorthProvider);
    final currency = ref.watch(currencySymbolProvider);
    final hidden = ref.watch(hideAmountsProvider);
    final hasInvestments = worth.investments != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          hasInvestments ? 'PATRIMONIO' : 'SALDO TOTAL',
          style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
        ),
        const SizedBox(height: 10),
        AnimatedNumber(
          value: hasInvestments ? worth.total : worth.cash,
          style: AppTypography.displayL.copyWith(color: c.textPrimary),
          prefix: currency,
          duration: const Duration(milliseconds: 900),
          showChangeBadge: true,
          animate: ref.watch(animationsEnabledProvider),
          hidden: hidden,
        ),
        if (hasInvestments) ...[
          const SizedBox(height: AppSpacing.md),
          _NetWorthBreakdown(worth: worth),
        ],
        const SizedBox(height: AppSpacing.md),
        const _MonthBadge(),
      ],
    );
  }
}

class _NetWorthBreakdown extends ConsumerWidget {
  const _NetWorthBreakdown({required this.worth});
  final NetWorth worth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final freshness = ref.watch(portfolioProvider).valueOrNull?.worstFreshness;
    final DataProvenance provenance;
    String? provenanceLabel;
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
    final labelStyle = AppTypography.labelS.copyWith(color: c.textTertiary);
    final valueStyle = AppTypography.amountS.copyWith(color: c.textSecondary);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Efectivo', style: labelStyle),
              const SizedBox(height: 2),
              VxAmount(worth.cash, style: valueStyle),
            ],
          ),
        ),
        Expanded(
          child: Semantics(
            button: true,
            label: 'Ver inversiones',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ref.read(selectedNavIndexProvider.notifier).state =
                  AppTab.investments,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Inversiones', style: labelStyle),
                      const SizedBox(width: 6),
                      VxProvenanceBadge(provenance, label: provenanceLabel),
                    ],
                  ),
                  const SizedBox(height: 2),
                  VxAmount(worth.investments ?? 0, style: valueStyle),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Income month-over-month badge ─────────────────────────────────────────────

class _MonthBadge extends ConsumerWidget {
  const _MonthBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pct = ref.watch(monthOverMonthProvider);
    if (pct == null) return const SizedBox.shrink();

    final isUp = pct >= 0;
    final color = isUp ? AppColors.positive : AppColors.negative;
    final sign = isUp ? '+' : '−';
    // This is income, not balance: say so. Same day-span on both sides.
    final label =
        'Ingresos $sign${pct.abs().toStringAsFixed(1)}% vs. mismo periodo del mes anterior';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isUp ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: 12,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: AppTypography.labelS.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

// ── Income / Expense cards row ────────────────────────────────────────────────

class SummaryCardsRow extends ConsumerWidget {
  const SummaryCardsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final income = ref.watch(monthlyIncomeProvider);
    final expenses = ref.watch(monthlyExpensesProvider);
    final currency = ref.watch(currencySymbolProvider);
    final hidden = ref.watch(hideAmountsProvider);

    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            label: 'INGRESOS',
            value: income,
            currency: currency,
            icon: Icons.arrow_downward_rounded,
            color: AppColors.positive,
            type: TransactionType.income,
            hidden: hidden,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _SummaryCard(
            label: 'EGRESOS',
            value: expenses,
            currency: currency,
            icon: Icons.arrow_upward_rounded,
            color: AppColors.negative,
            type: TransactionType.expense,
            hidden: hidden,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.currency,
    required this.icon,
    required this.color,
    required this.type,
    this.hidden = false,
  });

  final String label;
  final double value;
  final String currency;
  final IconData icon;
  final Color color;
  final TransactionType type;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AllTransactionsPage(typeFilter: type),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius + 2.5),
          // Outer shell: very faint color gradient
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.08),
              color.withValues(alpha: 0.01),
            ],
          ),
          border: Border.all(color: color.withValues(alpha: 0.22), width: 0.8),
        ),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  // Icon with gradient background
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.withValues(alpha: 0.32),
                          color.withValues(alpha: 0.14),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Icon(icon, size: 15, color: color),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  // Label uses the card's accent color
                  Text(
                    label,
                    style: AppTypography.eyebrow.copyWith(
                      color: color.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AnimatedNumber(
                value: value,
                prefix: currency,
                style: AppTypography.headingM.copyWith(
                  color: c.textPrimary,
                  letterSpacing: -0.5,
                ),
                duration: const Duration(milliseconds: 1000),
                hidden: hidden,
              ),
              const SizedBox(height: 4),
              Text(
                'Este mes',
                style: AppTypography.labelS.copyWith(color: c.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
