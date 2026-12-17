import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../../core/money/cash_money.dart';
import '../../domain/time_machine.dart';

/// Vexa Time Machine: muestra el costo de oportunidad de un gasto.
/// No es una herramienta de inversión — es una reflexión financiera.
class TimeMachinePage extends ConsumerStatefulWidget {
  const TimeMachinePage({super.key});

  @override
  ConsumerState<TimeMachinePage> createState() => _TimeMachinePageState();
}

class _TimeMachinePageState extends ConsumerState<TimeMachinePage>
    with SingleTickerProviderStateMixin {
  final _amountCtrl = TextEditingController(text: '2000');
  double _annualRate = 0.08;
  int _selectedYears = 10;

  late AnimationController _anim;

  static Color get _accent => AppColors.accent;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..revealForward();
    _amountCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _anim.dispose();
    super.dispose();
  }

  double get _amount {
    final v = double.tryParse(_amountCtrl.text.replaceAll(',', '.')) ?? 0;
    return v.isFinite && v > 0 ? roundCash(v) : 0;
  }

  void _replay() => _anim.forward(from: 0);

  void _select(int years) {
    Haptics.selectionClick();
    setState(() => _selectedYears = years);
    _replay();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final transactions = ref.watch(transactionsProvider);
    final cats = ref.watch(walletCategoriesProvider);
    String money(double v, {bool compact = false}) => maskMoney(
      hide,
      formatAmount(v, symbol: sym, decimals: 0, compact: compact),
    );

    // Mayores gastos de los últimos 90 días como puntos de partida.
    final ninetyAgo = DateTime.now().subtract(const Duration(days: 90));
    final suggestions =
        (transactions
                .where((t) => !t.isIncome && t.date.isAfter(ninetyAgo))
                .toList()
              ..sort((a, b) => b.amount.compareTo(a.amount)))
            .take(3)
            .toList();

    final amount = _amount;
    final future = compoundValue(amount, _annualRate, _selectedYears);
    final growth = growthPercent(amount, future);

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: Column(
              children: [
                const VxPageHeader(title: 'Time Machine'),
                Expanded(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      AppSpacing.huge,
                    ),
                    children: [
                      // ── Monto ───────────────────────────────────────
                      VxGlass(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Si en lugar de gastar…',
                              style: AppTypography.labelM.copyWith(
                                color: c.textTertiary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              key: const Key('tm-amount'),
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onSubmitted: (_) => _replay(),
                              style: AppTypography.hero.copyWith(
                                color: c.textPrimary,
                                fontSize: 40,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              decoration: InputDecoration(
                                prefixText: sym,
                                prefixStyle: AppTypography.hero.copyWith(
                                  color: c.textTertiary,
                                  fontSize: 40,
                                ),
                                hintText: '0',
                                hintStyle: AppTypography.hero.copyWith(
                                  color: c.textTertiary,
                                  fontSize: 40,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            if (suggestions.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Prueba con tus mayores gastos recientes',
                                style: AppTypography.labelS.copyWith(
                                  color: c.textTertiary,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.sm,
                                children: [
                                  for (final t in suggestions)
                                    Builder(
                                      builder: (context) {
                                        final cat = resolveCategory(
                                          t.category,
                                          cats,
                                        );
                                        return VxPressable(
                                          semanticLabel: t.merchant,
                                          onTap: () {
                                            Haptics.selectionClick();
                                            _amountCtrl.text = t.amount
                                                .toStringAsFixed(2);
                                            _replay();
                                          },
                                          child: VxGlass(
                                            role: VxGlassRole.control,
                                            radius: AppRadii.pill,
                                            shadow: false,
                                            padding: const EdgeInsets.fromLTRB(
                                              4,
                                              4,
                                              12,
                                              4,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                VxGlyph(
                                                  cat.icon,
                                                  color: cat.color,
                                                  size: 24,
                                                  circle: true,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  '${t.merchant} · ${money(t.amount)}',
                                                  style: AppTypography.labelM
                                                      .copyWith(
                                                        color: c.textPrimary,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // ── Resultado del horizonte elegido ─────────────
                      AnimatedBuilder(
                        animation: _anim,
                        builder: (context, _) {
                          final t = Curves.easeOutCubic.transform(_anim.value);
                          final shown = amount + (future - amount) * t;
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
                                        'EN $_selectedYears ${_selectedYears == 1 ? 'AÑO' : 'AÑOS'} PODRÍAN SER',
                                        style: AppTypography.eyebrow.copyWith(
                                          color: c.textTertiary,
                                        ),
                                      ),
                                    ),
                                    const VxProvenanceBadge(
                                      DataProvenance.estimated,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    money(shown),
                                    style: AppTypography.hero.copyWith(
                                      fontSize: 44,
                                      color: c.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                if (growth != null)
                                  Text(
                                    '+$growth % sobre ${money(amount)}',
                                    style: AppTypography.labelL.copyWith(
                                      color: AppColors.positive,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.lg),
                                SizedBox(
                                  height: 96,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _GrowthCurvePainter(
                                      progress: t,
                                      rate: _annualRate,
                                      years: _selectedYears,
                                      color: _accent,
                                      gridColor: c.glassBorder,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // ── Línea de tiempo ─────────────────────────────
                      Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.xs,
                          bottom: AppSpacing.md,
                        ),
                        child: Text(
                          'Línea de tiempo',
                          style: AppTypography.headingS.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      _TimelineRow(
                        label: 'Hoy',
                        value: money(amount),
                        caption: 'Lo que gastarías',
                        isFirst: true,
                        selected: false,
                        onTap: null,
                      ),
                      for (var i = 0; i < kTimeMachineYears.length; i++)
                        Builder(
                          builder: (context) {
                            final y = kTimeMachineYears[i];
                            final v = compoundValue(amount, _annualRate, y);
                            final g = growthPercent(amount, v);
                            return _TimelineRow(
                              label: y == 1 ? 'En 1 año' : 'En $y años',
                              value: money(v),
                              caption: g == null ? null : '+$g %',
                              isLast: i == kTimeMachineYears.length - 1,
                              selected: y == _selectedYears,
                              onTap: () => _select(y),
                            );
                          },
                        ),
                      const SizedBox(height: AppSpacing.xl),

                      // ── Tasa anual ──────────────────────────────────
                      VxGlass(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Rendimiento anual supuesto',
                                    style: AppTypography.labelL.copyWith(
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(_annualRate * 100).round()} %',
                                  style: AppTypography.labelL.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: _accent,
                                inactiveTrackColor: c.ink(0.12),
                                thumbColor: Colors.white,
                                overlayColor: _accent.withValues(alpha: 0.15),
                                trackHeight: 4,
                              ),
                              child: Slider(
                                value: _annualRate,
                                min: 0.04,
                                max: 0.15,
                                divisions: 11,
                                onChanged: (v) =>
                                    setState(() => _annualRate = v),
                                onChangeEnd: (_) => _replay(),
                              ),
                            ),
                            Text(
                              'Referencia: un fondo indexado histórico ronda el 8–10 % anual. '
                              'El rendimiento real varía y puede ser negativo.',
                              style: AppTypography.labelS.copyWith(
                                color: c.textTertiary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const VxNote(
                        'Esto no es una recomendación de inversión. Es una forma de ver '
                        'tus gastos con otros ojos: cada compra también tiene un costo en el futuro.',
                        icon: Icons.self_improvement_rounded,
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

/// One milestone of the vertical timeline: a node on a rail and a glass
/// row with the value. Tapping a future row shows it in the result card.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
    this.caption,
    this.isFirst = false,
    this.isLast = false,
  });

  final String label;
  final String value;
  final String? caption;
  final bool selected;
  final bool isFirst;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = AppColors.accent;
    final row = VxGlass(
      role: selected ? VxGlassRole.card : VxGlassRole.control,
      tint: selected ? accent : null,
      shadow: false,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.labelL.copyWith(
                color: selected ? c.textPrimary : c.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: AppTypography.amountM.copyWith(
                  color: c.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (caption != null)
                Text(
                  caption!,
                  style: AppTypography.labelS.copyWith(
                    color: isFirst ? c.textTertiary : AppColors.positive,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: 2,
                    color: isFirst ? Colors.transparent : c.ink(0.14),
                  ),
                ),
                AnimatedContainer(
                  duration: AppMotion.enabled
                      ? const Duration(milliseconds: 200)
                      : Duration.zero,
                  width: selected ? 14 : 10,
                  height: selected ? 14 : 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? accent
                        : (isFirst ? c.textSecondary : c.ink(0.3)),
                    border: selected
                        ? Border.all(color: Colors.white, width: 2)
                        : null,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast ? Colors.transparent : c.ink(0.14),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: onTap == null
                  ? row
                  : VxPressable(onTap: onTap, semanticLabel: label, child: row),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Curva de crecimiento compuesto ────────────────────────────────────────────

class _GrowthCurvePainter extends CustomPainter {
  const _GrowthCurvePainter({
    required this.progress,
    required this.rate,
    required this.years,
    required this.color,
    required this.gridColor,
  });

  final double progress;
  final double rate;
  final int years;
  final Color color;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Líneas guía
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;
    for (var i = 1; i <= 2; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final maxVal = math.pow(1 + rate, years).toDouble();
    final path = Path()..moveTo(0, size.height);
    final visible = (size.width * progress).clamp(1.0, size.width);

    for (double x = 0; x <= visible; x += 2) {
      final yearAt = x / size.width * years;
      final val = math.pow(1 + rate, yearAt).toDouble();
      final y = size.height - (val - 1) / (maxVal - 1) * size.height * 0.92;
      path.lineTo(x, y);
    }

    // Área bajo la curva
    final area = Path.from(path)
      ..lineTo(visible, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Punto final
    if (progress > 0.05) {
      final yearAt = visible / size.width * years;
      final val = math.pow(1 + rate, yearAt).toDouble();
      final y = size.height - (val - 1) / (maxVal - 1) * size.height * 0.92;
      canvas.drawCircle(Offset(visible, y), 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_GrowthCurvePainter old) =>
      old.progress != progress || old.rate != rate || old.years != years;
}
