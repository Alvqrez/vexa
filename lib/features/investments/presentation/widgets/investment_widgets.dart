import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../data/market_data/market_data.dart';
import '../../domain/money.dart';
import '../../domain/models/investment_models.dart';
import '../../domain/portfolio_engine.dart';

/// Exact [Money] rendered through the design system (privacy mask, tabular
/// figures). The double conversion here is display-only.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.money, {
    super.key,
    this.style,
    this.signed = false,
    this.colorBySign = false,
    this.compact = false,
  });

  final Money money;
  final TextStyle? style;
  final bool signed;
  final bool colorBySign;
  final bool compact;

  @override
  Widget build(BuildContext context) => VxAmount(
    money.toDouble(),
    symbol: currencyInfo(money.currency).symbol,
    decimals: money.decimals,
    style: style,
    signed: signed,
    colorBySign: colorBySign,
    compact: compact,
  );
}

/// "—" placeholder for figures that cannot be computed honestly.
class UnknownValue extends StatelessWidget {
  const UnknownValue({super.key, this.style});
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    '—',
    style: (style ?? AppTypography.amountM).copyWith(
      color: context.colors.textTertiary,
    ),
  );
}

final _dateFmt = DateFormat('d MMM yyyy', 'es');
final _dateTimeFmt = DateFormat('d MMM yyyy · HH:mm', 'es');

String formatDate(DateTime d) => _dateFmt.format(d.toLocal());
String formatDateTime(DateTime d) => _dateTimeFmt.format(d.toLocal());

/// "hace 3 min" style relative age for quote timestamps.
String formatAge(DateTime asOf, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).toUtc().difference(asOf.toUtc());
  if (diff.inMinutes < 1) return 'ahora';
  if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'hace ${diff.inHours} h';
  return 'el ${formatDate(asOf)}';
}

DataProvenance provenanceFor(QuoteFreshness? f) => switch (f) {
  QuoteFreshness.live => DataProvenance.api,
  QuoteFreshness.manual => DataProvenance.manual,
  QuoteFreshness.stale => DataProvenance.stale,
  QuoteFreshness.unavailable => DataProvenance.unavailable,
  null => DataProvenance.manual,
};

IconData institutionIcon(InvestmentInstitution i) => switch (i) {
  InvestmentInstitution.mercadoPago => Icons.account_balance_wallet_outlined,
  InvestmentInstitution.gbm => Icons.show_chart_rounded,
  InvestmentInstitution.bitcoin => Icons.currency_bitcoin_rounded,
  InvestmentInstitution.other => Icons.pie_chart_outline_rounded,
};

Color institutionColor(InvestmentInstitution i) => switch (i) {
  InvestmentInstitution.mercadoPago => AppColors.petroleumLight,
  InvestmentInstitution.gbm => AppColors.series[3],
  InvestmentInstitution.bitcoin => AppColors.warning,
  InvestmentInstitution.other => AppColors.catOther,
};

/// Single stacked bar + legend. Proportions are always labelled with a
/// percentage, so the chart never relies on colour alone.
class AllocationBar extends StatelessWidget {
  const AllocationBar({super.key, required this.slices});
  final List<AllocationSlice> slices;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (slices.isEmpty) return const SizedBox.shrink();
    Color colorAt(int i) => AppColors.series[i % AppColors.series.length];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                for (var i = 0; i < slices.length; i++)
                  Expanded(
                    flex: (slices[i].fraction * 1000).round().clamp(1, 1000),
                    child: Container(
                      margin: EdgeInsets.only(
                        right: i == slices.length - 1 ? 0 : 2,
                      ),
                      color: colorAt(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          children: [
            for (var i = 0; i < slices.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colorAt(i),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    slices[i].label,
                    style: AppTypography.labelM.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${(slices[i].fraction * 100).toStringAsFixed(1)}%',
                    style: AppTypography.labelM.copyWith(color: c.textPrimary),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Warnings produced by the valuation engine. Shown, never swallowed.
class IssuesList extends StatelessWidget {
  const IssuesList({super.key, required this.issues});
  final List<ValidationIssue> issues;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warningSurface,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Revisa estos datos',
                style: AppTypography.labelL.copyWith(color: c.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final i in issues.take(5))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '· ${i.message}',
                style: AppTypography.bodyS.copyWith(color: c.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}
