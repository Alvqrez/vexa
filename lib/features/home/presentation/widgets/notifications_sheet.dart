import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../budget/presentation/providers/budget_provider.dart';
import '../../../calendar/presentation/pages/financial_calendar_page.dart';
import '../../domain/home_overview.dart';
import '../../domain/notices.dart';
import '../providers/home_provider.dart';
import 'home_hero.dart';

/// All notices that apply right now, dismissed or not.
final noticesProvider = Provider.autoDispose<List<Notice>>((ref) {
  final now = DateTime.now();
  final prediction = ref.watch(predictionProvider);
  final txns = ref.watch(transactionsProvider);
  return buildNotices(
    now: now,
    hasMovementsThisMonth: txns.any(
      (t) => t.date.month == now.month && t.date.year == now.year,
    ),
    onTrack: prediction.isOnTrack,
    predictedSavings: prediction.predictedSavings,
    budgets: ref
        .watch(budgetWithSpentProvider)
        .map(
          (b) => BudgetSnapshot(
            id: b.item.id,
            name: b.item.name,
            spent: b.spent,
            limit: b.item.limit,
          ),
        ),
    upcoming: ref.watch(upcomingItemsProvider),
  );
});

/// Ids the user swiped away or cleared (kept in LocalPrefs).
class DismissedNoticesNotifier extends StateNotifier<Set<String>> {
  DismissedNoticesNotifier() : super(const {}) {
    _load();
  }

  static const _key = 'notif_dismissed_ids';

  /// Oldest ids are dropped past this many; notice ids carry their day or
  /// month, so old ones never come back anyway.
  static const _cap = 200;

  Future<void> _load() async {
    final raw = await LocalPrefsService.getString(_key);
    if (raw == null) return;
    try {
      final list = (jsonDecode(raw) as List).cast<String>();
      state = {...state, ...list};
    } catch (_) {}
  }

  Future<void> dismiss(Iterable<String> ids) async {
    final list = [...state, ...ids.where((id) => !state.contains(id))];
    final kept = list.length > _cap ? list.sublist(list.length - _cap) : list;
    state = kept.toSet();
    await LocalPrefsService.setString(_key, jsonEncode(kept));
  }
}

final dismissedNoticesProvider =
    StateNotifierProvider<DismissedNoticesNotifier, Set<String>>(
      (ref) => DismissedNoticesNotifier(),
    );

/// Notices still showing in the bell.
final activeNoticesProvider = Provider.autoDispose<List<Notice>>((ref) {
  final dismissed = ref.watch(dismissedNoticesProvider);
  return ref
      .watch(noticesProvider)
      .where((n) => !dismissed.contains(n.id))
      .toList();
});

Future<void> showNotificationsSheet(BuildContext context) {
  Haptics.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const NotificationsSheet(),
  );
}

/// The bell's sheet: notices grouped in "Hoy" and "Esta semana". Swipe a row
/// left to dismiss it; "Limpiar" dismisses all. Tapping a row opens where
/// it can be acted on.
class NotificationsSheet extends ConsumerWidget {
  const NotificationsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final notices = ref.watch(activeNoticesProvider);
    final today = notices.where((n) => n.group == NoticeGroup.today).toList();
    final week = notices.where((n) => n.group == NoticeGroup.week).toList();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: VxSheetSurface(
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const DragHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    4,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Notificaciones',
                          style: AppTypography.headingL.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      if (notices.isNotEmpty)
                        TextButton(
                          onPressed: () {
                            Haptics.mediumImpact();
                            ref
                                .read(dismissedNoticesProvider.notifier)
                                .dismiss(notices.map((n) => n.id));
                          },
                          child: Text(
                            'Limpiar',
                            style: AppTypography.labelL.copyWith(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (notices.isEmpty)
                  const _EmptyNotices()
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      children: [
                        if (today.isNotEmpty) ...[
                          const _GroupLabel('Hoy'),
                          for (final n in today) _NoticeRow(notice: n),
                        ],
                        if (week.isNotEmpty) ...[
                          const _GroupLabel('Esta semana'),
                          for (final n in week) _NoticeRow(notice: n),
                        ],
                      ],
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

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.screenPadding,
      AppSpacing.md,
      AppSpacing.screenPadding,
      AppSpacing.xs,
    ),
    child: Text(
      text,
      style: AppTypography.labelM.copyWith(
        color: context.colors.textTertiary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _EmptyNotices extends StatelessWidget {
  const _EmptyNotices();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.xxl,
        AppSpacing.screenPadding,
        AppSpacing.huge,
      ),
      child: Center(
        child: Column(
          children: [
            VxGlyph(
              Icons.notifications_none_rounded,
              color: c.textSecondary,
              size: 52,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Todo al día',
              style: AppTypography.headingM.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Aquí verás avisos de tus presupuestos, pagos próximos y la predicción del mes.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyM.copyWith(color: c.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeRow extends ConsumerWidget {
  const _NoticeRow({required this.notice});

  final Notice notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));
    final n = notice;

    final (
      IconData icon,
      Color color,
      String title,
      String body,
    ) = switch (n.kind) {
      NoticeKind.onTrack => (
        Icons.auto_graph_rounded,
        AppColors.positive,
        'Vas bien este mes',
        n.amount == null
            ? 'Tus ingresos cubren tu ritmo de gasto.'
            : 'Ahorro estimado al cierre: ${money(n.amount!)}.',
      ),
      NoticeKind.offTrack => (
        Icons.auto_graph_rounded,
        AppColors.negative,
        'Atención con el ritmo',
        'A este paso, tus gastos superarán tus ingresos.',
      ),
      NoticeKind.budgetWarning => (
        Icons.donut_large_rounded,
        AppColors.warning,
        '${n.title} al ${n.percent}%',
        'Llevas ${money(n.amount!)} de este presupuesto.',
      ),
      NoticeKind.budgetReached => (
        Icons.donut_large_rounded,
        AppColors.warning,
        '${n.title}: límite alcanzado',
        'Llevas ${money(n.amount!)}, justo el límite.',
      ),
      NoticeKind.budgetOver => (
        Icons.error_outline_rounded,
        AppColors.negative,
        '${n.title}: te pasaste',
        'Llevas ${money(n.amount!)} en este presupuesto.',
      ),
      NoticeKind.upcomingPayment => (
        Icons.event_rounded,
        AppColors.accent,
        n.title,
        '${relativeDayLabel(n.date!, DateTime.now())} · ${money(n.amount!)}',
      ),
      NoticeKind.upcomingIncome => (
        Icons.event_available_rounded,
        AppColors.positive,
        n.title,
        '${relativeDayLabel(n.date!, DateTime.now())} · +${money(n.amount!)}',
      ),
    };

    return Dismissible(
      key: ValueKey(n.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        Haptics.selectionClick();
        ref.read(dismissedNoticesProvider.notifier).dismiss([n.id]);
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xxl),
        color: AppColors.negative.withValues(alpha: 0.18),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Descartar',
              style: AppTypography.labelM.copyWith(
                color: AppColors.negative,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.close_rounded,
              size: 18,
              color: AppColors.negative,
            ),
          ],
        ),
      ),
      child: InkWell(
        onTap: () => _open(context, ref),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenPadding,
            vertical: 10,
          ),
          child: Row(
            children: [
              VxGlyph(icon, color: color, size: 40),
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
                        color: c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyS.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.ink(0.3)),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref) {
    Haptics.selectionClick();
    final navigator = Navigator.of(context);
    navigator.pop();
    switch (notice.kind) {
      case NoticeKind.onTrack:
      case NoticeKind.offTrack:
        ref.read(selectedNavIndexProvider.notifier).state = AppTab.coach;
      case NoticeKind.budgetWarning:
      case NoticeKind.budgetReached:
      case NoticeKind.budgetOver:
        ref.read(planSectionProvider.notifier).state = PlanSection.budget;
        ref.read(selectedNavIndexProvider.notifier).state = AppTab.plan;
      case NoticeKind.upcomingPayment:
      case NoticeKind.upcomingIncome:
        navigator.push(
          MaterialPageRoute(builder: (_) => const FinancialCalendarPage()),
        );
    }
  }
}
