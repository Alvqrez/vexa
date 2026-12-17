import 'package:flutter/material.dart';
import '../../core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_curves.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/vexa_colors_ext.dart';
import 'vx_glass.dart';

export 'vx_glass.dart';

// Vexa design-system primitives.
//
// Principles (docs/architecture/DESIGN_SYSTEM.md):
// * Liquid glass: one aurora backdrop per screen ([VxBackdrop]) and glass
//   surfaces on top ([VxGlass]); blur depth follows Ajustes › Calidad visual.
// * Cards only where grouping communicates hierarchy; lists use dividers.
// * Money always renders through [VxAmount] so privacy masking and tabular
//   figures are consistent everywhere.
// * Meaning is never encoded by colour alone (deltas carry sign + arrow).

/// Page background: the aurora backdrop. Must be placed inside a [Stack]
/// (it is a [Positioned.fill]).
class VxPageBackground extends StatelessWidget {
  const VxPageBackground({super.key, this.anchor = VxAuroraAnchor.corner});

  final VxAuroraAnchor anchor;

  @override
  Widget build(BuildContext context) => VxBackdrop(anchor: anchor);
}

/// Grouped glass surface.
class VxSurface extends StatelessWidget {
  const VxSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.elevated = false,
    this.radius = AppRadii.xl,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool elevated;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final glass = VxGlass(
      radius: radius,
      padding: padding,
      strength: elevated ? 1.3 : 1.0,
      child: child,
    );
    if (onTap == null) return glass;
    return VxPressable(scale: 0.98, onTap: onTap, child: glass);
  }
}

/// Section title row with an optional trailing action.
class VxSectionHeader extends StatelessWidget {
  const VxSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.headingS.copyWith(color: c.textPrimary),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTypography.labelM.copyWith(color: c.textTertiary),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                minimumSize: const Size(44, 36),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Formats a decimal amount for display: `$12,345.67`.
/// Pure helper (no context) so domain-adjacent code and tests can share it.
String formatAmount(
  double value, {
  required String symbol,
  int decimals = 2,
  bool signed = false,
  bool compact = false,
}) {
  final negative = value < 0;
  final abs = value.abs();
  String body;
  if (compact && abs >= 1000000) {
    body = '${(abs / 1000000).toStringAsFixed(1)}M';
  } else if (compact && abs >= 10000) {
    body = '${(abs / 1000).toStringAsFixed(1)}k';
  } else {
    final fixed = abs.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
      buf.write(intPart[i]);
    }
    body = parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
  }
  final sign = negative ? '-' : (signed && value > 0 ? '+' : '');
  return '$sign$symbol$body';
}

/// Money text. Respects "Ocultar montos" and uses tabular figures.
class VxAmount extends ConsumerWidget {
  const VxAmount(
    this.value, {
    super.key,
    this.style,
    this.symbol,
    this.decimals = 2,
    this.signed = false,
    this.compact = false,
    this.colorBySign = false,
  });

  final double value;
  final TextStyle? style;

  /// Defaults to the user's currency symbol.
  final String? symbol;
  final int decimals;
  final bool signed;
  final bool compact;

  /// Tint positive/negative values with semantic colours. The sign is
  /// always rendered too, so meaning does not rely on colour.
  final bool colorBySign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hide = ref.watch(hideAmountsProvider);
    final String sym = symbol ?? ref.watch(currencySymbolProvider);
    final text = maskMoney(
      hide,
      formatAmount(
        value,
        symbol: sym,
        decimals: decimals,
        signed: signed || colorBySign,
        compact: compact,
      ),
    );
    var s = style ?? AppTypography.amountM;
    if (colorBySign && value != 0) {
      s = s.copyWith(
        color: value > 0 ? AppColors.positive : AppColors.negative,
      );
    } else if (s.color == null) {
      s = s.copyWith(color: context.colors.textPrimary);
    }
    return Text(text, style: s, maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

/// Percentage change with arrow + sign. `null` renders an em dash ("sin
/// datos") instead of a fabricated 0%.
class VxDelta extends StatelessWidget {
  const VxDelta(this.percent, {super.key, this.style, this.decimals = 2});

  /// Fractional change: 0.0123 == +1.23 %.
  final double? percent;
  final TextStyle? style;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final base = style ?? AppTypography.amountS;
    final p = percent;
    if (p == null || p.isNaN || p.isInfinite) {
      return Text(
        '—',
        style: base.copyWith(color: context.colors.textTertiary),
      );
    }
    final color = p > 0
        ? AppColors.positive
        : p < 0
        ? AppColors.negative
        : context.colors.textSecondary;
    final arrow = p > 0 ? '▲' : (p < 0 ? '▼' : '');
    final sign = p > 0 ? '+' : '';
    return Text(
      '$arrow $sign${(p * 100).toStringAsFixed(decimals)}%'.trim(),
      style: base.copyWith(color: color),
    );
  }
}

/// Label + value pair. The workhorse of dense financial summaries.
class VxMetric extends StatelessWidget {
  const VxMetric({
    super.key,
    required this.label,
    required this.value,
    this.footnote,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String label;
  final Widget value;
  final Widget? footnote;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: AppTypography.labelM.copyWith(color: c.textTertiary),
        ),
        const SizedBox(height: 4),
        value,
        if (footnote != null) ...[const SizedBox(height: 2), footnote!],
      ],
    );
  }
}

/// Where a figure comes from. Shown next to any figure that is not computed
/// from the user's own recorded data, so manual, estimated or demo values are
/// never mistaken for live account information.
enum DataProvenance { manual, api, estimated, stale, demo, unavailable }

class VxProvenanceBadge extends StatelessWidget {
  const VxProvenanceBadge(this.provenance, {super.key, this.label});

  final DataProvenance provenance;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (provenance) {
      DataProvenance.manual => ('Manual', context.colors.textSecondary),
      DataProvenance.api => ('En vivo', AppColors.positive),
      DataProvenance.estimated => ('Estimado', AppColors.petroleumLight),
      DataProvenance.stale => ('Desactualizado', AppColors.warning),
      DataProvenance.demo => ('Demo', AppColors.warning),
      DataProvenance.unavailable => ('Sin datos', context.colors.textTertiary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xs),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label ?? text,
        style: AppTypography.labelS.copyWith(color: color, height: 1.2),
      ),
    );
  }
}

/// List row: leading glyph, title/subtitle, trailing value column.
class VxListRow extends StatelessWidget {
  const VxListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.trailingSub,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final Widget? trailingSub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              Haptics.selectionClick();
              onTap!();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelL.copyWith(
                        color: c.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelM.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null || trailingSub != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (trailing != null) trailing!,
                    if (trailingSub != null) ...[
                      const SizedBox(height: 2),
                      trailingSub!,
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round glass button (back, close, "⋯", header actions).
class VxCircleButton extends StatelessWidget {
  const VxCircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 40,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return VxPressable(
      onTap: onTap,
      scale: 0.9,
      semanticLabel: label,
      child: VxGlass(
        role: VxGlassRole.control,
        shape: BoxShape.circle,
        shadow: false,
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            icon,
            size: size * 0.5,
            color: color ?? context.colors.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// Top bar of a pushed page: glass back button, centred title, optional
/// trailing actions (kept the same width as the back button so the title
/// stays centred).
class VxPageHeader extends StatelessWidget {
  const VxPageHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onBack,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.screenPadding,
      AppSpacing.sm,
      AppSpacing.screenPadding,
      AppSpacing.sm,
    ),
  });

  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;

  /// [EdgeInsets.zero] when the header sits inside an already padded list.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: padding,
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headingS.copyWith(color: c.textPrimary),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: VxCircleButton(
                icon: Icons.arrow_back_rounded,
                label: 'Atrás',
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              ),
            ),
            if (trailing != null)
              Align(alignment: Alignment.centerRight, child: trailing),
          ],
        ),
      ),
    );
  }
}

/// A label/value row inside a glass group (receipts, details).
class VxInfoRow extends StatelessWidget {
  const VxInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.leading,
    this.valueColor,
    this.onTap,
    this.multiline = false,
  });

  final String label;
  final String value;
  final Widget? leading;
  final Color? valueColor;
  final VoidCallback? onTap;

  /// Value below the label, wrapping (notes).
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final labelText = Text(
      label,
      style: AppTypography.bodyM.copyWith(color: c.textSecondary),
    );
    final valueStyle = AppTypography.labelL.copyWith(
      color: valueColor ?? c.textPrimary,
      fontWeight: FontWeight.w600,
    );
    final body = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 14,
      ),
      child: multiline
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labelText,
                const SizedBox(height: 4),
                Text(value, style: valueStyle.copyWith(height: 1.4)),
              ],
            )
          : Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: AppSpacing.md),
                ],
                labelText,
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: valueStyle,
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: c.textTertiary,
                  ),
                ],
              ],
            ),
    );
    if (onTap == null) return body;
    return VxPressable(onTap: onTap, scale: 0.99, child: body);
  }
}

/// A titled glass group of rows (Apple Settings style, as in Perfil).
class VxSettingsSection extends StatelessWidget {
  const VxSettingsSection({
    super.key,
    required this.children,
    this.title,
    this.footer,
    this.trailingTitle,
    this.titleAccessory,
    this.dividerIndent = AppSpacing.lg + 32 + AppSpacing.md,
  });

  final String? title;
  final List<Widget> children;

  /// Small widget at the right of the header (e.g. a "?" help button).
  /// Shown even without a [title].
  final Widget? titleAccessory;

  /// Small text at the right of the title (e.g. a count or total).
  final String? trailingTitle;

  /// Left inset of the row dividers (align it with the row text).
  final double dividerIndent;

  /// Small explanatory text under the group.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null || titleAccessory != null)
          Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.lg,
              right: titleAccessory != null ? AppSpacing.xs : AppSpacing.lg,
              bottom: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title ?? '',
                    style: AppTypography.labelM.copyWith(
                      color: c.textTertiary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (titleAccessory != null) titleAccessory!,
                if (trailingTitle != null)
                  Text(
                    trailingTitle!,
                    style: AppTypography.labelM.copyWith(
                      color: c.textTertiary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
        VxGlass(
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) VxRowDivider(indent: dividerIndent),
                children[i],
              ],
            ],
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
            child: Text(
              footer!,
              style: AppTypography.labelS.copyWith(
                color: c.textTertiary,
                height: 1.4,
              ),
            ),
          ),
      ],
    );
  }
}

/// One row of a [VxSettingsSection]: tinted glyph, label (and optional
/// subtitle), then a value, a custom trailing widget (e.g. a switch) or a
/// chevron when tappable.
class VxSettingsRow extends StatelessWidget {
  const VxSettingsRow({
    super.key,
    required this.icon,
    required this.label,
    this.color,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final Color? color;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = destructive
        ? AppColors.negative
        : (color ?? const Color(0xFF9AA0B0));
    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 12,
      ),
      child: Row(
        children: [
          VxGlyph(icon, color: tint, size: 32),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.bodyL.copyWith(
                    color: destructive ? AppColors.negative : c.textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTypography.labelS.copyWith(
                      color: c.textTertiary,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (value != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: AppSpacing.sm, right: 2),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppTypography.bodyM.copyWith(color: c.textTertiary),
                ),
              ),
            ),
          if (trailing != null)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: trailing!,
            )
          else if (onTap != null && !destructive)
            Icon(Icons.chevron_right_rounded, size: 20, color: c.ink(0.3)),
        ],
      ),
    );
    if (onTap == null) return row;
    return VxPressable(
      onTap: () {
        Haptics.selectionClick();
        onTap!();
      },
      scale: 0.99,
      semanticLabel: label,
      child: row,
    );
  }
}

/// Hairline between rows of a glass group.
class VxRowDivider extends StatelessWidget {
  const VxRowDivider({super.key, this.indent = AppSpacing.lg});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 0.5,
    indent: indent,
    endIndent: AppSpacing.lg,
    color: context.colors.glassBorder,
  );
}

/// Tinted-glass icon tile, the one icon container of the app (categories,
/// settings rows, movements, actions).
///
/// Glass is drawn, not blurred: a tint gradient, a light rim that is bright
/// at the top and fades down, and a sheen over the upper half. No
/// [BackdropFilter], so long lists of glyphs stay cheap at every
/// Calidad visual level.
class VxGlyph extends StatelessWidget {
  const VxGlyph(
    this.icon, {
    super.key,
    this.color,
    this.size = 36,
    this.circle = false,
    this.iconSize,
    this.child,
  });

  final IconData icon;
  final Color? color;
  final double size;

  /// Round instead of a rounded square.
  final bool circle;

  /// Defaults to half of [size].
  final double? iconSize;

  /// Replaces the icon (e.g. an emoji or initials); keeps the glass tile.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.textSecondary;
    final dark = context.isDark;
    final radius = circle
        ? BorderRadius.circular(size)
        : BorderRadius.circular(size * 0.32);
    final rim = size >= 44 ? 1.0 : 0.8;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        // Rim: bright at the top edge, fading into the tint below.
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: dark ? 0.34 : 0.85),
              tint.withValues(alpha: dark ? 0.16 : 0.22),
            ],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(rim),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tint.withValues(alpha: dark ? 0.32 : 0.24),
                  tint.withValues(alpha: dark ? 0.12 : 0.10),
                ],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Sheen over the upper half.
                Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.5,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: circle
                            ? BorderRadius.vertical(top: Radius.circular(size))
                            : BorderRadius.vertical(
                                top: Radius.circular(size * 0.32),
                              ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: dark ? 0.14 : 0.40),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child:
                      child ??
                      Icon(
                        icon,
                        size: iconSize ?? size * 0.5,
                        color: dark
                            ? Color.lerp(tint, Colors.white, 0.12)
                            : tint,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Glass segmented control (2–4 options) with a sliding selection pill.
class VxSegmented<T> extends StatelessWidget {
  const VxSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.height = 40,
  });

  final List<(T value, String label)> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = segments.length;
    final index = segments.indexWhere((s) => s.$1 == selected).clamp(0, n - 1);
    final dur = AppMotion.enabled
        ? const Duration(milliseconds: 320)
        : Duration.zero;
    return VxGlass(
      role: VxGlassRole.control,
      radius: height / 2,
      shadow: false,
      padding: const EdgeInsets.all(3),
      child: SizedBox(
        height: height - 6,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: dur,
              curve: AppCurves.spring,
              alignment: Alignment(n == 1 ? 0 : -1 + 2 * index / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(height / 2),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.ink(0.20), c.ink(0.08)],
                    ),
                    border: Border.all(color: c.ink(0.16)),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (value, label) in segments)
                  Expanded(
                    child: Semantics(
                      selected: value == selected,
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (value == selected) return;
                          Haptics.selectionClick();
                          onChanged(value);
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: dur,
                            style: AppTypography.labelL.copyWith(
                              fontWeight: value == selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: value == selected
                                  ? c.textPrimary
                                  : c.textSecondary,
                            ),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline error block with retry. Used instead of silent failure.
class VxErrorState extends StatelessWidget {
  const VxErrorState({
    super.key,
    required this.title,
    this.message,
    this.onRetry,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelL.copyWith(
                    color: c.textPrimary,
                    fontSize: 14,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    message!,
                    style: AppTypography.bodyS.copyWith(color: c.textSecondary),
                  ),
                ],
                if (onRetry != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 32),
                    ),
                    child: const Text('Reintentar'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Informational note (methodology, disclaimers, provenance explanations).
class VxNote extends StatelessWidget {
  const VxNote(this.text, {super.key, this.icon = Icons.info_outline_rounded});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 14, color: c.textTertiary),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: AppTypography.labelM.copyWith(
              color: c.textTertiary,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

/// Thin labelled progress bar (allocation, budget, goal).
class VxBar extends StatelessWidget {
  const VxBar({super.key, required this.fraction, this.color, this.height = 4});

  final double fraction;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: context.colors.glassMedium),
            ),
            FractionallySizedBox(
              widthFactor: f,
              child: ColoredBox(color: color ?? AppColors.emerald),
            ),
          ],
        ),
      ),
    );
  }
}

/// One figure of a [VxSummaryCard] stat strip.
class VxSummaryStat {
  const VxSummaryStat(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;
}

/// Screen-top summary (Suscripciones, Préstamos, Recurrentes): an eyebrow,
/// one big figure, a caption, then a strip of small stats and an optional
/// footer row (e.g. the next charge).
class VxSummaryCard extends StatelessWidget {
  const VxSummaryCard({
    super.key,
    required this.eyebrow,
    required this.amount,
    this.caption,
    this.stats = const [],
    this.footer,
  });

  final String eyebrow;

  /// Usually a [VxAmount] (masking and tabular figures included).
  final Widget amount;
  final String? caption;
  final List<VxSummaryStat> stats;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      strength: 1.3,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
          ),
          const SizedBox(height: AppSpacing.sm),
          amount,
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              style: AppTypography.labelM.copyWith(color: c.textSecondary),
            ),
          ],
          if (stats.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < stats.length; i++) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: AppSpacing.xl,
                        thickness: 0.5,
                        color: c.glassBorder,
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stats[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stats[i].value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelL.copyWith(
                              color: stats[i].color ?? c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Divider(height: 1, thickness: 0.5, color: c.glassBorder),
            const SizedBox(height: AppSpacing.md),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// A row inside a [VxSettingsSection] for a money item (subscription, loan,
/// recurring movement): glyph, name, one line of detail, amount + caption.
class VxItemRow extends StatelessWidget {
  const VxItemRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.amount,
    this.subtitle,
    this.subtitleColor,
    this.caption,
    this.amountColor,
    this.onTap,
    this.dimmed = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;

  /// Already formatted (and masked) amount.
  final String amount;
  final Color? amountColor;

  /// Small text under the amount (e.g. "/mes", "de \$12,000").
  final String? caption;
  final VoidCallback? onTap;

  /// Paused / settled items.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 12,
      ),
      child: Row(
        children: [
          VxGlyph(icon, color: dimmed ? c.textTertiary : color, size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelL.copyWith(
                    color: dimmed ? c.textSecondary : c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelM.copyWith(
                      color: subtitleColor ?? c.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: AppTypography.amountM.copyWith(
                  color: dimmed
                      ? c.textTertiary
                      : (amountColor ?? c.textPrimary),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (caption != null) ...[
                const SizedBox(height: 2),
                Text(
                  caption!,
                  style: AppTypography.labelS.copyWith(color: c.textTertiary),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return VxPressable(
      onTap: () {
        Haptics.selectionClick();
        onTap!();
      },
      scale: 0.98,
      semanticLabel: title,
      child: row,
    );
  }
}

/// Divider indent that lines up with [VxItemRow] text.
const double kVxItemDividerIndent = AppSpacing.lg + 40 + AppSpacing.md;

/// Friendly empty state inside a glass card.
class VxEmptyState extends StatelessWidget {
  const VxEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.color,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: Column(
        children: [
          VxGlyph(icon, color: color ?? AppColors.accent, size: 56),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: AppTypography.bodyM.copyWith(color: c.textTertiary),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            VxPressable(
              onTap: () {
                Haptics.selectionClick();
                onAction!();
              },
              semanticLabel: actionLabel,
              child: VxGlass(
                role: VxGlassRole.control,
                radius: AppRadii.pill,
                shadow: false,
                tint: color ?? AppColors.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: 12,
                ),
                child: Text(
                  actionLabel!,
                  style: AppTypography.labelL.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Horizontal row of glass cards (as "Para ti"): the next card peeks in
/// from the right; a counter ("2 de 5") and dots say where you are.
class VxCarousel extends StatefulWidget {
  const VxCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    this.title,
    this.viewportFraction = 0.86,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;
  final String? title;
  final double viewportFraction;

  @override
  State<VxCarousel> createState() => _VxCarouselState();
}

class _VxCarouselState extends State<VxCarousel> {
  late final PageController _controller = PageController(
    viewportFraction: widget.viewportFraction,
  );
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.itemCount;
    if (n == 0) return const SizedBox.shrink();
    final page = _page.clamp(0, n - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.title != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title!,
                  style: AppTypography.headingS.copyWith(color: c.textPrimary),
                ),
              ),
              if (n > 1)
                Text(
                  '${page + 1} de $n',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            clipBehavior: Clip.none,
            itemCount: n,
            onPageChanged: (i) {
              Haptics.selectionClick();
              setState(() => _page = i);
            },
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(right: n > 1 ? AppSpacing.md : 0),
              child: widget.itemBuilder(context, i),
            ),
          ),
        ),
        if (n > 1) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < n; i++)
                  AnimatedContainer(
                    duration: AppMotion.enabled
                        ? const Duration(milliseconds: 320)
                        : Duration.zero,
                    curve: AppCurves.spring,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == page ? c.textPrimary : c.ink(0.22),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ── Entry screens & forms (round 3, batch 3) ─────────────────────────────────

/// Primary call to action: a solid pill, white on dark and ink on light.
/// Disabled when [onTap] is null.
class VxPillButton extends StatelessWidget {
  const VxPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.expand = true,
    this.height = 54,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final IconData? trailingIcon;

  /// Fill the available width (true) or hug the label (false).
  final bool expand;
  final double height;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = context.isDark;
    final enabled = onTap != null && !busy;
    final bg = enabled
        ? (dark ? Colors.white : AppColors.lightTextPrimary)
        : c.ink(0.10);
    final fg = enabled ? (dark ? Colors.black : Colors.white) : c.textTertiary;
    final content = Container(
      height: height,
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.35 : 0.18),
                  blurRadius: 24,
                  spreadRadius: -6,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          else if (icon != null)
            Icon(icon, size: 20, color: fg),
          if (busy || icon != null) const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelL.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Icon(trailingIcon, size: 18, color: fg),
          ],
        ],
      ),
    );
    return VxPressable(
      semanticLabel: label,
      onTap: enabled
          ? () {
              Haptics.lightImpact();
              onTap!();
            }
          : null,
      child: content,
    );
  }
}

/// The Vexa mark: a glass tile holding the check, used on splash, login,
/// lock and the introduction.
class VxLogoMark extends StatelessWidget {
  const VxLogoMark({
    super.key,
    this.size = 84,
    this.icon,
    this.checkProgress = 1,
    this.shadow = true,
  });

  final double size;

  /// How much of the check is drawn (0..1); the splash animates it.
  final double checkProgress;

  /// Drop shadow under the tile (off where it must match the flat native
  /// splash image).
  final bool shadow;

  /// Replaces the check (e.g. a lock on the lock screen).
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      role: VxGlassRole.card,
      radius: size * 0.3,
      strength: 1.4,
      shadow: shadow,
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: icon != null
              ? Icon(icon, size: size * 0.42, color: c.textPrimary)
              : CustomPaint(
                  size: Size.square(size * 0.5),
                  painter: VxCheckPainter(
                    color: c.textPrimary,
                    progress: checkProgress,
                  ),
                ),
        ),
      ),
    );
  }
}

/// The check stroke of the Vexa mark.
class VxCheckPainter extends CustomPainter {
  const VxCheckPainter({required this.color, this.progress = 1});
  final Color color;

  /// Drawn fraction of the stroke, from the short arm to the long one.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.092
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(size.width * 0.17, size.height * 0.52)
      ..lineTo(size.width * 0.41, size.height * 0.74)
      ..lineTo(size.width * 0.81, size.height * 0.27);
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    if (p >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    final metric = path.computeMetrics().first;
    canvas.drawPath(metric.extractPath(0, metric.length * p), paint);
  }

  @override
  bool shouldRepaint(VxCheckPainter old) =>
      old.color != color || old.progress != progress;
}

/// A text field drawn as a row of a glass group: optional leading icon,
/// no border of its own. Put several inside one [VxGlass] separated by
/// [VxRowDivider], or use it alone inside a [VxGlass].
class VxGlassField extends StatelessWidget {
  const VxGlassField({
    super.key,
    required this.controller,
    this.hint,
    this.icon,
    this.keyboardType,
    this.readOnly = false,
    this.obscure = false,
    this.onToggleObscure,
    this.onSubmitted,
    this.autofocus = false,
    this.textInputAction,
    this.error = false,
    this.onChanged,
    this.fieldKey,
    this.enabled = true,
    this.plain = false,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;
  final bool enabled;

  /// No autocorrect or suggestions (URLs, tokens, passwords).
  final bool plain;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool readOnly;
  final bool obscure;

  /// When set, shows an eye button that calls it.
  final VoidCallback? onToggleObscure;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextField(
      key: fieldKey,
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      enabled: enabled,
      onChanged: onChanged,
      autocorrect: !(plain || obscure),
      enableSuggestions: !(plain || obscure),
      obscureText: obscure,
      autofocus: autofocus,
      onSubmitted: onSubmitted,
      textInputAction: textInputAction,
      style: AppTypography.bodyL.copyWith(
        color: readOnly ? c.textTertiary : c.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodyL.copyWith(color: c.textTertiary),
        prefixIcon: icon == null
            ? null
            : Icon(
                icon,
                size: 20,
                color: error ? AppColors.negative : c.textTertiary,
              ),
        suffixIcon: onToggleObscure == null
            ? null
            : IconButton(
                tooltip: obscure ? 'Mostrar' : 'Ocultar',
                onPressed: onToggleObscure,
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: c.textTertiary,
                ),
              ),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 16,
        ),
      ),
    );
  }
}
