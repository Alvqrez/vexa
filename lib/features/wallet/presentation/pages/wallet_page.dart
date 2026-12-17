import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/money/cash_money.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../accounts/presentation/pages/all_accounts_page.dart';
import '../../../accounts/presentation/widgets/wallet_stack.dart';
import '../../../home/domain/home_overview.dart';
import '../../../home/presentation/providers/home_provider.dart';

/// "Cuentas" tab: total, the Wallet stack of cash accounts, transfers and
/// account tools (CSV import, categories, all movements). Subscriptions,
/// loans and recurring movements live in Plan › Compromisos.
class WalletPage extends ConsumerStatefulWidget {
  const WalletPage({super.key});

  @override
  ConsumerState<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends ConsumerState<WalletPage> {
  final _pull = ValueNotifier<double>(0);
  final _scroll = ValueNotifier<double>(0);

  @override
  void dispose() {
    _pull.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    return Stack(
      children: [
        const VxPageBackground(),
        SafeArea(
          bottom: false,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                final over = -n.metrics.pixels;
                _pull.value = over > 0 ? over : 0;
                _scroll.value = n.metrics.pixels > 0 ? n.metrics.pixels : 0;
              }
              return false;
            },
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenPadding,
              ),
              children: [
                const SizedBox(height: AppSpacing.lg),
                const VxEntrance(child: _Header()),
                const SizedBox(height: AppSpacing.xxl),
                if (accounts.isEmpty)
                  const _EmptyAccounts()
                else
                  WalletStack(accounts: accounts, pull: _pull, scroll: _scroll),
                const SizedBox(height: AppSpacing.md),
                if (accounts.length > 1)
                  Center(
                    child: Text(
                      'Toca para ver el resumen · desliza a los lados para transferir o agregar · mantén presionada para moverla',
                      textAlign: TextAlign.center,
                      style: AppTypography.labelS.copyWith(
                        color: context.colors.textMuted,
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xxl),
                const VxEntrance(
                  delay: Duration(milliseconds: 220),
                  child: _Transfers(),
                ),
                const NavBarClearance(extra: AppSpacing.xxxl),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final total = ref.watch(totalBalanceProvider);
    final count = ref.watch(accountsProvider).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Cuentas',
                style: AppTypography.titleL.copyWith(color: c.textPrimary),
              ),
            ),
            VxCircleButton(
              icon: Icons.tune_rounded,
              label: 'Administrar cuentas',
              size: 42,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AllAccountsPage()),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            VxPressable(
              semanticLabel: 'Agregar cuenta',
              onTap: () => showAddAccountSheet(context, ref),
              child: VxGlass(
                role: VxGlassRole.control,
                shape: BoxShape.circle,
                shadow: false,
                child: SizedBox.square(
                  dimension: 42,
                  child: Icon(Icons.add_rounded, color: c.textPrimary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          count == 1 ? 'Total en 1 cuenta' : 'Total en $count cuentas',
          style: AppTypography.labelL.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: VxOdometer(total, style: AppTypography.displayL),
        ),
      ],
    );
  }
}

class _EmptyAccounts extends ConsumerWidget {
  const _EmptyAccounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return VxSurface(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(Icons.credit_card_rounded, size: 32, color: c.textTertiary),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Aún no tienes cuentas',
            style: AppTypography.headingS.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: () => showAddAccountSheet(context, ref),
            child: const Text('Agregar cuenta'),
          ),
        ],
      ),
    );
  }
}

// ── Transfers ────────────────────────────────────────────────────────────────

class _Transfers extends ConsumerWidget {
  const _Transfers();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final transfers = [...ref.watch(transferHistoryProvider)]
      ..sort((a, b) => b.date.compareTo(a.date));
    final accounts = ref.watch(accountsProvider);
    String name(String id) =>
        accounts.where((a) => a.id == id).firstOrNull?.name ?? 'Cuenta';
    final now = DateTime.now();
    final recent = transfers.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VxSectionHeader(
          title: 'Transferencias',
          subtitle: 'Mover dinero entre tus cuentas no cuenta como gasto',
          actionLabel: 'Transferir',
          onAction: accounts.length < 2
              ? null
              : () => requestShell(ref, ShellRequest.transfer),
        ),
        VxSurface(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: recent.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    accounts.length < 2
                        ? 'Agrega otra cuenta para transferir entre ellas.'
                        : 'Sin transferencias todavía.',
                    style: AppTypography.bodyS.copyWith(color: c.textTertiary),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < recent.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: c.ink(0.08)),
                      VxListRow(
                        leading: VxGlyph(
                          Icons.swap_horiz_rounded,
                          color: AppColors.accent,
                        ),
                        title:
                            '${name(recent[i].fromAccountId)} → ${name(recent[i].toAccountId)}',
                        subtitle: relativeDayLabel(recent[i].date, now),
                        trailing: VxAmount(
                          roundCash(recent[i].amount),
                          style: AppTypography.amountM.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

// ── Tools ────────────────────────────────────────────────────────────────────
