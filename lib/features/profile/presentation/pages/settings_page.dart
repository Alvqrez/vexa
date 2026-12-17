import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_accent.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/providers/appearance_provider.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/providers/isar_provider.dart';
import '../../../../core/data/isar_service.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/utils/export_utils.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../gamification/presentation/providers/gamification_provider.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';
import '../../../wallet/presentation/providers/subcategories_provider.dart';
import '../../../goals/presentation/providers/goals_provider.dart';
import '../../../budget/presentation/providers/budget_provider.dart';
import '../../../subscriptions/presentation/providers/subscriptions_provider.dart';
import '../../../loans/presentation/providers/loans_provider.dart';
import '../../../../core/services/local_auth_service.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../../../splash/presentation/pages/splash_page.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;

  bool _haptics = true;
  bool _analytics = false;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..revealForward();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final haptics = await LocalPrefsService.getBool(
      'settings_haptics',
      defaultValue: true,
    );
    final analytics = await LocalPrefsService.getBool(
      'settings_analytics',
      defaultValue: false,
    );
    if (!mounted) return;
    setState(() {
      _haptics = haptics;
      _analytics = analytics;
    });
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, int total, Widget child) {
    final start = i / total * 0.5;
    final end = (start + 0.6).clamp(0.0, 1.0);
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _stagger,
        curve: Interval(start, end, curve: AppCurves.gentle),
      ),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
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

  void _showComingSoon() {
    final c = context.colors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Selección de idioma disponible próximamente.',
          style: AppTypography.labelM.copyWith(color: c.textPrimary),
        ),
        backgroundColor: c.card,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
      ),
    );
  }

  Future<void> _showResetConfirm() async {
    final c = context.colors;
    final confirmed = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: 'Reiniciar todos los datos',
      message:
          'Se eliminarán todas tus transacciones, metas, presupuestos y '
          'suscripciones, y se restaurarán las cuentas a sus valores '
          'iniciales. Esta acción no se puede deshacer.',
      confirmLabel: 'Reiniciar',
    );

    if (confirmed != true || !mounted) return;
    Haptics.heavyImpact();

    await ref.read(transactionsProvider.notifier).reset();
    await ref.read(streakProvider.notifier).reset();
    await ref.read(goalsProvider.notifier).reset();
    await ref.read(budgetProvider.notifier).reset();
    await ref.read(subscriptionsProvider.notifier).reset();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Datos reiniciados correctamente.',
          style: AppTypography.labelM.copyWith(color: c.textPrimary),
        ),
        backgroundColor: c.card,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
      ),
    );
  }

  Future<void> _showDeleteConfirm() async {
    final confirmed = await showVxNotice(
      context,
      kind: VxNoticeKind.warning,
      destructive: true,
      title: 'Eliminar cuenta',
      message:
          'Esta acción es irreversible. Se borrarán todos tus datos y '
          'volverás a la pantalla inicial.',
      confirmLabel: 'Eliminar',
    );

    if (confirmed != true || !mounted) return;
    Haptics.heavyImpact();

    try {
      // Reset in-memory state for notifiers that have reset()
      await ref.read(transactionsProvider.notifier).reset();
      await ref.read(streakProvider.notifier).reset();
      await ref.read(goalsProvider.notifier).reset();
      await ref.read(budgetProvider.notifier).reset();
      await ref.read(subscriptionsProvider.notifier).reset();
      // Invalidate providers that lack reset() — forces fresh instance on next use
      ref.invalidate(loansProvider);
      ref.invalidate(walletCategoriesProvider);
      ref.invalidate(subcategoriesProvider);

      // Clear ALL Isar collections atomically
      final isar = ref.read(isarProvider);
      await isar.writeTxn(() async {
        await isar.isarTransactions.clear();
        await isar.isarLoans.clear();
        await isar.isarWalletCategorys.clear();
        await isar.isarSubcategorys.clear();
        await isar.isarSubscriptions.clear();
        await isar.isarFinancialGoals.clear();
        await isar.isarBudgetItems.clear();
        await isar.isarAccounts.clear();
      });

      // Wipe all local prefs (clears onboarding_done, transactions_seeded, currency, etc.)
      await LocalPrefsService.clear();
      // Wipe auth credentials so the login screen shows registration, not sign-in
      await LocalAuthService.wipeAll();

      // Delete profile photo file so it doesn't get auto-restored
      try {
        final dir = await getApplicationDocumentsDirectory();
        final photo = File('${dir.path}/profile_photo.jpg');
        if (photo.existsSync()) await photo.delete();
      } catch (_) {}

      // Clear profile notifier state (keeps photo from reappearing in-session)
      await ref.read(userProfileProvider.notifier).clearProfile();
    } catch (e) {
      if (!mounted) return;
      await showVxCannot(
        context,
        title: 'No se pudieron borrar los datos',
        message: 'Algo falló al eliminar tus datos. Inténtalo de nuevo.',
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (ctx, anim, _) => const SplashPage(),
        transitionsBuilder: (ctx, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          _SettingsBg(),
          SafeArea(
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
                      _reveal(
                        0,
                        5,
                        const _SubPageHeader(title: 'Configuración'),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // Apariencia
                      _reveal(
                        1,
                        5,
                        _SettingsSection(
                          title: 'Apariencia',
                          items: [
                            _ThemeSelectorItem(
                              current: ref.watch(themeModeProvider),
                              onSelect: (mode) {
                                Haptics.selectionClick();
                                ref.read(themeModeProvider.notifier).state =
                                    mode;
                                saveThemeMode(mode);
                              },
                            ),
                            const _AccentItem(),
                            const _VisualQualityItem(),
                            const _HomeCoverItem(),
                            _ActionItem(
                              icon: Icons.language_rounded,
                              color: AppColors.catTransport,
                              title: 'Idioma',
                              trailing: 'Próximamente',
                              onTap: _showComingSoon,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Accesibilidad
                      _reveal(
                        2,
                        5,
                        _SettingsSection(
                          title: 'Accesibilidad',
                          items: [
                            _ToggleItem(
                              icon: Icons.vibration_rounded,
                              color: AppColors.catEntertainment,
                              title: 'Vibración y hápticos',
                              subtitle: 'Feedback táctil en acciones.',
                              value: _haptics,
                              onChanged: (v) {
                                Haptics.enabled = v; // gate before the click
                                Haptics.selectionClick();
                                setState(() => _haptics = v);
                                LocalPrefsService.setBool(
                                  'settings_haptics',
                                  v,
                                );
                              },
                            ),
                            _ToggleItem(
                              icon: Icons.animation_rounded,
                              color: AppColors.catShopping,
                              title: 'Animaciones',
                              subtitle: 'Transiciones y efectos visuales.',
                              value: ref.watch(animationsEnabledProvider),
                              onChanged: (v) {
                                Haptics.selectionClick();
                                AppMotion.enabled =
                                    v; // static mirror for routes
                                ref
                                        .read(
                                          animationsEnabledProvider.notifier,
                                        )
                                        .state =
                                    v;
                                LocalPrefsService.setBool(
                                  'settings_animations',
                                  v,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Privacidad
                      _reveal(
                        3,
                        5,
                        _SettingsSection(
                          title: 'Privacidad y datos',
                          items: [
                            _ToggleItem(
                              icon: Icons.visibility_off_outlined,
                              color: AppColors.negative,
                              title: 'Ocultar montos',
                              subtitle:
                                  'Muestra asteriscos en lugar de valores.',
                              value: ref.watch(hideAmountsProvider),
                              onChanged: (v) {
                                Haptics.selectionClick();
                                AppPrivacy.hideAmounts = v; // static mirror
                                ref.read(hideAmountsProvider.notifier).state =
                                    v;
                                LocalPrefsService.setBool(
                                  'settings_hide_amounts',
                                  v,
                                );
                              },
                            ),
                            _ToggleItem(
                              icon: Icons.analytics_outlined,
                              color: c.textSecondary,
                              title: 'Enviar analíticas',
                              subtitle:
                                  'Ayuda a mejorar Vexa de forma anónima.',
                              value: _analytics,
                              onChanged: (v) {
                                Haptics.selectionClick();
                                setState(() => _analytics = v);
                                LocalPrefsService.setBool(
                                  'settings_analytics',
                                  v,
                                );
                              },
                            ),
                            _ActionItem(
                              icon: Icons.download_outlined,
                              color: AppColors.emerald,
                              title: 'Exportar mis datos (CSV)',
                              onTap: () async {
                                final txns = ref.read(transactionsProvider);
                                final accs = ref.read(accountsProvider);
                                final cats = ref.read(walletCategoriesProvider);
                                final subs = ref.read(subcategoriesProvider);
                                final count = await ExportUtils.copyToClipboard(
                                  txns,
                                  accounts: accs,
                                  categories: cats,
                                  subcategories: subs,
                                );
                                if (!context.mounted) return;
                                final sc = context.colors;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '$count transacciones copiadas al portapapeles.',
                                      style: AppTypography.labelM.copyWith(
                                        color: sc.textPrimary,
                                      ),
                                    ),
                                    backgroundColor: sc.card,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.cardRadius,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Zona peligrosa
                      _reveal(
                        4,
                        5,
                        VxSettingsSection(
                          title: 'Zona de cuidado',
                          footer:
                              'Reiniciar borra movimientos, metas, presupuestos y '
                              'suscripciones, y deja las cuentas en sus valores '
                              'iniciales. No se puede deshacer.',
                          children: [
                            VxSettingsRow(
                              icon: Icons.restart_alt_rounded,
                              color: AppColors.warning,
                              label: 'Reiniciar todos los datos',
                              onTap: _showResetConfirm,
                            ),
                            VxSettingsRow(
                              icon: Icons.delete_outline_rounded,
                              label: 'Eliminar cuenta',
                              destructive: true,
                              onTap: _showDeleteConfirm,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxxl),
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

// ── Section widget ────────────────────────────────────────────────────────────

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.items});
  final String title;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) =>
      VxSettingsSection(title: title, children: items);
}

// ── Color (fondo + acento) ────────────────────────────────────────────────────

class _AccentItem extends ConsumerWidget {
  const _AccentItem();

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    AccentChoice choice,
  ) async {
    if (choice == AccentChoice.photo &&
        !ref.read(homeCoverProvider).showsPhoto) {
      await showVxNotice(
        context,
        kind: VxNoticeKind.info,
        title: 'Primero elige una foto',
        message:
            'Para tomar el color de tu foto, ponla como Portada de Inicio '
            '(aquí abajo). Vexa usará su tono principal.',
      );
      return;
    }
    Haptics.selectionClick();
    await ref.read(accentProvider.notifier).choose(choice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final accent = ref.watch(accentProvider);
    final cover = ref.watch(homeCoverProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(Icons.palette_outlined, color: AppColors.accent),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Color',
                      style: AppTypography.labelL.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fondo y botones · ${accent.choice.label}',
                      style: AppTypography.labelS.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            key: const Key('accent-choices'),
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final choice in AccentChoice.values)
                _AccentSwatch(
                  choice: choice,
                  color: choice.preset ?? accent.photoColor,
                  photoPath: choice == AccentChoice.photo && cover.showsPhoto
                      ? cover.photoPath
                      : null,
                  selected: accent.choice == choice,
                  onTap: () => _choose(context, ref, choice),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.choice,
    required this.color,
    required this.photoPath,
    required this.selected,
    required this.onTap,
  });

  final AccentChoice choice;
  final Color? color;
  final String? photoPath;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isPhoto = choice == AccentChoice.photo;
    final path = photoPath;
    final fill = color ?? c.ink(0.10);
    return VxPressable(
      onTap: onTap,
      semanticLabel: 'Color ${choice.label}${selected ? ', elegido' : ''}',
      child: AnimatedContainer(
        duration: AppMotion.enabled
            ? const Duration(milliseconds: 220)
            : Duration.zero,
        width: 38,
        height: 38,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? c.textPrimary : Colors.transparent,
            width: 2,
          ),
        ),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isPhoto && path != null)
                Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  cacheWidth: 96,
                  errorBuilder: (_, _, _) => ColoredBox(color: fill),
                )
              else
                ColoredBox(color: isPhoto ? c.ink(0.10) : fill),
              if (isPhoto)
                Center(
                  child: Icon(
                    Icons.photo_outlined,
                    size: 16,
                    color: path != null ? Colors.white : c.textTertiary,
                  ),
                )
              else if (selected)
                Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: fill.computeLuminance() > 0.55
                      ? Colors.black87
                      : Colors.white,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Calidad visual ────────────────────────────────────────────────────────────

class _VisualQualityItem extends ConsumerWidget {
  const _VisualQualityItem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final q = ref.watch(visualQualityProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(Icons.blur_on_rounded, color: AppColors.accent),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calidad visual',
                      style: AppTypography.labelL.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q.description,
                      style: AppTypography.labelS.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          VxSegmented<VisualQuality>(
            key: const Key('visual-quality'),
            segments: [for (final v in VisualQuality.values) (v, v.label)],
            selected: q,
            onChanged: (v) => ref.read(visualQualityProvider.notifier).set(v),
          ),
        ],
      ),
    );
  }
}

// ── Portada de Inicio ─────────────────────────────────────────────────────────

class _HomeCoverItem extends ConsumerWidget {
  const _HomeCoverItem();

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      await ref.read(homeCoverProvider.notifier).usePhoto(picked.path);
    } catch (e) {
      if (!context.mounted) return;
      await showVxCannot(
        context,
        title: 'No se pudo usar la foto',
        message: 'Prueba con otra imagen de tu galería.',
      );
    }
  }

  void _open(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) {
        final c = ctx.colors;
        final cover = ref.read(homeCoverProvider);
        Widget option(
          IconData icon,
          String title,
          String sub,
          bool selected,
          VoidCallback onTap,
        ) => VxListRow(
          leading: VxGlyph(icon, color: c.textPrimary),
          title: title,
          subtitle: sub,
          trailing: selected
              ? Icon(Icons.check_rounded, color: AppColors.accent)
              : null,
          onTap: onTap,
        );
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: VxSheetSurface(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Portada de Inicio',
                    style: AppTypography.headingM.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'La foto se guarda solo en tu teléfono.',
                    style: AppTypography.bodyS.copyWith(color: c.textTertiary),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  option(
                    Icons.gradient_rounded,
                    'Arte de Vexa',
                    'Luz suave con el color de la app',
                    !cover.showsPhoto,
                    () {
                      Navigator.of(ctx).pop();
                      ref.read(homeCoverProvider.notifier).useArt();
                    },
                  ),
                  option(
                    Icons.photo_outlined,
                    cover.showsPhoto ? 'Cambiar foto' : 'Elegir foto',
                    'Se oscurece para que se lean los montos',
                    cover.showsPhoto,
                    () {
                      Navigator.of(ctx).pop();
                      _pick(context, ref);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final cover = ref.watch(homeCoverProvider);
    return InkWell(
      key: const Key('home-cover'),
      onTap: () => _open(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            VxGlyph(Icons.wallpaper_rounded, color: AppColors.accent),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Portada de Inicio',
                    style: AppTypography.labelL.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Arte de Vexa o una foto tuya',
                    style: AppTypography.labelS.copyWith(color: c.textTertiary),
                  ),
                ],
              ),
            ),
            Text(
              cover.showsPhoto ? 'Foto' : 'Arte',
              style: AppTypography.labelM.copyWith(color: c.textSecondary),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: c.textTertiary, size: 20),
          ],
        ),
      ),
    );
  }
}

// ── Theme selector item ───────────────────────────────────────────────────────

class _ThemeSelectorItem extends StatelessWidget {
  const _ThemeSelectorItem({required this.current, required this.onSelect});
  final ThemeMode current;
  final ValueChanged<ThemeMode> onSelect;

  static const _options = [
    (
      mode: ThemeMode.system,
      label: 'Sistema',
      icon: Icons.brightness_auto_rounded,
    ),
    (mode: ThemeMode.light, label: 'Claro', icon: Icons.light_mode_outlined),
    (mode: ThemeMode.dark, label: 'Oscuro', icon: Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(
                Icons.palette_outlined,
                color: AppColors.petroleum,
                size: 36,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tema',
                      style: AppTypography.labelL.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Claro, oscuro o el del sistema.',
                      style: AppTypography.labelS.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            decoration: BoxDecoration(
              color: c.glass,
              borderRadius: BorderRadius.circular(AppSpacing.md),
              border: Border.all(color: c.glassBorder, width: 0.5),
            ),
            padding: const EdgeInsets.all(3),
            child: Row(
              children: [
                for (final o in _options)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onSelect(o.mode),
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: current == o.mode
                              ? c.ink(0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppSpacing.sm),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              o.icon,
                              size: 16,
                              color: current == o.mode
                                  ? AppColors.emerald
                                  : c.textTertiary,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              o.label,
                              style: AppTypography.labelS.copyWith(
                                color: current == o.mode
                                    ? AppColors.emerald
                                    : c.textSecondary,
                                fontWeight: current == o.mode
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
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

// ── Toggle item ───────────────────────────────────────────────────────────────

class _ToggleItem extends StatelessWidget {
  const _ToggleItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => VxSettingsRow(
    icon: icon,
    color: color,
    label: title,
    subtitle: subtitle,
    trailing: Switch.adaptive(
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: AppColors.accent,
    ),
  );
}

// ── Action item ───────────────────────────────────────────────────────────────

class _ActionItem extends StatelessWidget {
  const _ActionItem({
    required this.icon,
    required this.color,
    required this.title,
    this.trailing,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => VxSettingsRow(
    icon: icon,
    color: color,
    label: title,
    value: trailing,
    onTap: onTap,
  );
}

// ── Shared ────────────────────────────────────────────────────────────────────

class _SubPageHeader extends StatelessWidget {
  const _SubPageHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) =>
      VxPageHeader(title: title, padding: EdgeInsets.zero);
}

class _SettingsBg extends StatelessWidget {
  const _SettingsBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}
