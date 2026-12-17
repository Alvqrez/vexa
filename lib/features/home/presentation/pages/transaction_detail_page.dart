import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/receipt_image_store.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../wallet/domain/models/subcategory.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/subcategories_provider.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../domain/models/account.dart';
import '../../domain/models/transaction.dart';
import '../providers/home_provider.dart';
import 'add_transaction_page.dart';

/// A movement as a glass receipt (Apple Wallet style): big glyph, the amount
/// centred, merchant and when, then one glass card with the details and the
/// two actions. Follows the stored transaction, so an edit shows at once.
class TransactionDetailPage extends ConsumerWidget {
  const TransactionDetailPage({super.key, required this.transaction});

  final Transaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final currency = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final t =
        ref
            .watch(transactionsProvider)
            .where((x) => x.id == transaction.id)
            .firstOrNull ??
        transaction;
    final accounts = ref.watch(accountsProvider);
    final account = t.accountId != null
        ? accounts.where((a) => a.id == t.accountId).firstOrNull
        : null;
    final cat = resolveCategory(
      t.category,
      ref.watch(walletCategoriesProvider),
    );
    final sub = resolveSubcategory(
      t.subcategoryId,
      ref.watch(subcategoriesProvider),
    );
    final glyphColor = sub?.effectiveColor(cat.color) ?? cat.color;
    final amount = maskMoney(
      hide,
      formatAmount(
        t.isIncome ? t.amount : -t.amount,
        symbol: currency,
        signed: true,
      ),
    );

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxBackdrop(anchor: VxAuroraAnchor.center),
          SafeArea(
            child: Column(
              children: [
                const VxPageHeader(title: 'Detalle'),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.lg,
                      AppSpacing.screenPadding,
                      AppSpacing.xxxl,
                    ),
                    children: [
                      // ── Receipt head ─────────────────────────────────
                      Center(
                        child: Hero(
                          tag: 'txn_icon_${t.id}',
                          child: VxGlyph(
                            sub?.icon ?? cat.icon,
                            color: glyphColor,
                            size: 80,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amount,
                          textAlign: TextAlign.center,
                          style: AppTypography.hero.copyWith(
                            fontSize: 48,
                            height: 1.05,
                            color: t.isIncome
                                ? AppColors.positive
                                : c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        t.merchant,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingM.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${t.isIncome ? 'Ingreso' : 'Gasto'} · '
                        '${_formatDate(t.date)}, '
                        '${DateFormat('HH:mm').format(t.date)}',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyM.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // ── Details ─────────────────────────────────────
                      VxGlass(
                        child: Column(
                          children: [
                            VxInfoRow(
                              leading: VxGlyph(
                                cat.icon,
                                color: cat.color,
                                size: 30,
                              ),
                              label: 'Categoría',
                              value: cat.name,
                            ),
                            if (sub != null) ...[
                              const VxRowDivider(indent: 62),
                              VxInfoRow(
                                leading: VxGlyph(
                                  sub.icon,
                                  color: glyphColor,
                                  size: 30,
                                ),
                                label: 'Subcategoría',
                                value: sub.name,
                              ),
                            ],
                            if (account != null) ...[
                              const VxRowDivider(indent: 62),
                              VxInfoRow(
                                leading: VxGlyph(
                                  account.icon.iconData,
                                  color: account.color,
                                  size: 30,
                                ),
                                label: 'Cuenta',
                                value: account.name,
                              ),
                            ],
                            const VxRowDivider(),
                            VxInfoRow(
                              label: 'Fecha',
                              value: DateFormat(
                                "EEEE d 'de' MMMM yyyy",
                                'es',
                              ).format(t.date),
                            ),
                            const VxRowDivider(),
                            VxInfoRow(
                              label: 'Hora',
                              value: DateFormat('HH:mm').format(t.date),
                            ),
                            if (t.note != null && t.note!.isNotEmpty) ...[
                              const VxRowDivider(),
                              VxInfoRow(
                                label: 'Nota',
                                value: t.note!,
                                multiline: true,
                              ),
                            ],
                          ],
                        ),
                      ),

                      // ── Photos ──────────────────────────────────────
                      if (t.imagePaths.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxl),
                        const VxSectionHeader(title: 'Fotos adjuntas'),
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          height: 88,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: t.imagePaths.length,
                            separatorBuilder: (_, i) =>
                                const SizedBox(width: AppSpacing.md),
                            itemBuilder: (_, i) =>
                                _ReceiptPhoto(fileName: t.imagePaths[i]),
                          ),
                        ),
                      ],

                      const SizedBox(height: AppSpacing.xxl),

                      // ── Actions ─────────────────────────────────────
                      Row(
                        children: [
                          Expanded(
                            child: _GlassAction(
                              label: 'Editar',
                              icon: Icons.edit_rounded,
                              color: c.textPrimary,
                              onTap: () => _openEdit(context, t),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _GlassAction(
                              label: 'Eliminar',
                              icon: Icons.delete_outline_rounded,
                              color: AppColors.negative,
                              onTap: () => _deleteWithUndo(context, ref, t),
                            ),
                          ),
                        ],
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

  void _openEdit(BuildContext context, Transaction t) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTransactionSheet(existing: t),
    );
  }

  void _deleteWithUndo(BuildContext context, WidgetRef ref, Transaction t) {
    Haptics.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(transactionsProvider.notifier);
    final c = context.colors;

    notifier.delete(t);
    Navigator.of(context).pop();

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '"${t.merchant}" eliminada',
          style: AppTypography.labelM.copyWith(color: c.textPrimary),
        ),
        action: SnackBarAction(
          label: 'Deshacer',
          textColor: AppColors.accent,
          onPressed: () => notifier.add(t),
        ),
        backgroundColor: c.card,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final txDay = DateTime(date.year, date.month, date.day);
    if (txDay == today) return 'Hoy';
    if (txDay == today.subtract(const Duration(days: 1))) return 'Ayer';
    return DateFormat('d MMM yyyy', 'es').format(date);
  }
}

/// Glass pill action of the receipt (Editar / Eliminar).
class _GlassAction extends StatelessWidget {
  const _GlassAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return VxPressable(
      onTap: () {
        Haptics.lightImpact();
        onTap();
      },
      scale: 0.96,
      semanticLabel: label,
      child: VxGlass(
        role: VxGlassRole.control,
        radius: AppRadii.pill,
        shadow: false,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Text(
                label,
                style: AppTypography.labelL.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Receipt photo (thumbnail + visor a pantalla completa) ─────────────────────

class _ReceiptPhoto extends StatelessWidget {
  const _ReceiptPhoto({required this.fileName});
  final String fileName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final path = ReceiptImageStore.resolve(fileName);
    if (path == null) {
      return Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: c.glass,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: c.glassBorder, width: 0.5),
        ),
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 22,
          color: c.textTertiary,
        ),
      );
    }
    return GestureDetector(
      onTap: () {
        Haptics.lightImpact();
        Navigator.of(context).push(
          PageRouteBuilder(
            opaque: false,
            barrierColor: Colors.black.withValues(alpha: 0.92),
            pageBuilder: (_, anim, secondaryAnim) => FadeTransition(
              opacity: anim,
              child: _FullScreenPhoto(path: path),
            ),
          ),
        );
      },
      child: Hero(
        tag: 'receipt_$fileName',
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: c.glassBorder, width: 0.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(
            File(path),
            fit: BoxFit.cover,
            cacheWidth: 264,
            errorBuilder: (_, e, st) => Icon(
              Icons.broken_image_outlined,
              size: 22,
              color: c.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

class _FullScreenPhoto extends StatelessWidget {
  const _FullScreenPhoto({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.file(File(path), fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 16,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: context.colors.ink(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
