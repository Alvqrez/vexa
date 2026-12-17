import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/services/local_auth_service.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../shell/presentation/pages/main_shell.dart';
import '../../../../shared/design_system/vx_components.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _isRegistration = false;
  bool _loading = true;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final setup = await LocalAuthService.isAccountSetup();
    final email = await LocalAuthService.getAccountEmail();
    if (mounted) {
      setState(() {
        _isRegistration = !setup;
        _loading = false;
        if (email != null) _emailCtrl.text = email;
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMsg = 'Introduce un email válido');
      return;
    }
    if (pass.length < 4) {
      setState(
        () => _errorMsg = 'La contraseña debe tener al menos 4 caracteres',
      );
      return;
    }

    if (_isRegistration) {
      final confirm = _confirmCtrl.text;
      if (pass != confirm) {
        setState(() => _errorMsg = 'Las contraseñas no coinciden');
        return;
      }
      await LocalAuthService.setupAccount(email, pass);
      Haptics.mediumImpact();
      _goToApp();
    } else {
      final ok = await LocalAuthService.verifyAccount(email, pass);
      if (ok) {
        Haptics.mediumImpact();
        _goToApp();
      } else {
        Haptics.heavyImpact();
        setState(() => _errorMsg = 'Email o contraseña incorrectos');
        _passCtrl.clear();
      }
    }
  }

  void _goToApp() {
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, a1, a2) => const MainShell(),
        transitionsBuilder: (_, anim, a2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
      (route) => false,
    );
  }

  Future<void> _showForgotPassword() async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadiusL),
        ),
        title: Text(
          '¿Olvidaste tu contraseña?',
          style: AppTypography.headingS.copyWith(color: c.textPrimary),
        ),
        content: Text(
          'Esta app guarda tus datos solo en tu dispositivo. '
          'No hay forma de recuperar tu contraseña sin borrar los datos.\n\n'
          '⚠️ Si continúas, se eliminarán todas tus cuentas, transacciones y configuración.',
          style: AppTypography.bodyM.copyWith(
            color: c.textSecondary,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: AppTypography.labelM.copyWith(color: c.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Borrar todo y empezar',
              style: AppTypography.labelM.copyWith(
                color: AppColors.negative,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await LocalAuthService.wipeAll();
      await LocalPrefsService.clear();
      if (mounted) {
        setState(() {
          _isRegistration = true;
          _emailCtrl.clear();
          _passCtrl.clear();
          _confirmCtrl.clear();
          _errorMsg = null;
        });
      }
    }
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
                      const SizedBox(height: AppSpacing.xxl),
                      const VxLogoMark(),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        _isRegistration
                            ? 'Crea tu cuenta'
                            : 'Bienvenido de vuelta',
                        textAlign: TextAlign.center,
                        style: AppTypography.headingL.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _isRegistration
                            ? 'Configura tu acceso a Vexa. Todo se guarda solo en este dispositivo.'
                            : 'Inicia sesión para continuar.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyM.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      VxGlass(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            VxGlassField(
                              controller: _emailCtrl,
                              hint: 'tu@email.com',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              readOnly: !_isRegistration,
                              textInputAction: TextInputAction.next,
                            ),
                            const VxRowDivider(),
                            VxGlassField(
                              controller: _passCtrl,
                              hint: _isRegistration
                                  ? 'Contraseña (mínimo 4 caracteres)'
                                  : 'Contraseña',
                              icon: Icons.lock_outline_rounded,
                              obscure: _obscurePass,
                              error: _errorMsg != null,
                              onToggleObscure: () =>
                                  setState(() => _obscurePass = !_obscurePass),
                              onSubmitted: _isRegistration
                                  ? null
                                  : (_) => _submit(),
                            ),
                            if (_isRegistration) ...[
                              const VxRowDivider(),
                              VxGlassField(
                                controller: _confirmCtrl,
                                hint: 'Repite tu contraseña',
                                icon: Icons.lock_reset_rounded,
                                obscure: _obscureConfirm,
                                onToggleObscure: () => setState(
                                  () => _obscureConfirm = !_obscureConfirm,
                                ),
                                onSubmitted: (_) => _submit(),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (_errorMsg != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: AppColors.negative,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _errorMsg!,
                                style: AppTypography.labelM.copyWith(
                                  color: AppColors.negative,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: AppSpacing.xl),
                      VxPillButton(
                        label: _isRegistration ? 'Crear cuenta' : 'Entrar',
                        onTap: () {
                          setState(() => _errorMsg = null);
                          _submit();
                        },
                      ),
                      if (!_isRegistration) ...[
                        const SizedBox(height: AppSpacing.sm),
                        TextButton(
                          onPressed: _showForgotPassword,
                          child: Text(
                            '¿Olvidaste tu contraseña?',
                            style: AppTypography.labelM.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxl),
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
