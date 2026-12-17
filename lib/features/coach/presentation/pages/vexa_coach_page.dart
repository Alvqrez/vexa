import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../calendar/presentation/pages/financial_calendar_page.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../domain/models/vexa_score.dart';
import '../../domain/insights_engine.dart';
import '../providers/vexa_score_provider.dart';
import '../providers/coach_insights_provider.dart';
import '../widgets/coach_charts.dart';
import '../widgets/cashflow_projection_section.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../../../shared/widgets/drag_handle.dart';
import 'time_machine_page.dart';

/// Centro de inteligencia financiera de Vexa.
/// One scroll: Vexa Score ring, today's insights, tools, and the month in
/// detail.
class VexaCoachPage extends ConsumerStatefulWidget {
  const VexaCoachPage({super.key});

  @override
  ConsumerState<VexaCoachPage> createState() => _VexaCoachPageState();
}

class _VexaCoachPageState extends ConsumerState<VexaCoachPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;
  static const _sectionCount = 6;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..revealForward();
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, Widget child) {
    final start = (i / _sectionCount * 0.50).clamp(0.0, 0.65);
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

  void _showProjection() {
    Haptics.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (_) => const _ProjectionSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const _CoachBg(),
        SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: AppSpacing.sm),

                    // ── Header ────────────────────────────────────────────
                    _reveal(0, const _CoachHeader()),
                    const SizedBox(height: AppSpacing.xl),

                    // ── Vexa Score ────────────────────────────────────────
                    _reveal(1, const _VexaScoreCard()),
                    const SizedBox(height: AppSpacing.xxxl),

                    // ── Lo importante hoy ─────────────────────────────────
                    _reveal(2, const _InsightsSection()),
                    const SizedBox(height: AppSpacing.xxxl),

                    // ── Herramientas ──────────────────────────────────────
                    _reveal(3, _QuickActionRow(onProjection: _showProjection)),
                    const SizedBox(height: AppSpacing.xxxl),

                    // ── Tu mes ────────────────────────────────────────────
                    _reveal(4, const _MonthAnalysis()),

                    const NavBarClearance(extra: AppSpacing.xxxl),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Background ────────────────────────────────────────────────────────────────

class _CoachBg extends StatelessWidget {
  const _CoachBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}

// ── Header ────────────────────────────────────────────────────────────────────

class _CoachHeader extends ConsumerWidget {
  const _CoachHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Coach',
            style: AppTypography.titleL.copyWith(color: c.textPrimary),
          ),
        ),
        VxPressable(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const FinancialCalendarPage()),
          ),
          semanticLabel: 'Calendario financiero',
          child: VxGlass(
            role: VxGlassRole.control,
            shape: BoxShape.circle,
            shadow: false,
            child: SizedBox.square(
              dimension: 40,
              child: Icon(
                Icons.calendar_month_rounded,
                size: 19,
                color: c.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Vexa Score ────────────────────────────────────────────────────────────────

class _VexaScoreCard extends ConsumerStatefulWidget {
  const _VexaScoreCard();

  @override
  ConsumerState<_VexaScoreCard> createState() => _VexaScoreCardState();
}

class _VexaScoreCardState extends ConsumerState<_VexaScoreCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _arc;
  late Animation<double> _arcAnim;

  @override
  void initState() {
    super.initState();
    _arc = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _arcAnim = CurvedAnimation(parent: _arc, curve: Curves.easeOutCubic);
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) _arc.forward();
    });
  }

  @override
  void dispose() {
    _arc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final score = ref.watch(vexaScoreProvider);
    final deltaAsync = ref.watch(vexaScoreDeltaProvider);
    final level = score.level;
    final color = level.color;

    if (!score.hasData) {
      return VxGlass(
        radius: AppSpacing.cardRadiusL,
        shadow: false,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Row(
          children: [
            VxGlyph(Icons.speed_rounded, color: AppColors.emerald, size: 48),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tu Vexa Score',
                    style: AppTypography.labelL.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Registra tus primeros movimientos para calcular '
                    'tu puntuación financiera.',
                    style: AppTypography.labelM.copyWith(
                      color: c.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final weakest = score.weakestFactor;
    final delta = deltaAsync.valueOrNull;

    return Column(
      children: [
        // Big centred ring.
        AnimatedBuilder(
          animation: _arcAnim,
          builder: (_, _) => SizedBox(
            width: 210,
            height: 210,
            child: CustomPaint(
              painter: _ScoreArcPainter(
                progress: score.score / 100 * _arcAnim.value,
                color: color,
                trackColor: c.ink(0.08),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'VEXA SCORE',
                      style: AppTypography.eyebrow.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(score.score * _arcAnim.value).round()}',
                      style: AppTypography.displayXL.copyWith(
                        color: c.textPrimary,
                        fontSize: 60,
                      ),
                    ),
                    Text(
                      level.label,
                      style: AppTypography.labelL.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (delta != null && delta.abs() >= 0.5)
          _PointsDelta(delta: delta)
        else
          Text(
            'Se actualiza cada semana',
            style: AppTypography.labelM.copyWith(color: c.textTertiary),
          ),
        const SizedBox(height: AppSpacing.xl),
        VxSurface(
          child: Column(
            children: [
              Row(
                children: [
                  _FactorPill(label: 'Ahorro', value: score.savingsScore),
                  const SizedBox(width: AppSpacing.lg),
                  _FactorPill(label: 'Presupuesto', value: score.budgetScore),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  _FactorPill(
                    label: 'Consistencia',
                    value: score.consistencyScore,
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  _FactorPill(label: 'Control', value: score.excessScore),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Divider(height: 1, thickness: 0.5, color: c.glassBorder),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.tips_and_updates_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Tu punto débil es ${weakest.name.toLowerCase()} '
                      '(${weakest.value.round()}/100). ${weakest.advice}',
                      style: AppTypography.bodyS.copyWith(
                        color: c.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "↑ 3 pts esta semana", signed with an arrow and colour.
class _PointsDelta extends StatelessWidget {
  const _PointsDelta({required this.delta});
  final double delta;

  @override
  Widget build(BuildContext context) {
    final up = delta >= 0;
    final color = up ? AppColors.positive : AppColors.negative;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            '${up ? '+' : '−'}${delta.abs().round()} pts esta semana',
            style: AppTypography.labelM.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FactorPill extends StatelessWidget {
  const _FactorPill({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = value >= 70
        ? AppColors.positive
        : value >= 40
        ? AppColors.warning
        : AppColors.negative;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelM.copyWith(color: c.textSecondary),
                ),
              ),
              Text(
                '${value.round()}',
                style: AppTypography.labelL.copyWith(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          VxPaceBar(fraction: value / 100, color: color, height: 5),
        ],
      ),
    );
  }
}

class _ScoreArcPainter extends CustomPainter {
  const _ScoreArcPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });
  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    const startAngle = math.pi * 0.75;
    const sweepAngle = math.pi * 1.5;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = trackColor
        ..strokeWidth = 12
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    if (progress <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: startAngle,
          endAngle: startAngle + sweepAngle * progress.clamp(0.0, 1.0),
          colors: [color.withValues(alpha: 0.5), color],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..strokeWidth = 12
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ScoreArcPainter old) =>
      old.progress != progress || old.color != color;
}

// ── Quick action chips row ────────────────────────────────────────────────────

class _QuickActionRow extends ConsumerWidget {
  const _QuickActionRow({required this.onProjection});
  final VoidCallback onProjection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VxSectionHeader(title: 'Herramientas'),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _ActionChip(
                icon: Icons.timeline_rounded,
                label: 'Proyección',
                color: AppColors.petroleum,
                subtitle: 'Tu saldo a 30–90 días',
                onTap: onProjection,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _ActionChip(
                icon: Icons.history_toggle_off_rounded,
                label: 'Time Machine',
                color: AppColors.accent,
                subtitle: 'Simula tu futuro',
                onTap: () {
                  Haptics.lightImpact();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TimeMachinePage()),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    required this.subtitle,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(icon, color: color, size: 38),
              const Spacer(),
              Icon(Icons.arrow_outward_rounded, size: 18, color: c.ink(0.35)),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyS.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Insights tab ──────────────────────────────────────────────────────────────

class _InsightsSection extends ConsumerWidget {
  const _InsightsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(coachInsightsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VxSectionHeader(title: 'Lo importante hoy'),
        const SizedBox(height: AppSpacing.md),
        if (insights.isEmpty)
          const _EmptyState(
            icon: Icons.auto_awesome_rounded,
            title: 'Sin insights aún',
            body: 'Registra movimientos y el Coach analizará tus patrones.',
          )
        else
          for (final insight in insights)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _InsightCard(insight: insight),
            ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});
  final CoachInsight insight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VxGlyph(insight.icon, color: insight.color, size: 38),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: AppTypography.labelL.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  insight.body,
                  style: AppTypography.bodyS.copyWith(
                    color: c.textSecondary,
                    height: 1.5,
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

// ── "Tu mes" tab ──────────────────────────────────────────────────────────────

class _MonthAnalysis extends ConsumerWidget {
  const _MonthAnalysis();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MonthSectionHeader(),
        SizedBox(height: AppSpacing.md),
        CoachOverviewRow(),
        SizedBox(height: AppSpacing.md),
        CoachInterpretCard(),
        SizedBox(height: AppSpacing.xl),
        CoachDailyHeatMap(),
        SizedBox(height: AppSpacing.xl),
        CoachCategoryMonthlyBars(),
        SizedBox(height: AppSpacing.xl),
        CoachCategoryPieChart(),
        SizedBox(height: AppSpacing.xl),
        CoachCategoryBreakdown(),
        SizedBox(height: AppSpacing.xl),
        // Incluye su propio espaciado inferior cuando hay datos.
        CoachTopSubcategoriesList(),
        CoachTopSpendsList(),
      ],
    );
  }
}

// ── Month section header (selector ← mes →) ───────────────────────────────────

class _MonthSectionHeader extends ConsumerWidget {
  const _MonthSectionHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final selected = ref.watch(selectedAnalysisMonthProvider);
    final now = DateTime.now();
    final isCurrentMonth =
        selected.year == now.year && selected.month == now.month;
    final label = DateFormat('MMMM yyyy', 'es').format(selected);
    final capitalized = label[0].toUpperCase() + label.substring(1);

    return Row(
      children: [
        Expanded(
          child: Text(
            'Tu mes en detalle',
            style: AppTypography.headingM.copyWith(color: c.textPrimary),
          ),
        ),
        GestureDetector(
          onTap: () {
            Haptics.selectionClick();
            ref.read(selectedAnalysisMonthProvider.notifier).state = DateTime(
              selected.year,
              selected.month - 1,
            );
          },
          child: Icon(
            Icons.chevron_left_rounded,
            size: 20,
            color: c.textSecondary,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          capitalized,
          style: AppTypography.labelM.copyWith(color: c.textTertiary),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: isCurrentMonth
              ? null
              : () {
                  Haptics.selectionClick();
                  ref.read(selectedAnalysisMonthProvider.notifier).state =
                      DateTime(selected.year, selected.month + 1);
                },
          child: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: isCurrentMonth
                ? c.textTertiary.withValues(alpha: 0.3)
                : c.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ── Projection sheet ──────────────────────────────────────────────────────────

class _ProjectionSheet extends StatelessWidget {
  const _ProjectionSheet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: VxSheetSurface(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DragHandle(),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.sm,
                  AppSpacing.screenPadding,
                  MediaQuery.of(context).padding.bottom + AppSpacing.xl,
                ),
                child: const CashflowProjectionSection(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        children: [
          VxGlyph(icon, color: AppColors.accent, size: 48),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AppTypography.bodyS.copyWith(
              color: c.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
