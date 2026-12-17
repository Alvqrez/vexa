import 'package:flutter/material.dart';
import 'package:vexa_finance/core/utils/haptics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/widgets/animated_number.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../home/domain/models/account.dart';
import '../../../../core/utils/id_gen.dart';
import 'account_detail_page.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_forms.dart';
import '../../../../core/providers/settings_provider.dart';

/// Opens the "new cash account" sheet (used by Cuentas and this page).
void showAddAccountSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddAccountSheet(
      onSave: (account) async =>
          await ref.read(accountsProvider.notifier).addAccount(account),
    ),
  );
}

class AllAccountsPage extends ConsumerWidget {
  const AllAccountsPage({super.key});

  void _showAddAccount(BuildContext context, WidgetRef ref) =>
      showAddAccountSheet(context, ref);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    final totalBalance = accounts.fold(0.0, (s, a) => s + a.balance);

    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          Positioned(
            top: -80,
            left: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.emerald.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.lg,
                    AppSpacing.screenPadding,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Haptics.lightImpact();
                              Navigator.of(context).pop();
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: context.colors.ink(0.06),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                              ),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 18,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Text(
                            'Mis cuentas',
                            style: AppTypography.headingM.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          // Add account button
                          GestureDetector(
                            onTap: () {
                              Haptics.lightImpact();
                              _showAddAccount(context, ref);
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.emerald.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                                border: Border.all(
                                  color: AppColors.emerald.withValues(
                                    alpha: 0.25,
                                  ),
                                  width: 0.5,
                                ),
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                size: 18,
                                color: AppColors.emerald,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // Drag-to-reorder hint
                          Tooltip(
                            message: 'Arrastra para ordenar',
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: c.glass,
                                borderRadius: BorderRadius.circular(
                                  AppRadii.sm,
                                ),
                                border: Border.all(
                                  color: c.glassBorder,
                                  width: 0.5,
                                ),
                              ),
                              child: Icon(
                                Icons.swap_vert_rounded,
                                size: 16,
                                color: c.textTertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      // Total balance
                      Text(
                        'PATRIMONIO TOTAL',
                        style: AppTypography.eyebrow.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AnimatedNumber(
                        value: totalBalance,
                        style: AppTypography.displayM.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),

                      Text(
                        '${accounts.length} cuentas',
                        style: AppTypography.headingS.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),

                // ── Reorderable list ─────────────────────────────────────
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenPadding,
                      0,
                      AppSpacing.screenPadding,
                      120,
                    ),
                    onReorderItem: (oldIndex, newIndex) {
                      Haptics.mediumImpact();
                      ref
                          .read(accountsProvider.notifier)
                          .reorder(oldIndex, newIndex);
                    },
                    proxyDecorator: (child, index, animation) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (context, child) {
                          final double elevation =
                              Tween<double>(begin: 0, end: 8)
                                  .evaluate(
                                    CurvedAnimation(
                                      parent: animation,
                                      curve: Curves.easeOut,
                                    ),
                                  )
                                  .toDouble();
                          return Material(
                            elevation: elevation,
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.cardRadius,
                            ),
                            child: child,
                          );
                        },
                        child: child,
                      );
                    },
                    itemCount: accounts.length,
                    itemBuilder: (context, index) {
                      final account = accounts[index];
                      return Padding(
                        key: ValueKey(account.id),
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: _AccountRow(
                          account: account,
                          totalBalance: totalBalance,
                        ),
                      );
                    },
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

// ── Account row ───────────────────────────────────────────────────────────────

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.account, required this.totalBalance});
  final Account account;
  final double totalBalance;

  @override
  Widget build(BuildContext context) {
    final color = account.color;

    return GestureDetector(
      onTap: () {
        Haptics.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AccountDetailPage(accountId: account.id),
          ),
        );
      },
      child: VxGlass(
        radius: AppSpacing.cardRadius,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            // Account icon
            VxGlyph(account.icon.iconData, color: color, size: 44),
            const SizedBox(width: AppSpacing.md),

            // Name + progress bar
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        account.name,
                        style: AppTypography.labelL.copyWith(
                          color: context.colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (account.isSavings) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emerald.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadii.xs),
                          ),
                          child: Text(
                            'Ahorro',
                            style: AppTypography.labelS.copyWith(
                              color: AppColors.emerald,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: totalBalance > 0
                          ? (account.balance / totalBalance).clamp(0.0, 1.0)
                          : 0.0,
                      backgroundColor: color.withValues(alpha: 0.10),
                      valueColor: AlwaysStoppedAnimation(color),
                      minHeight: 3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.lg),

            // Balance
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AnimatedNumber(
                  value: account.balance,
                  style: AppTypography.headingS.copyWith(
                    color: context.colors.textPrimary,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ver detalle',
                  style: AppTypography.labelS.copyWith(
                    color: AppColors.petroleum,
                  ),
                ),
              ],
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: context.colors.textTertiary,
            ),

            // Drag handle
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.drag_handle_rounded,
              size: 20,
              color: context.colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Add Account sheet ─────────────────────────────────────────────────────────

const _accountColors = [
  Color(0xFF1565C0),
  Color(0xFF607D8B),
  Color(0xFF00D68F),
  Color(0xFFFF6B35),
  Color(0xFFE91E63),
  Color(0xFF00BCD4),
  Color(0xFFFF9800),
  Color(0xFF4CAF50),
  Color(0xFF795548),
  Color(0xFFF44336),
];

class _AddAccountSheet extends ConsumerStatefulWidget {
  const _AddAccountSheet({required this.onSave});
  final Future<void> Function(Account) onSave;

  @override
  ConsumerState<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends ConsumerState<_AddAccountSheet> {
  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  AccountIcon _icon = AccountIcon.bank;
  Color _color = _accountColors.first;
  bool _isSavings = false;

  static const _icons = AccountIcon.values;
  static const _iconLabels = [
    'Banco',
    'Tarjeta',
    'Cartera',
    'Ahorros',
    'Inversión',
    'Efectivo',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  void _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final balance =
        double.tryParse(_balanceCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final account = Account(
      id: generateId(),
      name: name,
      balance: balance,
      color: _color,
      icon: _icon,
      isSavings: _isSavings,
    );
    await widget.onSave(account);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _pickType() async {
    final picked = await showVxOptions<AccountIcon>(
      context,
      title: 'Tipo',
      selected: _icon,
      options: [
        for (var i = 0; i < _icons.length; i++)
          VxOption(
            _icons[i],
            _iconLabels[i],
            icon: _icons[i].iconData,
            color: _color,
          ),
      ],
    );
    if (picked != null && mounted) setState(() => _icon = picked);
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return VxFormSheet(
      title: 'Nueva cuenta',
      primaryLabel: 'Crear cuenta',
      onPrimary: _save,
      children: [
        Center(child: VxGlyph(_icon.iconData, color: color, size: 64)),
        VxAmountInput(
          controller: _balanceCtrl,
          currency: ref.watch(currencySymbolProvider),
          label: 'Saldo inicial',
          signed: true,
        ),
        VxFormSection(
          dividerIndent: AppSpacing.lg,
          children: [
            VxFormTextRow(
              label: 'Nombre',
              controller: _nameCtrl,
              hint: 'Ej. BBVA, Efectivo…',
              autofocus: true,
            ),
            VxSettingsRow(
              icon: _icon.iconData,
              color: color,
              label: 'Tipo',
              value: _iconLabels[_icons.indexOf(_icon)],
              onTap: _pickType,
            ),
          ],
        ),
        VxFormSection(
          help: const VxHelp(
            'Cuenta de ahorro',
            'Lo que transfieres a una cuenta de ahorro suma al ahorro del '
                'mes; lo que sacas de ella, resta. Además, los cobros '
                'automáticos de suscripciones no usan esta cuenta.',
          ),
          children: [
            VxFormSwitchRow(
              icon: Icons.savings_outlined,
              label: 'Cuenta de ahorro',
              value: _isSavings,
              onChanged: (v) => setState(() => _isSavings = v),
            ),
          ],
        ),
        VxMoreOptions(
          label: 'Personalizar',
          summary: 'Color de la tarjeta',
          children: [
            VxFormSection(
              title: 'Color',
              children: [
                VxColorChoices(
                  colors: _accountColors,
                  selected: color,
                  onChanged: (col) => setState(() => _color = col),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
