import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../domain/models/financial_goal.dart';
import '../providers/goals_provider.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../core/money/cash_money.dart';
import 'goal_detail_page.dart';

class GoalsPage extends ConsumerWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (active, completed, totalSaved) = ref.watch(
      goalsProgressSummaryProvider,
    );
    final goals = ref.watch(goalsProvider);

    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final open = goals.where((g) => !g.isCompleted).toList();
    final done = goals.where((g) => g.isCompleted).toList();

    Widget grid(List<Widget> tiles) => LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - AppSpacing.md) / 2;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );

    return Stack(
      children: [
        _GoalsBg(),
        SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: AppSpacing.lg),

                    // ── Summary ──────────────────────────────────────────
                    VxSurface(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ahorrado en metas',
                                  style: AppTypography.labelM.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: VxOdometer(
                                    totalSaved,
                                    symbol: sym,
                                    style: AppTypography.displayL.copyWith(
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '$active ${active == 1 ? 'activa' : 'activas'} · '
                                  '$completed ${completed == 1 ? 'completada' : 'completadas'}',
                                  style: AppTypography.bodyS.copyWith(
                                    color: c.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          VxPressable(
                            onTap: () => _showAddGoalSheet(context, ref),
                            semanticLabel: 'Nueva meta',
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.isDark
                                    ? Colors.white
                                    : AppColors.lightTextPrimary,
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                color: context.isDark
                                    ? Colors.black
                                    : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),

                    if (goals.isEmpty)
                      _EmptyGoals(onAdd: () => _showAddGoalSheet(context, ref))
                    else ...[
                      VxSectionHeader(
                        title: 'En progreso',
                        subtitle: open.isEmpty
                            ? 'Todas tus metas están completas'
                            : 'Toca una meta para ver su detalle',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      grid([
                        for (final g in open) _GoalCard(goal: g),
                        _AddGoalTile(
                          onTap: () => _showAddGoalSheet(context, ref),
                        ),
                      ]),
                      if (done.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxl),
                        const VxSectionHeader(title: 'Completadas'),
                        const SizedBox(height: AppSpacing.md),
                        grid([for (final g in done) _GoalCard(goal: g)]),
                      ],
                      const SizedBox(height: AppSpacing.xxl),
                      const _TipBanner(),
                      const SizedBox(height: AppSpacing.md),
                      const _TipBanner(
                        text:
                            '¿Cómo administrar tus metas? Preferiblemente, utiliza bolsos, carteras, cajas o algún otro recipiente donde puedas poner dinero y déjalos en un lugar donde sepas que ese dinero no lo puedes tomar — es un ahorro destinado a una meta.',
                      ),
                    ],

                    const NavBarClearance(extra: AppSpacing.xxxl),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showAddGoalSheet(BuildContext context, WidgetRef ref) {
    showVxSheet(
      context,
      (_) => _AddGoalSheet(
        onAdd: (goal) async {
          await ref.read(goalsProvider.notifier).add(goal);
        },
      ),
    );
  }
}

// ── Goal card ─────────────────────────────────────────────────────────────────

/// A goal as a grid tile: a large progress ring (Apple Fitness style) with
/// the percentage, the name, saved of target and the deadline. Tap opens the
/// detail; the pencil (or a long press) edits it.
class _GoalCard extends ConsumerWidget {
  const _GoalCard({required this.goal});
  final FinancialGoal goal;

  void _edit(BuildContext context, WidgetRef ref) {
    Haptics.selectionClick();
    showVxSheet(
      context,
      (_) => _EditGoalSheet(
        goal: goal,
        onSave: (updated) => ref.read(goalsProvider.notifier).update(updated),
        onDelete: () => ref.read(goalsProvider.notifier).remove(goal.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = goal;
    final c = context.colors;
    final sym = ref.watch(currencySymbolProvider);
    final color = g.isCompleted ? AppColors.positive : g.color;
    String money(double v) =>
        pmask(formatAmount(v, symbol: sym, compact: true));

    return GestureDetector(
      onLongPress: () => _edit(context, ref),
      child: VxSurface(
        onTap: () {
          Haptics.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => GoalDetailPage(goalId: g.id)),
          );
        },
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VxRing(
                  fraction: g.progress,
                  size: 76,
                  stroke: 9,
                  color: color,
                  child: g.isCompleted
                      ? Icon(Icons.check_rounded, size: 28, color: color)
                      : Text(
                          g.progressLabel,
                          style: AppTypography.labelL.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                const Spacer(),
                Semantics(
                  button: true,
                  label: 'Editar meta',
                  child: GestureDetector(
                    onTap: () => _edit(context, ref),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.edit_rounded,
                        size: 16,
                        color: c.ink(0.4),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Icon(g.icon, size: 15, color: g.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    g.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelL.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${money(g.current)} de ${money(g.target)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyS.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              g.isCompleted ? '¡Meta completada!' : g.deadlineLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelS.copyWith(
                color: g.isCompleted ? AppColors.positive : c.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddGoalTile extends StatelessWidget {
  const _AddGoalTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.ink(0.18), width: 1.5),
            ),
            child: Icon(Icons.add_rounded, size: 30, color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Nueva meta',
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Viaje, fondo, compra…',
            style: AppTypography.bodyS.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            ' ',
            style: AppTypography.labelS.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Add goal sheet ────────────────────────────────────────────────────────────

class _AddGoalSheet extends ConsumerStatefulWidget {
  const _AddGoalSheet({required this.onAdd});
  final Future<void> Function(FinancialGoal) onAdd;

  @override
  ConsumerState<_AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends ConsumerState<_AddGoalSheet> {
  final _titleCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  int _selectedIcon = 0;
  Color _color = _colors.first;

  static const _icons = [
    Icons.savings_outlined,
    Icons.flight_outlined,
    Icons.laptop_outlined,
    Icons.home_outlined,
    Icons.directions_car_outlined,
    Icons.school_outlined,
    Icons.favorite_outline,
    Icons.emoji_events_outlined,
  ];

  static final _colors = [
    AppColors.petroleum,
    AppColors.catShopping,
    AppColors.catTransport,
    AppColors.emerald,
    AppColors.catFood,
    AppColors.catEntertainment,
    AppColors.catHealth,
    AppColors.negative,
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final targetText = _targetCtrl.text.trim();
    if (title.isEmpty) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: 'Falta el nombre',
        message: 'Escribe un nombre para la meta.',
      );
      return;
    }
    if (targetText.isEmpty) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: 'Falta el monto',
        message: 'Escribe el monto objetivo de la meta.',
      );
      return;
    }
    final target = double.tryParse(targetText);
    if (target == null || target <= 0) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: 'Monto inválido',
        message: 'El monto objetivo debe ser mayor a cero.',
      );
      return;
    }

    final goal = FinancialGoal(
      id: generateId(),
      title: title,
      icon: _icons[_selectedIcon],
      color: _color,
      current: 0,
      target: target,
      deadline: DateTime.now().add(const Duration(days: 90)),
      note: normalizeGoalNote(_noteCtrl.text),
    );

    Haptics.mediumImpact();
    await widget.onAdd(goal);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return VxFormSheet(
      title: 'Nueva meta',
      primaryLabel: 'Crear meta',
      onPrimary: _submit,
      children: [
        Center(child: VxGlyph(_icons[_selectedIcon], color: color, size: 64)),
        VxAmountInput(
          controller: _targetCtrl,
          currency: ref.watch(currencySymbolProvider),
          label: 'Monto objetivo',
          autofocus: true,
        ),
        VxFormSection(
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _titleCtrl,
              hint: 'Viaje, fondo, compra…',
            ),
          ],
        ),
        VxMoreOptions(
          summary: 'Nota, ícono y color',
          initiallyExpanded: _noteCtrl.text.isNotEmpty,
          children: [
            VxFormSection(
              children: [
                VxFormTextRow(
                  fieldKey: const Key('goal-note'),
                  label: 'Nota',
                  controller: _noteCtrl,
                  hint: 'Para qué es, cómo piensas lograrla…',
                  stacked: true,
                  maxLines: 4,
                  maxLength: kGoalNoteMaxLength,
                ),
              ],
            ),
            VxFormSection(
              title: 'Ícono',
              children: [
                VxIconChoices(
                  icons: _icons,
                  selected: _icons[_selectedIcon],
                  color: color,
                  onChanged: (ic) =>
                      setState(() => _selectedIcon = _icons.indexOf(ic)),
                ),
              ],
            ),
            VxFormSection(
              title: 'Color',
              children: [
                VxColorChoices(
                  colors: _colors,
                  selected: color,
                  onChanged: (col) => setState(() => _color = col),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyGoals extends StatelessWidget {
  const _EmptyGoals({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: AppSpacing.xxxl),
        VxGlyph(Icons.flag_outlined, color: AppColors.emerald, size: 64),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Sin metas aún',
          style: AppTypography.headingS.copyWith(
            color: context.colors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Crea tu primera meta de ahorro\ny empieza a trabajar hacia ella.',
          style: AppTypography.bodyS.copyWith(
            color: context.colors.textTertiary,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xl),
        GestureDetector(
          onTap: onAdd,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.emerald, AppColors.emeraldDim],
              ),
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
            ),
            child: Text(
              'Crear primera meta',
              style: AppTypography.labelM.copyWith(
                color: AppColors.textInverse,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Tip banner ────────────────────────────────────────────────────────────────

class _TipBanner extends StatelessWidget {
  const _TipBanner({
    this.text =
        'Destina el 20% de tus ingresos a tus metas de ahorro cada mes.',
  });
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.petroleumSurface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(
          color: AppColors.petroleum.withValues(alpha: 0.22),
          width: 0.5,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VxGlyph(
            Icons.lightbulb_outlined,
            color: AppColors.petroleum,
            size: 36,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Consejo',
                  style: AppTypography.labelL.copyWith(
                    color: AppColors.petroleumLight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: AppTypography.labelS.copyWith(
                    color: AppColors.petroleum,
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

// ── Edit goal sheet ───────────────────────────────────────────────────────────

class _EditGoalSheet extends ConsumerStatefulWidget {
  const _EditGoalSheet({
    required this.goal,
    required this.onSave,
    required this.onDelete,
  });
  final FinancialGoal goal;
  final void Function(FinancialGoal) onSave;
  final VoidCallback onDelete;

  @override
  ConsumerState<_EditGoalSheet> createState() => _EditGoalSheetState();
}

class _EditGoalSheetState extends ConsumerState<_EditGoalSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _currentCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _deadline;

  /// The goal's own icon and colour are kept even when they are not in the
  /// choices below (before, saving replaced them with the first choice).
  late IconData _icon;
  late Color _color;

  static const _icons = [
    Icons.savings_outlined,
    Icons.flight_outlined,
    Icons.laptop_outlined,
    Icons.home_outlined,
    Icons.directions_car_outlined,
    Icons.school_outlined,
    Icons.favorite_outline,
    Icons.emoji_events_outlined,
  ];
  static final _colors = [
    AppColors.petroleum,
    AppColors.catShopping,
    AppColors.catTransport,
    AppColors.emerald,
    AppColors.catFood,
    AppColors.catEntertainment,
    AppColors.catHealth,
    AppColors.negative,
  ];

  static const _monthNames = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    _titleCtrl = TextEditingController(text: g.title);
    // Cents are shown when present, so saving never rounds them away.
    _targetCtrl = TextEditingController(text: _plainAmount(g.target));
    _currentCtrl = TextEditingController(text: _plainAmount(g.current));
    _noteCtrl = TextEditingController(text: g.note ?? '');
    _deadline = g.deadline;
    _icon = g.icon;
    _color = g.color;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetCtrl.dispose();
    _currentCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    Haptics.selectionClick();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline.isAfter(DateTime.now())
          ? _deadline
          : DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now(),
      lastDate: DateTime(DateTime.now().year + 10),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.dark(
            primary: AppColors.emerald,
            onPrimary: Colors.white,
            surface: ctx.colors.card,
            onSurface: ctx.colors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _deadline = picked);
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final target = double.tryParse(_targetCtrl.text.trim());
    final current = double.tryParse(_currentCtrl.text.trim());
    if (title.isEmpty) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: 'Falta el nombre',
        message: 'Escribe un nombre para la meta.',
      );
      return;
    }
    if (target == null || target <= 0) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: 'Monto inválido',
        message: 'El monto objetivo debe ser mayor a cero.',
      );
      return;
    }
    final safeCurrent = (current ?? widget.goal.current).clamp(0.0, target);
    final note = normalizeGoalNote(_noteCtrl.text);
    final updated = widget.goal.copyWith(
      title: title,
      icon: _icon,
      color: _color,
      note: note,
      clearNote: note == null,
      target: target,
      current: safeCurrent,
      deadline: _deadline,
      completed: safeCurrent >= target,
    );
    Haptics.mediumImpact();
    widget.onSave(updated);
    Navigator.of(context).pop();
  }

  String get _deadlineLabel {
    final d = _deadline;
    return '${d.day} ${_monthNames[d.month - 1]} ${d.year}';
  }

  Future<void> _confirmDelete() async {
    final ok = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: '¿Eliminar meta?',
      message:
          'Se eliminará "${widget.goal.title}" y su progreso registrado. '
          'Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar',
    );
    if (!ok || !mounted) return;
    Navigator.of(context).pop(); // cerrar sheet
    widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    final icons = [
      if (!_icons.any((i) => i.codePoint == _icon.codePoint)) _icon,
      ..._icons,
    ];
    final colors = [
      if (!_colors.any((x) => x.toARGB32() == _color.toARGB32())) _color,
      ..._colors,
    ];
    return VxFormSheet(
      title: 'Editar meta',
      primaryLabel: 'Guardar cambios',
      onPrimary: _submit,
      footer: TextButton.icon(
        onPressed: _confirmDelete,
        icon: const Icon(
          Icons.delete_outline_rounded,
          size: 18,
          color: AppColors.negative,
        ),
        label: Text(
          'Eliminar meta',
          style: AppTypography.labelL.copyWith(
            color: AppColors.negative,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      children: [
        Center(child: VxGlyph(_icon, color: color, size: 64)),
        VxAmountInput(
          controller: _targetCtrl,
          currency: ref.watch(currencySymbolProvider),
          label: 'Monto objetivo',
        ),
        VxFormSection(
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _titleCtrl,
              hint: 'Nombre de la meta',
            ),
            VxFormTextRow(
              label: 'Ahorrado hasta hoy',
              controller: _currentCtrl,
              hint: '0',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            VxSettingsRow(
              icon: Icons.calendar_today_rounded,
              color: AppColors.accent,
              label: 'Fecha límite',
              value: _deadlineLabel,
              onTap: _pickDeadline,
            ),
          ],
        ),
        VxMoreOptions(
          summary: 'Nota, ícono y color',
          initiallyExpanded: _noteCtrl.text.isNotEmpty,
          children: [
            VxFormSection(
              children: [
                VxFormTextRow(
                  fieldKey: const Key('goal-note'),
                  label: 'Nota',
                  controller: _noteCtrl,
                  hint: 'Para qué es, cómo piensas lograrla…',
                  stacked: true,
                  maxLines: 4,
                  maxLength: kGoalNoteMaxLength,
                ),
              ],
            ),
            VxFormSection(
              title: 'Ícono',
              children: [
                VxIconChoices(
                  icons: icons,
                  selected: _icon,
                  color: color,
                  onChanged: (ic) => setState(() => _icon = ic),
                ),
              ],
            ),
            VxFormSection(
              title: 'Color',
              children: [
                VxColorChoices(
                  colors: colors,
                  selected: color,
                  onChanged: (col) => setState(() => _color = col),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// An amount as plain editable text: no decimals when whole, else cents.
String _plainAmount(double v) {
  final r = roundCash(v);
  return r == r.truncateToDouble()
      ? r.toStringAsFixed(0)
      : r.toStringAsFixed(2);
}

// ── Background ────────────────────────────────────────────────────────────────

class _GoalsBg extends StatelessWidget {
  const _GoalsBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}
