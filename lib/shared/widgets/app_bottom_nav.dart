import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vexa_finance/core/utils/haptics.dart';

import '../../core/constants/app_curves.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/vexa_colors_ext.dart';
import '../../features/home/presentation/providers/home_provider.dart';
import '../design_system/vx_glass.dart';
import '../navigation/app_tabs.dart';

class _NavItem {
  const _NavItem(this.tab, this.label, this.icon, this.activeIcon);
  final int tab;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Floating liquid-glass tab capsule (iOS 26 style). A glass bubble slides
/// under the active tab with a spring; the active icon takes the accent.
/// The quick-add circle is a separate widget placed beside it by the shell.
class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({super.key});

  static const _items = [
    _NavItem(AppTab.home, 'Inicio', Icons.home_outlined, Icons.home_rounded),
    _NavItem(
      AppTab.wallet,
      'Cuentas',
      Icons.credit_card_outlined,
      Icons.credit_card_rounded,
    ),
    _NavItem(
      AppTab.investments,
      'Invertir',
      Icons.show_chart_rounded,
      Icons.show_chart_rounded,
    ),
    _NavItem(
      AppTab.plan,
      'Plan',
      Icons.donut_large_outlined,
      Icons.donut_large_rounded,
    ),
    _NavItem(
      AppTab.coach,
      'Coach',
      Icons.auto_awesome_outlined,
      Icons.auto_awesome_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final selected = ref.watch(selectedNavIndexProvider);
    final animated = ref.watch(animationsEnabledProvider);
    final index = _items.indexWhere((i) => i.tab == selected).clamp(0, 4);

    return VxGlass(
      role: VxGlassRole.chrome,
      radius: AppSpacing.bottomNavHeight / 2,
      strength: 1.55,
      child: SizedBox(
        height: AppSpacing.bottomNavHeight,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Stack(
            children: [
              // Sliding glass bubble under the active tab.
              AnimatedAlign(
                duration: animated
                    ? const Duration(milliseconds: 460)
                    : Duration.zero,
                curve: AppCurves.spring,
                alignment: Alignment(-1 + 2 * index / (_items.length - 1), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / _items.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [c.ink(0.20), c.ink(0.07)],
                      ),
                      border: Border(
                        top: BorderSide(color: c.ink(0.35), width: 0.8),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final item in _items)
                    Expanded(
                      child: _NavButton(
                        item: item,
                        active: item.tab == selected,
                        animated: animated,
                        onTap: () {
                          if (item.tab == selected) return;
                          Haptics.selectionClick();
                          ref.read(selectedNavIndexProvider.notifier).state =
                              item.tab;
                        },
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.active,
    required this.animated,
    required this.onTap,
  });

  final _NavItem item;
  final bool active;
  final bool animated;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = animated
        ? const Duration(milliseconds: 220)
        : Duration.zero;

    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: active ? 1.0 : 0.92,
              duration: duration,
              curve: AppCurves.pop,
              child: Icon(
                active ? item.activeIcon : item.icon,
                size: 22,
                color: active ? AppColors.accent : c.ink(0.74),
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: AppTypography.labelS.copyWith(
                fontSize: 10.5,
                height: 1.1,
                letterSpacing: 0,
                color: active ? c.textPrimary : c.ink(0.74),
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
