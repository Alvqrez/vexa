import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../domain/models/financial_tip.dart';
import 'tip_detail_page.dart';
import '../../../../shared/design_system/vx_components.dart';

/// Educación financiera: the tip of the day on top, then one swipeable row
/// of glass cards per topic.
class EducationPage extends StatelessWidget {
  const EducationPage({super.key});

  static void _open(BuildContext context, FinancialTip tip) {
    Haptics.lightImpact();
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TipDetailPage(tip: tip)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final daily = FinancialTips.daily;
    final topics = [
      for (final cat in TipCategory.values)
        (cat, FinancialTips.all.where((t) => t.category == cat).toList()),
    ].where((e) => e.$2.isNotEmpty).toList();

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const VxPageHeader(title: 'Educación'),
                Expanded(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      120,
                    ),
                    children: [
                      _FeaturedTipCard(
                        tip: daily,
                        onTap: () => _open(context, daily),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${FinancialTips.all.length} consejos en ${topics.length} temas',
                        textAlign: TextAlign.center,
                        style: AppTypography.labelS.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      for (final (cat, tips) in topics) ...[
                        const SizedBox(height: AppSpacing.xl),
                        VxCarousel(
                          title: cat.label,
                          height: 176,
                          itemCount: tips.length,
                          itemBuilder: (context, i) => _TipCard(
                            tip: tips[i],
                            onTap: () => _open(context, tips[i]),
                          ),
                        ),
                      ],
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

// ── Featured tip ──────────────────────────────────────────────────────────────

class _FeaturedTipCard extends StatelessWidget {
  const _FeaturedTipCard({required this.tip, required this.onTap});
  final FinancialTip tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = tip.category.color;
    return VxSurface(
      elevated: true,
      padding: const EdgeInsets.all(AppSpacing.xl),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(tip.category.icon, color: color, size: 44),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'CONSEJO DEL DÍA · ${tip.category.label.toUpperCase()}',
                  style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            tip.title,
            style: AppTypography.headingM.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            tip.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyM.copyWith(
              color: c.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Leer completo',
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tip card ──────────────────────────────────────────────────────────────────

class _TipCard extends StatelessWidget {
  const _TipCard({required this.tip, required this.onTap});
  final FinancialTip tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VxGlyph(tip.category.icon, color: tip.category.color, size: 36),
          const SizedBox(height: AppSpacing.md),
          Text(
            tip.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              tip.content,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelM.copyWith(
                color: c.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
