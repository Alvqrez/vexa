import 'package:flutter/material.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/vexa_colors_ext.dart';
import '../../core/utils/haptics.dart';
import 'vx_components.dart';

/// What a notice is about.
enum VxNoticeKind {
  /// The action cannot be done (e.g. not enough money). One "Entendido".
  blocked,

  /// The action can be done but deserves a second look: "Cancelar" and a
  /// confirm button. Also used for destructive confirmations.
  warning,

  /// Plain information. One "Entendido".
  info,
}

/// Shows a centred glass window explaining why something cannot be done
/// (or what to watch out for). [details] are label/value rows (e.g.
/// Disponible / Necesitas / Te faltan).
///
/// Returns true only when a [VxNoticeKind.warning] is confirmed.
Future<bool> showVxNotice(
  BuildContext context, {
  required VxNoticeKind kind,
  required String title,
  required String message,
  List<(String, String)> details = const [],
  String? confirmLabel,
  bool destructive = false,
}) async {
  switch (kind) {
    case VxNoticeKind.blocked:
      Haptics.heavyImpact();
    case VxNoticeKind.warning:
      Haptics.mediumImpact();
    case VxNoticeKind.info:
      Haptics.selectionClick();
  }
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: AppMotion.enabled
        ? const Duration(milliseconds: 260)
        : Duration.zero,
    pageBuilder: (ctx, _, _) => _VxNoticeDialog(
      kind: kind,
      title: title,
      message: message,
      details: details,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
    transitionBuilder: (ctx, anim, _, child) {
      final t = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(t),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}

/// A "can't do that" window with one "Entendido" (validation problems,
/// failed saves). Prefer it over a SnackBar, which can hide behind an open
/// sheet.
Future<void> showVxCannot(
  BuildContext context, {
  required String title,
  required String message,
}) => showVxNotice(
  context,
  kind: VxNoticeKind.blocked,
  title: title,
  message: message,
);

class _VxNoticeDialog extends StatelessWidget {
  const _VxNoticeDialog({
    required this.kind,
    required this.title,
    required this.message,
    required this.details,
    required this.confirmLabel,
    required this.destructive,
  });

  final VxNoticeKind kind;
  final String title;
  final String message;
  final List<(String, String)> details;
  final String? confirmLabel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (IconData icon, Color tint) = switch (kind) {
      VxNoticeKind.blocked => (Icons.block_rounded, AppColors.negative),
      VxNoticeKind.warning => (
        destructive
            ? Icons.delete_outline_rounded
            : Icons.warning_amber_rounded,
        destructive ? AppColors.negative : AppColors.warning,
      ),
      VxNoticeKind.info => (Icons.info_outline_rounded, AppColors.accent),
    };
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: title,
                child: VxGlass(
                  role: VxGlassRole.chrome,
                  radius: AppRadii.xl,
                  strength: 1.3,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.xl,
                    AppSpacing.xl,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VxGlyph(icon, color: tint, size: 56, circle: true),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: AppTypography.headingS.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyM.copyWith(
                          color: c.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          decoration: BoxDecoration(
                            color: c.ink(0.05),
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < details.length; i++) ...[
                                if (i > 0) const VxRowDivider(),
                                VxInfoRow(
                                  label: details[i].$1,
                                  value: details[i].$2,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      if (kind == VxNoticeKind.warning) ...[
                        VxPillButton(
                          label: confirmLabel ?? 'Continuar',
                          onTap: () => Navigator.of(context).pop(true),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: Text(
                            'Cancelar',
                            style: AppTypography.labelL.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ] else
                        VxPillButton(
                          label: 'Entendido',
                          onTap: () => Navigator.of(context).pop(false),
                        ),
                    ],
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
