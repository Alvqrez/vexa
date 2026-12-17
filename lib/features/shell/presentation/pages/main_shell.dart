import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/utils/id_gen.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../home/presentation/pages/home_page.dart';
import '../../../home/presentation/pages/add_transaction_page.dart';
import '../../../home/presentation/pages/quick_add_sheet.dart';
import '../../../wallet/presentation/pages/wallet_page.dart';
import '../../../coach/presentation/pages/vexa_coach_page.dart';
import '../../../investments/presentation/pages/investments_page.dart';
import '../../../plan/presentation/pages/plan_page.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../goals/domain/models/financial_goal.dart';
import '../../../goals/presentation/providers/goals_provider.dart';
import '../../../subscriptions/presentation/pages/subscriptions_page.dart';
import '../../../subscriptions/presentation/providers/subscriptions_provider.dart';
import '../../../budget/presentation/providers/budget_provider.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/services/notification_service.dart';
import '../../../home/domain/models/account.dart';
import '../../../home/domain/models/transaction.dart';
import '../../../home/domain/models/recurring_transaction.dart';
import '../../../home/presentation/pages/recurring_transactions_page.dart';
import '../../../home/domain/models/transfer_record.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import '../../../../shared/design_system/vx_dialogs.dart';
import '../../../../core/money/cash_money.dart';
import '../../../home/presentation/widgets/funds_guard.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

// ── Tutorial step data ────────────────────────────────────────────────────────

class _TutorialStep {
  const _TutorialStep({
    required this.navIndex,
    required this.title,
    required this.description,
  });
  final int navIndex; // -1 = FAB
  final String title;
  final String description;
}

const _kTutorialSteps = [
  _TutorialStep(
    navIndex: AppTab.home,
    title: 'Inicio',
    description:
        'Tu patrimonio, el resumen del mes y las últimas transacciones de todas tus cuentas.',
  ),
  _TutorialStep(
    navIndex: AppTab.wallet,
    title: 'Cuentas',
    description:
        'Tus cuentas como tarjetas: desliza la pila para verlas, toca una para abrirla. Aquí también están las transferencias, la importación de estados de cuenta y las categorías.',
  ),
  _TutorialStep(
    navIndex: AppTab.investments,
    title: 'Invertir',
    description:
        'Registra tus inversiones (Mercado Pago, Bitcoin…) y sigue su valor, rendimiento y costo promedio. Todo es informativo: Vexa nunca opera por ti.',
  ),
  _TutorialStep(
    navIndex: AppTab.plan,
    title: 'Plan',
    description:
        'Presupuesto, metas de ahorro y compromisos (suscripciones, préstamos y pagos recurrentes), en un solo lugar.',
  ),
  _TutorialStep(
    navIndex: AppTab.coach,
    title: 'Vexa Coach',
    description:
        'Tu centro de inteligencia financiera: score, insights, retos, proyecciones y el análisis completo de tu mes.',
  ),
  _TutorialStep(
    navIndex: -1,
    title: 'Registro rápido',
    description:
        'Toca el botón y registra un gasto en segundos: monto, categoría y listo. Desde ahí también creas ingresos, transferencias, metas y suscripciones.',
  ),
];

// ── Main shell state ──────────────────────────────────────────────────────────

class _MainShellState extends ConsumerState<MainShell>
    with SingleTickerProviderStateMixin {
  late AnimationController _fabCtrl;

  bool _showTutorial = false;
  int _tutorialStep = 0;

  // Order must match AppTab.
  static const _pages = [
    HomePage(),
    WalletPage(),
    InvestmentsPage(),
    PlanPage(),
    VexaCoachPage(),
  ];

  /// The goals screen has its own "Nueva meta" action, so the quick-add FAB
  /// steps aside there (same behaviour as when Metas was its own tab).
  bool _fabHidden(int tab, PlanSection section) =>
      tab == AppTab.plan && section == PlanSection.goals;

  void _syncFab() {
    final hidden = _fabHidden(
      ref.read(selectedNavIndexProvider),
      ref.read(planSectionProvider),
    );
    if (hidden) {
      _fabCtrl.reverse();
    } else {
      _fabCtrl.forward();
    }
  }

  @override
  void initState() {
    super.initState();
    _fabCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final shown = await LocalPrefsService.getBool('tutorial_shown');
      if (!shown && mounted) {
        setState(() => _showTutorial = true);
        // Savings explainer fires after the tutorial (_endTutorial handles it)
      } else {
        // Tutorial already done — show savings explainer once if not yet seen
        await Future.delayed(const Duration(milliseconds: 600));
        if (!mounted) return;
        await _maybeShowSavingsExplainer();
      }
      if (!mounted) return;
      await _processRecurring();
      if (!mounted) return;
      await _scheduleNotifications();
    });
  }

  @override
  void dispose() {
    _fabCtrl.dispose();
    super.dispose();
  }

  void _nextTutorialStep() {
    if (_tutorialStep < _kTutorialSteps.length - 1) {
      final next = _tutorialStep + 1;
      final navIndex = _kTutorialSteps[next].navIndex;
      if (navIndex >= 0) {
        ref.read(selectedNavIndexProvider.notifier).state = navIndex;
      }
      setState(() => _tutorialStep = next);
    } else {
      _endTutorial();
    }
  }

  // Maximum occurrences to backfill per recurring rule per session.
  // Prevents runaway loops when the app hasn't been opened for months.
  static const _kMaxBackfillPerRule = 62;

  Future<void> _processRecurring() async {
    try {
      final all = await RecurringTransaction.loadAll();
      if (all.isEmpty) return;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Build a set of existing transaction IDs to prevent duplicates on restart.
      final existingIds = ref
          .read(transactionsProvider)
          .map((t) => t.id)
          .toSet();

      bool changed = false;
      final updated = <RecurringTransaction>[];
      int failCount = 0;
      int cappedCount = 0;

      for (var r in all) {
        if (!r.isActive) {
          updated.add(r);
          continue;
        }
        var current = r;
        int backfillCount = 0;
        try {
          while (!current.nextDate.isAfter(today) &&
              backfillCount < _kMaxBackfillPerRule) {
            backfillCount++;

            final dayAllowed =
                current.weekDays == null ||
                current.weekDays!.isEmpty ||
                current.weekDays!.contains(current.nextDate.weekday);
            if (dayAllowed) {
              final baseType = TransactionType.values.firstWhere(
                (v) => v.name == current.type,
                orElse: () => TransactionType.expense,
              );
              for (var i = 0; i < current.timesPerOccurrence; i++) {
                final nd = current.nextDate;
                final txId =
                    '${current.id}_${nd.year}${nd.month.toString().padLeft(2, '0')}${nd.day.toString().padLeft(2, '0')}_$i';
                // Skip if already processed (e.g. app crashed before saveAll).
                if (existingIds.contains(txId)) continue;
                existingIds.add(txId);
                final t = Transaction(
                  id: txId,
                  merchant: current.merchant,
                  amount: current.amount,
                  type: baseType,
                  category: current.category,
                  date: current.nextDate,
                  accountId: current.accountId,
                  note: current.note,
                );
                await ref.read(transactionsProvider.notifier).add(t);
              }
            }
            final nextD = current.frequency.nextDateFrom(
              current.nextDate,
              current.weekDays,
            );
            current = current.copyWith(nextDate: nextD);
            changed = true;
          }
          // Si el while salió por límite y aún quedan fechas pendientes, contar.
          if (backfillCount >= _kMaxBackfillPerRule &&
              !current.nextDate.isAfter(today)) {
            cappedCount++;
          }
        } catch (_) {
          failCount++;
        }
        updated.add(current);
      }

      if (changed) {
        await RecurringTransaction.saveAll(updated);
        // Sync in-memory provider so RecurringTransactionsPage shows updated nextDates.
        ref.read(recurringListProvider.notifier).refresh();
      }

      if ((failCount > 0 || cappedCount > 0) && mounted) {
        await showVxNotice(
          context,
          kind: VxNoticeKind.info,
          title: cappedCount > 0
              ? 'Recurrentes por revisar'
              : 'No se pudieron registrar',
          message: cappedCount > 0
              ? 'Algunas transacciones recurrentes tienen más de '
                    '$_kMaxBackfillPerRule cobros pendientes. Revísalas en '
                    'Recurrentes.'
              : 'No se pudieron procesar $failCount transacción(es) '
                    'recurrente(s).',
        );
      }
    } catch (_) {}
  }

  Future<void> _scheduleNotifications() async {
    final prefs = ref.read(notifPrefsProvider);

    // Recurring scheduled notifications (gated by their toggles).
    if (prefs.dailyTip) {
      await NotificationService.scheduleDailyTip();
    } else {
      await NotificationService.cancelDailyTip();
    }
    if (prefs.logReminder) {
      await NotificationService.scheduleLogReminder();
    } else {
      await NotificationService.cancelLogReminder();
    }

    // Immediate alerts (subscription + budget) fire at most once per calendar day.
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}';
    final lastAlertDay = await LocalPrefsService.getString('last_alert_day');
    if (lastAlertDay == todayKey) return;
    await LocalPrefsService.setString('last_alert_day', todayKey);

    // Subscription expiry alerts
    if (prefs.subscriptionAlerts) {
      final subs = ref
          .read(subscriptionsProvider)
          .where((s) => s.isActive && s.daysUntilBilling <= 3)
          .toList();
      for (var i = 0; i < subs.length; i++) {
        await NotificationService.showSubscriptionAlert(
          name: subs[i].name,
          daysLeft: subs[i].daysUntilBilling,
          index: i,
        );
      }
    }
    // Budget alerts (≥ 80%)
    if (prefs.budgetAlerts) {
      final budgets = ref.read(budgetWithSpentProvider);
      for (var i = 0; i < budgets.length; i++) {
        if (budgets[i].isWarning || budgets[i].isOver) {
          await NotificationService.showBudgetAlert(
            categoryName: budgets[i].item.name,
            percent: (budgets[i].ratio * 100).round(),
            index: i,
          );
        }
      }
    }
  }

  Future<void> _endTutorial() async {
    setState(() => _showTutorial = false);
    await LocalPrefsService.setBool('tutorial_shown', true);
    await Future.delayed(const Duration(milliseconds: 400));
    await _maybeShowSavingsExplainer();
  }

  Future<void> _maybeShowSavingsExplainer() async {
    final already = await LocalPrefsService.getBool('savings_explained');
    if (already || !mounted) return;
    await LocalPrefsService.setBool('savings_explained', true);
    if (!mounted) return;
    final name = ref.read(userProfileProvider).firstName;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      builder: (_) => _SavingsExplainerSheet(name: name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(selectedNavIndexProvider);

    ref.listen<int>(selectedNavIndexProvider, (_, _) => _syncFab());
    ref.listen<PlanSection>(planSectionProvider, (_, _) => _syncFab());
    ref.listen<(ShellRequest, int)?>(shellRequestProvider, (_, next) {
      if (next == null) return;
      final accountId = ref.read(shellRequestAccountProvider);
      ref.read(shellRequestAccountProvider.notifier).state = null;
      switch (next.$1) {
        case ShellRequest.quickAdd:
          _openQuickAdd(context, accountId: accountId);
        case ShellRequest.transfer:
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _TransferSheet(fromAccountId: accountId),
          );
      }
    });

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Stack(
          children: [
            // ── Animated tab content ───────────────────────────────────
            _FadeIndexedStack(index: index, children: _pages),

            // ── Floating glass tab capsule ─────────────────────────────
            // It widens into the quick-add circle's slot when that hides.
            AnimatedBuilder(
              animation: _fabCtrl,
              builder: (context, child) => Positioned(
                left: AppSpacing.bottomNavSide,
                right:
                    AppSpacing.bottomNavSide +
                    (AppSpacing.bottomNavHeight + AppSpacing.bottomNavGap) *
                        Curves.easeOutCubic.transform(_fabCtrl.value),
                bottom: navBarBottom(context),
                child: child!,
              ),
              child: const AppBottomNav(),
            ),

            // ── Tutorial coach marks ───────────────────────────────────
            if (_showTutorial)
              _TutorialOverlay(
                step: _tutorialStep,
                steps: _kTutorialSteps,
                onNext: _nextTutorialStep,
                onSkip: _endTutorial,
              ),

            // ── Quick add (glass circle beside the capsule) ────────────
            Positioned(
              right: AppSpacing.bottomNavSide,
              bottom: navBarBottom(context),
              child: ScaleTransition(
                scale: CurvedAnimation(
                  parent: _fabCtrl,
                  curve: Curves.easeOutBack,
                ),
                child: FadeTransition(
                  opacity: CurvedAnimation(
                    parent: _fabCtrl,
                    curve: Curves.easeOut,
                  ),
                  child: _QuickAddFab(
                    onTap: () {
                      _openQuickAdd(context);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openQuickAdd(BuildContext context, {String? accountId}) async {
    final lastAccountId =
        accountId ?? await LocalPrefsService.getString('last_account_id');
    if (!context.mounted) return;
    await Navigator.of(context).push(
      QuickAddPage.route(
        initialAccountId: lastAccountId,
        onTransfer: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const _TransferSheet(),
        ),
        onGoal: () => _showAddGoal(context),
        onSubscription: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const AddSubscriptionSheet(),
        ),
        onMoreDetails: (type, amount, catId, subId) => showTransactionSheet(
          context,
          defaultType: type,
          initialAmount: amount,
          initialCategoryId: catId,
          initialSubcategoryId: subId,
        ),
      ),
    );
  }

  void _showAddGoal(BuildContext context) {
    ref.read(planSectionProvider.notifier).state = PlanSection.goals;
    ref.read(selectedNavIndexProvider.notifier).state = AppTab.plan;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!context.mounted) return;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _QuickAddGoalSheet(),
      );
    });
  }
}

// ── Global helper to show AddTransactionSheet consistently ────────────────────

Future<void> showTransactionSheet(
  BuildContext context, {
  Transaction? existing,
  TransactionType defaultType = TransactionType.expense,
  String? initialAmount,
  String? initialCategoryId,
  String? initialSubcategoryId,
}) async {
  String? lastAccountId;
  if (existing == null) {
    lastAccountId = await LocalPrefsService.getString('last_account_id');
    if (!context.mounted) return;
  }
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => AddTransactionSheet(
      existing: existing,
      defaultType: defaultType,
      defaultAccountId: lastAccountId,
      initialAmount: initialAmount,
      initialCategoryId: initialCategoryId,
      initialSubcategoryId: initialSubcategoryId,
    ),
  );
}

// ── Quick add FAB ─────────────────────────────────────────────────────────────

class _QuickAddFab extends ConsumerStatefulWidget {
  const _QuickAddFab({required this.onTap});
  final VoidCallback onTap;

  @override
  ConsumerState<_QuickAddFab> createState() => _QuickAddFabState();
}

class _QuickAddFabState extends ConsumerState<_QuickAddFab>
    with TickerProviderStateMixin {
  late final AnimationController _press;
  late final AnimationController _pulse;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.92,
      upperBound: 1.0,
      value: 1.0,
    );
    // Initialised at value=1 so the ring starts invisible (opacity ends at 0).
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
      value: 1.0,
    );
    // Button scale: 1.0 → 1.14 → 1.0 in a single forward pass.
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.14,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.14,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.elasticOut)),
        weight: 70,
      ),
    ]).animate(_pulse);
    // Ring expands outward from the FAB.
    _ringScale = Tween<double>(
      begin: 1.0,
      end: 1.9,
    ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeOut));
    // Ring fades in quickly then fades out slowly.
    _ringOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.65), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 0.65, end: 0.0), weight: 85),
    ]).animate(_pulse);
  }

  @override
  void dispose() {
    _press.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(fabPulseProvider, (_, _) => _pulse.forward(from: 0));

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Expanding ring — only painted while the pulse is running.
            Transform.scale(
              scale: _ringScale.value,
              child: Container(
                width: AppSpacing.bottomNavHeight,
                height: AppSpacing.bottomNavHeight,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.accent.withValues(
                      alpha: _ringOpacity.value,
                    ),
                    width: 2.5,
                  ),
                ),
              ),
            ),
            // Button with combined press + pulse scale.
            Transform.scale(scale: _scaleAnim.value, child: child),
          ],
        );
      },
      child: Semantics(
        button: true,
        label: 'Registro rápido',
        child: GestureDetector(
          onTapDown: (_) => _press.reverse(),
          onTapUp: (_) => _press.forward(),
          onTapCancel: () => _press.forward(),
          onTap: () {
            Haptics.selectionClick();
            widget.onTap();
          },
          child: ScaleTransition(
            scale: _press,
            child: VxGlass(
              role: VxGlassRole.chrome,
              shape: BoxShape.circle,
              strength: 1.55,
              child: SizedBox.square(
                dimension: AppSpacing.bottomNavHeight,
                child: Icon(
                  Icons.add_rounded,
                  color: context.colors.textPrimary,
                  size: 30,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Fade-in tab switcher (replaces IndexedStack) ──────────────────────────────
//
// • All pages stay in the tree (no state is lost), keyed so they can be
//   reordered without rebuilding.
// • On a switch the incoming page is painted on top and fades/slides in;
//   the previous page stays still beneath it (pages are opaque) and goes
//   offstage when the fade ends. Only ONE page animates, and the hidden
//   ones are offstage, so the glass blur work per frame is about halved.
// • Offstage pages have their tickers paused (`TickerMode`), so their
//   animations (e.g. the streak flame) do not run in the background.
// • Each page has its own `BackdropGroup`: its glass cards share one blur.

class _FadeIndexedStack extends StatefulWidget {
  const _FadeIndexedStack({required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<_FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<_FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  late final CurvedAnimation _fade = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.03),
    end: Offset.zero,
  ).animate(_fade);
  late final List<BackdropKey> _keys = List.generate(
    widget.children.length,
    (_) => BackdropKey(),
  );

  /// Page under the incoming one while it fades in.
  int? _previous;

  @override
  void initState() {
    super.initState();
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && _previous != null) {
        if (mounted) setState(() => _previous = null);
      }
    });
  }

  @override
  void didUpdateWidget(_FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (!AppMotion.enabled) {
      _ctrl.value = 1;
      _previous = null;
      return;
    }
    _previous = old.index;
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _fade.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  static const _still = AlwaysStoppedAnimation<double>(1);
  static const _noSlide = AlwaysStoppedAnimation<Offset>(Offset.zero);

  @override
  Widget build(BuildContext context) {
    final current = widget.index;
    final previous = _previous;
    final order = [
      for (var i = 0; i < widget.children.length; i++)
        if (i != current && i != previous) i,
      if (previous != null) previous,
      current,
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final i in order)
          KeyedSubtree(
            key: ValueKey(i),
            child: _page(i, visible: i == current || i == previous),
          ),
      ],
    );
  }

  Widget _page(int i, {required bool visible}) {
    final incoming = i == widget.index;
    return TickerMode(
      enabled: visible,
      child: Offstage(
        offstage: !visible,
        child: FadeTransition(
          opacity: incoming ? _fade : _still,
          child: SlideTransition(
            position: incoming ? _slide : _noSlide,
            child: RepaintBoundary(
              child: BackdropGroup(
                backdropKey: _keys[i],
                child: widget.children[i],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Quick add goal sheet ──────────────────────────────────────────────────────

class _QuickAddGoalSheet extends ConsumerStatefulWidget {
  @override
  ConsumerState<_QuickAddGoalSheet> createState() => _QuickAddGoalSheetState();
}

class _QuickAddGoalSheetState extends ConsumerState<_QuickAddGoalSheet> {
  final _titleCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  Color _color = AppColors.petroleum;
  IconData _icon = Icons.flag_rounded;

  static const _icons = [
    Icons.flag_rounded,
    Icons.laptop_rounded,
    Icons.flight_rounded,
    Icons.directions_car_rounded,
    Icons.home_rounded,
    Icons.savings_rounded,
  ];
  static final _colors = [
    AppColors.petroleum,
    AppColors.emerald,
    AppColors.catFood,
    AppColors.catTransport,
    AppColors.warning,
    AppColors.catShopping,
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final target = double.tryParse(_targetCtrl.text.replaceAll(',', '.'));
    if (title.isEmpty || target == null || target <= 0) {
      await showVxCannot(
        context,
        title: title.isEmpty ? 'Falta el nombre' : 'Falta el monto',
        message: title.isEmpty
            ? 'Escribe un nombre para la meta.'
            : 'Escribe un monto objetivo mayor a cero.',
      );
      return;
    }
    ref
        .read(goalsProvider.notifier)
        .add(
          FinancialGoal(
            id: generateId(),
            title: title,
            icon: _icon,
            color: _color,
            current: 0,
            target: target,
            deadline: DateTime.now().add(const Duration(days: 90)),
          ),
        );
    Haptics.mediumImpact();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return VxFormSheet(
      title: 'Nueva meta',
      primaryLabel: 'Crear meta',
      onPrimary: _submit,
      children: [
        Center(child: VxGlyph(_icon, color: _color, size: 64)),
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
              autofocus: true,
            ),
          ],
        ),
        VxFormSection(
          title: 'Ícono',
          children: [
            VxIconChoices(
              icons: _icons,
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
              colors: _colors,
              selected: _color,
              onChanged: (col) => setState(() => _color = col),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Tutorial overlay ──────────────────────────────────────────────────────────

class _TutorialOverlay extends StatefulWidget {
  const _TutorialOverlay({
    required this.step,
    required this.steps,
    required this.onNext,
    required this.onSkip,
  });
  final int step;
  final List<_TutorialStep> steps;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  State<_TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<_TutorialOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..forward();
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void didUpdateWidget(_TutorialOverlay old) {
    super.didUpdateWidget(old);
    if (old.step != widget.step) _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final step = widget.steps[widget.step];
    const navH = AppSpacing.bottomNavHeight;
    // Same geometry as the floating capsule (see AppBottomNav / app_tabs).
    final navCenterY = size.height - navBarBottom(context) - navH / 2;

    final Offset center;
    final double radius;
    if (step.navIndex >= 0) {
      center = Offset(navTabCenterX(size.width, step.navIndex), navCenterY);
      radius = 34;
    } else {
      // Quick-add circle
      center = Offset(
        size.width - AppSpacing.bottomNavSide - navH / 2,
        navCenterY,
      );
      radius = 40;
    }

    // Card sits above the spotlight, clamped within safe area
    final cardTop = (center.dy - radius - 20 - 190).clamp(
      16.0,
      size.height - 240.0,
    );

    return Positioned.fill(
      child: FadeTransition(
        opacity: _fade,
        child: Stack(
          children: [
            // Absorbs all touches so the underlying app is not interactive during the tutorial.
            GestureDetector(
              onTap: () {},
              behavior: HitTestBehavior.opaque,
              child: CustomPaint(
                size: size,
                painter: _SpotlightPainter(center: center, radius: radius),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              top: cardTop,
              child: _TutorialCard(
                step: widget.step,
                total: widget.steps.length,
                title: step.title,
                description: step.description,
                isLast: widget.step == widget.steps.length - 1,
                onNext: widget.onNext,
                onSkip: widget.onSkip,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({required this.center, required this.radius});
  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Rect.fromLTWH(0, 0, size.width, size.height), Paint());
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.black.withValues(alpha: 0.78),
    );
    canvas.drawCircle(center, radius, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.center != center || old.radius != radius;
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.step,
    required this.total,
    required this.title,
    required this.description,
    required this.isLast,
    required this.onNext,
    required this.onSkip,
  });
  final int step;
  final int total;
  final String title;
  final String description;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      radius: AppSpacing.cardRadiusL,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSurface,
                  borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
                ),
                child: Text(
                  '${step + 1} / $total',
                  style: AppTypography.eyebrow.copyWith(
                    color: AppColors.emerald,
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Haptics.selectionClick();
                  onSkip();
                },
                child: Text(
                  'Omitir',
                  style: AppTypography.labelM.copyWith(color: c.textTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            description,
            style: AppTypography.bodyM.copyWith(
              color: c.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          GestureDetector(
            onTap: () {
              Haptics.selectionClick();
              onNext();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.emerald, AppColors.emeraldDim],
                ),
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.emerald.withValues(alpha: 0.30),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                isLast ? 'Comenzar' : 'Siguiente',
                textAlign: TextAlign.center,
                style: AppTypography.labelL.copyWith(
                  color: AppColors.textInverse,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Transfer sheet ────────────────────────────────────────────────────────────

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({this.fromAccountId});

  /// Preselected origin (swipe on a Cuentas card); null = first account.
  final String? fromAccountId;

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _amountCtrl = TextEditingController();
  String? _fromId;
  String? _toId;

  @override
  void initState() {
    super.initState();
    final accounts = ref.read(accountsProvider);
    final from = accounts
        .where((a) => a.id == widget.fromAccountId)
        .firstOrNull;
    if (from != null) {
      _fromId = from.id;
      _toId = accounts.where((a) => a.id != from.id).firstOrNull?.id;
    } else if (accounts.length >= 2) {
      _fromId = accounts.first.id;
      _toId = accounts.elementAt(1).id;
    } else if (accounts.isNotEmpty) {
      _fromId = accounts.first.id;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _showError(String title, String msg) =>
      showVxCannot(context, title: title, message: msg);

  Future<void> _confirm() async {
    final amount = double.tryParse(
      _amountCtrl.text.trim().replaceAll(',', '.'),
    );
    if (amount == null || amount <= 0) {
      _showError('Falta el monto', 'Escribe cuánto quieres transferir.');
      return;
    }
    if (_fromId == null || _toId == null) {
      _showError(
        'Faltan cuentas',
        'Elige la cuenta de origen y la de destino.',
      );
      return;
    }
    if (_fromId == _toId) {
      _showError(
        'Misma cuenta',
        'El origen y el destino deben ser cuentas diferentes.',
      );
      return;
    }
    final fromAccount = ref
        .read(accountsProvider)
        .firstWhere((a) => a.id == _fromId);
    if (!await ensureFunds(
      context,
      ref,
      account: fromAccount,
      outflow: roundCash(amount),
      action: 'transferir',
    )) {
      return;
    }
    if (!mounted) return;
    Haptics.mediumImpact();
    final accounts = ref.read(accountsProvider);
    final toAccount = accounts.firstWhere((a) => a.id == _toId);
    final notifier = ref.read(accountsProvider.notifier);
    await notifier.transfer(_fromId!, _toId!, amount);
    // Ahorro del mes = neto de depósitos menos retiros. Mover dinero ENTRE dos
    // cuentas de Ahorro se compensa (suma y resta), por lo que no altera el neto.
    if (toAccount.isSavings) {
      await ref.read(savingsTransfersProvider.notifier).addTransfer(amount);
    }
    if (fromAccount.isSavings) {
      await ref.read(savingsTransfersProvider.notifier).removeTransfer(amount);
    }
    // Save audit record
    final record = TransferRecord(
      id: generateId(),
      fromAccountId: _fromId!,
      toAccountId: _toId!,
      amount: amount,
      date: DateTime.now(),
    );
    await ref.read(transferHistoryProvider.notifier).add(record);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _pickAccount({required bool isFrom}) async {
    final accounts = ref.read(accountsProvider);
    final picked = await showVxOptions<String>(
      context,
      title: isFrom ? 'Cuenta origen' : 'Cuenta destino',
      selected: isFrom ? _fromId : _toId,
      options: [
        for (final a in accounts)
          VxOption(a.id, a.name, icon: a.icon.iconData, color: a.color),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromId = picked;
      } else {
        _toId = picked;
      }
    });
  }

  void _swap() {
    Haptics.selectionClick();
    setState(() {
      final t = _fromId;
      _fromId = _toId;
      _toId = t;
    });
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final currency = ref.watch(currencySymbolProvider);
    final hide = ref.watch(hideAmountsProvider);
    final fromAccount = accounts.where((a) => a.id == _fromId).firstOrNull;
    final toAccount = accounts.where((a) => a.id == _toId).firstOrNull;
    final c = context.colors;

    if (accounts.length < 2) {
      return VxFormSheet(
        title: 'Transferencia',
        primaryLabel: 'Entendido',
        onPrimary: () => Navigator.pop(context),
        children: const [
          VxEmptyState(
            icon: Icons.compare_arrows_rounded,
            title: 'Necesitas otra cuenta',
            message:
                'Necesitas al menos 2 cuentas para hacer una transferencia',
          ),
        ],
      );
    }

    return VxFormSheet(
      title: 'Transferencia',
      primaryLabel: 'Confirmar transferencia',
      onPrimary: _confirm,
      children: [
        VxAmountInput(
          controller: _amountCtrl,
          currency: currency,
          label: 'Monto',
          autofocus: true,
          caption: fromAccount == null
              ? null
              : 'Disponible en ${fromAccount.name}: '
                    '${maskMoney(hide, formatAmount(fromAccount.balance, symbol: currency))}',
        ),
        VxFormSection(
          dividerIndent: kVxItemDividerIndent - 8,
          children: [
            VxSettingsRow(
              icon:
                  fromAccount?.icon.iconData ??
                  Icons.account_balance_wallet_rounded,
              color: fromAccount?.color ?? c.textTertiary,
              label: 'Desde',
              value: fromAccount?.name ?? 'Origen',
              onTap: () => _pickAccount(isFrom: true),
            ),
            VxSettingsRow(
              icon:
                  toAccount?.icon.iconData ??
                  Icons.account_balance_wallet_rounded,
              color: toAccount?.color ?? c.textTertiary,
              label: 'Hacia',
              value: toAccount?.name ?? 'Destino',
              onTap: () => _pickAccount(isFrom: false),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _swap,
            icon: Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: c.textSecondary,
            ),
            label: Text(
              'Intercambiar',
              style: AppTypography.labelM.copyWith(color: c.textSecondary),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Savings explainer sheet ───────────────────────────────────────────────────

class _SavingsExplainerSheet extends StatelessWidget {
  const _SavingsExplainerSheet({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    const savingsColor = Color(0xFF7C5CFC);
    final greeting = name.isEmpty ? '' : '$name, ';

    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.cardRadiusL),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        AppSpacing.md,
        AppSpacing.xxl,
        AppSpacing.xxxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppSpacing.xl),
              decoration: BoxDecoration(
                color: c.textTertiary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Icon + title
          Row(
            children: [
              VxGlyph(Icons.savings_outlined, color: savingsColor, size: 48),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  'Tu cuenta de Ahorro',
                  style: AppTypography.headingS.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),

          // Body text
          Text(
            'Lo más importante para una buena gestión de finanzas es el ahorro. '
            'Hemos creado una cuenta especialmente para ello.',
            style: AppTypography.bodyM.copyWith(
              color: c.textSecondary,
              height: 1.55,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Tip card
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: savingsColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: Border.all(
                color: savingsColor.withValues(alpha: 0.22),
                width: 0.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 18)),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    '${greeting}en tu cuarto o en tu hogar, designa una botella '
                    'con un corte, una cartera, una lata —cualquier recipiente '
                    'donde puedas guardar monedas y billetes. Ponle "Ahorro" con plumón.',
                    style: AppTypography.bodyM.copyWith(
                      color: c.textSecondary,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          Text(
            'Cada vez que metas dinero en ese recipiente, regístralo en esta cuenta. '
            'Vexa usará ese dato para darte predicciones del mes y mostrarte '
            'información financiera más precisa.',
            style: AppTypography.bodyM.copyWith(
              color: c.textSecondary,
              height: 1.55,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),

          // CTA button
          GestureDetector(
            onTap: () {
              Haptics.mediumImpact();
              Navigator.of(context).pop();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C5CFC), Color(0xFF5A3FD4)],
                ),
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7C5CFC).withValues(alpha: 0.30),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Text(
                '¡Entendido!',
                textAlign: TextAlign.center,
                style: AppTypography.labelL.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
