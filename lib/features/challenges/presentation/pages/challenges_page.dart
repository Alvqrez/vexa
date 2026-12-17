import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/utils/id_gen.dart';
import '../../domain/models/challenge.dart';
import '../providers/challenges_provider.dart';
import '../widgets/month_heatmap.dart';
import 'challenge_detail_page.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../../../core/providers/settings_provider.dart';

class ChallengesPage extends ConsumerWidget {
  const ChallengesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final active = ref.watch(activeChallengesProvider);
    final finished = ref.watch(finishedChallengesProvider);
    final all = ref.watch(challengesProvider);

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                VxPageHeader(
                  title: 'Retos',
                  trailing: VxCircleButton(
                    icon: Icons.add_rounded,
                    label: 'Nuevo reto',
                    onTap: () {
                      Haptics.lightImpact();
                      showCreateChallengeSheet(context, ref);
                    },
                  ),
                ),
                Expanded(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      AppSpacing.huge,
                    ),
                    children: [
                      if (all.isEmpty)
                        VxEmptyState(
                          icon: Icons.emoji_events_rounded,
                          title: 'Sin retos aún',
                          message:
                              'Los hábitos pequeños construyen finanzas grandes. Crea tu primer reto y mantén la racha.',
                          actionLabel: 'Crear primer reto',
                          onAction: () =>
                              showCreateChallengeSheet(context, ref),
                        )
                      else ...[
                        if (active.isNotEmpty) ...[
                          VxCarousel(
                            title: 'En curso',
                            height: 236,
                            itemCount: active.length,
                            itemBuilder: (context, i) =>
                                _ChallengeCard(challenge: active[i]),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                        ],
                        VxGlass(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tu constancia',
                                style: AppTypography.headingS.copyWith(
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              MonthHeatmap(
                                dayBuilder: (day) => _combinedDay(all, day),
                              ),
                            ],
                          ),
                        ),
                        if (finished.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xl),
                          VxSettingsSection(
                            title: 'Terminados',
                            trailingTitle: '${finished.length}',
                            dividerIndent: kVxItemDividerIndent,
                            children: [
                              for (final ch in finished)
                                VxItemRow(
                                  icon: ch.icon,
                                  color: ch.color,
                                  title: ch.name,
                                  subtitle:
                                      '${ch.frequency.shortLabel} · Reto terminado',
                                  amount:
                                      '${(ch.completionRate * 100).round()}%',
                                  caption: 'cumplido',
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ChallengeDetailPage(
                                        challengeId: ch.id,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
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

  /// Intensidad combinada de todos los retos para el heatmap global.
  HeatmapDay _combinedDay(List<Challenge> all, DateTime day) {
    final scheduled = all
        .where((c) => !c.isArchived && c.isScheduled(day))
        .toList();
    if (scheduled.isEmpty) {
      return const HeatmapDay(status: HeatmapDayStatus.unscheduled);
    }
    final done = scheduled.where((c) => c.isDoneOn(day)).length;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(day.year, day.month, day.day);

    if (done > 0) {
      return HeatmapDay(
        status: HeatmapDayStatus.done,
        intensity: done / scheduled.length,
      );
    }
    if (d.isBefore(today)) {
      return const HeatmapDay(status: HeatmapDayStatus.missed);
    }
    return const HeatmapDay(status: HeatmapDayStatus.pending);
  }
}

// ── Tarjeta de reto ───────────────────────────────────────────────────────────

/// Tall glass card of the "En curso" carousel.
class _ChallengeCard extends ConsumerWidget {
  const _ChallengeCard({required this.challenge});
  final Challenge challenge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ch = challenge;
    final now = DateTime.now();
    final doneToday = ch.frequency == ChallengeFrequency.weekly
        ? ch.isWeekDone(now)
        : ch.isDoneToday;
    final canMarkToday = !ch.isFinished && ch.isScheduled(now);
    final streakColor = ch.currentStreak > 0
        ? AppColors.warning
        : c.textTertiary;

    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: () {
        Haptics.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChallengeDetailPage(challengeId: ch.id),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(ch.icon, color: ch.color, size: 48),
              const Spacer(),
              if (canMarkToday)
                Semantics(
                  button: true,
                  label: doneToday ? 'Desmarcar hoy' : 'Marcar hoy',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Haptics.mediumImpact();
                      ref
                          .read(challengesProvider.notifier)
                          .toggleDay(ch.id, now);
                    },
                    child: AnimatedContainer(
                      duration: AppMotion.enabled
                          ? const Duration(milliseconds: 180)
                          : Duration.zero,
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: doneToday
                            ? ch.color
                            : ch.color.withValues(alpha: 0.12),
                        border: Border.all(
                          color: doneToday
                              ? ch.color
                              : ch.color.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 22,
                        color: doneToday ? Colors.white : ch.color,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            ch.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            canMarkToday
                ? (doneToday
                      ? '${ch.frequency.shortLabel} · Hecho hoy'
                      : '${ch.frequency.shortLabel} · Pendiente hoy')
                : ch.frequency.shortLabel,
            style: AppTypography.labelM.copyWith(color: c.textTertiary),
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 22,
                color: streakColor,
              ),
              const SizedBox(width: 4),
              Text(
                '${ch.currentStreak}',
                style: AppTypography.headingL.copyWith(
                  color: c.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'de racha',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${(ch.completionRate * 100).round()}% cumplido',
                  style: AppTypography.labelM.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          VxPaceBar(fraction: ch.timeProgress, color: ch.color, height: 5),
          const SizedBox(height: 6),
          Text(
            ch.isFinished ? 'Reto terminado' : '${ch.daysLeft} días restantes',
            style: AppTypography.labelS.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

// ── Crear reto ────────────────────────────────────────────────────────────────

void showCreateChallengeSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => _CreateChallengeSheet(
      onCreate: (ch) => ref.read(challengesProvider.notifier).add(ch),
    ),
  );
}

class _ChallengeTemplate {
  const _ChallengeTemplate(this.name, this.description, this.icon, this.color);
  final String name;
  final String description;
  final IconData icon;
  final Color color;
}

class _CreateChallengeSheet extends StatefulWidget {
  const _CreateChallengeSheet({required this.onCreate});
  final Future<void> Function(Challenge) onCreate;

  @override
  State<_CreateChallengeSheet> createState() => _CreateChallengeSheetState();
}

class _CreateChallengeSheetState extends State<_CreateChallengeSheet> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  ChallengeFrequency _frequency = ChallengeFrequency.daily;
  int _duration = 30;
  int _iconIdx = 0;
  late Color _color = _colors.first;

  static final _templates = [
    _ChallengeTemplate(
      'Ahorrar diariamente',
      'Guarda algo de dinero cada día, aunque sea poco.',
      Icons.savings_outlined,
      AppColors.emerald,
    ),
    _ChallengeTemplate(
      'Sin refresco',
      'Cero refrescos. Tu salud y tu cartera lo agradecen.',
      Icons.no_drinks_outlined,
      AppColors.catTransport,
    ),
    _ChallengeTemplate(
      'Sin comida rápida',
      'Evita la comida rápida y cocina en casa.',
      Icons.fastfood_outlined,
      AppColors.catFood,
    ),
    _ChallengeTemplate(
      'Registrar gastos',
      'Registra todos tus gastos del día en Vexa.',
      Icons.edit_note_rounded,
      AppColors.petroleum,
    ),
    _ChallengeTemplate(
      'Leer 10 minutos',
      'Lee al menos 10 minutos al día.',
      Icons.menu_book_outlined,
      AppColors.catShopping,
    ),
    _ChallengeTemplate(
      'Caminar',
      'Sal a caminar todos los días.',
      Icons.directions_walk_rounded,
      AppColors.catHealth,
    ),
    _ChallengeTemplate(
      'Tomar agua',
      'Toma suficiente agua durante el día.',
      Icons.water_drop_outlined,
      AppColors.catTransport,
    ),
  ];

  static const _icons = [
    Icons.savings_outlined,
    Icons.no_drinks_outlined,
    Icons.fastfood_outlined,
    Icons.edit_note_rounded,
    Icons.menu_book_outlined,
    Icons.directions_walk_rounded,
    Icons.water_drop_outlined,
    Icons.fitness_center_rounded,
    Icons.bedtime_outlined,
    Icons.emoji_events_outlined,
  ];
  static final _colors = [
    AppColors.emerald,
    AppColors.petroleum,
    AppColors.catFood,
    AppColors.catTransport,
    AppColors.catShopping,
    AppColors.catEntertainment,
    AppColors.catHealth,
    AppColors.warning,
  ];
  static const _durations = [7, 14, 21, 30, 60, 90];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _applyTemplate(_ChallengeTemplate t) {
    Haptics.selectionClick();
    setState(() {
      _nameCtrl.text = t.name;
      _descCtrl.text = t.description;
      final ic = _icons.indexOf(t.icon);
      if (ic >= 0) _iconIdx = ic;
      _color = t.color;
    });
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Haptics.heavyImpact();
      return;
    }
    final challenge = Challenge(
      id: generateId(),
      name: name,
      description: _descCtrl.text.trim(),
      icon: _icons[_iconIdx],
      color: _color,
      frequency: _frequency,
      durationDays: _duration,
      startDate: DateTime.now(),
    );
    Haptics.mediumImpact();
    await widget.onCreate(challenge);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickDuration() async {
    final d = await showVxOptions<int>(
      context,
      title: 'Duración',
      selected: _duration,
      options: [
        for (final d in _durations)
          VxOption(d, '$d días', icon: Icons.timelapse_rounded),
      ],
    );
    if (d != null && mounted) setState(() => _duration = d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = _color;
    return VxFormSheet(
      title: 'Nuevo reto',
      primaryLabel: 'Comenzar reto',
      onPrimary: _submit,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Text(
          'SUGERENCIAS',
          style: AppTypography.eyebrow.copyWith(color: c.textTertiary),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _templates.length,
            separatorBuilder: (_, i) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (_, i) {
              final t = _templates[i];
              return VxPressable(
                semanticLabel: t.name,
                onTap: () => _applyTemplate(t),
                child: VxGlass(
                  role: VxGlassRole.control,
                  radius: AppRadii.pill,
                  shadow: false,
                  padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VxGlyph(t.icon, color: t.color, size: 28, circle: true),
                      const SizedBox(width: 6),
                      Text(
                        t.name,
                        style: AppTypography.labelM.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        VxFormSection(
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _nameCtrl,
              hint: 'Nombre del reto',
              leading: VxGlyph(_icons[_iconIdx], color: color, size: 32),
            ),
          ],
        ),
        VxFormSection(
          title: 'Frecuencia',
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: VxSegmented<ChallengeFrequency>(
                segments: [
                  for (final f in ChallengeFrequency.values) (f, f.label),
                ],
                selected: _frequency,
                onChanged: (f) => setState(() => _frequency = f),
              ),
            ),
            VxSettingsRow(
              icon: Icons.timelapse_rounded,
              color: AppColors.warning,
              label: 'Duración',
              value: '$_duration días',
              onTap: _pickDuration,
            ),
          ],
        ),
        VxMoreOptions(
          summary: 'Descripción, ícono y color',
          children: [
            VxFormSection(
              children: [
                VxFormTextRow(
                  label: 'Descripción',
                  controller: _descCtrl,
                  hint: 'Opcional',
                  stacked: true,
                  maxLines: 3,
                ),
              ],
            ),
            VxFormSection(
              title: 'Ícono',
              children: [
                VxIconChoices(
                  icons: _icons,
                  selected: _icons[_iconIdx],
                  color: color,
                  onChanged: (ic) =>
                      setState(() => _iconIdx = _icons.indexOf(ic)),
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
