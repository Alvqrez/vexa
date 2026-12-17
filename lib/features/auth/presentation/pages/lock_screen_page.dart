import 'dart:async';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/services/local_auth_service.dart';
import '../../../shell/presentation/pages/main_shell.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../shared/design_system/vx_components.dart';

class LockScreenPage extends StatefulWidget {
  const LockScreenPage({super.key});

  @override
  State<LockScreenPage> createState() => _LockScreenPageState();
}

class _LockScreenPageState extends State<LockScreenPage>
    with SingleTickerProviderStateMixin {
  static const _maxAttempts = 5;
  static const _lockDuration = Duration(seconds: 30);

  final List<String> _digits = [];
  bool _usePassword = false;
  bool _hasPinEnabled = false;
  bool _hasPasswordEnabled = false;
  bool _error = false;
  bool _loading = true;
  int _failedAttempts = 0;
  DateTime? _lockUntil;
  Timer? _lockTimer;
  int _lockSecondsLeft = 0;
  late AnimationController _shakeCtrl;
  late Animation<double> _shakeAnim;
  final _passCtrl = TextEditingController();
  bool _obscure = true;

  bool get _isLockedOut =>
      _lockUntil != null && DateTime.now().isBefore(_lockUntil!);

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnim = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _shakeCtrl, curve: Curves.elasticIn));
    _init();
  }

  Future<void> _init() async {
    _hasPinEnabled = await LocalAuthService.isPinEnabled();
    _hasPasswordEnabled = await LocalAuthService.isPasswordEnabled();
    setState(() {
      _usePassword = !_hasPinEnabled && _hasPasswordEnabled;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _shakeCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _startLockTimer() {
    _lockTimer?.cancel();
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final left = _lockUntil!.difference(DateTime.now()).inSeconds;
      if (left <= 0) {
        _lockTimer?.cancel();
        setState(() {
          _lockUntil = null;
          _lockSecondsLeft = 0;
          _error = false;
        });
      } else {
        setState(() => _lockSecondsLeft = left);
      }
    });
  }

  void _registerFailure() {
    _failedAttempts++;
    if (_failedAttempts >= _maxAttempts) {
      _lockUntil = DateTime.now().add(_lockDuration);
      _lockSecondsLeft = _lockDuration.inSeconds;
      _failedAttempts = 0;
      _startLockTimer();
    }
  }

  void _addDigit(String d) {
    if (_digits.length >= 4 || _isLockedOut) return;
    Haptics.selectionClick();
    setState(() {
      _digits.add(d);
      _error = false;
    });
    if (_digits.length == 4) _verifyPin();
  }

  void _removeDigit() {
    if (_digits.isEmpty || _isLockedOut) return;
    Haptics.lightImpact();
    setState(() => _digits.removeLast());
  }

  Future<void> _verifyPin() async {
    final pin = _digits.join();
    final ok = await LocalAuthService.verifyPin(pin);
    if (ok) {
      _unlock();
    } else {
      Haptics.heavyImpact();
      _shakeCtrl.forward(from: 0);
      setState(() {
        _error = true;
        _digits.clear();
      });
      _registerFailure();
    }
  }

  Future<void> _verifyPassword() async {
    if (_isLockedOut) return;
    final ok = await LocalAuthService.verifyPassword(_passCtrl.text);
    if (ok) {
      _unlock();
    } else {
      Haptics.heavyImpact();
      _shakeCtrl.forward(from: 0);
      setState(() => _error = true);
      _passCtrl.clear();
      _registerFailure();
    }
  }

  void _unlock() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, a1, a2) => const MainShell(),
        transitionsBuilder: (_, anim, a2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  double _shakeOffset(double amplitude) {
    final t = _shakeAnim.value;
    return amplitude * (t < 0.5 ? t * 2 : (1 - t) * 2) * (_error ? -1 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) {
      return Scaffold(
        backgroundColor: c.background,
        body: const Stack(
          children: [
            VxPageBackground(),
            Center(child: CircularProgressIndicator()),
          ],
        ),
      );
    }

    final remaining = _maxAttempts - _failedAttempts;
    final status = _isLockedOut
        ? 'Demasiados intentos. Espera $_lockSecondsLeft s'
        : _error
        ? (_usePassword
              ? 'Contraseña incorrecta'
              : 'PIN incorrecto. $remaining intento${remaining == 1 ? '' : 's'} restante${remaining == 1 ? '' : 's'}')
        : 'Vexa está protegida';

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          const VxPageBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: AppSpacing.xl),
                      const VxLogoMark(
                        size: 76,
                        icon: Icons.lock_outline_rounded,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        _usePassword
                            ? 'Introduce tu contraseña'
                            : 'Introduce tu PIN',
                        style: AppTypography.headingM.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        status,
                        style: AppTypography.labelM.copyWith(
                          color: _isLockedOut || _error
                              ? AppColors.negative
                              : c.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      if (_usePassword) ...[
                        AnimatedBuilder(
                          animation: _shakeAnim,
                          builder: (_, child) => Transform.translate(
                            offset: Offset(_shakeOffset(8), 0),
                            child: child,
                          ),
                          child: VxGlass(
                            padding: EdgeInsets.zero,
                            tint: _error ? AppColors.negative : null,
                            child: VxGlassField(
                              controller: _passCtrl,
                              hint: 'Contraseña',
                              icon: Icons.lock_outline_rounded,
                              obscure: _obscure,
                              autofocus: true,
                              error: _error,
                              onToggleObscure: () =>
                                  setState(() => _obscure = !_obscure),
                              onSubmitted: (_) => _verifyPassword(),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        VxPillButton(
                          label: 'Entrar',
                          onTap: _isLockedOut ? null : _verifyPassword,
                        ),
                      ] else ...[
                        AnimatedBuilder(
                          animation: _shakeAnim,
                          builder: (_, child) => Transform.translate(
                            offset: Offset(_shakeOffset(12), 0),
                            child: child,
                          ),
                          child: Semantics(
                            label: '${_digits.length} de 4 dígitos',
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(4, (i) {
                                final filled = i < _digits.length;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                  ),
                                  child: AnimatedContainer(
                                    duration: AppMotion.enabled
                                        ? const Duration(milliseconds: 150)
                                        : Duration.zero,
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: filled
                                          ? (_error
                                                ? AppColors.negative
                                                : c.textPrimary)
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: filled
                                            ? Colors.transparent
                                            : c.ink(0.35),
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxl),
                        _Keypad(
                          onDigit: _addDigit,
                          onDelete: _removeDigit,
                          enabled: !_isLockedOut,
                        ),
                      ],

                      const SizedBox(height: AppSpacing.lg),
                      if (_hasPinEnabled && _hasPasswordEnabled)
                        TextButton(
                          onPressed: () => setState(() {
                            _usePassword = !_usePassword;
                            _digits.clear();
                            _error = false;
                            _passCtrl.clear();
                          }),
                          child: Text(
                            _usePassword ? 'Usar PIN' : 'Usar contraseña',
                            style: AppTypography.labelL.copyWith(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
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

// ── Keypad ────────────────────────────────────────────────────────────────────

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onDigit,
    required this.onDelete,
    required this.enabled,
  });
  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;
  final bool enabled;

  static const _gap = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    Widget row(List<String> keys) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          _KeyButton(
            label: keys[i],
            onTap: enabled ? () => onDigit(keys[i]) : null,
          ),
        ],
      ],
    );
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Column(
        children: [
          row(const ['1', '2', '3']),
          const SizedBox(height: AppSpacing.md),
          row(const ['4', '5', '6']),
          const SizedBox(height: AppSpacing.md),
          row(const ['7', '8', '9']),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: _KeyButton.size),
              const SizedBox(width: _gap),
              _KeyButton(
                label: '0',
                onTap: enabled ? () => onDigit('0') : null,
              ),
              const SizedBox(width: _gap),
              _DeleteButton(onDelete: enabled ? onDelete : null),
            ],
          ),
        ],
      ),
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  static const double size = 74;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxPressable(
      semanticLabel: label,
      onTap: onTap,
      child: VxGlass(
        role: VxGlassRole.control,
        shape: BoxShape.circle,
        shadow: false,
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Text(
              label,
              style: AppTypography.headingM.copyWith(
                color: c.textPrimary,
                fontSize: 28,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton({required this.onDelete});
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return VxPressable(
      semanticLabel: 'Borrar dígito',
      onTap: onDelete,
      child: SizedBox.square(
        dimension: _KeyButton.size,
        child: Center(
          child: Icon(
            Icons.backspace_outlined,
            size: 24,
            color: context.colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
