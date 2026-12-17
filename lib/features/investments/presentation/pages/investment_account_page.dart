import 'package:fl_chart/fl_chart.dart';
import '../../../../shared/design_system/vx_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../data/market_data/market_data.dart';
import '../../domain/money.dart';
import '../../domain/models/investment_models.dart';
import '../../domain/performance.dart';
import '../../domain/portfolio_engine.dart';
import '../providers/investments_providers.dart';
import '../widgets/investment_sheets.dart';
import '../widgets/investment_widgets.dart';
import '../../../import/domain/import_models.dart' show ImportTargetKind;
import '../../../import/presentation/import_page.dart';

typedef _HistoryKey = ({String assetId, String currency, int days});

final _priceHistoryProvider = FutureProvider.autoDispose
    .family<
      ({List<PriceQuote> points, MarketDataException? error}),
      _HistoryKey
    >((ref, k) async {
      final asset = Assets.byId(k.assetId);
      if (asset == null) return (points: <PriceQuote>[], error: null);
      return ref
          .watch(marketDataServiceProvider)
          .history(asset, k.currency, days: k.days);
    });

class InvestmentAccountPage extends ConsumerWidget {
  const InvestmentAccountPage({super.key, required this.accountId});
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final view = ref.watch(portfolioProvider).valueOrNull;
    final v = view?.valuations[accountId];
    final entries =
        ref.watch(investmentsProvider).valueOrNull?.entriesFor(accountId) ??
        const <InvestmentEntry>[];

    if (v == null) {
      // Deleted while open, or still loading.
      return Scaffold(
        backgroundColor: c.background,
        body: const Stack(
          children: [
            VxPageBackground(),
            SafeArea(
              child: Column(
                children: [
                  VxPageHeader(title: ''),
                  Expanded(child: Center(child: CircularProgressIndicator())),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final a = v.account;
    final ordered = sortEntries(entries).reversed.toList();
    final snapshot = a.valuationMethod == ValuationMethod.balanceSnapshot;

    return Scaffold(
      backgroundColor: c.background,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: VxPillButton(
        label: snapshot ? 'Registrar' : 'Movimiento',
        icon: Icons.add_rounded,
        expand: false,
        onTap: () => showAddEntrySheet(context, a),
      ),
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: Column(
              children: [
                VxPageHeader(
                  title: a.name,
                  trailing: VxCircleButton(
                    icon: Icons.more_horiz_rounded,
                    label: 'Opciones',
                    onTap: () => _showOptions(context, ref, a),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.emerald,
                    backgroundColor: c.card,
                    onRefresh: () => refreshQuotes(ref),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        AppSpacing.sm,
                        AppSpacing.screenPadding,
                        120,
                      ),
                      children: [
                        _Summary(v: v, view: view!),
                        if (v.issues.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.lg),
                          IssuesList(issues: v.issues),
                        ],
                        if (snapshot)
                          _YieldSection(v: v)
                        else
                          _PositionsSection(
                            v: v,
                            freshness: {
                              for (final q in view.quotes.entries)
                                if (q.key.currency == a.currency)
                                  q.key.assetId: q.value.freshness,
                            },
                          ),
                        if (v.openPositions.any(
                          (p) => p.asset.marketDataId != null,
                        )) ...[
                          const SizedBox(height: AppSpacing.xl),
                          VxGlass(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: _PriceChart(
                              asset: v.openPositions
                                  .firstWhere(
                                    (p) => p.asset.marketDataId != null,
                                  )
                                  .asset,
                              currency: a.currency,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xl),
                        if (ordered.isEmpty)
                          VxSettingsSection(
                            title: 'Movimientos',
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Text(
                                  snapshot
                                      ? 'Empieza registrando tu primer depósito y el saldo que '
                                            've en la app.'
                                      : 'Registra tu primera compra.',
                                  style: AppTypography.bodyM.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          VxSettingsSection(
                            title: 'Movimientos',
                            trailingTitle: '${entries.length} en total',
                            footer:
                                'Desliza un movimiento a la izquierda para eliminarlo.',
                            children: [
                              for (final e in ordered)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.lg,
                                  ),
                                  child: _EntryRow(entry: e),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showOptions(BuildContext context, WidgetRef ref, InvestmentAccount a) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (sheetContext) => VxSheetSurface(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.sm,
            AppSpacing.screenPadding,
            AppSpacing.xl,
          ),
          child: VxSettingsSection(
            title: a.name,
            children: [
              VxSettingsRow(
                icon: Icons.upload_file_rounded,
                label: 'Importar CSV',
                color: AppColors.accent,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _onMenu(context, ref, a, 'import');
                },
              ),
              VxSettingsRow(
                icon: a.archived
                    ? Icons.unarchive_rounded
                    : Icons.archive_rounded,
                label: a.archived ? 'Desarchivar' : 'Archivar',
                color: AppColors.warning,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _onMenu(context, ref, a, 'archive');
                },
              ),
              VxSettingsRow(
                icon: Icons.delete_outline_rounded,
                label: 'Eliminar',
                destructive: true,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _onMenu(context, ref, a, 'delete');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    InvestmentAccount a,
    String value,
  ) async {
    final notifier = ref.read(investmentsProvider.notifier);
    if (value == 'import') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImportPage(
            initialTarget: ImportTargetKind.investment,
            initialAccountId: a.id,
          ),
        ),
      );
      return;
    }
    if (value == 'archive') {
      await notifier.updateAccount(a.copyWith(archived: !a.archived));
      return;
    }
    final reversal = notifier.cashReversalFor(a.id);
    final total = reversal.values.fold<Money>(
      Money.zero(a.currency),
      (s, m) => s + m,
    );
    final ok = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: 'Eliminar cuenta',
      message:
          'Se eliminarán la cuenta y todos sus movimientos. '
          '${reversal.values.every((m) => m.isZero) ? '' : 'Los movimientos vinculados a Cartera se revertirán '
                    '(neto ${total.isNegative ? '' : '+'}${total.toDecimalString()} ${a.currency}). '}'
          'Si solo quieres ocultarla, archívala.',
      confirmLabel: 'Eliminar',
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    await notifier.deleteAccount(a.id);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.v, required this.view});
  final AccountValuation v;
  final PortfolioView view;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = v.account;
    final ret = v.totalReturn;
    QuoteFreshness? freshness;
    for (final e in view.quotes.entries) {
      if (e.key.currency == a.currency &&
          v.openPositions.any((p) => p.asset.id == e.key.assetId)) {
        freshness = e.value.freshness;
      }
    }

    final badge = switch (v.status) {
      ValuationStatus.estimated => const VxProvenanceBadge(
        DataProvenance.estimated,
      ),
      ValuationStatus.partial => const VxProvenanceBadge(
        DataProvenance.unavailable,
      ),
      _ when a.valuationMethod == ValuationMethod.balanceSnapshot =>
        const VxProvenanceBadge(DataProvenance.manual),
      _ => VxProvenanceBadge(provenanceFor(freshness)),
    };

    final metrics = <Widget>[
      VxMetric(label: 'Aportado neto', value: MoneyText(v.netContributions)),
      VxMetric(
        label: 'Rendimiento total',
        value: ret == null
            ? const UnknownValue()
            : MoneyText(ret, colorBySign: true),
        footnote: VxDelta(v.totalReturnPct),
      ),
      if (a.valuationMethod == ValuationMethod.marketPriced) ...[
        VxMetric(
          label: 'Ganancia realizada',
          value: MoneyText(v.realizedPnl, colorBySign: true),
        ),
        VxMetric(
          label: 'No realizada',
          value: v.unrealizedPnl == null
              ? const UnknownValue()
              : MoneyText(v.unrealizedPnl!, colorBySign: true),
        ),
        if (v.cash != null)
          VxMetric(label: 'Efectivo en cuenta', value: MoneyText(v.cash!)),
        if (!v.fees.isZero)
          VxMetric(label: 'Comisiones pagadas', value: MoneyText(v.fees)),
      ],
    ];

    return VxGlass(
      strength: 1.3,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'VALOR ACTUAL',
                  style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
                ),
              ),
              badge,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(
              v.value,
              style: AppTypography.hero.copyWith(
                fontSize: 40,
                color: c.textPrimary,
              ),
            ),
          ),
          if (v.valueAsOf != null) ...[
            const SizedBox(height: 4),
            Text(
              a.valuationMethod == ValuationMethod.balanceSnapshot
                  ? 'Último saldo registrado: ${formatDateTime(v.valueAsOf!)}'
                  : freshness == QuoteFreshness.manual
                  ? 'Precio manual más antiguo: ${formatDateTime(v.valueAsOf!)}'
                  : 'Precio ${formatAge(v.valueAsOf!)}',
              style: AppTypography.labelM.copyWith(color: c.textTertiary),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Divider(color: c.glassBorder, height: 1),
          const SizedBox(height: AppSpacing.lg),
          LayoutBuilder(
            builder: (context, box) {
              final half = (box.maxWidth - AppSpacing.md) / 2;
              return Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.lg,
                children: [
                  for (final m in metrics) SizedBox(width: half, child: m),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PositionsSection extends StatelessWidget {
  const _PositionsSection({required this.v, required this.freshness});
  final AccountValuation v;
  final Map<String, QuoteFreshness> freshness;

  @override
  Widget build(BuildContext context) {
    final open = v.openPositions;
    if (open.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: VxSettingsSection(
        title: 'Posiciones',
        trailingTitle: '${open.length}',
        dividerIndent: AppSpacing.lg + 40 + AppSpacing.md,
        footer: open.any((p) => p.asset.isCustom)
            ? 'Los activos propios usan el precio que registras tú; toca uno para actualizarlo.'
            : null,
        children: [
          for (final p in open)
            _PositionRow(
              p: p,
              currency: v.account.currency,
              freshness: freshness[p.asset.id],
            ),
        ],
      ),
    );
  }
}

class _PositionRow extends StatelessWidget {
  const _PositionRow({required this.p, required this.currency, this.freshness});
  final PositionValuation p;
  final String currency;
  final QuoteFreshness? freshness;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final avg = p.averageCost;
    final custom = p.asset.isCustom;
    final symbol = p.asset.symbol;
    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          VxGlyph(
            Icons.show_chart_rounded,
            color: custom ? AppColors.warning : AppColors.accent,
            size: 40,
            circle: true,
            child: Text(
              symbol.isEmpty ? '?' : symbol.substring(0, 1).toUpperCase(),
              style: AppTypography.labelL.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      symbol,
                      style: AppTypography.monoL.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        p.quantity.toDecimalString(),
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.monoS.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      'Costo prom. ',
                      style: AppTypography.labelS.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                    if (avg != null)
                      Flexible(
                        child: MoneyText(
                          avg,
                          style: AppTypography.labelS.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      )
                    else
                      Text(
                        '—',
                        style: AppTypography.labelS.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                  ],
                ),
                if (custom) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (p.quote != null) ...[
                        const VxProvenanceBadge(DataProvenance.manual),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            '${formatDate(p.quote!.asOf.toLocal())} · '
                            '${p.quote!.price.toDecimalString()} c/u',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                      ] else
                        Flexible(
                          child: Text(
                            'Sin precio registrado',
                            style: AppTypography.labelS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              p.marketValue == null
                  ? const UnknownValue()
                  : MoneyText(p.marketValue!),
              if (p.unrealizedPnl != null) ...[
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MoneyText(
                      p.unrealizedPnl!,
                      colorBySign: true,
                      style: AppTypography.labelS,
                    ),
                    const SizedBox(width: 6),
                    VxDelta(p.unrealizedPct),
                  ],
                ),
              ],
              if (custom) ...[
                const SizedBox(height: 4),
                Text(
                  p.quote == null ? 'Registrar precio' : 'Actualizar',
                  style: AppTypography.labelM.copyWith(
                    color: AppColors.emerald,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    if (!custom) return row;
    return InkWell(
      key: Key('position-$symbol'),
      onTap: () => showManualPriceSheet(context, p.asset, currency),
      child: row,
    );
  }
}

class _YieldSection extends StatelessWidget {
  const _YieldSection({required this.v});
  final AccountValuation v;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final periods = v.yieldPeriods.reversed.toList();
    final last = v.lastYieldPeriod;
    if (!v.hasSnapshot) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xl),
        child: VxSurface(
          onTap: () => showAddEntrySheet(
            context,
            v.account,
            initialType: InvestmentEntryType.balanceSnapshot,
          ),
          child: const VxNote(
            'Registra el saldo que ves en la app de la institución. Con dos o '
            'más saldos, Vexa calcula cuánto rindió tu dinero entre cada uno '
            '— sin confundirlo con tus depósitos.',
            icon: Icons.edit_note_rounded,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (last != null) ...[
            VxGlass(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: VxMetric(
                      label: 'Rendimiento diario prom. (último periodo)',
                      value: averageDailyYield(last) == null
                          ? const UnknownValue()
                          : MoneyText(
                              averageDailyYield(last)!,
                              colorBySign: true,
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: VxMetric(
                      label: 'Tasa anualizada estimada',
                      value: Text(
                        _annualized(last),
                        style: AppTypography.amountM.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          VxSettingsSection(
            title: 'Rendimientos',
            footer:
                'Rendimiento del periodo = saldo final − saldo inicial − '
                '(depósitos − retiros). Registrar saldos con frecuencia mejora la '
                'precisión.',
            children: [
              if (periods.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Con un segundo saldo registrado verás el primer periodo.',
                    style: AppTypography.bodyM.copyWith(color: c.textSecondary),
                  ),
                ),
              for (final period in periods)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: VxListRow(
                    title:
                        '${formatDate(period.start)} → ${formatDate(period.end)}',
                    subtitle: period.netFlows.isZero
                        ? 'Sin depósitos ni retiros'
                        : 'Flujos netos ${period.netFlows.isNegative ? '' : '+'}'
                              '${period.netFlows.toDecimalString()}',
                    trailing: MoneyText(period.yieldAmount, colorBySign: true),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _annualized(YieldPeriod p) {
    final r = periodYieldRate(p);
    if (r == null) return '—';
    final days = p.length.inSeconds / 86400;
    // Simple (non-compounded) scaling for short windows; compounding a few
    // days of yield exaggerates. Shown as an estimate only.
    final annual = r * 365 / days;
    return '${(annual * 100).toStringAsFixed(2)}%';
  }
}

class _EntryRow extends ConsumerWidget {
  const _EntryRow({required this.entry});
  final InvestmentEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final sub = [
      formatDate(e.timestamp),
      if (e.quantity != null)
        '${e.quantity!.toDecimalString()} ${e.assetId?.toUpperCase()}',
      if (e.linkedCashAccountId != null) 'vinculado a Cartera',
      if (e.note != null) e.note!,
    ].join(' · ');
    final signed = switch (e.type) {
      InvestmentEntryType.withdrawal ||
      InvestmentEntryType.sell ||
      InvestmentEntryType.fee => -e.amount,
      _ => e.amount,
    };
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        color: AppColors.negativeSurface,
        child: const Icon(
          Icons.delete_outline_rounded,
          color: AppColors.negative,
        ),
      ),
      confirmDismiss: (_) async {
        Haptics.mediumImpact();
        final err = await ref.read(investmentsProvider.notifier).deleteEntry(e);
        if (err != null && context.mounted) {
          await showVxCannot(
            context,
            title: 'No se puede eliminar',
            message: err,
          );
          return false;
        }
        return true;
      },
      child: VxListRow(
        title: e.type.label,
        subtitle: sub,
        trailing: e.type == InvestmentEntryType.balanceSnapshot
            ? MoneyText(e.amount)
            : MoneyText(signed, signed: true),
      ),
    );
  }
}

class _PriceChart extends ConsumerStatefulWidget {
  const _PriceChart({required this.asset, required this.currency});
  final Asset asset;
  final String currency;

  @override
  ConsumerState<_PriceChart> createState() => _PriceChartState();
}

class _PriceChartState extends ConsumerState<_PriceChart> {
  int _days = 90;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final async = ref.watch(
      _priceHistoryProvider((
        assetId: widget.asset.id,
        currency: widget.currency,
        days: _days,
      )),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VxSectionHeader(
          title: 'Precio de ${widget.asset.symbol}',
          subtitle: 'Fuente: CoinGecko · ${widget.currency}',
        ),
        VxSegmented<int>(
          segments: const [(30, '30D'), (90, '90D'), (365, '1A')],
          selected: _days,
          onChanged: (d) => setState(() => _days = d),
        ),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          height: 160,
          child: async.when(
            loading: () => const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (e, _) => Center(
              child: Text(
                'No disponible',
                style: AppTypography.labelM.copyWith(color: c.textTertiary),
              ),
            ),
            data: (r) {
              if (r.points.length < 2) {
                return Center(
                  child: Text(
                    r.error?.userMessage ?? 'Sin historial todavía',
                    textAlign: TextAlign.center,
                    style: AppTypography.labelM.copyWith(color: c.textTertiary),
                  ),
                );
              }
              final spots = [
                for (final p in r.points)
                  FlSpot(
                    p.asOf.millisecondsSinceEpoch.toDouble(),
                    p.price.toDouble(),
                  ),
              ];
              final up = spots.last.y >= spots.first.y;
              final color = up ? AppColors.positive : AppColors.negative;
              return LineChart(
                LineChartData(
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => c.cardElevated,
                      getTooltipItems: (items) => [
                        for (final it in items)
                          LineTooltipItem(
                            '${formatDate(DateTime.fromMillisecondsSinceEpoch(it.x.toInt()))}\n'
                            '${formatAmount(it.y, symbol: currencyInfo(widget.currency).symbol, decimals: 0)}',
                            AppTypography.labelM.copyWith(color: c.textPrimary),
                          ),
                      ],
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: false,
                      color: color,
                      barWidth: 1.6,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: color.withValues(alpha: 0.08),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (async.valueOrNull?.error != null &&
            (async.valueOrNull?.points.length ?? 0) >= 2)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: VxNote(
              'Mostrando historial guardado: ${async.valueOrNull!.error!.userMessage}',
            ),
          ),
      ],
    );
  }
}
