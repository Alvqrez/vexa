import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/shared/design_system/vx_forms.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/utils/due_label.dart';
import '../../domain/models/subscription.dart';
import '../../domain/subscription_summary.dart';
import '../providers/subscriptions_provider.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../home/domain/models/account.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../shared/widgets/numeric_keypad.dart';
import '../../../../shared/widgets/drag_handle.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;
  static const _sectionCount = 3;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..revealForward();
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, Widget child) {
    final start = i / _sectionCount * 0.5;
    final end = (start + 0.5).clamp(0.0, 1.0);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _stagger,
        curve: Interval(start, end, curve: AppCurves.gentle),
      ),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: _stagger,
                curve: Interval(start, end, curve: AppCurves.spring),
              ),
            ),
        child: child,
      ),
    );
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddSubscriptionSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: Column(
              children: [
                _reveal(
                  0,
                  VxPageHeader(
                    title: 'Suscripciones',
                    trailing: VxCircleButton(
                      icon: Icons.add_rounded,
                      label: 'Nueva suscripción',
                      onTap: () {
                        Haptics.selectionClick();
                        _showAddSheet(context);
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      AppSpacing.sm,
                      AppSpacing.screenPadding,
                      AppSpacing.xxxl,
                    ),
                    children: [
                      _reveal(1, const _SubsSummary()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(
                        2,
                        _SubsLists(onAdd: () => _showAddSheet(context)),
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

/// Opens the subscription detail sheet (info + every action).
void _openSubscription(BuildContext context, Subscription s) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => _SubsDetailSheet(subscriptionId: s.id),
  );
}

// ── Summary ───────────────────────────────────────────────────────────────────

class _SubsSummary extends ConsumerWidget {
  const _SubsSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final total = ref.watch(monthlySubscriptionsTotalProvider);
    final active = ref.watch(activeSubscriptionsProvider);
    final dueSoon = ref.watch(subscriptionsDueSoonProvider);
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final annual = annualSubscriptionsCost(active);
    final next = active.isEmpty ? null : active.first;

    return VxSummaryCard(
      eyebrow: 'Al mes',
      amount: VxAmount(
        total,
        style: AppTypography.hero.copyWith(fontSize: 40, height: 1.05),
      ),
      caption: active.isEmpty
          ? 'Sin suscripciones activas'
          : '${maskMoney(hide, formatAmount(annual, symbol: sym))} al año',
      stats: [
        VxSummaryStat('Activas', '${active.length}'),
        VxSummaryStat(
          'Próximos 7 días',
          '${dueSoon.length}',
          color: dueSoon.isEmpty ? null : AppColors.warning,
        ),
      ],
      footer: next == null
          ? null
          : Row(
              children: [
                VxGlyph(next.icon, color: next.color, size: 30),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Siguiente cobro · ',
                          style: TextStyle(color: c.textTertiary),
                        ),
                        TextSpan(
                          text: next.name,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelM,
                  ),
                ),
                Text(
                  dueLabel(next.nextBillingDate, DateTime.now()),
                  style: AppTypography.labelM.copyWith(
                    color: next.isDueSoon ? AppColors.warning : c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
    );
  }
}

// ── Lists ─────────────────────────────────────────────────────────────────────

class _SubsLists extends ConsumerWidget {
  const _SubsLists({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(subscriptionsProvider);
    if (all.isEmpty) {
      return VxEmptyState(
        icon: Icons.subscriptions_rounded,
        title: 'Sin suscripciones',
        message:
            'Agrega Netflix, el gimnasio o cualquier pago fijo y te avisamos antes de cada cobro.',
        actionLabel: 'Agregar suscripción',
        onAction: onAdd,
      );
    }
    final groups = groupSubscriptions(all, DateTime.now());
    final sections = <Widget>[
      if (groups.soon.isNotEmpty)
        _SubsGroup(title: 'Próximos 7 días', items: groups.soon),
      if (groups.later.isNotEmpty)
        _SubsGroup(title: 'Más adelante', items: groups.later),
      if (groups.paused.isNotEmpty)
        _SubsGroup(title: 'En pausa', items: groups.paused),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xl),
          sections[i],
        ],
      ],
    );
  }
}

class _SubsGroup extends ConsumerWidget {
  const _SubsGroup({required this.title, required this.items});
  final String title;
  final List<Subscription> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final now = DateTime.now();
    return VxSettingsSection(
      title: title,
      trailingTitle: '${items.length}',
      dividerIndent: kVxItemDividerIndent,
      children: [
        for (final s in items)
          VxItemRow(
            icon: s.icon,
            color: s.color,
            title: s.name,
            subtitle: s.isActive
                ? '${s.frequency.label} · ${dueLabel(s.nextBillingDate, now)}'
                : '${s.frequency.label} · En pausa',
            subtitleColor: s.isActive && s.isDueSoon ? AppColors.warning : null,
            amount: maskMoney(hide, formatAmount(s.amount, symbol: sym)),
            caption: s.frequency.shortLabel,
            dimmed: !s.isActive,
            onTap: () => _openSubscription(context, s),
          ),
      ],
    );
  }
}

// ── Detail sheet ──────────────────────────────────────────────────────────────

class _SubsDetailSheet extends ConsumerWidget {
  const _SubsDetailSheet({required this.subscriptionId});
  final String subscriptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = ref
        .watch(subscriptionsProvider)
        .where((x) => x.id == subscriptionId)
        .firstOrNull;
    if (s == null) return const SizedBox.shrink();
    final sym = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final account = s.accountId == null
        ? null
        : ref
              .watch(accountsProvider)
              .where((a) => a.id == s.accountId)
              .firstOrNull;
    final notifier = ref.read(subscriptionsProvider.notifier);
    String money(double v) => maskMoney(hide, formatAmount(v, symbol: sym));

    Future<void> charge() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Registrar pago'),
          content: Text(
            '¿Confirmar pago de ${s.name} por ${formatAmount(s.amount, symbol: sym)}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.emerald),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await notifier.chargeSubscription(s);
      if (context.mounted) Navigator.pop(context);
    }

    void edit() {
      Navigator.pop(context);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _EditSubscriptionSheet(
          subscription: s,
          onSave: (updated) async => await notifier.update(updated),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: VxSheetSurface(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: DragHandle()),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: VxGlyph(
                    s.icon,
                    color: s.isActive ? s.color : c.textTertiary,
                    size: 72,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  s.name,
                  textAlign: TextAlign.center,
                  style: AppTypography.headingM.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  '${money(s.amount)}${s.frequency.shortLabel}',
                  textAlign: TextAlign.center,
                  style: AppTypography.headingL.copyWith(
                    color: c.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (!s.isActive) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: Text(
                      'En pausa',
                      style: AppTypography.labelM.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                VxGlass(
                  child: Column(
                    children: [
                      VxInfoRow(label: 'Frecuencia', value: s.frequency.label),
                      const VxRowDivider(),
                      VxInfoRow(
                        label: 'Próximo cobro',
                        value:
                            '${DateFormat("d 'de' MMMM yyyy", 'es').format(s.nextBillingDate)} · ${dueLabel(s.nextBillingDate, DateTime.now())}',
                      ),
                      if (s.frequency != SubscriptionFrequency.monthly) ...[
                        const VxRowDivider(),
                        VxInfoRow(
                          label: 'Equivale a',
                          value: '${money(s.monthlyEquivalent)}/mes',
                        ),
                      ],
                      if (account != null) ...[
                        const VxRowDivider(),
                        VxInfoRow(label: 'Cuenta', value: account.name),
                      ],
                      if (s.note != null && s.note!.trim().isNotEmpty) ...[
                        const VxRowDivider(),
                        VxInfoRow(
                          label: 'Nota',
                          value: s.note!,
                          multiline: true,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                VxSettingsSection(
                  children: [
                    VxSettingsRow(
                      icon: Icons.payment_rounded,
                      label: 'Registrar pago ahora',
                      color: AppColors.emerald,
                      onTap: charge,
                    ),
                    VxSettingsRow(
                      icon: Icons.edit_rounded,
                      label: 'Editar suscripción',
                      color: AppColors.petroleum,
                      onTap: edit,
                    ),
                    VxSettingsRow(
                      icon: s.isActive
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      label: s.isActive
                          ? 'Pausar suscripción'
                          : 'Activar suscripción',
                      color: AppColors.warning,
                      onTap: () async {
                        await notifier.toggleActive(s.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                    VxSettingsRow(
                      icon: Icons.delete_outline_rounded,
                      label: 'Eliminar suscripción',
                      color: AppColors.negative,
                      destructive: true,
                      onTap: () async {
                        Navigator.pop(context);
                        await notifier.delete(s.id);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Subscription form (new / edit) ───────────────────────────────────────────

/// "Nueva suscripción": the glass form with the amount on top.
class AddSubscriptionSheet extends StatelessWidget {
  const AddSubscriptionSheet({super.key});

  @override
  Widget build(BuildContext context) => const _SubscriptionFormSheet();
}

class _EditSubscriptionSheet extends StatelessWidget {
  const _EditSubscriptionSheet({
    required this.subscription,
    required this.onSave,
  });
  final Subscription subscription;
  final ValueChanged<Subscription> onSave;

  @override
  Widget build(BuildContext context) =>
      _SubscriptionFormSheet(initial: subscription, onSave: onSave);
}

class _SubscriptionFormSheet extends ConsumerStatefulWidget {
  const _SubscriptionFormSheet({this.initial, this.onSave});

  /// Null when creating.
  final Subscription? initial;
  final ValueChanged<Subscription>? onSave;

  @override
  ConsumerState<_SubscriptionFormSheet> createState() =>
      _SubscriptionFormSheetState();
}

class _SubscriptionFormSheetState
    extends ConsumerState<_SubscriptionFormSheet> {
  static const _noAccount = '__none__';

  late final TextEditingController _nameCtrl;
  late final ValueNotifier<String> _amountNotifier;
  late SubscriptionFrequency _freq;
  late WalletCategory _cat;
  late Color _color;
  late IconData _icon;
  late DateTime _billingDate;
  String? _accountId;

  bool get _editing => widget.initial != null;

  static const _iconOptions = [
    Icons.play_circle_rounded,
    Icons.music_note_rounded,
    Icons.smart_toy_rounded,
    Icons.ondemand_video_rounded,
    Icons.local_shipping_rounded,
    Icons.cloud_rounded,
    Icons.fitness_center_rounded,
    Icons.menu_book_rounded,
    Icons.games_rounded,
    Icons.subscriptions_rounded,
  ];

  static final _colorOptions = [
    Color(0xFFE50914),
    Color(0xFF1DB954),
    Color(0xFF10A37F),
    Color(0xFFFF0000),
    Color(0xFFFF9900),
    AppColors.emerald,
    AppColors.petroleum,
    AppColors.catFood,
    AppColors.catShopping,
  ];

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    if (s != null) {
      _nameCtrl = TextEditingController(text: s.name);
      _amountNotifier = ValueNotifier<String>(s.amount.toStringAsFixed(2));
      _freq = s.frequency;
      _cat = resolveCategory(s.category, ref.read(walletCategoriesProvider));
      _color = s.color;
      _icon = s.icon;
      _billingDate = s.nextBillingDate;
      _accountId = s.accountId;
    } else {
      _nameCtrl = TextEditingController();
      _amountNotifier = ValueNotifier<String>('');
      _freq = SubscriptionFrequency.monthly;
      final cats = ref.read(expenseCategoriesProvider);
      _cat = cats.firstWhere((c) => c.id == 'wc4', orElse: () => cats.first);
      _color = AppColors.emerald;
      _icon = Icons.subscriptions_rounded;
      _billingDate = DateTime.now().add(const Duration(days: 30));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountNotifier.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) => DateFormat('d MMM yyyy', 'es').format(d);

  /// Avanza `date` al próximo ciclo futuro según `freq` si está en el pasado.
  DateTime _ensureFuture(DateTime date, SubscriptionFrequency freq) {
    final today = DateTime.now();
    var d = date;
    while (!d.isAfter(today)) {
      switch (freq) {
        case SubscriptionFrequency.weekly:
          d = d.add(const Duration(days: 7));
        case SubscriptionFrequency.monthly:
          d = DateTime(d.year, d.month + 1, d.day);
        case SubscriptionFrequency.quarterly:
          d = DateTime(d.year, d.month + 3, d.day);
        case SubscriptionFrequency.annual:
          d = DateTime(d.year + 1, d.month, d.day);
      }
    }
    return d;
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final amount = double.tryParse(_amountNotifier.value.replaceAll(',', '.'));
    if (name.isEmpty || amount == null || amount <= 0) {
      Haptics.heavyImpact();
      await showVxCannot(
        context,
        title: name.isEmpty ? 'Falta el nombre' : 'Falta el monto',
        message: name.isEmpty
            ? 'Escribe el nombre de la suscripción.'
            : 'Escribe un monto mayor a cero.',
      );
      return;
    }
    final initial = widget.initial;
    if (initial != null) {
      widget.onSave?.call(
        initial.copyWith(
          name: name,
          amount: amount,
          frequency: _freq,
          category: _cat.id,
          color: _color,
          icon: _icon,
          nextBillingDate: _billingDate,
          accountId: _accountId,
          clearAccountId: _accountId == null,
        ),
      );
      Haptics.mediumImpact();
      Navigator.pop(context);
      return;
    }
    final billingDate = _ensureFuture(_billingDate, _freq);
    await ref
        .read(subscriptionsProvider.notifier)
        .add(
          Subscription(
            id: generateId(),
            name: name,
            amount: amount,
            nextBillingDate: billingDate,
            category: _cat.id,
            icon: _icon,
            color: _color,
            frequency: _freq,
            accountId: _accountId,
          ),
        );
    Haptics.mediumImpact();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    Haptics.selectionClick();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _editing
          ? (_billingDate.isBefore(now) ? now : _billingDate)
          : (_billingDate.isAfter(now)
                ? _billingDate
                : now.add(const Duration(days: 1))),
      firstDate: _editing ? now : DateTime(now.year - 5),
      lastDate: _editing
          ? now.add(const Duration(days: 365 * 5))
          : DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _billingDate = picked);
  }

  Future<void> _pickFrequency() async {
    final f = await showVxOptions<SubscriptionFrequency>(
      context,
      title: 'Frecuencia',
      selected: _freq,
      options: [
        for (final f in SubscriptionFrequency.values)
          VxOption(f, f.label, icon: Icons.repeat_rounded),
      ],
    );
    if (f != null && mounted) setState(() => _freq = f);
  }

  Future<void> _pickAccount() async {
    final accounts = ref.read(accountsProvider);
    final id = await showVxOptions<String>(
      context,
      title: 'Cuenta',
      selected: _accountId ?? _noAccount,
      options: [
        VxOption(
          _noAccount,
          'Automática',
          icon: Icons.auto_mode_rounded,
          color: context.colors.textTertiary,
          subtitle: 'Tu primera cuenta que no es de ahorro',
        ),
        for (final a in accounts)
          VxOption(a.id, a.name, icon: a.icon.iconData, color: a.color),
      ],
    );
    if (id != null && mounted) {
      setState(() => _accountId = id == _noAccount ? null : id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final currency = ref.watch(currencySymbolProvider);
    final accounts = ref.watch(accountsProvider);
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    final icons = [if (!_iconOptions.contains(_icon)) _icon, ..._iconOptions];
    final colors = [
      if (!_colorOptions.any((x) => x.toARGB32() == _color.toARGB32())) _color,
      ..._colorOptions,
    ];

    return VxFormSheet(
      title: _editing ? 'Editar suscripción' : 'Nueva suscripción',
      footer: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenPadding,
        ),
        child: ValueListenableBuilder<String>(
          valueListenable: _amountNotifier,
          builder: (_, raw, _) => NumericKeypad(
            value: raw,
            onValueChanged: (v) => _amountNotifier.value = v,
            confirmColor: AppColors.accent,
            onConfirm: _submit,
            keyHeight: 44,
            confirmHeight: 48,
          ),
        ),
      ),
      children: [
        ValueListenableBuilder<String>(
          valueListenable: _amountNotifier,
          builder: (_, raw, _) => VxAmountHero(
            raw: raw,
            currency: currency,
            label: 'Cobro ${_freq.label.toLowerCase()}',
          ),
        ),
        VxFormSection(
          dividerIndent: kVxItemDividerIndent - 8,
          help: const VxHelp(
            'Cobro automático',
            'En la fecha del próximo cobro, Vexa registra el gasto en la '
                'cuenta elegida y avanza la fecha según la frecuencia. Si la '
                'app estuvo cerrada, registra los cobros pendientes con su '
                'fecha real.\n\n'
                'Con "Automática", el cobro va a tu primera cuenta que no es '
                'de ahorro.',
          ),
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _nameCtrl,
              hint: 'ej. Netflix, Spotify…',
              leading: VxGlyph(_icon, color: _color, size: 32),
            ),
            VxSettingsRow(
              icon: Icons.repeat_rounded,
              color: AppColors.accent,
              label: 'Frecuencia',
              value: _freq.label,
              onTap: _pickFrequency,
            ),
            VxSettingsRow(
              icon: Icons.calendar_today_rounded,
              color: AppColors.warning,
              label: 'Próximo cobro',
              value: _formatDate(_billingDate),
              onTap: _pickDate,
            ),
            VxSettingsRow(
              icon:
                  account?.icon.iconData ??
                  Icons.account_balance_wallet_rounded,
              color: account?.color ?? c.textTertiary,
              label: 'Cuenta',
              value: account?.name ?? 'Automática',
              onTap: _pickAccount,
            ),
          ],
        ),
        VxMoreOptions(
          summary: 'Ícono y color',
          label: 'Personalizar',
          children: [
            VxFormSection(
              title: 'Ícono',
              children: [
                VxIconChoices(
                  icons: icons,
                  selected: _icon,
                  color: _color,
                  onChanged: (ic) => setState(() => _icon = ic),
                ),
              ],
            ),
            VxFormSection(
              title: 'Color',
              children: [
                VxColorChoices(
                  colors: colors,
                  selected: _color,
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
