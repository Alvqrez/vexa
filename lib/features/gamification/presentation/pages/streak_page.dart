import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/providers/settings_provider.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../domain/streak_calendar.dart';
import '../providers/gamification_provider.dart';

const _flame = Color(0xFFFF7A3D);
const _flameHot = Color(0xFFFFC24B);

/// Racha: a softly flickering flame with the current streak, the record
/// beside it, and a month calendar lighting every day that has movements.
class StreakPage extends ConsumerWidget {
  const StreakPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final streak = ref.watch(streakProvider);
    final now = DateTime.now();
    final current = currentStreakAt(streak, now);
    final activeToday = streak.isActiveToday;
    final dates = ref.watch(transactionsProvider).map((t) => t.date).toList();

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxBackdrop(anchor: VxAuroraAnchor.center),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const VxPageHeader(title: 'Racha'),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.lg,
                      AppSpacing.screenPadding,
                      120,
                    ),
                    children: [
                      Center(child: _Flame(lit: activeToday || current > 0)),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        '$current',
                        textAlign: TextAlign.center,
                        style: AppTypography.hero.copyWith(
                          fontSize: 72,
                          height: 1,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${current == 1 ? 'día seguido' : 'días seguidos'}'
                        ' · récord ${streak.longestStreak}',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyL.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Center(child: _TodayPill(active: activeToday)),
                      const SizedBox(height: AppSpacing.xxl),
                      _MonthCalendar(dates: dates, now: now),
                      const SizedBox(height: AppSpacing.xxl),
                      const VxSectionHeader(title: 'Cómo mantenerla'),
                      const SizedBox(height: AppSpacing.md),
                      VxGlass(
                        child: Column(
                          children: [
                            for (var i = 0; i < _tips.length; i++) ...[
                              if (i > 0) const VxRowDivider(indent: 64),
                              _TipRow(tip: _tips[i]),
                            ],
                          ],
                        ),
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

  static List<({IconData icon, Color color, String text})> get _tips => [
    (
      icon: Icons.add_rounded,
      color: AppColors.accent,
      text: 'Registra al menos un movimiento al día.',
    ),
    (
      icon: Icons.notifications_rounded,
      color: AppColors.catEntertainment,
      text: 'Activa el recordatorio para que no se te pase un día.',
    ),
    (
      icon: Icons.nightlight_round,
      color: AppColors.petroleum,
      text: 'Hazlo rutina: revisa tus gastos cada noche antes de dormir.',
    ),
  ];
}

// ── Flame ─────────────────────────────────────────────────────────────────────

/// The flame breathes slowly like a candle (scale and glow). Grey and still
/// when the streak is out; still too when animations are off.
class _Flame extends StatefulWidget {
  const _Flame({required this.lit});

  final bool lit;

  @override
  State<_Flame> createState() => _FlameState();
}

class _FlameState extends State<_Flame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Flame old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.lit && AppMotion.enabled) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = 0.5;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const size = 120.0;
    return Semantics(
      label: widget.lit ? 'Racha encendida' : 'Racha apagada',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return SizedBox.square(
            dimension: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.lit)
                  Container(
                    width: size * (0.80 + 0.12 * t),
                    height: size * (0.80 + 0.12 * t),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _flame.withValues(alpha: 0.30 + 0.20 * t),
                          blurRadius: 46,
                          spreadRadius: -6,
                        ),
                      ],
                    ),
                  ),
                VxGlyph(
                  Icons.local_fire_department_rounded,
                  color: widget.lit ? _flame : c.textTertiary,
                  size: 96,
                  child: Transform.scale(
                    scale: widget.lit ? 0.96 + 0.08 * t : 1,
                    alignment: Alignment.bottomCenter,
                    child: ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (r) => LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: widget.lit
                            ? [_flame, _flameHot]
                            : [c.textTertiary, c.textTertiary],
                      ).createShader(r),
                      child: const Icon(
                        Icons.local_fire_department_rounded,
                        size: 54,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TodayPill extends StatelessWidget {
  const _TodayPill({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      role: VxGlassRole.control,
      radius: AppRadii.pill,
      shadow: false,
      tint: active ? _flame.withValues(alpha: 0.18) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.check_circle_rounded : Icons.schedule_rounded,
              size: 15,
              color: active ? _flame : c.textTertiary,
            ),
            const SizedBox(width: 6),
            Text(
              active ? 'Registraste hoy' : 'Registra hoy para seguir',
              style: AppTypography.labelM.copyWith(
                color: active ? c.textPrimary : c.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Calendar ──────────────────────────────────────────────────────────────────

class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar({required this.dates, required this.now});

  final List<DateTime> dates;
  final DateTime now;

  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  /// 0 = this month, 1 = last month, …
  int _back = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final month = DateTime(widget.now.year, widget.now.month - _back);
    final active = activeDaysInMonth(widget.dates, month.year, month.month);
    final cells = monthGrid(month.year, month.month);
    final isThisMonth = _back == 0;
    final rawTitle = DateFormat('MMMM yyyy', 'es').format(month);
    final title = rawTitle[0].toUpperCase() + rawTitle.substring(1);
    final oldest = widget.dates.isEmpty
        ? widget.now
        : widget.dates.reduce((a, b) => a.isBefore(b) ? a : b);
    final canGoBack =
        DateTime(oldest.year, oldest.month).isBefore(month) && _back < 120;

    void go(int delta) {
      Haptics.selectionClick();
      setState(() => _back += delta);
    }

    return VxSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        children: [
          Row(
            children: [
              _ArrowButton(
                icon: Icons.chevron_left_rounded,
                label: 'Mes anterior',
                onTap: canGoBack ? () => go(1) : null,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      title,
                      style: AppTypography.headingS.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      active.length == 1
                          ? '1 día con movimientos'
                          : '${active.length} días con movimientos',
                      style: AppTypography.labelS.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              _ArrowButton(
                icon: Icons.chevron_right_rounded,
                label: 'Mes siguiente',
                onTap: isThisMonth ? null : () => go(-1),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              for (final d in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: AppTypography.labelS.copyWith(
                      color: c.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var w = 0; w < cells.length; w += 7)
            Row(
              children: [
                for (final day in cells.sublist(w, w + 7))
                  Expanded(
                    child: day == null
                        ? const SizedBox(height: 40)
                        : _DayCell(
                            day: day,
                            active: active.contains(day),
                            today: isThisMonth && day == widget.now.day,
                            future: isThisMonth && day > widget.now.day,
                          ),
                  ),
              ],
            ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _LegendDot(filled: true),
              const SizedBox(width: 6),
              Text(
                'Registraste',
                style: AppTypography.labelS.copyWith(color: c.textTertiary),
              ),
              const SizedBox(width: AppSpacing.lg),
              const _LegendDot(filled: false),
              const SizedBox(width: 6),
              Text(
                'Hoy',
                style: AppTypography.labelS.copyWith(color: c.textTertiary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.3,
      child: VxCircleButton(
        icon: icon,
        label: label,
        size: 36,
        color: c.textSecondary,
        onTap: onTap ?? () {},
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.active,
    required this.today,
    required this.future,
  });

  final int day;
  final bool active;
  final bool today;
  final bool future;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = Text(
      '$day',
      style: AppTypography.labelM.copyWith(
        color: active
            ? Colors.white
            : future
            ? c.ink(0.25)
            : c.textSecondary,
        fontWeight: active || today ? FontWeight.w700 : FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return SizedBox(
      height: 40,
      child: Center(
        child: SizedBox.square(
          dimension: 34,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: active
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_flameHot, _flame],
                    )
                  : null,
              border: today
                  ? Border.all(
                      color: active ? Colors.white : _flame,
                      width: 1.6,
                    )
                  : null,
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: _flame.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Center(child: label),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.filled});

  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: filled ? _flame : null,
      border: filled ? null : Border.all(color: _flame, width: 1.4),
    ),
  );
}

// ── Tips ──────────────────────────────────────────────────────────────────────

class _TipRow extends StatelessWidget {
  const _TipRow({required this.tip});

  final ({IconData icon, Color color, String text}) tip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 14,
      ),
      child: Row(
        children: [
          VxGlyph(tip.icon, color: tip.color, size: 34),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              tip.text,
              style: AppTypography.bodyM.copyWith(
                color: context.colors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
