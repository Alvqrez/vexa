import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../onboarding/presentation/pages/onboarding_page.dart';
import '../../../auth/presentation/pages/lock_screen_page.dart';
import '../../../shell/presentation/pages/main_shell.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/services/local_auth_service.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with TickerProviderStateMixin {
  // 1. The aurora fades in behind the tile the native splash left.
  // 2. The check draws itself.  3. "Vexa" fades in while the tile rises.
  late final AnimationController _lightCtrl;
  late final AnimationController _checkCtrl;
  late final AnimationController _textCtrl;
  late final AnimationController _exitCtrl;

  late final Animation<double> _check;
  late final Animation<double> _textOpacity;
  late final Animation<double> _rise;
  late final Animation<double> _exitOpacity;

  @override
  void initState() {
    super.initState();

    _lightCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _checkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _textCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _check = CurvedAnimation(parent: _checkCtrl, curve: Curves.easeInOutCubic);
    _textOpacity = CurvedAnimation(
      parent: _textCtrl,
      curve: const Interval(0.2, 1, curve: Curves.easeOut),
    );
    _rise = CurvedAnimation(parent: _textCtrl, curve: Curves.easeOutCubic);
    _exitOpacity = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _exitCtrl, curve: Curves.easeIn));

    _runSequence();
  }

  Future<void> _runSequence() async {
    try {
      final motion = await LocalPrefsService.getBool(
        'settings_animations',
        defaultValue: true,
      );
      if (!mounted) return;
      if (motion) {
        _lightCtrl.forward();
        await Future.delayed(const Duration(milliseconds: 180));
        await _checkCtrl.forward();
        Haptics.lightImpact();
        await Future.delayed(const Duration(milliseconds: 60));
        await _textCtrl.forward();
        await Future.delayed(const Duration(milliseconds: 720));
        await _exitCtrl.forward();
      } else {
        // Reduced motion: the finished mark at once, no drawing.
        _lightCtrl.value = 1;
        _checkCtrl.value = 1;
        _textCtrl.value = 1;
        await Future.delayed(const Duration(milliseconds: 600));
      }
      if (!mounted) return;

      final onboardingDone = await LocalPrefsService.getBool('onboarding_done');
      final savedSymbol = await LocalPrefsService.getString('currency_symbol');
      final savedCode = await LocalPrefsService.getString('currency_code');
      final savedTheme = await loadThemeMode();
      final savedAnimations = await LocalPrefsService.getBool(
        'settings_animations',
        defaultValue: true,
      );
      final savedHideAmounts = await LocalPrefsService.getBool(
        'settings_hide_amounts',
        defaultValue: false,
      );
      final savedHaptics = await LocalPrefsService.getBool(
        'settings_haptics',
        defaultValue: true,
      );

      // Static gates read outside Riverpod (haptics calls, route transitions,
      // deep money widgets).
      Haptics.enabled = savedHaptics;
      AppMotion.enabled = savedAnimations;
      AppPrivacy.hideAmounts = savedHideAmounts;

      if (!mounted) return;

      if (savedSymbol != null) {
        ref.read(currencySymbolProvider.notifier).state = savedSymbol;
      }
      if (savedCode != null) {
        ref.read(currencyCodeProvider.notifier).state = savedCode;
      }
      ref.read(themeModeProvider.notifier).state = savedTheme;
      ref.read(animationsEnabledProvider.notifier).state = savedAnimations;
      ref.read(hideAmountsProvider.notifier).state = savedHideAmounts;

      Widget destination;
      if (!onboardingDone) {
        destination = const OnboardingPage();
      } else if (await LocalAuthService.isAnyLockEnabled()) {
        destination = const LockScreenPage();
      } else {
        destination = const MainShell();
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (ctx, a1, a2) => destination,
          transitionsBuilder: (ctx, anim, a2, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 420),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('SplashPage._runSequence error: $e\n$stackTrace');
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Error'),
            content: Text('$e'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _lightCtrl.dispose();
    _checkCtrl.dispose();
    _textCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  /// Half the height of the wordmark block (gap + "Vexa" + subtitle): the
  /// tile starts this much lower, at the exact centre like the native image.
  static const double _riseBy = (26 + 42 + 6 + 11) / 2;

  @override
  Widget build(BuildContext context) {
    // Always dark, like the native splash it continues.
    return Theme(
      data: AppTheme.dark,
      child: Builder(builder: _buildDark),
    );
  }

  Widget _buildDark(BuildContext context) {
    final c = context.colors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.splashBase,
      ),
      child: Scaffold(
        backgroundColor: AppColors.splashBase,
        body: FadeTransition(
          opacity: _exitOpacity,
          // Full screen, so the mark sits at the exact centre where the
          // native splash left it (a bare Stack would shrink to the logo).
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              // The light of the chosen colour.
              Positioned.fill(
                child: FadeTransition(
                  opacity: _lightCtrl,
                  child: const Stack(
                    children: [VxBackdrop(anchor: VxAuroraAnchor.center)],
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: Listenable.merge([_checkCtrl, _textCtrl]),
                builder: (context, _) => Center(
                  child: Transform.translate(
                    offset: Offset(0, _riseBy * (1 - _rise.value)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VxLogoMark(
                          size: 92,
                          checkProgress: _check.value,
                          shadow: false,
                        ),
                        const SizedBox(height: 26),
                        Opacity(
                          opacity: _textOpacity.value,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Vexa',
                                style: TextStyle(
                                  fontFamily: AppTypography.displayFamily,
                                  fontSize: 42,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.8,
                                  height: 1.0,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'PERSONAL FINANCE',
                                style: TextStyle(
                                  fontFamily: AppTypography.displayFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 3.8,
                                  height: 1.0,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}
