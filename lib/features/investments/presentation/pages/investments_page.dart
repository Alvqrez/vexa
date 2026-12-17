import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../../../shared/widgets/vexa_empty_state.dart';
import '../../../intelligence/presentation/pages/intelligence_page.dart';
import '../../domain/models/investment_models.dart';
import '../../domain/money.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../domain/portfolio_engine.dart';
import '../providers/investments_providers.dart';
import '../widgets/investment_sheets.dart';
import '../widgets/investment_widgets.dart';
import 'investment_account_page.dart';

/// Investments tab: portfolio overview → accounts → market intelligence.
class InvestmentsPage extends ConsumerWidget {
  const InvestmentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(portfolioProvider);
    final c = context.colors;

    return Stack(
      children: [
        const VxPageBackground(),
        SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppColors.emerald,
            backgroundColor: c.card,
            onRefresh: () => refreshQuotes(ref),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.lg,
                    AppSpacing.screenPadding,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Invertir',
                            style: AppTypography.titleL.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        Tooltip(
                          message: 'Nueva cuenta de inversión',
                          child: VxPressable(
                            semanticLabel: 'Nueva cuenta de inversión',
                            onTap: () => showAddInvestmentAccountSheet(context),
                            child: VxGlass(
                              role: VxGlassRole.control,
                              shape: BoxShape.circle,
                              shadow: false,
                              child: SizedBox.square(
                                dimension: 42,
                                child: Icon(
                                  Icons.add_rounded,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenPadding,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: async.when(
                      loading: () => const _Loading(),
                      error: (e, _) => Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xl),
                        child: VxErrorState(
                          title: 'No se pudieron cargar tus inversiones',
                          message: 'Tus datos están seguros en el dispositivo.',
                          onRetry: () =>
                              ref.read(investmentsProvider.notifier).load(),
                        ),
                      ),
                      data: (view) =>
                          view.portfolio.accounts.isEmpty &&
                              view.portfolio.otherCurrencyAccounts.isEmpty
                          ? const _Empty()
                          : _Content(view: view),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: NavBarClearance(extra: AppSpacing.huge * 2),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: AppSpacing.xxl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonPlaceholder(width: 120, height: 12),
        SizedBox(height: AppSpacing.md),
        SkeletonPlaceholder(width: 220, height: 36),
        SizedBox(height: AppSpacing.xxl),
        AccountListSkeleton(),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.huge),
    child: Column(
      children: [
        VexaEmptyState(
          icon: Icons.show_chart_rounded,
          title: 'Aún no registras inversiones',
          body:
              'Agrega tu cuenta de Mercado Pago o tu Bitcoin para ver '
              'tu patrimonio completo, rendimientos reales y asignación.',
          actionLabel: 'Agregar cuenta',
          onAction: () => showAddInvestmentAccountSheet(context),
        ),
        const SizedBox(height: AppSpacing.xxl),
        const _IntelligenceEntry(),
      ],
    ),
  );
}

class _Content extends StatelessWidget {
  const _Content({required this.view});
  final PortfolioView view;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pf = view.portfolio;
    final freshness = view.worstFreshness;
    final ret = pf.totalReturn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xl),
        VxEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Valor del portafolio',
                    style: AppTypography.labelL.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (pf.isEstimated)
                    const VxProvenanceBadge(DataProvenance.estimated)
                  else if (freshness != null)
                    VxProvenanceBadge(provenanceFor(freshness)),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: VxOdometer(
                  pf.totalValue.toDouble(),
                  symbol: currencyInfo(pf.totalValue.currency).symbol,
                  decimals: pf.totalValue.decimals,
                  style: AppTypography.hero,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        VxSurface(
          child: Row(
            children: [
              Expanded(
                child: VxMetric(
                  label: 'Aportado neto',
                  value: MoneyText(pf.netContributions),
                ),
              ),
              Container(width: 1, height: 36, color: c.ink(0.10)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: VxMetric(
                  label: 'Rendimiento total',
                  value: ret == null
                      ? const UnknownValue()
                      : MoneyText(ret, colorBySign: true),
                  footnote: VxDelta(pf.totalReturnPct),
                ),
              ),
            ],
          ),
        ),
        if (pf.isPartial) ...[
          const SizedBox(height: AppSpacing.md),
          const VxNote(
            'Algunas posiciones no tienen precio disponible: el '
            'valor mostrado es parcial y el rendimiento no se calcula.',
          ),
        ],
        if (pf.byClass.length > 1) ...[
          const SizedBox(height: AppSpacing.xxl),
          const VxSectionHeader(title: 'Distribución'),
          VxSurface(child: AllocationBar(slices: pf.byClass)),
        ],
        const SizedBox(height: AppSpacing.xxl),
        VxSectionHeader(
          title: 'Posiciones',
          actionLabel: 'Agregar',
          onAction: () => showAddInvestmentAccountSheet(context),
        ),
        _AccountList(valuations: pf.accounts),
        if (pf.otherCurrencyAccounts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          VxSectionHeader(
            title: 'En otras monedas',
            subtitle:
                'No se suman al total: Vexa no convierte divisas '
                'automáticamente.',
          ),
          _AccountList(valuations: pf.otherCurrencyAccounts),
        ],
        const SizedBox(height: AppSpacing.xxl),
        const _IntelligenceEntry(),
        const SizedBox(height: AppSpacing.xl),
        const VxNote(
          'Rendimiento total = valor actual − (depósitos − retiros). Es un '
          'rendimiento simple, no ponderado por tiempo. Vexa no ejecuta '
          'operaciones: toda la información es informativa.',
        ),
      ],
    );
  }
}

class _AccountList extends StatelessWidget {
  const _AccountList({required this.valuations});
  final List<AccountValuation> valuations;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final visible = valuations.where((v) => !v.account.archived).toList();
    return VxSurface(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) Divider(color: c.glassBorder, height: 1),
            _AccountRow(v: visible[i]),
          ],
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.v});
  final AccountValuation v;

  @override
  Widget build(BuildContext context) {
    final a = v.account;
    final ret = v.totalReturn;
    final subtitle = switch (v.status) {
      ValuationStatus.empty => 'Sin movimientos',
      ValuationStatus.partial => 'Precio no disponible',
      ValuationStatus.estimated
          when !v.hasSnapshot &&
              a.valuationMethod == ValuationMethod.balanceSnapshot =>
        'Registra tu saldo para ver el rendimiento',
      ValuationStatus.estimated => 'Estimado desde el último saldo',
      _ => a.institution.label,
    };
    return VxListRow(
      leading: VxGlyph(
        institutionIcon(a.institution),
        color: institutionColor(a.institution),
      ),
      title: a.name,
      subtitle: subtitle,
      trailing: MoneyText(v.value),
      trailingSub: ret == null
          ? null
          : MoneyText(ret, colorBySign: true, style: AppTypography.amountS),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => InvestmentAccountPage(accountId: a.id),
        ),
      ),
    );
  }
}

class _IntelligenceEntry extends StatelessWidget {
  const _IntelligenceEntry();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const IntelligencePage())),
      child: Row(
        children: [
          VxGlyph(Icons.insights_rounded, color: AppColors.accent),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vexa Intelligence',
                  style: AppTypography.headingS.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Indicadores técnicos, régimen y probabilidades',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.textTertiary),
        ],
      ),
    );
  }
}
