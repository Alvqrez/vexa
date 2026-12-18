import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import '../../data/intelligence_api.dart';
import '../../data/intelligence_settings.dart';

Future<void> showIntelligenceConnectionSheet(BuildContext context) =>
    showVxSheet(context, (_) => const IntelligenceConnectionSheet());

/// Configure the self-hosted service: URL + optional token, test, disconnect.
class IntelligenceConnectionSheet extends ConsumerStatefulWidget {
  const IntelligenceConnectionSheet({super.key});

  @override
  ConsumerState<IntelligenceConnectionSheet> createState() =>
      _IntelligenceConnectionSheetState();
}

class _IntelligenceConnectionSheetState
    extends ConsumerState<IntelligenceConnectionSheet> {
  late final TextEditingController _url;
  final _token = TextEditingController();
  bool _tokenTouched = false;
  bool _obscure = true;
  bool _busy = false;
  String? _urlError;

  @override
  void initState() {
    super.initState();
    final s = ref.read(intelligenceSettingsProvider);
    _url = TextEditingController(text: s.config.baseUrl);
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _saveAndTest() async {
    setState(() {
      _busy = true;
      _urlError = null;
    });
    final problem = await ref
        .read(intelligenceSettingsProvider.notifier)
        .save(url: _url.text, token: _tokenTouched ? _token.text : null);
    if (!mounted) return;
    if (problem != null) {
      Haptics.mediumImpact();
      setState(() {
        _busy = false;
        _urlError = serviceUrlProblemMessage(problem);
      });
      return;
    }
    await ref.read(connectionStatusProvider.notifier).check();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _disconnect() async {
    setState(() => _busy = true);
    await ref.read(intelligenceSettingsProvider.notifier).clear();
    if (!mounted) return;
    final s = ref.read(intelligenceSettingsProvider);
    setState(() {
      _busy = false;
      _url.text = s.config.baseUrl;
      _token.clear();
      _tokenTouched = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(intelligenceSettingsProvider);
    final status = ref.watch(connectionStatusProvider);
    final runtime = settings.source == IntelligenceConfigSource.runtime;

    return VxFormSheet(
      title: 'Conexión del servicio',
      help: const VxHelp(
        'Vexa Intelligence',
        'Es un servicio que tú ejecutas en tu propio equipo o servidor. La '
            'app solo le envía el activo y la moneda; nunca tus movimientos.',
      ),
      primaryLabel: 'Guardar y probar conexión',
      primaryKey: const Key('intel-test'),
      busy: _busy,
      onPrimary: _saveAndTest,
      footer: runtime
          ? TextButton(
              key: const Key('intel-disconnect'),
              onPressed: _busy ? null : _disconnect,
              child: Text(
                IntelligenceConfig.fromEnvironment.isConfigured
                    ? 'Quitar y usar la configuración de la compilación'
                    : 'Desconectar',
              ),
            )
          : null,
      children: [
        VxFormSection(
          title: 'Dirección',
          help: const VxHelp(
            'Dirección',
            kReleaseMode
                ? 'La dirección https:// de tu servicio, por ejemplo la que te '
                      'da Tailscale: https://tu-pc.tu-red.ts.net. Esta versión '
                      'de la app no acepta http://.'
                : 'La dirección donde corre el servicio, por ejemplo '
                      'http://192.168.1.20:8000 en tu red local. En el '
                      'emulador de Android usa http://10.0.2.2:8000. Los '
                      'servidores públicos requieren https://.',
          ),
          children: [
            VxGlassField(
              fieldKey: const Key('intel-url'),
              controller: _url,
              icon: Icons.dns_outlined,
              hint: kReleaseMode
                  ? 'https://tu-pc.tu-red.ts.net'
                  : 'http://192.168.1.20:8000',
              keyboardType: TextInputType.url,
              plain: true,
              enabled: !_busy,
              error: _urlError != null,
              onChanged: (_) {
                if (_urlError != null) setState(() => _urlError = null);
              },
            ),
          ],
        ),
        if (_urlError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
            child: Text(
              _urlError!,
              style: AppTypography.labelM.copyWith(color: AppColors.negative),
            ),
          ),
        VxFormSection(
          title: 'Token (opcional)',
          help: const VxHelp(
            'Token',
            'Solo hace falta si tu servicio usa VEXA_INTEL_TOKEN. Se guarda '
                'cifrado en el almacenamiento seguro del dispositivo.',
          ),
          children: [
            VxGlassField(
              fieldKey: const Key('intel-token'),
              controller: _token,
              icon: Icons.key_rounded,
              hint: settings.hasToken
                  ? '•••••••• guardado — escribe para reemplazar'
                  : 'Solo si el servicio usa VEXA_INTEL_TOKEN',
              obscure: _obscure,
              onToggleObscure: () => setState(() => _obscure = !_obscure),
              plain: true,
              enabled: !_busy,
              onChanged: (_) => _tokenTouched = true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ConnectionStatusCard(status: status),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}

/// Honest summary of the last connection check.
class ConnectionStatusCard extends StatelessWidget {
  const ConnectionStatusCard({super.key, required this.status});
  final ConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (
      IconData icon,
      Color color,
      String title,
      String? body,
    ) = switch (status) {
      ConnectionUnknown() => (
        Icons.radio_button_unchecked_rounded,
        c.textTertiary,
        'Sin probar',
        'Prueba la conexión para confirmar que el servicio responde.',
      ),
      ConnectionChecking() => (
        Icons.sync_rounded,
        c.textSecondary,
        'Probando…',
        null,
      ),
      ConnectionOk(:final check) when check.authorized == true => (
        Icons.check_circle_rounded,
        AppColors.positive,
        'Conectado',
        'Versión ${check.health.version} · modelo '
            '${check.health.modelVersion} · datos: ${check.health.dataSource}',
      ),
      ConnectionOk(:final check) when check.authorized == null => (
        Icons.help_outline_rounded,
        AppColors.warning,
        'El servicio responde (versión ${check.health.version})',
        'Es una versión anterior del servicio y no permite verificar el '
            'token. Actualízalo para comprobarlo.',
      ),
      ConnectionOk() => (
        Icons.lock_outline_rounded,
        AppColors.warning,
        'El servicio responde, pero rechazó el token',
        'Revisa que el token coincida con VEXA_INTEL_TOKEN del servidor.',
      ),
      ConnectionFailed(:final error) => (
        Icons.error_outline_rounded,
        AppColors.negative,
        'Sin conexión',
        error.userMessage,
      ),
    };
    return VxSurface(
      key: const Key('intel-status'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelL.copyWith(
                    color: c.textPrimary,
                    fontSize: 14,
                  ),
                ),
                if (body != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: AppTypography.bodyS.copyWith(color: c.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
