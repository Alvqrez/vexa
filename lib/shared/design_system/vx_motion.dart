import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_curves.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/vexa_colors_ext.dart';
import 'vx_components.dart';

// Motion primitives for the liquid-glass redesign. Every animation here
// jumps to its end state when the user turns animations off
// (Ajustes › Animaciones → AppMotion.enabled).

// ── Odometer ─────────────────────────────────────────────────────────────────

/// Splits a formatted amount into its integer part and its cents part
/// (`"$1,234.56"` → `("$1,234", ".56")`). No decimals → empty cents.
(String, String) splitCents(String formatted, int decimals) {
  if (decimals <= 0) return (formatted, '');
  final dot = formatted.lastIndexOf('.');
  if (dot < 0) return (formatted, '');
  return (formatted.substring(0, dot), formatted.substring(dot));
}

/// Large money figure whose digits roll like an odometer when the value
/// changes — only the digits that change move. At rest it is plain text
/// (cheap, selectable by finders and screen readers). Cents render smaller and
/// dimmer. Respects "Ocultar montos".
class VxOdometer extends ConsumerStatefulWidget {
  const VxOdometer(
    this.value, {
    super.key,
    this.style,
    this.symbol,
    this.decimals = 2,
    this.signed = false,
    this.dimCents = true,
    this.centsScale = 0.86,
    this.centsColor,
    this.duration = const Duration(milliseconds: 900),
  });

  final double value;
  final TextStyle? style;
  final String? symbol;
  final int decimals;
  final bool signed;
  final bool dimCents;
  final double centsScale;
  final Color? centsColor;
  final Duration duration;

  @override
  ConsumerState<VxOdometer> createState() => _VxOdometerState();
}

class _VxOdometerState extends ConsumerState<VxOdometer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) setState(() {});
        });
  String? _shown;
  String _from = '';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _format(String symbol) => formatAmount(
    widget.value,
    symbol: symbol,
    decimals: widget.decimals,
    signed: widget.signed,
  );

  @override
  Widget build(BuildContext context) {
    final hide = ref.watch(hideAmountsProvider);
    final String symbol = widget.symbol ?? ref.watch(currencySymbolProvider);
    final text = _format(symbol);
    if (_shown != null && _shown != text && AppMotion.enabled && !hide) {
      _from = _shown!;
      _c.forward(from: 0);
    }
    _shown = text;

    final base = (widget.style ?? AppTypography.hero).copyWith(
      color: widget.style?.color ?? context.colors.textPrimary,
    );
    final cents = widget.dimCents
        ? base.copyWith(
            fontSize: (base.fontSize ?? 46) * widget.centsScale,
            color: widget.centsColor ?? context.colors.cents,
          )
        : base;

    if (hide) return Text(maskMoney(true, text), style: base, maxLines: 1);

    if (!_c.isAnimating) {
      final (i, d) = splitCents(text, widget.decimals);
      return Text.rich(
        TextSpan(
          text: i,
          style: base,
          children: [if (d.isNotEmpty) TextSpan(text: d, style: cents)],
        ),
        maxLines: 1,
        semanticsLabel: text,
      );
    }

    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => _RollingRow(
        from: _from,
        to: text,
        t: AppCurves.counter.transform(_c.value),
        decimals: widget.decimals,
        base: base,
        cents: cents,
      ),
    );
  }
}

class _RollingRow extends StatelessWidget {
  const _RollingRow({
    required this.from,
    required this.to,
    required this.t,
    required this.decimals,
    required this.base,
    required this.cents,
  });

  final String from;
  final String to;
  final double t;
  final int decimals;
  final TextStyle base;
  final TextStyle cents;

  @override
  Widget build(BuildContext context) {
    final len = math.max(from.length, to.length);
    final a = from.padLeft(len);
    final b = to.padLeft(len);
    final centsStart = decimals > 0 ? b.lastIndexOf('.') : -1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (var i = 0; i < len; i++)
          _Cell(
            from: a[i],
            to: b[i],
            t: t,
            style: centsStart >= 0 && i >= centsStart ? cents : base,
          ),
      ],
    );
  }
}

bool _isDigit(String ch) => ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;

class _Cell extends StatelessWidget {
  const _Cell({
    required this.from,
    required this.to,
    required this.t,
    required this.style,
  });

  final String from;
  final String to;
  final double t;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (from == to) return Text(to, style: style);
    if (_isDigit(from) && _isDigit(to)) {
      final tp = TextPainter(
        text: TextSpan(text: '0', style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final h = tp.height;
      final baseline = tp.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      final pos = ui.lerpDouble(
        double.parse(from),
        double.parse(to),
        t,
      )!; // 0..9, fractional
      return _BaselineBox(
        baseline: baseline,
        child: SizedBox(
          width: tp.width,
          height: h,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: h * 10,
              child: Transform.translate(
                offset: Offset(0, -pos * h),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var d = 0; d < 10; d++)
                      SizedBox(
                        height: h,
                        child: Text('$d', style: style),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    // Separators, sign, a new leading digit: cross-fade.
    return Stack(
      alignment: Alignment.centerRight,
      children: [
        if (from.trim().isNotEmpty)
          Opacity(
            opacity: (1 - t).clamp(0.0, 1.0),
            child: Text(from, style: style),
          ),
        Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Text(to, style: style),
        ),
      ],
    );
  }
}

/// Reports a fixed alphabetic baseline for a box child (so rolling digits
/// align with the static text around them).
class _BaselineBox extends SingleChildRenderObjectWidget {
  const _BaselineBox({required this.baseline, required super.child});
  final double baseline;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBaselineBox(baseline);

  @override
  void updateRenderObject(BuildContext context, _RenderBaselineBox ro) =>
      ro.baselineValue = baseline;
}

class _RenderBaselineBox extends RenderProxyBox {
  _RenderBaselineBox(this.baselineValue);
  double baselineValue;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      baselineValue;
}

// ── Entrance ─────────────────────────────────────────────────────────────────

/// Fades and lifts its child in once, after [delay]. Use for the first
/// sections of a screen (stagger with increasing delays), never for every
/// list row.
class VxEntrance extends StatefulWidget {
  const VxEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 14,
  });

  final Widget child;
  final Duration delay;
  final double offset;

  @override
  State<VxEntrance> createState() => _VxEntranceState();
}

class _VxEntranceState extends State<VxEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void initState() {
    super.initState();
    if (!AppMotion.enabled) {
      _c.value = 1;
    } else if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = AppCurves.spring.transform(_c.value);
        return Opacity(
          opacity: Curves.easeOut.transform(_c.value),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * widget.offset),
            child: child,
          ),
        );
      },
    );
  }
}

// ── Sparkline ────────────────────────────────────────────────────────────────

/// Minimal line chart with a soft fill, drawn in once from left to right.
/// Fewer than two points renders nothing (never a fabricated line).
class VxSparkline extends StatelessWidget {
  const VxSparkline({
    super.key,
    required this.values,
    this.color,
    this.height = 56,
    this.strokeWidth = 2,
    this.fill = true,
    this.dashedReference,
  });

  final List<double> values;
  final Color? color;
  final double height;
  final double strokeWidth;
  final bool fill;

  /// Optional second series drawn dashed (e.g. "Aportado").
  final List<double>? dashedReference;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(height: height);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: AppMotion.enabled ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 1100),
        curve: AppCurves.gentle,
        builder: (context, t, _) => CustomPaint(
          painter: _SparkPainter(
            values: values,
            reference: dashedReference,
            color: color ?? AppColors.accent,
            strokeWidth: strokeWidth,
            fill: fill,
            progress: t,
            refColor: context.colors.ink(0.45),
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.values,
    required this.reference,
    required this.color,
    required this.strokeWidth,
    required this.fill,
    required this.progress,
    required this.refColor,
  });

  final List<double> values;
  final List<double>? reference;
  final Color color;
  final double strokeWidth;
  final bool fill;
  final double progress;
  final Color refColor;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...values, ...?reference];
    var lo = all.reduce(math.min);
    var hi = all.reduce(math.max);
    if (hi - lo < 1e-9) {
      hi += 1;
      lo -= 1;
    }
    final pad = strokeWidth + 2;
    Offset pt(int i, double v, int n) => Offset(
      n == 1 ? 0 : size.width * i / (n - 1),
      pad + (size.height - 2 * pad) * (1 - (v - lo) / (hi - lo)),
    );

    Path smooth(List<double> vs) {
      final p = Path();
      for (var i = 0; i < vs.length; i++) {
        final o = pt(i, vs[i], vs.length);
        if (i == 0) {
          p.moveTo(o.dx, o.dy);
        } else {
          final prev = pt(i - 1, vs[i - 1], vs.length);
          final mx = (prev.dx + o.dx) / 2;
          p.cubicTo(mx, prev.dy, mx, o.dy, o.dx, o.dy);
        }
      }
      return p;
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));

    final ref = reference;
    if (ref != null && ref.length >= 2) {
      final metric = smooth(ref).computeMetrics();
      final dash = Paint()
        ..color = refColor
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      for (final m in metric) {
        for (double d = 0; d < m.length; d += 9) {
          canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), dash);
        }
      }
    }

    final line = smooth(values);
    if (fill) {
      final area = Path.from(line)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    if (progress >= 1) {
      final end = pt(values.length - 1, values.last, values.length);
      canvas.drawCircle(end, 7, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(end, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.progress != progress ||
      old.values != values ||
      old.reference != reference ||
      old.color != color;
}

// ── Pace bar ─────────────────────────────────────────────────────────────────

/// Progress bar that fills on first show, with an optional white "today"
/// marker (how far through the period we are). Overspend turns it negative.
class VxPaceBar extends StatelessWidget {
  const VxPaceBar({
    super.key,
    required this.fraction,
    this.marker,
    this.color,
    this.height = 6,
  });

  final double fraction;
  final double? marker;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    final m = marker == null || marker!.isNaN ? null : marker!.clamp(0.0, 1.0);
    final over = fraction > 1;
    final fillColor = over ? AppColors.negative : (color ?? AppColors.accent);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: AppMotion.enabled ? 0 : f, end: f),
      duration: const Duration(milliseconds: 900),
      curve: AppCurves.spring,
      builder: (context, v, _) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return SizedBox(
            height: height + 6,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: context.colors.ink(0.10),
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
                Container(
                  height: height,
                  width: w * v,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(height),
                    gradient: LinearGradient(
                      colors: [fillColor.withValues(alpha: 0.75), fillColor],
                    ),
                  ),
                ),
                if (m != null)
                  Positioned(
                    left: (w * m - 1.5).clamp(0, math.max(0, w - 3)),
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 3,
                      decoration: BoxDecoration(
                        color: context.colors.textPrimary,
                        borderRadius: BorderRadius.circular(2),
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

// ── Ring & arc gauge ─────────────────────────────────────────────────────────

/// Circular progress ring that sweeps in on first show.
class VxRing extends StatelessWidget {
  const VxRing({
    super.key,
    required this.fraction,
    this.size = 56,
    this.stroke = 6,
    this.color,
    this.child,
  });

  final double fraction;
  final double size;
  final double stroke;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: AppMotion.enabled ? 0 : f, end: f),
      duration: const Duration(milliseconds: 1000),
      curve: AppCurves.spring,
      builder: (context, v, c) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ArcPainter(
            fraction: v,
            sweep: 2 * math.pi,
            start: -math.pi / 2,
            stroke: stroke,
            color: color ?? AppColors.accent,
            track: context.colors.ink(0.10),
          ),
          child: Center(child: c),
        ),
      ),
      child: child,
    );
  }
}

/// 240° arc gauge (Vexa Score).
class VxArcGauge extends StatelessWidget {
  const VxArcGauge({
    super.key,
    required this.fraction,
    this.size = 180,
    this.stroke = 12,
    this.color,
    this.child,
  });

  final double fraction;
  final double size;
  final double stroke;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    const sweep = 4 * math.pi / 3;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: AppMotion.enabled ? 0 : f, end: f),
      duration: const Duration(milliseconds: 1200),
      curve: AppCurves.spring,
      builder: (context, v, c) => SizedBox(
        width: size,
        height: size * 0.82,
        child: CustomPaint(
          painter: _ArcPainter(
            fraction: v,
            sweep: sweep,
            start: math.pi / 2 + (2 * math.pi - sweep) / 2,
            stroke: stroke,
            color: color ?? AppColors.accent,
            track: context.colors.ink(0.10),
            squareBox: size,
          ),
          child: Center(child: c),
        ),
      ),
      child: child,
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.fraction,
    required this.sweep,
    required this.start,
    required this.stroke,
    required this.color,
    required this.track,
    this.squareBox,
  });

  final double fraction;
  final double sweep;
  final double start;
  final double stroke;
  final Color color;
  final Color track;
  final double? squareBox;

  @override
  void paint(Canvas canvas, Size size) {
    final side = squareBox ?? math.min(size.width, size.height);
    final rect = Rect.fromLTWH(
      (size.width - side) / 2 + stroke / 2,
      stroke / 2,
      side - stroke,
      side - stroke,
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, p..color = track);
    if (fraction > 0) {
      p
        ..color = color
        ..shader = SweepGradient(
          startAngle: start,
          endAngle: start + sweep,
          colors: [color.withValues(alpha: 0.65), color],
          transform: GradientRotation(0),
        ).createShader(rect);
      canvas.drawArc(rect, start, sweep * fraction, false, p);
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}
