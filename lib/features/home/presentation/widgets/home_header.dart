import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'notifications_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../gamification/presentation/providers/gamification_provider.dart';
import '../../../gamification/presentation/pages/streak_page.dart';
import '../pages/all_transactions_page.dart';
import '../../../../shared/design_system/vx_glass.dart';

/// Inicio top bar: avatar (→ Perfil y ajustes), global search, streak and
/// notifications — all on glass so they read over the cover.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final streak = ref.watch(currentStreakProvider);
    const flameColor = Color(0xFFFF8A3D);

    return Row(
      children: [
        const _AvatarButton(),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: VxPressable(
            scale: 0.98,
            semanticLabel: 'Buscar movimientos',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AllTransactionsPage()),
            ),
            child: VxGlass(
              role: VxGlassRole.control,
              radius: 20,
              shadow: false,
              child: SizedBox(
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 14),
                    Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: c.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Buscar',
                      style: AppTypography.bodyM.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        VxPressable(
          semanticLabel: 'Racha de $streak días',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const StreakPage())),
          child: VxGlass(
            role: VxGlassRole.control,
            radius: 20,
            shadow: false,
            child: SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      size: 16,
                      color: flameColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$streak',
                      style: AppTypography.labelL.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const _NotificationButton(),
      ],
    );
  }
}

// ── Notification button with dropdown ────────────────────────────────────────

class _NotificationButton extends ConsumerWidget {
  const _NotificationButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final count = ref.watch(activeNoticesProvider).length;
    return VxPressable(
      onTap: () => showNotificationsSheet(context),
      semanticLabel: count == 0
          ? 'Notificaciones'
          : 'Notificaciones, $count sin revisar',
      child: VxGlass(
        role: VxGlassRole.control,
        shape: BoxShape.circle,
        shadow: false,
        child: SizedBox.square(
          dimension: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                color: c.textPrimary,
                size: 20,
              ),
              if (count > 0)
                Positioned(
                  top: 9,
                  right: 10,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Avatar button → Profile page ─────────────────────────────────────────────

class _AvatarButton extends ConsumerWidget {
  const _AvatarButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final path = profile.photoPath;
    final file = path != null ? File(path) : null;
    final hasPhoto = file != null && file.existsSync();

    return VxPressable(
      semanticLabel: 'Perfil y ajustes',
      onTap: () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const ProfilePage()));
      },
      child: ClipOval(
        child: SizedBox(
          width: 40,
          height: 40,
          child: hasPhoto
              ? Image.file(
                  file,
                  fit: BoxFit.cover,
                  // Decode near display size (x2: a landscape photo still fills the circle).
                  cacheWidth: (80 * MediaQuery.devicePixelRatioOf(context))
                      .round(),
                )
              : Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.accent, AppColors.accentDim],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      profile.initial,
                      style: AppTypography.labelL.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
