import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/shared/design_system/vx_motion.dart';
import 'package:vexa_finance/shared/design_system/vx_forms.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/widgets/confetti_overlay.dart';
import '../../domain/models/financial_goal.dart';
import '../providers/goals_provider.dart';
import '../providers/goal_contributions_provider.dart';
import '../../domain/goal_plan.dart';
import '../../../../core/money/cash_money.dart';

class GoalDetailPage extends ConsumerStatefulWidget {
  const GoalDetailPage({super.key, required this.goalId});

  final String goalId;

  @override
  ConsumerState<GoalDetailPage> createState() => _GoalDetailPageState();
}

class _GoalDetailPageState extends ConsumerState<GoalDetailPage> {
  Future<void> _confirmDelete(FinancialGoal goal) async {
    final ok = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: '¿Eliminar meta?',
      message:
          'Se eliminará "${goal.title}" y su progreso registrado. '
          'Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar',
    );
    if (!ok || !mounted) return;
    Navigator.of(context).pop(); // salir del detalle
    await ref.read(goalsProvider.notifier).remove(goal.id);
  }

  void _showAddProgress(FinancialGoal goal) {
    showVxSheet(
      context,
      (_) => _AddProgressSheet(
        goal: goal,
        onAdd: (amount) async {
          await ref.read(goalsProvider.notifier).addProgress(goal.id, amount);
          final newProgress =
              cashRatio(addCash(goal.current, amount), goal.target) ?? 0;
          if (newProgress >= 1.0 && !goal.completed) {
            Haptics.heavyImpact();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ConfettiOverlay.show(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '¡Meta cumplida! 🎉',
                    style: AppTypography.labelM.copyWith(
                      color: context.colors.textPrimary,
                    ),
                  ),
                  backgroundColor: context.colors.card,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  ),
                ),
              );
            });
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goals = ref.watch(goalsProvider);
    final goal = goals.where((g) => g.id == widget.goalId).firstOrNull;
    if (goal == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final log = ref.watch(goalContributionsProvider)[goal.id] ?? const [];
    final color = goal.isCompleted ? AppColors.positive : goal.color;
    final now = DateTime.now();
    final remaining = subtractCash(goal.target, goal.current);
    final perMonth = monthlySavingNeeded(
      current: goal.current,
      target: goal.target,
      deadline: goal.deadline,
      now: now,
    );
    final monthsLeft = goalMonthsLeft(goal.deadline, now);
    final untracked = untrackedSavings(goal.current, log);
    String money(double v, {bool signed = false}) =>
        maskMoney(hide, formatAmount(v, symbol: sym, signed: signed));

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: Column(
              children: [
                VxPageHeader(
                  title: 'Meta',
                  trailing: VxCircleButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Eliminar meta',
                    color: AppColors.negative,
                    onTap: () => _confirmDelete(goal),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.md,
                      AppSpacing.screenPadding,
                      AppSpacing.xxxl,
                    ),
                    children: [
                      Center(
                        child: VxRing(
                          fraction: goal.progress,
                          size: 208,
                          stroke: 12,
                          color: color,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              VxGlyph(
                                goal.isCompleted
                                    ? Icons.check_rounded
                                    : goal.icon,
                                color: color,
                                size: 52,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                '${(goal.progress * 100).floor()}%',
                                style: AppTypography.hero.copyWith(
                                  fontSize: 38,
                                  color: c.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        goal.title,
                        textAlign: TextAlign.center,
                        style: AppTypography.headingM.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${money(goal.current)} de ${money(goal.target)}',
                        textAlign: TextAlign.center,
                        style: AppTypography.labelL.copyWith(
                          color: c.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (goal.isCompleted) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Center(
                          child: Text(
                            '¡Meta completada!',
                            style: AppTypography.labelL.copyWith(
                              color: AppColors.positive,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      if (!goal.isCompleted) ...[
                        VxSummaryCard(
                          eyebrow: perMonth == null
                              ? 'Falta por ahorrar'
                              : 'Ahorra al mes',
                          amount: Text(
                            money(perMonth ?? remaining),
                            style: AppTypography.hero.copyWith(
                              fontSize: 34,
                              height: 1.05,
                              color: c.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          caption: perMonth == null
                              ? 'El plazo (${goal.deadlineLabel}) ya pasó. Edítalo para recalcular el plan.'
                              : 'durante $monthsLeft ${monthsLeft == 1 ? 'mes' : 'meses'} para llegar a tiempo',
                          stats: [
                            VxSummaryStat('Falta', money(remaining)),
                            VxSummaryStat(
                              'Plazo',
                              goal.deadlineLabel,
                              color: goal.daysLeft < 0
                                  ? AppColors.negative
                                  : goal.daysLeft < 30
                                  ? AppColors.warning
                                  : null,
                            ),
                            VxSummaryStat(
                              goal.daysLeft >= 0 ? 'Días' : 'Días pasados',
                              '${goal.daysLeft.abs()}',
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        VxPressable(
                          onTap: () {
                            Haptics.lightImpact();
                            _showAddProgress(goal);
                          },
                          semanticLabel: 'Añadir aporte',
                          child: Container(
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: context.isDark
                                  ? Colors.white
                                  : AppColors.lightTextPrimary,
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 20,
                                  color: context.isDark
                                      ? Colors.black
                                      : Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Añadir aporte',
                                  style: AppTypography.labelL.copyWith(
                                    color: context.isDark
                                        ? Colors.black
                                        : Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                      if (goal.note != null &&
                          goal.note!.trim().isNotEmpty) ...[
                        VxGlass(
                          child: VxInfoRow(
                            label: 'Nota',
                            value: goal.note!,
                            multiline: true,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                      if (log.isEmpty)
                        VxSettingsSection(
                          title: 'Aportes',
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Text(
                                'Aún no hay aportes registrados. Desde ahora, cada aporte que añadas aparecerá aquí con su fecha.',
                                style: AppTypography.bodyM.copyWith(
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        VxSettingsSection(
                          title: 'Aportes',
                          trailingTitle: '${log.length}',
                          dividerIndent: kVxItemDividerIndent,
                          footer: untracked > 0
                              ? '${money(untracked)} ya estaban en la meta antes de que se guardara el historial.'
                              : null,
                          children: [
                            for (final e in log)
                              VxItemRow(
                                icon: e.amount >= 0
                                    ? Icons.savings_rounded
                                    : Icons.remove_rounded,
                                color: e.amount >= 0
                                    ? color
                                    : AppColors.negative,
                                title: e.amount >= 0 ? 'Aporte' : 'Retiro',
                                subtitle: DateFormat(
                                  "d 'de' MMMM yyyy · HH:mm",
                                  'es',
                                ).format(e.date),
                                amount: money(e.amount, signed: true),
                                amountColor: e.amount >= 0
                                    ? AppColors.positive
                                    : null,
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
}

// ── Add progress sheet ────────────────────────────────────────────────────────

class _AddProgressSheet extends ConsumerStatefulWidget {
  const _AddProgressSheet({required this.goal, required this.onAdd});

  final FinancialGoal goal;
  final Future<void> Function(double) onAdd;

  @override
  ConsumerState<_AddProgressSheet> createState() => _AddProgressSheetState();
}

class _AddProgressSheetState extends ConsumerState<_AddProgressSheet> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_ctrl.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      Haptics.heavyImpact();
      return;
    }
    Haptics.mediumImpact();
    setState(() => _busy = true);
    await widget.onAdd(roundCash(amount));
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final remaining = subtractCash(goal.target, goal.current);
    return VxFormSheet(
      title: 'Añadir aporte',
      subtitle: goal.title,
      primaryLabel: 'Guardar',
      onPrimary: _submit,
      busy: _busy,
      children: [
        Center(child: VxGlyph(goal.icon, color: goal.color, size: 56)),
        VxAmountInput(
          controller: _ctrl,
          currency: sym,
          label: 'Monto a agregar',
          autofocus: true,
          color: goal.color,
          caption: remaining > 0
              ? 'Faltan ${maskMoney(hide, formatAmount(remaining, symbol: sym))}'
              : 'Meta alcanzada',
          onSubmitted: (_) => _submit(),
        ),
      ],
    );
  }
}
