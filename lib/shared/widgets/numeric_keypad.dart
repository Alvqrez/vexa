import '../../core/constants/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/vexa_colors_ext.dart';

/// Premium numeric keypad that replaces the native keyboard.
///
/// Layout:
///   1  2  3
///   4  5  6
///   7  8  9
///   .  0  ⌫
///   [  CONFIRMAR  ]
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({
    super.key,
    required this.value,
    required this.onValueChanged,
    required this.onConfirm,
    this.confirmColor,
    this.currencySymbol = '\$',
    this.keyHeight = 58,
    this.confirmHeight = 58,
    this.maxAmount = 9999999.99,
    this.plain = false,
    this.showConfirm = true,
  });

  final String value;
  final ValueChanged<String> onValueChanged;
  final Future<void> Function() onConfirm;
  final Color? confirmColor;
  final String currencySymbol;
  final double keyHeight;
  final double confirmHeight;
  final double maxAmount;

  /// Borderless keys with larger digits (full-screen quick add).
  final bool plain;

  /// Whether the keypad draws its own "Guardar" button.
  final bool showConfirm;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', '⌫'],
  ];

  void _press(String key) {
    Haptics.selectionClick();
    String next = value;

    if (key == '⌫') {
      if (next.isNotEmpty) next = next.substring(0, next.length - 1);
    } else if (key == '.') {
      if (!next.contains('.')) {
        next = next.isEmpty ? '0.' : '$next.';
      }
    } else {
      // Digit
      if (next.contains('.')) {
        final parts = next.split('.');
        if (parts[1].length >= 2) return; // max 2 decimal places
      }
      // Replace leading zero only if followed by a digit
      if (next == '0') {
        next = key;
      } else {
        next = '$next$key';
      }
      // Enforce max amount
      final parsed = double.tryParse(next) ?? 0;
      if (parsed > maxAmount) return;
    }

    onValueChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Glass keys: a faint fill with a brighter top rim (see _KeyButton).
    final btnBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final btnBgAlt = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.03);
    final btnFg = context.colors.textPrimary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Digit + decimal rows
        for (final row in _rows) ...[
          Row(
            children: row.map((key) {
              final isBackspace = key == '⌫';
              final isDot = key == '.';
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: _KeyButton(
                    key: ValueKey('keypad-$key'),
                    label: key,
                    bg: isBackspace ? btnBgAlt : btnBg,
                    fg: isBackspace ? context.colors.textSecondary : btnFg,
                    isDot: isDot,
                    isBackspace: isBackspace,
                    plain: plain,
                    height: keyHeight,
                    onTap: () => _press(key),
                  ),
                ),
              );
            }).toList(),
          ),
        ],

        // Confirm button
        if (showConfirm) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: _ConfirmButton(
              color: confirmColor ?? AppColors.emerald,
              height: confirmHeight,
              onTap: () async {
                Haptics.mediumImpact();
                await onConfirm();
              },
            ),
          ),
        ],
      ],
    );
  }
}

// ── Single key button ─────────────────────────────────────────────────────────

class _KeyButton extends StatefulWidget {
  const _KeyButton({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    required this.isDot,
    required this.isBackspace,
    required this.height,
    required this.onTap,
    this.plain = false,
  });

  final String label;
  final bool plain;
  final Color bg;
  final Color fg;
  final bool isDot;
  final bool isBackspace;
  final double height;
  final VoidCallback onTap;

  @override
  State<_KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<_KeyButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _press;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      lowerBound: 0.92,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.isBackspace
          ? 'Borrar'
          : widget.isDot
          ? 'Punto decimal'
          : widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        // The whole key is the target: `plain` keys paint no background, and
        // without this only the glyph itself would take the tap.
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press.reverse(),
        onTapUp: (_) => _press.forward(),
        onTapCancel: () => _press.forward(),
        onTap: widget.onTap,
        child: ScaleTransition(
          scale: _press,
          child: Container(
            height: widget.height,
            decoration: widget.plain
                ? null
                : BoxDecoration(
                    color: widget.bg,
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                    border: Border(
                      top: BorderSide(
                        color: widget.fg.withValues(alpha: 0.14),
                        width: 0.8,
                      ),
                    ),
                  ),
            alignment: Alignment.center,
            child: widget.isBackspace
                ? Icon(
                    Icons.backspace_outlined,
                    size: widget.plain ? 24 : 20,
                    color: widget.fg,
                  )
                : widget.isDot
                ? Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: widget.fg,
                      shape: BoxShape.circle,
                    ),
                  )
                : Text(
                    widget.label,
                    style: AppTypography.headingL.copyWith(
                      fontSize: widget.plain ? 30 : 24,
                      fontWeight: FontWeight.w500,
                      color: widget.fg,
                      height: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// ── Confirm button ─────────────────────────────────────────────────────────────

class _ConfirmButton extends StatefulWidget {
  const _ConfirmButton({
    required this.color,
    required this.height,
    required this.onTap,
  });
  final Color color;
  final double height;
  final VoidCallback onTap;

  @override
  State<_ConfirmButton> createState() => _ConfirmButtonState();
}

class _ConfirmButtonState extends State<_ConfirmButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _press;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.97,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _press.reverse(),
      onTapUp: (_) => _press.forward(),
      onTapCancel: () => _press.forward(),
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _press,
        // Revolut-style primary: white pill, black label (ink on light).
        child: Builder(
          builder: (context) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            final fg = dark ? Colors.black : Colors.white;
            return Container(
              height: widget.height,
              width: double.infinity,
              decoration: BoxDecoration(
                color: dark ? Colors.white : AppColors.lightTextPrimary,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, color: fg, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Guardar',
                    style: AppTypography.labelL.copyWith(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
