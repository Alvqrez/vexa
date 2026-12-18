import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../investments/domain/money.dart' show kCurrencies;
import '../../data/intelligence_api.dart';
import '../../data/intelligence_settings.dart';
import '../widgets/connection_sheet.dart';

final _analysisProvider = FutureProvider.autoDispose
    .family<MarketAnalysis, String>(
      (ref, vs) => ref.watch(intelligenceApiProvider).analysis('btc', vs),
    );

final _forecastProvider = FutureProvider.autoDispose
    .family<Forecast, ({String vs, int horizon})>(
      (ref, k) =>
          ref.watch(intelligenceApiProvider).forecast('btc', k.vs, k.horizon),
    );

final _performanceProvider = FutureProvider.autoDispose
    .family<LivePerformance, ({String vs, int horizon})>(
      (ref, k) => ref
          .watch(intelligenceApiProvider)
          .performance('btc', k.vs, horizonDays: k.horizon),
    );

String _pct(double? v, {int d = 1, bool signed = true}) {
  if (v == null) return '—';
  final s = (v * 100).toStringAsFixed(d);
  return signed && v > 0 ? '+$s%' : '$s%';
}

/// Vexa Intelligence — market analysis grounded in data, with its own
/// track record shown next to every probability.
class IntelligencePage extends ConsumerStatefulWidget {
  const IntelligencePage({super.key});

  @override
  ConsumerState<IntelligencePage> createState() => _IntelligencePageState();
}

class _IntelligencePageState extends ConsumerState<IntelligencePage> {
  int _horizon = 7;

  @override
  void initState() {
    super.initState();
    // One honest status probe per visit (health + auth check; no market data).
    ref.listenManual<IntelligenceSettings>(intelligenceSettingsProvider, (
      prev,
      next,
    ) {
      final becameReady =
          next.loaded &&
          next.config.isConfigured &&
          (prev == null || !prev.loaded || prev.config != next.config);
      if (becameReady &&
          ref.read(connectionStatusProvider) is ConnectionUnknown) {
        ref.read(connectionStatusProvider.notifier).check();
      }
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(intelligenceSettingsProvider);
    final vs = ref.watch(currencyCodeProvider).toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vexa Intelligence'),
        actions: [
          IconButton(
            key: const Key('intel-settings'),
            tooltip: 'Conexión del servicio',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => showIntelligenceConnectionSheet(context),
          ),
        ],
      ),
      body: !settings.loaded
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : !settings.config.isConfigured
          ? const _NotConfigured()
          : RefreshIndicator(
              color: AppColors.emerald,
              onRefresh: () async {
                ref.invalidate(_analysisProvider(vs));
                ref.invalidate(_forecastProvider((vs: vs, horizon: _horizon)));
                ref.invalidate(
                  _performanceProvider((vs: vs, horizon: _horizon)),
                );
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.sm,
                  AppSpacing.screenPadding,
                  AppSpacing.huge,
                ),
                children: [
                  const _ConnectionChip(),
                  const SizedBox(height: AppSpacing.lg),
                  _AnalysisSection(vs: vs),
                  const SizedBox(height: AppSpacing.xxl),
                  const VxSectionHeader(
                    title: 'Probabilidad de subida',
                    subtitle:
                        'Modelo estadístico evaluado contra una base histórica',
                  ),
                  VxSegmented<int>(
                    segments: const [
                      (1, '24 h'),
                      (7, '7 días'),
                      (30, '30 días'),
                    ],
                    selected: _horizon,
                    onChanged: (h) => setState(() => _horizon = h),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _ForecastSection(vs: vs, horizon: _horizon),
                ],
              ),
            ),
    );
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        const SizedBox(height: AppSpacing.xl),
        const VxGlyph(
          Icons.insights_rounded,
          color: AppColors.petroleumLight,
          size: 48,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'El servicio de análisis no está conectado',
          style: AppTypography.headingM.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Vexa Intelligence se ejecuta como un servicio aparte (Python) para '
          'que los modelos y los datos de mercado no vivan en tu teléfono. '
          'Todavía no hay una dirección de servicio configurada, así que no '
          'se muestra ningún análisis. Nada de lo que verías aquí sería '
          'inventado.',
          style: AppTypography.bodyM.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton.icon(
          key: const Key('intel-connect'),
          onPressed: () => showIntelligenceConnectionSheet(context),
          icon: const Icon(Icons.link_rounded, size: 18),
          label: const Text('Conectar servicio'),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'Cómo iniciar el servicio en tu computadora',
          style: AppTypography.labelM.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        VxSurface(
          child: Text(
            intelligenceSetupSteps(release: kReleaseMode),
            style: AppTypography.monoS.copyWith(
              color: c.textPrimary,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const VxNote(
          kReleaseMode
              ? 'Guía completa en docs/intelligence/GUIA_APK_RELEASE.md.'
              : 'Guía completa en intelligence_service/README.md.',
        ),
      ],
    );
  }
}

class _AnalysisSection extends ConsumerWidget {
  const _AnalysisSection({required this.vs});
  final String vs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final async = ref.watch(_analysisProvider(vs));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (e, _) => VxErrorState(
        title: 'Análisis no disponible',
        message: e is IntelligenceException ? e.userMessage : '$e',
        onRetry: () => ref.invalidate(_analysisProvider(vs)),
      ),
      data: (a) {
        final ind = a.indicators;
        final sym = kCurrencies[vs.toUpperCase()]?.symbol ?? '';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'BTC / ${vs.toUpperCase()}',
                  style: AppTypography.monoS.copyWith(color: c.textTertiary),
                ),
                const SizedBox(width: AppSpacing.sm),
                VxProvenanceBadge(
                  a.staleWarning == null
                      ? DataProvenance.api
                      : DataProvenance.stale,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              formatAmount(a.lastClose, symbol: sym, decimals: 0),
              style: AppTypography.displayM.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Cierre del ${a.asOf} · ${a.dataPoints} días de historial',
              style: AppTypography.labelM.copyWith(color: c.textTertiary),
            ),
            if (a.staleWarning != null) ...[
              const SizedBox(height: AppSpacing.sm),
              VxNote(
                'Datos guardados: ${a.staleWarning}',
                icon: Icons.history_rounded,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: VxMetric(
                    label: '24 h',
                    value: VxDelta(ind['change_1d']),
                  ),
                ),
                Expanded(
                  child: VxMetric(
                    label: '7 días',
                    value: VxDelta(ind['change_7d']),
                  ),
                ),
                Expanded(
                  child: VxMetric(
                    label: '30 días',
                    value: VxDelta(ind['change_30d']),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(height: 140, child: _SeriesChart(points: a.series)),
            const SizedBox(height: AppSpacing.xl),
            VxSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Régimen',
                        style: AppTypography.labelM.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _regimeLabel(a.regimeLabel),
                        style: AppTypography.labelL.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    a.regimeExplanation,
                    style: AppTypography.bodyS.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Text(
                        'Tendencia (50 días)',
                        style: AppTypography.labelM.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _trendLabel(a.trend),
                        style: AppTypography.labelL.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const VxSectionHeader(title: 'Indicadores técnicos'),
            VxSurface(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                children: [
                  _IndRow(
                    'RSI (14)',
                    ind['rsi_14']?.toStringAsFixed(1) ?? '—',
                    _rsiZone(ind['rsi_14']),
                  ),
                  _IndRow(
                    'MACD hist.',
                    ind['macd_hist']?.toStringAsFixed(0) ?? '—',
                    (ind['macd_hist'] ?? 0) >= 0
                        ? 'Impulso positivo'
                        : 'Impulso negativo',
                  ),
                  _IndRow(
                    'Precio vs SMA 50',
                    _vsSma(a.lastClose, ind['sma_50']),
                    null,
                  ),
                  _IndRow(
                    'Precio vs SMA 200',
                    _vsSma(a.lastClose, ind['sma_200']),
                    ind['sma_200'] == null ? 'Requiere 200 días' : null,
                  ),
                  _IndRow(
                    'Volatilidad 30 d (anual.)',
                    _pct(ind['volatility_30d'], signed: false),
                    null,
                  ),
                  _IndRow(
                    'Caída desde máximo',
                    _pct(ind['current_drawdown']),
                    null,
                  ),
                  _IndRow(
                    'Máx. caída del periodo',
                    _pct(ind['max_drawdown']),
                    null,
                    last: true,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static String _vsSma(double price, double? sma) =>
      sma == null || sma == 0 ? '—' : _pct(price / sma - 1);

  static String _rsiZone(double? r) => r == null
      ? ''
      : r >= 70
      ? 'Sobrecompra histórica'
      : r <= 30
      ? 'Sobreventa histórica'
      : 'Zona neutral';

  static String _trendLabel(String t) => switch (t) {
    'up' => 'Alcista',
    'down' => 'Bajista',
    'sideways' => 'Lateral',
    _ => 'Sin datos',
  };

  static String _regimeLabel(String r) => switch (r) {
    'bull_calm' => 'Alcista · calma',
    'bull_volatile' => 'Alcista · volátil',
    'bear_calm' => 'Bajista · calma',
    'bear_volatile' => 'Bajista · volátil',
    _ => 'Indeterminado',
  };
}

class _IndRow extends StatelessWidget {
  const _IndRow(this.label, this.value, this.note, {this.last = false});
  final String label;
  final String value;
  final String? note;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.glassBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.labelL.copyWith(color: c.textPrimary),
                ),
                if (note != null && note!.isNotEmpty)
                  Text(
                    note!,
                    style: AppTypography.labelS.copyWith(color: c.textTertiary),
                  ),
              ],
            ),
          ),
          Text(
            value,
            style: AppTypography.monoS.copyWith(
              color: c.textPrimary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeriesChart extends StatelessWidget {
  const _SeriesChart({required this.points});
  final List<PricePoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return const SizedBox.shrink();
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].close),
    ];
    final color = spots.last.y >= spots.first.y
        ? AppColors.positive
        : AppColors.negative;
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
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
  }
}

class _ForecastSection extends ConsumerWidget {
  const _ForecastSection({required this.vs, required this.horizon});
  final String vs;
  final int horizon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final key = (vs: vs, horizon: horizon);
    final async = ref.watch(_forecastProvider(key));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (e, _) => VxErrorState(
        title: 'Estimación no disponible',
        message: e is IntelligenceException ? e.userMessage : '$e',
        onRetry: () => ref.invalidate(_forecastProvider(key)),
      ),
      data: (f) {
        final ev = f.evaluation;
        final (verdictTitle, verdictBody, verdictColor) = switch (ev.verdict) {
          'evidence_of_skill' => (
            'El modelo mostró ventaja sobre la base histórica',
            'En ${ev.nTest} días no vistos, sus probabilidades fueron más '
                'precisas que la frecuencia histórica de subidas. Aun así, el '
                'pasado no garantiza el futuro.',
            AppColors.positive,
          ),
          'inconclusive' => (
            'Sin evidencia clara de ventaja',
            'En datos no vistos el modelo fue apenas mejor que la base '
                'histórica, dentro del margen de error. Trátalo como orientativo.',
            AppColors.warning,
          ),
          'no_skill' => (
            'El modelo no supera a la base histórica',
            'En ${ev.nTest} días no vistos, sus probabilidades fueron menos '
                'precisas que simplemente usar la frecuencia histórica de '
                'subidas. Esta estimación no debería influir en tus decisiones.',
            AppColors.negative,
          ),
          _ => (
            'Datos insuficientes para evaluar',
            'No hay suficiente historial fuera de muestra para medir el modelo.',
            c.textSecondary,
          ),
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProbabilityBar(f: f),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: verdictColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: verdictColor.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    verdictTitle,
                    style: AppTypography.labelL.copyWith(
                      color: c.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    verdictBody,
                    style: AppTypography.bodyS.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const VxSectionHeader(title: 'Evaluación fuera de muestra'),
            VxSurface(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                children: [
                  _IndRow(
                    'Error (Brier) del modelo',
                    ev.brierModel?.toStringAsFixed(4) ?? '—',
                    'Menor es mejor',
                  ),
                  _IndRow(
                    'Error (Brier) de la base',
                    ev.brierBaseline?.toStringAsFixed(4) ?? '—',
                    'Frecuencia histórica de subidas',
                  ),
                  _IndRow(
                    'Ventaja vs base',
                    _pct(ev.skill),
                    'Intervalo 90%: ${_pct(ev.skillLow)} a ${_pct(ev.skillHigh)}',
                  ),
                  _IndRow(
                    'Aciertos de dirección',
                    _pct(ev.accuracy, signed: false),
                    null,
                  ),
                  _IndRow(
                    'Días evaluados',
                    '${ev.nTest}',
                    ev.testStart == null
                        ? null
                        : '${ev.testStart} → ${ev.testEnd}',
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const VxSectionHeader(
              title: 'Estrategia simulada',
              subtitle: 'Invertido si P(subida) > 50 %, si no en efectivo',
            ),
            VxSurface(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                children: [
                  _IndRow(
                    'Con el modelo',
                    _pct(f.strategyReturn),
                    '${f.trades} operaciones · costo ${_pct(f.costPerTrade, d: 2, signed: false)} c/u',
                  ),
                  _IndRow(
                    'Comprar y mantener',
                    _pct(f.buyHoldReturn),
                    'Mismo periodo',
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            _LivePerformance(vs: vs, horizon: horizon),
            const SizedBox(height: AppSpacing.xl),
            VxNote(
              'Modelo ${f.modelVersion} · entrenado con ${f.nTrain} días '
              '(${f.trainStart} → ${f.trainEnd}). ${f.disclaimer}',
            ),
          ],
        );
      },
    );
  }
}

class _ProbabilityBar extends StatelessWidget {
  const _ProbabilityBar({required this.f});
  final Forecast f;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        double x(double p) => (p.clamp(0.0, 1.0)) * w;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _pct(f.probUp, signed: false, d: 0),
                  style: AppTypography.displayM.copyWith(color: c.textPrimary),
                ),
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'rango ${_pct(f.probLow, d: 0, signed: false)}–${_pct(f.probHigh, d: 0, signed: false)}',
                    style: AppTypography.labelM.copyWith(color: c.textTertiary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 22,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 9,
                    child: Container(height: 4, color: c.glassMedium),
                  ),
                  Positioned(
                    left: x(f.probLow),
                    width: (x(f.probHigh) - x(f.probLow)).clamp(2.0, w),
                    top: 7,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.petroleumLight.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (x(f.baselineProbUp) - 1).clamp(0.0, w - 2),
                    top: 2,
                    child: Container(
                      width: 2,
                      height: 18,
                      color: c.textTertiary,
                    ),
                  ),
                  Positioned(
                    left: (x(f.probUp) - 6).clamp(0.0, w - 12),
                    top: 5,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: c.textPrimary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '0%',
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
                const Spacer(),
                Text(
                  '│ base histórica ${_pct(f.baselineProbUp, d: 0, signed: false)}',
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
                const Spacer(),
                Text(
                  '100%',
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _LivePerformance extends ConsumerWidget {
  const _LivePerformance({required this.vs, required this.horizon});
  final String vs;
  final int horizon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_performanceProvider((vs: vs, horizon: horizon)));
    final p = async.valueOrNull;
    if (p == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VxSectionHeader(
          title: 'Historial real de predicciones',
          subtitle:
              'Cada estimación servida se registra y se califica al vencer',
        ),
        VxSurface(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(
            children: [
              _IndRow(
                'Registradas',
                '${p.total}',
                '${p.pending} pendientes de vencer',
              ),
              _IndRow('Calificadas', '${p.resolved}', null),
              _IndRow(
                'Ventaja real vs base',
                _pct(p.skill),
                p.resolved < 20 ? 'Muestra todavía pequeña' : null,
              ),
              _IndRow(
                'Estado',
                p.degraded == true
                    ? 'Degradado'
                    : p.degraded == false
                    ? 'Estable'
                    : 'Sin datos',
                p.degraded == true
                    ? 'El error reciente supera al de la base histórica'
                    : null,
                last: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Compact status line above the analysis; tap opens the connection sheet.
class _ConnectionChip extends ConsumerWidget {
  const _ConnectionChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final status = ref.watch(connectionStatusProvider);
    final host = Uri.tryParse(
      ref.watch(intelligenceSettingsProvider).config.baseUrl,
    )?.authority;
    final (Color dot, String label) = switch (status) {
      ConnectionOk(:final check) when check.authorized == true => (
        AppColors.positive,
        'Conectado',
      ),
      ConnectionOk(:final check) when check.authorized == null => (
        AppColors.warning,
        'Token sin verificar',
      ),
      ConnectionOk() => (AppColors.warning, 'Token rechazado'),
      ConnectionFailed() => (AppColors.negative, 'Sin conexión'),
      ConnectionChecking() => (c.textTertiary, 'Probando…'),
      ConnectionUnknown() => (c.textTertiary, 'Servicio configurado'),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: VxSurface(
        key: const Key('intel-chip'),
        radius: AppRadii.pill,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        onTap: () => showIntelligenceConnectionSheet(context),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                host == null || host.isEmpty ? label : '$label · $host',
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelM.copyWith(color: c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Commands shown while no service is configured. Release builds only accept
/// https://, so they must never suggest a LAN http:// address.
String intelligenceSetupSteps({required bool release}) => release
    ? '# 1. En tu PC, inicia el servicio\n'
          'cd intelligence_service\n'
          'source .venv/Scripts/activate\n'
          'VEXA_INTEL_TOKEN=tu-token \\\n'
          '  uvicorn vexa_intel.api:app --port 8000\n\n'
          '# 2. Dale una dirección https (Tailscale)\n'
          'tailscale serve --bg 8000\n\n'
          '# 3. Aquí, en Conectar servicio\n'
          'https://tu-pc.tu-red.ts.net'
    : 'cd intelligence_service\n'
          'source .venv/Scripts/activate\n'
          'uvicorn vexa_intel.api:app --port 8000\n\n'
          '# Emulador Android → http://10.0.2.2:8000\n'
          '# Teléfono: adb reverse tcp:8000 tcp:8000\n'
          '#   y usa http://127.0.0.1:8000';
