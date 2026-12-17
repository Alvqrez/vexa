import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/providers/appearance_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/vexa_colors_ext.dart';
import '../../core/utils/haptics.dart';

// Liquid-glass material (Dec 2026 redesign).
//
// * One backdrop per screen: [VxBackdrop], a deep blue-black gradient lit by a
//   single-hue aurora of the accent.
// * Surfaces on top are glass ([VxGlass]): translucent white fill, a 1px rim
//   that is brighter at the top (the "inset highlight"), a soft drop shadow
//   and — depending on Ajustes › Calidad visual — a real backdrop blur.

// ── Backdrop ─────────────────────────────────────────────────────────────────

/// Where the main aurora light sits.
enum VxAuroraAnchor {
  /// Centered above the screen (Inicio).
  center,

  /// Top-right corner (every other screen).
  corner,
}

/// Full-bleed page background. Must be placed inside a [Stack] (it is a
/// [Positioned.fill]). Static (never animates), so it costs one paint.
class VxBackdrop extends StatelessWidget {
  const VxBackdrop({super.key, this.anchor = VxAuroraAnchor.corner});

  final VxAuroraAnchor anchor;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _AuroraPainter(
              dark: dark,
              anchor: anchor,
              accent: AppColors.accent,
              base: context.colors.background,
            ),
          ),
        ),
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter({
    required this.dark,
    required this.anchor,
    required this.accent,
    required this.base,
  });

  final bool dark;
  final VxAuroraAnchor anchor;
  final Color accent;
  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (dark) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.backdropTop,
              AppColors.backdropMid,
              AppColors.backdropBottom,
            ],
            stops: [0, 0.4, 1],
          ).createShader(rect),
      );
    } else {
      canvas.drawRect(rect, Paint()..color = base);
    }

    // Light mode keeps the aurora but much fainter.
    final k = dark ? 1.0 : 0.45;
    final centered = anchor == VxAuroraAnchor.center;
    _ellipse(
      canvas,
      center: Offset(size.width * (centered ? 0.5 : 1.0), -90),
      rx: size.width * 1.2,
      ry: 620,
      stops: const [0, 0.45, 0.70],
      alphas: [(centered ? 0.42 : 0.55) * k, 0.12 * k, 0],
    );
    _ellipse(
      canvas,
      center: Offset(0, size.height * 0.55),
      rx: size.width * 0.9,
      ry: 520,
      stops: const [0, 0.70],
      alphas: [0.16 * k, 0],
    );
    _ellipse(
      canvas,
      center: Offset(size.width, size.height * 0.96),
      rx: size.width * 0.9,
      ry: 520,
      stops: const [0, 0.70],
      alphas: [0.12 * k, 0],
    );
  }

  void _ellipse(
    Canvas canvas, {
    required Offset center,
    required double rx,
    required double ry,
    required List<double> stops,
    required List<double> alphas,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(rx / ry, 1);
    final circle = Rect.fromCircle(center: Offset.zero, radius: ry);
    canvas.drawRect(
      circle,
      Paint()
        ..shader = RadialGradient(
          colors: [for (final a in alphas) accent.withValues(alpha: a)],
          stops: stops,
        ).createShader(circle),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.dark != dark ||
      old.anchor != anchor ||
      old.accent != accent ||
      old.base != base;
}

// ── Glass ────────────────────────────────────────────────────────────────────

/// What a glass surface is. Decides whether it blurs at "Medio" quality.
enum VxGlassRole {
  /// Content cards (blur only at "Alto").
  card,

  /// Small controls: chips, circular buttons, segmented tracks.
  control,

  /// Navigation chrome, sheets and dialogs (blur at "Alto" and "Medio").
  chrome,
}

/// Whether a surface of [role] renders a real blur at [quality].
bool glassBlurs(VisualQuality quality, VxGlassRole role) => switch (quality) {
  VisualQuality.high => true,
  VisualQuality.medium => role == VxGlassRole.chrome,
  VisualQuality.low => false,
};

/// One shared backdrop for every glass card and control of a page, so the
/// engine blurs once per page instead of once per card. Pages get it from
/// the route transitions and the tab shell; the key is stable across
/// rebuilds.
class VxPageGroup extends StatefulWidget {
  const VxPageGroup({super.key, required this.child});
  final Widget child;

  @override
  State<VxPageGroup> createState() => _VxPageGroupState();
}

class _VxPageGroupState extends State<VxPageGroup> {
  final _key = BackdropKey();

  @override
  Widget build(BuildContext context) =>
      BackdropGroup(backdropKey: _key, child: widget.child);
}

/// Translucent glass surface.
class VxGlass extends ConsumerWidget {
  const VxGlass({
    super.key,
    required this.child,
    this.role = VxGlassRole.card,
    this.radius = AppRadii.xl,
    this.padding = EdgeInsets.zero,
    this.tint,
    this.shadow = true,
    this.shape = BoxShape.rectangle,
    this.strength = 1.0,
    this.borderRadius,
  });

  final Widget child;
  final VxGlassRole role;
  final double radius;

  /// Non-uniform corners (e.g. a sheet's top-only radius). Overrides [radius].
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;

  /// Optional colour wash (e.g. a selected state).
  final Color? tint;
  final bool shadow;
  final BoxShape shape;

  /// Multiplies fill and rim opacity (1 = card, ~1.4 = tab capsule).
  final double strength;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality = ref.watch(visualQualityProvider);
    final dark = context.isDark;
    final c = context.colors;
    final circle = shape == BoxShape.circle;
    final BorderRadius? borderRadius = circle
        ? null
        : (this.borderRadius ?? BorderRadius.circular(radius));
    final blur = glassBlurs(quality, role);
    final solid = quality == VisualQuality.low;

    final Decoration fill;
    if (solid) {
      fill = BoxDecoration(
        shape: shape,
        borderRadius: borderRadius,
        color: tint == null
            ? (role == VxGlassRole.chrome ? c.cardElevated : c.card)
            : Color.alphaBlend(tint!, c.card),
      );
    } else if (dark) {
      // Simulated glass is slightly more opaque so it still separates from
      // the backdrop without the blur.
      final top = (blur ? 0.09 : 0.11) * strength;
      final bottom = (blur ? 0.035 : 0.05) * strength;
      fill = BoxDecoration(
        shape: shape,
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _wash(Colors.white.withValues(alpha: top)),
            _wash(Colors.white.withValues(alpha: bottom)),
          ],
        ),
      );
    } else {
      fill = BoxDecoration(
        shape: shape,
        borderRadius: borderRadius,
        color: _wash(Colors.white.withValues(alpha: blur ? 0.62 : 0.80)),
      );
    }

    Widget body = DecoratedBox(
      decoration: fill,
      child: Padding(padding: padding, child: child),
    );

    body = CustomPaint(
      foregroundPainter: _RimPainter(
        borderRadius: borderRadius,
        top: dark
            ? Colors.white.withValues(alpha: (solid ? 0.12 : 0.22) * strength)
            : Colors.black.withValues(alpha: 0.06),
        bottom: dark
            ? Colors.white.withValues(alpha: (solid ? 0.08 : 0.09) * strength)
            : Colors.black.withValues(alpha: 0.08),
      ),
      child: body,
    );

    if (blur) {
      final sigma = switch (role) {
        VxGlassRole.chrome => 30.0,
        VxGlassRole.card => 24.0,
        VxGlassRole.control => 20.0,
      };
      final filter = ui.ImageFilter.compose(
        outer: const ColorFilter.matrix(_saturate170),
        inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      );
      // Cards and controls never overlap each other on a page, so they share
      // one backdrop read per page (`BackdropGroup` set up by the shell and
      // the route transitions): one blur pass instead of one per card, which
      // keeps transitions and scrolling smooth. Chrome (tab bar, sheets,
      // dialogs) overlaps cards, so it keeps its own read.
      final Widget filtered = role == VxGlassRole.chrome
          ? BackdropFilter(filter: filter, child: body)
          : BackdropFilter.grouped(filter: filter, child: body);
      body = circle
          ? ClipOval(child: filtered)
          : ClipRRect(borderRadius: borderRadius!, child: filtered);
    }

    if (!shadow) return body;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.30 : 0.08),
            blurRadius: role == VxGlassRole.chrome ? 40 : 32,
            offset: Offset(0, role == VxGlassRole.chrome ? 18 : 14),
          ),
        ],
      ),
      child: body,
    );
  }

  Color _wash(Color base) =>
      tint == null ? base : Color.alphaBlend(tint!, base);
}

/// saturate(170%) as a colour matrix (luminance-preserving).
const List<double> _saturate170 = <double>[
  1.5098, -0.4991, -0.0107, 0, 0, //
  -0.1502, 1.1609, -0.0107, 0, 0, //
  -0.1502, -0.4991, 1.6493, 0, 0, //
  0, 0, 0, 1, 0,
];

/// 1px rim with a vertical gradient: bright on top (the glass highlight),
/// faint at the bottom.
class _RimPainter extends CustomPainter {
  _RimPainter({
    required this.borderRadius,
    required this.top,
    required this.bottom,
  });

  /// Null draws an oval (circle glass).
  final BorderRadius? borderRadius;
  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom, bottom],
        stops: const [0, 0.35, 1],
      ).createShader(rect);
    final br = borderRadius;
    if (br == null) {
      canvas.drawOval(rect, paint);
    } else {
      canvas.drawRRect(br.toRRect(rect), paint);
    }
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.borderRadius != borderRadius ||
      old.top != top ||
      old.bottom != bottom;
}

// ── Pressable ────────────────────────────────────────────────────────────────

/// Scales its child down slightly while pressed (Apple-style tactile press)
/// and fires a selection haptic on tap. Respects reduced motion.
class VxPressable extends StatefulWidget {
  const VxPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final String? semanticLabel;

  @override
  State<VxPressable> createState() => _VxPressableState();
}

class _VxPressableState extends State<VxPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final animate = AppMotion.enabled;
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) Haptics.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down && animate ? widget.scale : 1,
          duration: Duration(milliseconds: _down ? 90 : 220),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}

// ── Glass sheets & dialogs ───────────────────────────────────────────────────

/// Glass background for modal bottom sheets. Wrap the sheet's content:
/// `showModalBottomSheet(backgroundColor: Colors.transparent, builder: (_) =>
/// VxSheetSurface(child: ...))`.
class VxSheetSurface extends StatelessWidget {
  const VxSheetSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return VxGlass(
      role: VxGlassRole.chrome,
      radius: 28,
      shadow: false,
      strength: 1.2,
      child: child,
    );
  }
}

// ── Grain ────────────────────────────────────────────────────────────────────

/// Tiled monochrome noise ("film grain"). Generated once per run.
class VxGrain extends StatefulWidget {
  const VxGrain({super.key, this.opacity = 0.1});
  final double opacity;

  @override
  State<VxGrain> createState() => _VxGrainState();
}

class _VxGrainState extends State<VxGrain> {
  static Future<ui.Image>? _noise;
  ui.Image? _img;

  static Future<ui.Image> _make() {
    const n = 128;
    final rnd = math.Random(7);
    final px = Uint8List(n * n * 4);
    for (var i = 0; i < n * n; i++) {
      final v = rnd.nextInt(256);
      px[i * 4] = v;
      px[i * 4 + 1] = v;
      px[i * 4 + 2] = v;
      px[i * 4 + 3] = 255;
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, n, n, ui.PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  @override
  void initState() {
    super.initState();
    (_noise ??= _make()).then((img) {
      if (mounted) setState(() => _img = img);
    });
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    if (img == null) return const SizedBox.shrink();
    return Opacity(
      opacity: widget.opacity,
      child: CustomPaint(painter: _GrainPainter(img)),
    );
  }
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.img);
  final ui.Image img;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..blendMode = BlendMode.overlay
        ..shader = ImageShader(
          img,
          TileMode.repeated,
          TileMode.repeated,
          Matrix4.identity().storage,
        ),
    );
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.img != img;
}
