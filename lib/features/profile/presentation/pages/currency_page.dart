import 'package:vexa_finance/shared/design_system/vx_components.dart';
import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_curves.dart';
import '../../../../core/data/local_prefs_service.dart';
import '../../../../core/providers/settings_provider.dart';

class CurrencyPage extends ConsumerStatefulWidget {
  const CurrencyPage({super.key});

  @override
  ConsumerState<CurrencyPage> createState() => _CurrencyPageState();
}

class _CurrencyPageState extends ConsumerState<CurrencyPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _stagger;
  String _selected = 'EUR';

  static const _currencies = [
    _Currency('EUR', '€', 'Euro', 'Zona Euro'),
    _Currency('USD', '\$', 'Dólar estadounidense', 'Estados Unidos'),
    _Currency('MXN', '\$', 'Peso mexicano', 'México'),
    _Currency('GBP', '£', 'Libra esterlina', 'Reino Unido'),
    _Currency('JPY', '¥', 'Yen japonés', 'Japón'),
    _Currency('BRL', 'R\$', 'Real brasileño', 'Brasil'),
    _Currency('ARS', '\$', 'Peso argentino', 'Argentina'),
    _Currency('COP', '\$', 'Peso colombiano', 'Colombia'),
  ];

  @override
  void initState() {
    super.initState();
    _stagger = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..revealForward();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final code = await LocalPrefsService.getString('currency_code');
    if (code != null && mounted) setState(() => _selected = code);
  }

  Future<void> _select(_Currency c) async {
    setState(() => _selected = c.code);
    await LocalPrefsService.setString('currency_code', c.code);
    await LocalPrefsService.setString('currency_symbol', c.symbol);
    ref.read(currencySymbolProvider.notifier).state = c.symbol;
    ref.read(currencyCodeProvider.notifier).state = c.code;
  }

  @override
  void dispose() {
    _stagger.dispose();
    super.dispose();
  }

  Widget _reveal(int i, int total, Widget child) {
    final start = i / total * 0.5;
    final end = (start + 0.55).clamp(0.0, 1.0);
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
                      _reveal(0, 3, const _SubPageHeader(title: 'Moneda')),
                      const SizedBox(height: AppSpacing.sm),
                      _reveal(
                        1,
                        3,
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            'Elige la moneda principal para mostrar tus cifras.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyS.copyWith(
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      _reveal(
                        2,
                        3,
                        VxGlass(
                          child: Column(
                            children: [
                              for (int i = 0; i < _currencies.length; i++) ...[
                                _CurrencyItem(
                                  currency: _currencies[i],
                                  selected: _currencies[i].code == _selected,
                                  onTap: () {
                                    Haptics.selectionClick();
                                    _select(_currencies[i]);
                                  },
                                ),
                                if (i < _currencies.length - 1)
                                  const VxRowDivider(
                                    indent: AppSpacing.lg + 36 + AppSpacing.md,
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
}

class _Currency {
  const _Currency(this.code, this.symbol, this.name, this.region);
  final String code;
  final String symbol;
  final String name;
  final String region;
}

class _CurrencyItem extends StatelessWidget {
  const _CurrencyItem({
    required this.currency,
    required this.selected,
    required this.onTap,
  });
  final _Currency currency;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = selected ? AppColors.accent : c.textSecondary;
    return VxPressable(
      onTap: onTap,
      scale: 0.99,
      semanticLabel: currency.name,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            VxGlyph(
              Icons.attach_money_rounded,
              color: tint,
              size: 36,
              child: Text(
                currency.symbol,
                style: AppTypography.headingS.copyWith(
                  color: tint,
                  fontSize: currency.symbol.length > 2 ? 12 : 16,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    currency.name,
                    style: AppTypography.bodyL.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${currency.code} · ${currency.region}',
                    style: AppTypography.labelS.copyWith(color: c.textTertiary),
                  ),
                ],
              ),
            ),
            AnimatedOpacity(
              opacity: selected ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: Icon(
                Icons.check_rounded,
                size: 20,
                color: AppColors.accent,
              ),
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
