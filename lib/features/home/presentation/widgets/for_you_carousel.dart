import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_curves.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../education/domain/models/financial_tip.dart';
import '../../../education/presentation/pages/tip_detail_page.dart';
import '../../domain/home_insights.dart';
import '../../domain/models/transaction.dart';
import '../providers/home_provider.dart';

/// The insights that apply this month, from [buildHomeInsights].
final homeInsightsProvider = Provider<List<HomeInsight>>((ref) {
  final prediction = ref.watch(predictionProvider);
  final topCat = ref.watch(topCategoryProvider);
  final breakdown = ref.watch(categoryBreakdownProvider);
  final txns = ref.watch(transactionsProvider);
  return buildHomeInsights(
    income: ref.watch(monthlyIncomeProvider),
    expenses: ref.watch(monthlyExpensesProvider),
    savedToAccount: ref.watch(monthlySavingsProvider),
    dailyAvgExpense: prediction.dailyAvgExpense,
    onTrack: prediction.isOnTrack,
    predictedBalance: prediction.predictedBalance,
    topCategoryName: topCat?.name,
    topCategoryAmount: topCat == null ? 0 : (breakdown[topCat.id] ?? 0),
    movements: txns
        .where((t) => t.type == TransactionType.expense)
        .map(
          (t) =>
              InsightMovement(date: t.date, amount: t.amount, isIncome: false),
        ),
    now: DateTime.now(),
    max: 4,
  );
});

/// One card of the carousel, already worded.
class _Card {
  const _Card({
    required this.icon,
    required this.color,
    required this.eyebrow,
    required this.title,
    required this.action,
    required this.onTap,
    this.body,
  });

  final IconData icon;
  final Color color;
  final String eyebrow;
  final String title;
  final String? body;
  final String action;
  final void Function(BuildContext context, WidgetRef ref) onTap;
}

/// "Para ti": this month's insights and the tip of the day in one swipeable
/// row of glass cards. The next card peeks in from the right; dots and a
/// counter say where you are. Insights open the Coach, the tip opens its page.
class ForYouCarousel extends ConsumerStatefulWidget {
  const ForYouCarousel({super.key});

  @override
  ConsumerState<ForYouCarousel> createState() => _ForYouCarouselState();
}

class _ForYouCarouselState extends ConsumerState<ForYouCarousel> {
  final _controller = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static void _openCoach(BuildContext context, WidgetRef ref) =>
      ref.read(selectedNavIndexProvider.notifier).state = AppTab.coach;

  List<_Card> _cards(List<HomeInsight> insights, String sym, bool hide) {
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));
    final cards = <_Card>[
      for (final i in insights)
        switch (i.kind) {
          HomeInsightKind.savingsGood => _Card(
            icon: Icons.savings_rounded,
            color: AppColors.positive,
            eyebrow: 'Ahorro',
            title: 'Ahorras el ${i.percent}% de tus ingresos este mes.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
          HomeInsightKind.savingsStarted => _Card(
            icon: Icons.savings_rounded,
            color: AppColors.petroleum,
            eyebrow: 'Ahorro',
            title: 'Llevas ${money(i.amount)} ahorrados este mes.',
            body: 'Cada transferencia a tu cuenta de ahorro suma.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
          HomeInsightKind.overspending => _Card(
            icon: Icons.warning_amber_rounded,
            color: AppColors.warning,
            eyebrow: 'Atención',
            title: 'Tus gastos superan tus ingresos este mes.',
            action: 'Revisar',
            onTap: _openCoach,
          ),
          HomeInsightKind.topCategory => _Card(
            icon: Icons.donut_small_rounded,
            color: AppColors.accent,
            eyebrow: 'Mayor gasto',
            title: '${money(i.amount)} en ${i.label!.toLowerCase()}.',
            body: 'Es la categoría donde más gastas este mes.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
          HomeInsightKind.dailyAverage => _Card(
            icon: Icons.today_rounded,
            color: AppColors.petroleum,
            eyebrow: 'Por día',
            title: 'Gastas en promedio ${money(i.amount)} al día.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
          HomeInsightKind.weekDown => _Card(
            icon: Icons.trending_down_rounded,
            color: AppColors.positive,
            eyebrow: 'Esta semana',
            title: 'Gastaste ${i.percent}% menos que la semana pasada.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
          HomeInsightKind.weekUp => _Card(
            icon: Icons.trending_up_rounded,
            color: AppColors.negative,
            eyebrow: 'Esta semana',
            title: 'Gastaste ${i.percent}% más que la semana pasada.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
          HomeInsightKind.projection => _Card(
            icon: Icons.flag_rounded,
            color: AppColors.accent,
            eyebrow: 'Proyección',
            title: 'Cerrarías el mes con ${money(i.amount)} disponibles.',
            body: 'Estimado con tu ritmo de gasto actual.',
            action: 'Ver proyección',
            onTap: _openCoach,
          ),
          HomeInsightKind.income => _Card(
            icon: Icons.account_balance_wallet_rounded,
            color: AppColors.petroleum,
            eyebrow: 'Ingresos',
            title: '${money(i.amount)} ingresados este mes.',
            action: 'Ver en Coach',
            onTap: _openCoach,
          ),
        },
    ];
    final tip = FinancialTips.daily;
    cards.add(
      _Card(
        icon: tip.category.icon,
        color: tip.category.color,
        eyebrow: 'Consejo del día · ${tip.category.label}',
        title: tip.title,
        body: tip.content,
        action: 'Leer consejo',
        onTap: (context, _) => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => TipDetailPage(tip: tip))),
      ),
    );
    return cards;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final cards = _cards(ref.watch(homeInsightsProvider), sym, hide);
    final page = _page.clamp(0, cards.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Para ti',
                style: AppTypography.headingM.copyWith(color: c.textPrimary),
              ),
            ),
            Text(
              '${page + 1} de ${cards.length}',
              style: AppTypography.labelM.copyWith(color: c.textTertiary),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 168,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            clipBehavior: Clip.none,
            itemCount: cards.length,
            onPageChanged: (i) {
              Haptics.selectionClick();
              setState(() => _page = i);
            },
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: _ForYouCard(card: cards[i]),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < cards.length; i++)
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
    );
  }
}

class _ForYouCard extends ConsumerWidget {
  const _ForYouCard({required this.card});

  final _Card card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: () => card.onTap(context, ref),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(card.icon, color: card.color, size: 30),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  card.eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelM.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            card.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headingS.copyWith(
              color: c.textPrimary,
              height: 1.3,
            ),
          ),
          if (card.body != null) ...[
            const SizedBox(height: 4),
            Text(
              card.body!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyS.copyWith(color: c.textTertiary),
            ),
          ],
          const Spacer(),
          Row(
            children: [
              Text(
                card.action,
                style: AppTypography.labelM.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 15,
                color: AppColors.accent,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
