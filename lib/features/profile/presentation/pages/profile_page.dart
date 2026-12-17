import 'package:vexa_finance/shared/navigation/app_tabs.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../subscriptions/presentation/providers/subscriptions_provider.dart';
import '../../../goals/presentation/providers/goals_provider.dart';
import '../../../budget/presentation/providers/budget_provider.dart';
import '../../../loans/presentation/providers/loans_provider.dart';
import '../../../gamification/presentation/pages/streak_page.dart';
import '../../../gamification/presentation/providers/gamification_provider.dart';
import '../../domain/profile_stats.dart';
import '../../../education/presentation/pages/education_page.dart';
import 'personal_data_page.dart';
import 'currency_page.dart';
import 'notifications_page.dart';
import 'security_page.dart';
import 'help_center_page.dart';
import '../../../coach/presentation/pages/time_machine_page.dart';
import 'rate_app_page.dart';
import 'about_page.dart';
import 'settings_page.dart';
import '../../../import/presentation/import_page.dart';
import '../../../home/presentation/pages/all_transactions_page.dart';
import '../../../wallet/presentation/pages/wallet_categories_page.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../home/presentation/pages/customize_home_sheet.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;

  static const _sectionCount = 7;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..revealForward();
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, Widget child) {
    final start = i / _sectionCount * 0.55;
    final end = (start + 0.55).clamp(0.0, 1.0);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _stagger,
        curve: Interval(start, end, curve: AppCurves.gentle),
      ),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const _ProfileBg(),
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
                      const SizedBox(height: AppSpacing.sm),
                      const _ProfilePageHeader(),
                      _reveal(0, const _ProfileHero()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(1, const _StatsRow()),
                      const SizedBox(height: AppSpacing.xxl),
                      _reveal(2, const _AccountSettings()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(3, const _DataSettings()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(4, const _AppSettings()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(5, const _SupportSettings()),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(6, const _SessionSettings()),
                      const NavBarClearance(extra: AppSpacing.xxxl),
                    ]),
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

// ── Background ────────────────────────────────────────────────────────────────

class _ProfileBg extends StatelessWidget {
  const _ProfileBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}

// ── Page header ───────────────────────────────────────────────────────────────

class _ProfilePageHeader extends StatelessWidget {
  const _ProfilePageHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canPop = Navigator.canPop(context);
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            'Perfil',
            style: AppTypography.labelL.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (canPop)
            Align(
              alignment: Alignment.centerLeft,
              child: VxPressable(
                onTap: () => Navigator.of(context).pop(),
                semanticLabel: 'Volver',
                child: VxGlass(
                  role: VxGlassRole.control,
                  shape: BoxShape.circle,
                  shadow: false,
                  child: SizedBox.square(
                    dimension: 40,
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: c.textPrimary,
                      size: 17,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Hero: avatar, name, edit ──────────────────────────────────────────────────

class _ProfileHero extends ConsumerWidget {
  const _ProfileHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final profile = ref.watch(userProfileProvider);
    final displayName = profile.name.isEmpty ? 'Tu nombre' : profile.name;
    final path = profile.photoPath;
    final file = path != null ? File(path) : null;
    final hasPhoto = file != null && file.existsSync();

    void edit() => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PersonalDataPage()));

    return Column(
      children: [
        const SizedBox(height: AppSpacing.md),
        VxPressable(
          onTap: edit,
          semanticLabel: 'Editar foto y datos',
          child: Container(
            width: 104,
            height: 104,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [c.ink(0.40), c.ink(0.06)],
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: hasPhoto
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.accent, AppColors.emeraldDim],
                      ),
                image: hasPhoto
                    ? DecorationImage(
                        image: ResizeImage(
                          FileImage(file),
                          width: (208 * MediaQuery.devicePixelRatioOf(context))
                              .round(),
                          policy: ResizeImagePolicy.fit,
                        ),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: hasPhoto
                  ? null
                  : Text(
                      profile.initial,
                      style: AppTypography.displayM.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          displayName,
          textAlign: TextAlign.center,
          style: AppTypography.headingL.copyWith(color: c.textPrimary),
        ),
        if (profile.email.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            profile.email,
            textAlign: TextAlign.center,
            style: AppTypography.bodyM.copyWith(color: c.textTertiary),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        VxPressable(
          onTap: edit,
          child: VxGlass(
            role: VxGlassRole.control,
            radius: 18,
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Text(
              'Editar perfil',
              style: AppTypography.labelM.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Stats pills ───────────────────────────────────────────────────────────────

class _StatsRow extends ConsumerWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final streak = ref.watch(currentStreakProvider);
    final monthTxns = ref
        .watch(transactionsProvider)
        .where((t) => t.date.month == now.month && t.date.year == now.year)
        .length;
    final rate = monthSavingsRatePercent(
      income: ref.watch(monthlyIncomeProvider),
      expenses: ref.watch(monthlyExpensesProvider),
    );

    return Row(
      children: [
        Expanded(
          child: _StatPill(
            value: '$streak',
            label: streak == 1 ? 'día de racha' : 'días de racha',
            icon: Icons.local_fire_department_rounded,
            color: AppColors.warning,
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const StreakPage())),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StatPill(
            value: '$monthTxns',
            label: 'movimientos este mes',
            icon: Icons.receipt_long_rounded,
            color: AppColors.accent,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StatPill(
            value: rate == null ? '—' : '$rate%',
            label: 'de ahorro este mes',
            icon: Icons.savings_rounded,
            color: AppColors.positive,
          ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTypography.headingM.copyWith(color: c.textPrimary),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: AppTypography.labelS.copyWith(
              color: c.textTertiary,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Settings sections ─────────────────────────────────────────────────────────

/// Neutral tile colour for system-type rows (security, settings, about).
const _kSettingsGrey = Color(0xFF9AA0B0);

void _push(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

class _AccountSettings extends ConsumerWidget {
  const _AccountSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencyCode = ref.watch(currencyCodeProvider);
    return _SettingsSection(
      title: 'Mi cuenta',
      items: [
        _SettingsItem(
          icon: Icons.person_rounded,
          label: 'Datos personales',
          color: AppColors.accent,
          onTap: () => _push(context, const PersonalDataPage()),
        ),
        _SettingsItem(
          icon: Icons.attach_money_rounded,
          label: 'Moneda',
          trailing: currencyCode,
          color: AppColors.positive,
          onTap: () => _push(context, const CurrencyPage()),
        ),
        _SettingsItem(
          icon: Icons.notifications_rounded,
          label: 'Notificaciones',
          color: AppColors.negative,
          onTap: () => _push(context, const NotificationsPage()),
        ),
        _SettingsItem(
          icon: Icons.lock_rounded,
          label: 'Seguridad',
          color: _kSettingsGrey,
          onTap: () => _push(context, const SecurityPage()),
        ),
      ],
    );
  }
}

class _AppSettings extends StatelessWidget {
  const _AppSettings();

  @override
  Widget build(BuildContext context) {
    return _SettingsSection(
      title: 'App',
      items: [
        _SettingsItem(
          icon: Icons.tune_rounded,
          label: 'Configuración y apariencia',
          color: _kSettingsGrey,
          onTap: () => _push(context, const SettingsPage()),
        ),
        _SettingsItem(
          icon: Icons.dashboard_customize_rounded,
          label: 'Personalizar Inicio',
          color: AppColors.petroleum,
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            useSafeArea: true,
            builder: (_) => const CustomizeHomeSheet(),
          ),
        ),
      ],
    );
  }
}

class _DataSettings extends ConsumerWidget {
  const _DataSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(walletCategoriesProvider).length;
    return _SettingsSection(
      title: 'Mis datos',
      items: [
        _SettingsItem(
          icon: Icons.receipt_long_rounded,
          label: 'Todos los movimientos',
          color: AppColors.accent,
          onTap: () => _push(context, const AllTransactionsPage()),
        ),
        _SettingsItem(
          icon: Icons.category_rounded,
          label: 'Categorías',
          trailing: '$cats',
          color: AppColors.catShopping,
          onTap: () => _push(context, const WalletCategoriesPage()),
        ),
        _SettingsItem(
          icon: Icons.upload_file_rounded,
          label: 'Importar movimientos (CSV)',
          color: AppColors.warning,
          onTap: () => _push(context, const ImportPage()),
        ),
      ],
    );
  }
}

class _SupportSettings extends StatelessWidget {
  const _SupportSettings();

  @override
  Widget build(BuildContext context) {
    return _SettingsSection(
      title: 'Aprender y soporte',
      items: [
        _SettingsItem(
          icon: Icons.school_rounded,
          label: 'Educación financiera',
          color: AppColors.petroleum,
          onTap: () => _push(context, const EducationPage()),
        ),
        _SettingsItem(
          icon: Icons.history_toggle_off_rounded,
          label: 'Vexa Time Machine',
          color: AppColors.accent,
          onTap: () => _push(context, const TimeMachinePage()),
        ),
        _SettingsItem(
          icon: Icons.help_rounded,
          label: 'Preguntas frecuentes',
          color: AppColors.positive,
          onTap: () => _push(context, const HelpCenterPage()),
        ),
        _SettingsItem(
          icon: Icons.star_rounded,
          label: 'Valorar Vexa',
          color: AppColors.warning,
          onTap: () => _push(context, const RateAppPage()),
        ),
        _SettingsItem(
          icon: Icons.info_rounded,
          label: 'Sobre Vexa',
          trailing: '1.0.0',
          color: _kSettingsGrey,
          onTap: () => _push(context, const AboutPage()),
        ),
      ],
    );
  }
}

class _SessionSettings extends StatelessWidget {
  const _SessionSettings();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxGlass(
      child: Column(
        children: [
          const _UseSeedButton(),
          Divider(
            height: 1,
            thickness: 0.5,
            indent: AppSpacing.lg,
            endIndent: AppSpacing.lg,
            color: c.glassBorder,
          ),
          const _SignOutButton(),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.items});
  final String title;
  final List<_SettingsItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            title,
            style: AppTypography.labelM.copyWith(
              color: c.textTertiary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        VxGlass(
          child: Column(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                items[i],
                if (i < items.length - 1)
                  Divider(
                    height: 1,
                    thickness: 0.5,
                    // Aligned with the label, past the icon (Apple style).
                    indent: AppSpacing.lg + 30 + AppSpacing.md,
                    color: c.glassBorder,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsItem extends StatelessWidget {
  const _SettingsItem({
    required this.icon,
    required this.label,
    required this.color,
    this.trailing,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: () {
        Haptics.selectionClick();
        onTap?.call();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            // Tinted glass tile (the app-wide icon style).
            VxGlyph(icon, color: color, size: 32),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyL.copyWith(color: c.textPrimary),
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Text(
                  trailing!,
                  style: AppTypography.bodyM.copyWith(color: c.textTertiary),
                ),
              ),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.ink(0.3)),
          ],
        ),
      ),
    );
  }
}

// ── Use seed ──────────────────────────────────────────────────────────────────

class _UseSeedButton extends ConsumerWidget {
  const _UseSeedButton();

  Future<void> _load(BuildContext context, WidgetRef ref) async {
    final confirmed = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      title: 'Cargar datos de ejemplo',
      message:
          'Se cargarán cuentas, transacciones, préstamos, suscripciones, '
          'metas y presupuestos de muestra. Los datos actuales serán '
          'reemplazados.',
      confirmLabel: 'Cargar',
    );

    if (confirmed != true || !context.mounted) return;
    Haptics.mediumImpact();
    await ref.read(accountsProvider.notifier).seed();
    await ref.read(transactionsProvider.notifier).seed();
    await ref.read(subscriptionsProvider.notifier).seed();
    await ref.read(goalsProvider.notifier).seed();
    await ref.read(budgetProvider.notifier).seed();
    await ref.read(loansProvider.notifier).seed();
    if (!context.mounted) return;
    final sc = context.colors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Datos de ejemplo cargados.',
          style: AppTypography.labelM.copyWith(color: sc.textPrimary),
        ),
        backgroundColor: sc.card,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () => _load(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Center(
          child: Text(
            'Cargar datos de ejemplo',
            style: AppTypography.bodyL.copyWith(color: AppColors.accent),
          ),
        ),
      ),
    );
  }
}

// ── Sign out ──────────────────────────────────────────────────────────────────

class _SignOutButton extends StatelessWidget {
  const _SignOutButton();

  Future<void> _confirm(BuildContext context) async {
    final confirmed = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: 'Cerrar sesión',
      message: '¿Seguro que quieres cerrar sesión?',
      confirmLabel: 'Cerrar sesión',
    );

    if (confirmed != true || !context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, a1, a2) => const LoginPage(),
        transitionsBuilder: (_, anim, a2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _confirm(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Center(
          child: Text(
            'Cerrar sesión',
            style: AppTypography.bodyL.copyWith(color: AppColors.negative),
          ),
        ),
      ),
    );
  }
}
