import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:vexa_finance/shared/design_system/vx_dialogs.dart';
import 'package:vexa_finance/shared/design_system/vx_forms.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/services/local_auth_service.dart';

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;

  bool _pinEnabled = false;
  bool _passwordEnabled = false;
  bool _biometricEnabled = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..revealForward();
    _load();
  }

  Future<void> _load() async {
    final pin = await LocalAuthService.isPinEnabled();
    final pass = await LocalAuthService.isPasswordEnabled();
    final bio = await LocalAuthService.isBiometricEnabled();
    setState(() {
      _pinEnabled = pin;
      _passwordEnabled = pass;
      _biometricEnabled = bio;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, int total, Widget child) {
    final start = (i / total * 0.5).clamp(0.0, 1.0);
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

  bool get _anyActive => _pinEnabled || _passwordEnabled || _biometricEnabled;

  // ── PIN ──────────────────────────────────────────────────────────────────────

  Future<void> _onPinToggle(bool value) async {
    if (value) {
      final ok = await _showPinSetup();
      if (ok == true) setState(() => _pinEnabled = true);
    } else {
      final ok = await _confirmDisable('PIN');
      if (ok == true) {
        await LocalAuthService.disablePin();
        setState(() => _pinEnabled = false);
      }
    }
  }

  Future<bool?> _showPinSetup() =>
      showVxSheet<bool>(context, (_) => const _PinSetupSheet());

  // ── Password ─────────────────────────────────────────────────────────────────

  Future<void> _onPasswordToggle(bool value) async {
    if (value) {
      final ok = await _showPasswordSetup();
      if (ok == true) setState(() => _passwordEnabled = true);
    } else {
      final ok = await _confirmDisable('contraseña');
      if (ok == true) {
        await LocalAuthService.disablePassword();
        setState(() => _passwordEnabled = false);
      }
    }
  }

  Future<bool?> _showPasswordSetup() =>
      showVxSheet<bool>(context, (_) => const _PasswordSetupSheet());

  // ── Change ────────────────────────────────────────────────────────────────────

  Future<void> _changePin() async {
    if (!_pinEnabled) return;
    await showVxSheet<bool>(
      context,
      (_) => const _PinSetupSheet(isChange: true),
    );
  }

  Future<void> _changePassword() async {
    if (!_passwordEnabled) return;
    await showVxSheet<bool>(
      context,
      (_) => const _PasswordSetupSheet(isChange: true),
    );
  }

  // ── Biometric ─────────────────────────────────────────────────────────────────

  Future<void> _onBiometricToggle(bool value) async {
    Haptics.selectionClick();
    await LocalAuthService.setBiometric(value);
    setState(() => _biometricEnabled = value);
  }

  // ── Confirm disable ───────────────────────────────────────────────────────────

  Future<bool?> _confirmDisable(String what) => showVxNotice(
    context,
    kind: VxNoticeKind.warning,
    destructive: true,
    title: 'Desactivar $what',
    message:
        '¿Seguro que quieres desactivar el $what? La app quedará sin '
        'protección.',
    confirmLabel: 'Desactivar',
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) {
      return Scaffold(
        backgroundColor: c.background,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          _ProfileSubBg(),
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
                      _reveal(0, 4, const _SubPageHeader(title: 'Seguridad')),
                      const SizedBox(height: AppSpacing.xxl),

                      // Status banner
                      _reveal(
                        1,
                        4,
                        VxSurface(
                          child: Row(
                            children: [
                              VxGlyph(
                                _anyActive
                                    ? Icons.verified_user_rounded
                                    : Icons.shield_outlined,
                                color: _anyActive
                                    ? AppColors.positive
                                    : AppColors.warning,
                                size: 48,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _anyActive
                                          ? 'App protegida'
                                          : 'Sin protección',
                                      style: AppTypography.headingS.copyWith(
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _anyActive
                                          ? 'Al menos una medida de seguridad está activa.'
                                          : 'Activa un PIN o una contraseña para proteger tu app.',
                                      style: AppTypography.bodyS.copyWith(
                                        color: c.textSecondary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Options card
                      _reveal(
                        2,
                        4,
                        VxGlass(
                          child: Column(
                            children: [
                              _SecurityToggle(
                                icon: Icons.fingerprint_rounded,
                                color: AppColors.petroleum,
                                title: 'Autenticación biométrica',
                                subtitle: 'Usa huella o Face ID al entrar.',
                                value: _biometricEnabled,
                                onChanged: _onBiometricToggle,
                              ),
                              _divider(c),
                              _SecurityToggle(
                                icon: Icons.pin_outlined,
                                color: AppColors.catTransport,
                                title: 'PIN de acceso',
                                subtitle: _pinEnabled
                                    ? 'Activo — se solicita al abrir la app.'
                                    : 'Desactivado.',
                                value: _pinEnabled,
                                onChanged: _onPinToggle,
                              ),
                              if (_pinEnabled) ...[
                                _divider(c),
                                _SecurityAction(
                                  icon: Icons.edit_rounded,
                                  color: AppColors.catTransport,
                                  title: 'Cambiar PIN',
                                  subtitle: 'Actualiza tu código de acceso.',
                                  onTap: _changePin,
                                ),
                              ],
                              _divider(c),
                              _SecurityToggle(
                                icon: Icons.lock_outline_rounded,
                                color: AppColors.warning,
                                title: 'Contraseña',
                                subtitle: _passwordEnabled
                                    ? 'Activa — se solicita al abrir la app.'
                                    : 'Desactivada.',
                                value: _passwordEnabled,
                                onChanged: _onPasswordToggle,
                              ),
                              if (_passwordEnabled) ...[
                                _divider(c),
                                _SecurityAction(
                                  icon: Icons.edit_rounded,
                                  color: AppColors.warning,
                                  title: 'Cambiar contraseña',
                                  subtitle: 'Actualiza tu contraseña.',
                                  onTap: _changePassword,
                                ),
                              ],
                            ],
                          ),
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

  Widget _divider(VexaColors c) =>
      const VxRowDivider(indent: AppSpacing.lg + 32 + AppSpacing.md);
}

// ── PIN Setup Sheet ───────────────────────────────────────────────────────────

class _PinSetupSheet extends StatefulWidget {
  const _PinSetupSheet({this.isChange = false});
  final bool isChange;

  @override
  State<_PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<_PinSetupSheet> {
  final List<String> _digits = [];
  List<String>? _firstPin;
  String _step = 'enter'; // 'enter' | 'confirm'
  bool _error = false;

  void _addDigit(String d) {
    if (_digits.length >= 4) return;
    Haptics.selectionClick();
    setState(() {
      _digits.add(d);
      _error = false;
    });
    if (_digits.length == 4) _next();
  }

  void _removeDigit() {
    if (_digits.isEmpty) return;
    Haptics.lightImpact();
    setState(() => _digits.removeLast());
  }

  Future<void> _next() async {
    if (_step == 'enter') {
      setState(() {
        _firstPin = List.from(_digits);
        _digits.clear();
        _step = 'confirm';
      });
    } else {
      if (_digits.join() == _firstPin!.join()) {
        await LocalAuthService.setPin(_digits.join());
        Haptics.mediumImpact();
        if (mounted) Navigator.of(context).pop(true);
      } else {
        Haptics.heavyImpact();
        setState(() {
          _error = true;
          _digits.clear();
          _firstPin = null;
          _step = 'enter';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxFormSheet(
      title: _step == 'enter'
          ? (widget.isChange ? 'Nuevo PIN' : 'Elige un PIN')
          : 'Confirma el PIN',
      subtitle: _error
          ? null
          : _step == 'enter'
          ? 'Introduce 4 dígitos'
          : 'Vuelve a escribirlo para confirmar',
      children: [
        Center(
          child: VxGlyph(
            Icons.dialpad_rounded,
            color: AppColors.accent,
            size: 64,
          ),
        ),
        if (_error)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'Los PINs no coinciden. Inténtalo de nuevo.',
              textAlign: TextAlign.center,
              style: AppTypography.labelM.copyWith(color: AppColors.negative),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        Semantics(
          label: '${_digits.length} de 4 dígitos',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (i) {
              final filled = i < _digits.length;
              final ink = _error ? AppColors.negative : c.textPrimary;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? ink : Colors.transparent,
                    border: Border.all(
                      color: filled ? Colors.transparent : c.ink(0.35),
                      width: 1.5,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        _Keypad(onDigit: _addDigit, onDelete: _removeDigit),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}

// ── Password Setup Sheet ──────────────────────────────────────────────────────

class _PasswordSetupSheet extends StatefulWidget {
  const _PasswordSetupSheet({this.isChange = false});
  final bool isChange;

  @override
  State<_PasswordSetupSheet> createState() => _PasswordSetupSheetState();
}

class _PasswordSetupSheetState extends State<_PasswordSetupSheet> {
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscure1 = true;
  bool _obscure2 = true;
  String? _errorMsg;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pass = _passCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();
    if (pass.length < 4) {
      setState(() => _errorMsg = 'Mínimo 4 caracteres');
      return;
    }
    if (pass != confirm) {
      setState(() => _errorMsg = 'Las contraseñas no coinciden');
      return;
    }
    await LocalAuthService.setPassword(pass);
    Haptics.mediumImpact();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return VxFormSheet(
      title: widget.isChange ? 'Nueva contraseña' : 'Elige una contraseña',
      subtitle: 'Mínimo 4 caracteres. Se guarda solo en este dispositivo.',
      primaryLabel: 'Guardar contraseña',
      onPrimary: _submit,
      children: [
        Center(
          child: VxGlyph(
            Icons.password_rounded,
            color: AppColors.accent,
            size: 64,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        VxGlass(
          role: VxGlassRole.card,
          radius: AppRadii.lg,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              VxGlassField(
                controller: _passCtrl,
                hint: 'Contraseña',
                icon: Icons.lock_outline_rounded,
                obscure: _obscure1,
                onToggleObscure: () => setState(() => _obscure1 = !_obscure1),
                textInputAction: TextInputAction.next,
                autofocus: true,
              ),
              const VxRowDivider(indent: 52),
              VxGlassField(
                controller: _confirmCtrl,
                hint: 'Confirmar contraseña',
                icon: Icons.lock_outline_rounded,
                obscure: _obscure2,
                onToggleObscure: () => setState(() => _obscure2 = !_obscure2),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        if (_errorMsg != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              _errorMsg!,
              textAlign: TextAlign.center,
              style: AppTypography.labelM.copyWith(color: AppColors.negative),
            ),
          ),
      ],
    );
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────

class _SecurityToggle extends StatelessWidget {
  const _SecurityToggle({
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

class _SecurityAction extends StatelessWidget {
  const _SecurityAction({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => VxSettingsRow(
    icon: icon,
    color: color,
    label: title,
    subtitle: subtitle,
    onTap: onTap,
  );
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onDelete});
  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _KeyRow(keys: const ['1', '2', '3'], onDigit: onDigit),
        const SizedBox(height: AppSpacing.md),
        _KeyRow(keys: const ['4', '5', '6'], onDigit: onDigit),
        const SizedBox(height: AppSpacing.md),
        _KeyRow(keys: const ['7', '8', '9'], onDigit: onDigit),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: _KeyButton.size + AppSpacing.lg),
            _KeyButton(label: '0', onTap: () => onDigit('0')),
            const SizedBox(width: AppSpacing.lg),
            VxPressable(
              semanticLabel: 'Borrar dígito',
              onTap: onDelete,
              child: SizedBox.square(
                dimension: _KeyButton.size,
                child: Center(
                  child: Icon(
                    Icons.backspace_outlined,
                    size: 22,
                    color: context.colors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyRow extends StatelessWidget {
  const _KeyRow({required this.keys, required this.onDigit});
  final List<String> keys;
  final ValueChanged<String> onDigit;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final k in keys) ...[
          _KeyButton(label: k, onTap: () => onDigit(k)),
          if (k != keys.last) const SizedBox(width: AppSpacing.lg),
        ],
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  static const double size = 68;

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
                fontSize: 26,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Background / header (reused from other profile pages) ────────────────────

class _SubPageHeader extends StatelessWidget {
  const _SubPageHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) =>
      VxPageHeader(title: title, padding: EdgeInsets.zero);
}

class _ProfileSubBg extends StatelessWidget {
  const _ProfileSubBg();

  @override
  Widget build(BuildContext context) => const VxPageBackground();
}
