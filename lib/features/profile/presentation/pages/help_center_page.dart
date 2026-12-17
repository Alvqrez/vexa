import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';

class HelpCenterPage extends StatefulWidget {
  const HelpCenterPage({super.key});

  @override
  State<HelpCenterPage> createState() => _HelpCenterPageState();
}

class _HelpCenterPageState extends State<HelpCenterPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;
  int? _expanded;

  static const _faqs = [
    _Faq(
      q: '¿Cómo agrego una transacción?',
      a: 'Pulsa el botón "+" en la esquina inferior derecha de la pantalla de inicio. Completa el importe, la descripción y la categoría.',
    ),
    _Faq(
      q: '¿Puedo agregar mis propias cuentas?',
      a: 'Sí. En la sección "Mis cuentas" del inicio puedes añadir, editar o eliminar cuentas bancarias y carteras.',
    ),
    _Faq(
      q: '¿Cómo funciona el presupuesto mensual?',
      a: 'Establece un límite mensual en la pestaña Presupuesto. Vexa trackea tus gastos y te avisa cuando te acercas al límite.',
    ),
    _Faq(
      q: '¿Mis datos están seguros?',
      a: 'Toda la información se almacena localmente en tu dispositivo. Vexa no comparte ni vende tus datos financieros.',
    ),
    _Faq(
      q: '¿Cómo cambio la moneda principal?',
      a: 'Ve a Perfil → Moneda y selecciona la divisa que prefieras. Las cifras se actualizarán de inmediato.',
    ),
    _Faq(
      q: '¿Puedo exportar mis transacciones?',
      a: 'La exportación a CSV y PDF estará disponible en una próxima actualización de Vexa.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..revealForward();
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
                      _reveal(
                        0,
                        2,
                        const _SubPageHeader(title: 'Preguntas frecuentes'),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // FAQ accordion
                      _reveal(
                        1,
                        2,
                        VxGlass(
                          child: Column(
                            children: [
                              for (int i = 0; i < _faqs.length; i++) ...[
                                _FaqTile(
                                  faq: _faqs[i],
                                  expanded: _expanded == i,
                                  onTap: () => setState(
                                    () => _expanded = _expanded == i ? null : i,
                                  ),
                                ),
                                if (i < _faqs.length - 1) const VxRowDivider(),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Contact button
                      _reveal(
                        1,
                        2,
                        VxSurface(
                          child: Row(
                            children: [
                              const VxGlyph(
                                Icons.support_agent_rounded,
                                color: AppColors.petroleum,
                                size: 44,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Contactar soporte',
                                      style: AppTypography.labelL.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Respuesta en menos de 24 h',
                                      style: AppTypography.labelS.copyWith(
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

class _Faq {
  const _Faq({required this.q, required this.a});
  final String q;
  final String a;
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    required this.faq,
    required this.expanded,
    required this.onTap,
  });
  final _Faq faq;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    faq.q,
                    style: AppTypography.bodyL.copyWith(
                      color: context.colors.textPrimary,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: context.colors.textTertiary,
                  ),
                ),
              ],
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  faq.a,
                  style: AppTypography.bodyM.copyWith(
                    color: context.colors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
              crossFadeState: expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 220),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shared ────────────────────────────────────────────────────────────────────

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
