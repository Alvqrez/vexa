import 'package:flutter/material.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/vexa_colors_ext.dart';
import '../../core/utils/amount_formatter.dart';
import '../../core/utils/haptics.dart';
import '../widgets/drag_handle.dart';
import 'vx_components.dart';

// Form sheets (round 3, batch 3): a glass sheet with the amount large on
// top, fields grouped Settings-style, and one pill action at the bottom.
//
//   showVxSheet(context, (_) => VxFormSheet(
//     title: 'Nueva meta',
//     primaryLabel: 'Crear meta',
//     onPrimary: _save,
//     children: [
//       VxAmountInput(controller: _target, currency: sym, label: 'Objetivo'),
//       VxFormSection(children: [VxFormTextRow(label: 'Nombre', ...)]),
//     ],
//   ));

/// Opens [builder] as a transparent, keyboard-aware modal bottom sheet.
Future<T?> showVxSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: builder,
  );
}

/// The glass form sheet: handle, centred title with a close button, a
/// scrolling body and an optional pill action pinned above the keyboard.
class VxFormSheet extends StatelessWidget {
  const VxFormSheet({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.primaryLabel,
    this.onPrimary,
    this.primaryKey,
    this.busy = false,
    this.footer,
    this.help,
  });

  /// Explanation behind a "?" next to the title (instead of long text).
  final VxHelp? help;

  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// The pill action. Hidden when null (e.g. a keypad confirms instead).
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final Key? primaryKey;
  final bool busy;

  /// Extra widget under the pill (e.g. a destructive text button).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mq = MediaQuery.of(context);
    final inset = mq.viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: VxSheetSurface(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: mq.size.height * 0.94),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DragHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    if (help != null)
                      VxHelpButton(help!, size: 36)
                    else
                      const SizedBox(width: 36),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: AppTypography.headingS.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          if (subtitle != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                subtitle!,
                                textAlign: TextAlign.center,
                                style: AppTypography.labelS.copyWith(
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    VxCircleButton(
                      icon: Icons.close_rounded,
                      label: 'Cerrar',
                      size: 36,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.sm,
                    AppSpacing.screenPadding,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
              if (primaryLabel != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    0,
                    AppSpacing.screenPadding,
                    AppSpacing.sm,
                  ),
                  child: VxPillButton(
                    key: primaryKey,
                    label: primaryLabel!,
                    onTap: onPrimary,
                    busy: busy,
                  ),
                ),
              if (footer != null) footer!,
              SizedBox(
                height: (inset > 0 ? 0 : mq.padding.bottom) + AppSpacing.md,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A Settings-style group inside a form (alias of [VxSettingsSection]
/// with form spacing).
class VxFormSection extends StatelessWidget {
  const VxFormSection({
    super.key,
    required this.children,
    this.title,
    this.footer,
    this.help,
    this.dividerIndent = AppSpacing.lg,
  });

  final String? title;
  final String? footer;

  /// Explanation behind a "?" at the right of the section header.
  final VxHelp? help;
  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: VxSettingsSection(
        title: title,
        footer: footer,
        titleAccessory: help == null ? null : VxHelpButton(help!),
        dividerIndent: dividerIndent,
        children: children,
      ),
    );
  }
}

/// Big centred amount shown from a raw keypad string ("1234.5").
class VxAmountHero extends StatelessWidget {
  const VxAmountHero({
    super.key,
    required this.raw,
    required this.currency,
    this.label,
    this.color,
    this.caption,
  });

  final String raw;
  final String currency;
  final String? label;
  final Color? color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final split = splitAmount(raw.isEmpty ? '0' : raw);
    final ink = raw.isEmpty ? c.textTertiary : (color ?? c.textPrimary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          if (label != null)
            Text(
              label!.toUpperCase(),
              style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
            ),
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            label:
                '${label ?? 'Monto'}: $currency${split.integer}${split.decimal}',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    currency,
                    style: AppTypography.hero.copyWith(
                      fontSize: 26,
                      color: ink.withValues(alpha: 0.55),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    split.integer,
                    style: AppTypography.hero.copyWith(
                      fontSize: 52,
                      color: ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    split.decimal,
                    style: AppTypography.hero.copyWith(
                      fontSize: 26,
                      color: ink.withValues(alpha: 0.45),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                caption!,
                textAlign: TextAlign.center,
                style: AppTypography.labelS.copyWith(color: c.textTertiary),
              ),
            ),
        ],
      ),
    );
  }
}

/// Big centred amount typed with the system keyboard.
class VxAmountInput extends StatelessWidget {
  const VxAmountInput({
    super.key,
    required this.controller,
    required this.currency,
    this.label,
    this.autofocus = false,
    this.color,
    this.caption,
    this.onChanged,
    this.onSubmitted,
    this.fieldKey,
    this.focusNode,
    this.signed = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;

  /// Allow a leading minus (e.g. a credit-card balance).
  final bool signed;
  final String currency;
  final String? label;
  final bool autofocus;
  final Color? color;
  final String? caption;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppTypography.hero.copyWith(
      fontSize: 48,
      color: color ?? c.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        children: [
          if (label != null)
            Text(
              label!.toUpperCase(),
              style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
            ),
          TextField(
            key: fieldKey,
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.numberWithOptions(
              decimal: true,
              signed: signed,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                signed ? RegExp(r'^-?[0-9.]*') : RegExp(r'[0-9.]'),
              ),
            ],
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            style: style,
            cursorColor: AppColors.accent,
            decoration: InputDecoration(
              hintText: '0',
              hintStyle: style.copyWith(color: c.textTertiary),
              prefixText: currency,
              prefixStyle: style.copyWith(
                fontSize: 26,
                color: (color ?? c.textPrimary).withValues(alpha: 0.55),
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              textAlign: TextAlign.center,
              style: AppTypography.labelS.copyWith(color: c.textTertiary),
            ),
        ],
      ),
    );
  }
}

/// A text field as a Settings row: label on the left, input on the right.
/// With [stacked] the label sits above a multi-line input (notes).
class VxFormTextRow extends StatelessWidget {
  const VxFormTextRow({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.sentences,
    this.maxLines = 1,
    this.maxLength,
    this.onChanged,
    this.inputFormatters,
    this.stacked = false,
    this.leading,
    this.fieldKey,
    this.errorText,
    this.obscure = false,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final bool stacked;

  /// e.g. a tappable glyph that opens an icon picker.
  final Widget? leading;
  final Key? fieldKey;
  final String? errorText;
  final bool obscure;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final field = TextField(
      key: fieldKey,
      controller: controller,
      autofocus: autofocus,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      maxLines: obscure ? 1 : maxLines,
      minLines: 1,
      maxLength: maxLength,
      obscureText: obscure,
      onChanged: onChanged,
      inputFormatters: inputFormatters,
      textAlign: stacked ? TextAlign.start : TextAlign.end,
      style: AppTypography.bodyL.copyWith(color: c.textPrimary),
      cursorColor: AppColors.accent,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodyL.copyWith(color: c.textTertiary),
        border: InputBorder.none,
        isDense: true,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(vertical: 4),
      ),
    );
    final labelText = Text(
      label,
      style: AppTypography.bodyL.copyWith(color: c.textSecondary),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stacked) ...[
            labelText,
            const SizedBox(height: 4),
            field,
          ] else
            Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: AppSpacing.md),
                ],
                labelText,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: field),
              ],
            ),
          if (errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                errorText!,
                textAlign: stacked ? TextAlign.start : TextAlign.end,
                style: AppTypography.labelS.copyWith(color: AppColors.negative),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row with a switch, Settings-style.
class VxFormSwitchRow extends StatelessWidget {
  const VxFormSwitchRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.color,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return VxSettingsRow(
      icon: icon,
      label: label,
      subtitle: subtitle,
      color: color ?? AppColors.accent,
      trailing: Switch.adaptive(
        value: value,
        activeTrackColor: AppColors.accent,
        onChanged: (v) {
          Haptics.selectionClick();
          onChanged(v);
        },
      ),
    );
  }
}

/// One choice of [showVxOptions].
class VxOption<T> {
  const VxOption(
    this.value,
    this.label, {
    this.icon,
    this.color,
    this.subtitle,
  });
  final T value;
  final String label;
  final IconData? icon;
  final Color? color;
  final String? subtitle;
}

/// A glass list of choices; resolves to the picked value (null if closed).
Future<T?> showVxOptions<T>(
  BuildContext context, {
  required String title,
  required List<VxOption<T>> options,
  T? selected,
}) {
  Haptics.selectionClick();
  return showVxSheet<T>(
    context,
    (sheetContext) => VxFormSheet(
      title: title,
      children: [
        VxSettingsSection(
          dividerIndent: kVxItemDividerIndent - 8,
          children: [
            for (final o in options)
              VxSettingsRow(
                icon: o.icon ?? Icons.circle_outlined,
                color: o.color ?? AppColors.accent,
                label: o.label,
                subtitle: o.subtitle,
                trailing: o.value == selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: AppColors.accent,
                      )
                    : const SizedBox(width: 20),
                onTap: () => Navigator.of(sheetContext).pop(o.value),
              ),
          ],
        ),
      ],
    ),
  );
}

/// A wrap of colour swatches; the selected one carries a check.
/// Shared colour palette for user items (accounts, goals, categories,
/// subscriptions, loans, challenges): reds, oranges, greens, teals, blues
/// and neutrals. No violet (design rule).
const List<Color> kVxPalette = [
  Color(0xFFE53935), // rojo
  Color(0xFFFF5A5F), // coral
  Color(0xFFFF8A80), // salmón
  Color(0xFFF06292), // rosa
  Color(0xFFD81B60), // frambuesa
  Color(0xFFFF7043), // mandarina
  Color(0xFFFB8C00), // naranja
  Color(0xFFFFB300), // ámbar
  Color(0xFFFDD835), // amarillo
  Color(0xFFD4A017), // oro
  Color(0xFF7CB342), // lima
  Color(0xFF43A047), // verde
  Color(0xFF1DB954), // menta
  Color(0xFF2E7D32), // bosque
  Color(0xFF00897B), // turquesa
  Color(0xFF4FC6D4), // petróleo
  Color(0xFF26C6DA), // cian
  Color(0xFF03A9F4), // celeste
  Color(0xFF3F8CFF), // azul
  Color(0xFF1565C0), // marino
  Color(0xFF795548), // café
  Color(0xFFA1887F), // arena
  Color(0xFF607D8B), // pizarra
  Color(0xFF9AA0B0), // gris
  Color(0xFF37474F), // grafito
  Color(0xFF212121), // negro
];

/// [own] first (keeps a screen's preferred order and any custom colour),
/// then the shared palette, without repeats.
List<Color> vxPaletteWith(List<Color> own) {
  final seen = <int>{};
  return [
    for (final c in [...own, ...kVxPalette])
      if (seen.add(c.toARGB32())) c,
  ];
}

class VxColorChoices extends StatelessWidget {
  const VxColorChoices({
    super.key,
    required this.colors,
    required this.selected,
    required this.onChanged,
    this.extended = true,
  });

  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onChanged;

  /// Adds the shared [kVxPalette] after [colors].
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final colors = extended ? vxPaletteWith(this.colors) : this.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final col in colors)
            Semantics(
              button: true,
              selected: col.toARGB32() == selected.toARGB32(),
              label: 'Color',
              child: GestureDetector(
                onTap: () {
                  Haptics.selectionClick();
                  onChanged(col);
                },
                child: AnimatedContainer(
                  duration: AppMotion.enabled
                      ? const Duration(milliseconds: 150)
                      : Duration.zero,
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: col,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: col.toARGB32() == selected.toARGB32()
                          ? context.colors.textPrimary
                          : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: col.toARGB32() == selected.toARGB32()
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          // Dark check on light swatches (yellow, salmon…).
                          color: col.computeLuminance() > 0.55
                              ? Colors.black87
                              : Colors.white,
                        )
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A wrap of tinted-glass icon choices; the selected one is tinted [color].
class VxIconChoices extends StatelessWidget {
  const VxIconChoices({
    super.key,
    required this.icons,
    required this.selected,
    required this.color,
    required this.onChanged,
  });

  final List<IconData> icons;
  final IconData selected;
  final Color color;
  final ValueChanged<IconData> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final ic in icons)
            Semantics(
              button: true,
              selected: ic == selected,
              child: GestureDetector(
                onTap: () {
                  Haptics.selectionClick();
                  onChanged(ic);
                },
                child: AnimatedOpacity(
                  duration: AppMotion.enabled
                      ? const Duration(milliseconds: 150)
                      : Duration.zero,
                  opacity: ic == selected ? 1 : 0.75,
                  child: ic == selected
                      ? VxGlyph(ic, color: color, size: 44)
                      : VxGlyph(ic, color: c.textTertiary, size: 44),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Help ("?"), "Más opciones", type grid ───────────────────────────────────

/// A short explanation shown on demand instead of inline text.
class VxHelp {
  const VxHelp(this.title, this.body);
  final String title;
  final String body;
}

/// Opens a small glass sheet with [help].
Future<void> showVxHelp(BuildContext context, VxHelp help) {
  Haptics.selectionClick();
  return showVxSheet<void>(
    context,
    (ctx) => VxFormSheet(
      title: help.title,
      primaryLabel: 'Entendido',
      onPrimary: () => Navigator.of(ctx).pop(),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md,
          ),
          child: Text(
            help.body,
            style: AppTypography.bodyL.copyWith(
              color: ctx.colors.textSecondary,
              height: 1.45,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A small round "?" that opens [help].
class VxHelpButton extends StatelessWidget {
  const VxHelpButton(this.help, {super.key, this.size = 28});
  final VxHelp help;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The visible circle can be small; the tap target stays 44 px.
    return VxPressable(
      onTap: () => showVxHelp(context, help),
      scale: 0.9,
      semanticLabel: 'Ayuda: ${help.title}',
      child: SizedBox.square(
        dimension: size < 44 ? 44 : size,
        child: Center(
          child: VxGlass(
            role: VxGlassRole.control,
            shape: BoxShape.circle,
            shadow: false,
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: ExcludeSemantics(
                  child: Text(
                    '?',
                    style: AppTypography.labelL.copyWith(
                      color: c.textSecondary,
                      fontSize: size * 0.5,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Optional fields folded behind one "Más opciones" row. [summary] names
/// what is inside (e.g. "Comisión, cuenta, nota"). Opens by itself when
/// [initiallyExpanded] (e.g. editing something that already uses them).
class VxMoreOptions extends StatefulWidget {
  const VxMoreOptions({
    super.key,
    required this.children,
    this.summary,
    this.label = 'Más opciones',
    this.initiallyExpanded = false,
  });

  final List<Widget> children;
  final String? summary;
  final String label;
  final bool initiallyExpanded;

  @override
  State<VxMoreOptions> createState() => _VxMoreOptionsState();
}

class _VxMoreOptionsState extends State<VxMoreOptions> {
  late bool _open = widget.initiallyExpanded;

  void _toggle() {
    Haptics.selectionClick();
    setState(() => _open = !_open);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = AppMotion.enabled
        ? const Duration(milliseconds: 260)
        : Duration.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Semantics(
            button: true,
            expanded: _open,
            child: VxPressable(
              onTap: _toggle,
              child: VxGlass(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 20, color: c.textSecondary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.label,
                            style: AppTypography.bodyL.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          if (widget.summary != null && !_open)
                            Text(
                              widget.summary!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelS.copyWith(
                                color: c.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: duration,
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: widget.children,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Equal glass tiles with an icon and a short name that fill the width:
/// 2 per row for 2 or 4 options, 3 per row otherwise.
class VxTypeGrid<T> extends StatelessWidget {
  const VxTypeGrid({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<VxOption<T>> options;
  final T? selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final n = options.length;
    final cols = n <= 2 ? n : (n == 4 ? 2 : 3);
    final rows = <List<VxOption<T>>>[
      for (var i = 0; i < n; i += cols)
        options.sublist(i, i + cols > n ? n : i + cols),
    ];
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < cols; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: i < rows[r].length
                      ? _TypeTile<T>(
                          option: rows[r][i],
                          selected: rows[r][i].value == selected,
                          onTap: () {
                            Haptics.selectionClick();
                            onChanged(rows[r][i].value);
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _TypeTile<T> extends StatelessWidget {
  const _TypeTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final VxOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = option.color ?? AppColors.accent;
    final fg = selected ? Colors.white : c.textPrimary;
    final duration = AppMotion.enabled
        ? const Duration(milliseconds: 180)
        : Duration.zero;
    return Semantics(
      button: true,
      selected: selected,
      child: VxPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: duration,
          height: 74,
          decoration: BoxDecoration(
            color: selected ? accent : c.ink(0.05),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: selected ? Colors.transparent : c.ink(0.09),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (option.icon != null)
                Icon(
                  option.icon,
                  size: 22,
                  color: selected ? Colors.white : accent,
                ),
              const SizedBox(height: 6),
              Text(
                option.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.labelL.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
