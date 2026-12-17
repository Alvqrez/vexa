import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/vexa_colors_ext.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../../shared/design_system/vx_motion.dart';
import '../../../../shared/navigation/app_tabs.dart';
import '../../../calendar/presentation/pages/financial_calendar_page.dart';
import '../../../home/domain/models/recurring_transaction.dart';
import '../../../home/domain/models/transaction.dart';
import '../../../home/presentation/pages/recurring_transactions_page.dart';
import '../../../home/presentation/providers/home_provider.dart';
import '../../../loans/domain/models/loan.dart';
import '../../../loans/presentation/pages/loans_page.dart';
import '../../../loans/presentation/providers/loans_provider.dart';
import '../../../subscriptions/domain/models/subscription.dart';
import '../../../subscriptions/presentation/pages/subscriptions_page.dart';
import '../../../subscriptions/presentation/providers/subscriptions_provider.dart';
import '../../../wallet/domain/models/wallet_category.dart';
import '../../../wallet/presentation/providers/wallet_provider.dart';

/// Plan › Compromisos: what is already committed every month —
/// subscriptions, loans and recurring movements — with a link to the
/// financial calendar. Each block opens its full management screen.
class CommitmentsPage extends ConsumerWidget {
  const CommitmentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final monthly = ref.watch(monthlySubscriptionsTotalProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.xl,
        AppSpacing.screenPadding,
        0,
      ),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: [
        VxEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Comprometido al mes',
                style: AppTypography.labelL.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 4),
              VxOdometer(monthly, style: AppTypography.displayL),
              const SizedBox(height: 4),
              Text(
                'Suscripciones activas, en su equivalente mensual',
                style: AppTypography.labelM.copyWith(color: c.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        VxSurface(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const FinancialCalendarPage()),
          ),
          child: Row(
            children: [
              VxGlyph(
                Icons.calendar_month_rounded,
                color: AppColors.accent,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calendario financiero',
                      style: AppTypography.headingS.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      'Cobros, pagos y vencimientos del mes',
                      style: AppTypography.labelM.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.textTertiary),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const _SubscriptionsPreviewSection(),
        const SizedBox(height: AppSpacing.lg),
        const _LoansPreviewSection(),
        const SizedBox(height: AppSpacing.lg),
        const _RecurringTransactionsCard(),
        const NavBarClearance(extra: AppSpacing.xxxl),
      ],
    );
  }
}

// ── Subscriptions preview ─────────────────────────────────────────────────────

class _SubscriptionsPreviewSection extends ConsumerWidget {
  const _SubscriptionsPreviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(upcomingSubscriptionsProvider).take(3).toList();
    final total = ref.watch(monthlySubscriptionsTotalProvider);
    final currency = ref.watch(currencySymbolProvider);

    return _CommitmentSection(
      title: 'Suscripciones',
      subtitle: pmask('$currency${total.toStringAsFixed(2)}/mes'),
      icon: Icons.subscriptions_rounded,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SubscriptionsPage()),
      ),
      child: upcoming.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(
                child: Text(
                  'Sin suscripciones',
                  style: AppTypography.labelM.copyWith(
                    color: context.colors.textTertiary,
                  ),
                ),
              ),
            )
          : Column(
              children: upcoming.map((s) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _SubsPreviewTile(subscription: s),
                );
              }).toList(),
            ),
    );
  }
}

class _SubsPreviewTile extends ConsumerWidget {
  const _SubsPreviewTile({required this.subscription});
  final Subscription subscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final currency = ref.watch(currencySymbolProvider);
    return Row(
      children: [
        VxGlyph(subscription.icon, color: subscription.color, size: 36),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            subscription.name,
            style: AppTypography.labelL.copyWith(color: c.textPrimary),
          ),
        ),
        Text(
          pmask('-$currency${subscription.amount.toStringAsFixed(2)}'),
          style: AppTypography.labelM.copyWith(
            color: AppColors.negative,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          subscription.daysUntilBilling == 0
              ? 'Hoy'
              : 'en ${subscription.daysUntilBilling}d',
          style: AppTypography.labelS.copyWith(
            color: subscription.isDueSoon ? AppColors.warning : c.textTertiary,
          ),
        ),
      ],
    );
  }
}

// ── Loans preview ─────────────────────────────────────────────────────────────

class _LoansPreviewSection extends ConsumerWidget {
  const _LoansPreviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeLoansProvider).take(3).toList();
    final totalLent = ref.watch(totalLentProvider);
    final totalBorrowed = ref.watch(totalBorrowedProvider);
    final currency = ref.watch(currencySymbolProvider);

    final subtitle = active.isEmpty
        ? 'Sin préstamos activos'
        : '$currency${totalLent.toStringAsFixed(0)} prestado · $currency${totalBorrowed.toStringAsFixed(0)} debido';

    return _CommitmentSection(
      title: 'Préstamos',
      subtitle: subtitle,
      icon: Icons.handshake_rounded,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoansPage()),
      ),
      child: active.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(
                child: Text(
                  'Sin préstamos activos',
                  style: AppTypography.labelM.copyWith(
                    color: context.colors.textTertiary,
                  ),
                ),
              ),
            )
          : Column(
              children: active.map((l) {
                final isLent = l.type == LoanType.lentByMe;
                final accentColor = isLent
                    ? AppColors.positive
                    : AppColors.negative;
                final cc = context.colors;
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      VxGlyph(l.icon, color: l.color, size: 36),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.name,
                              style: AppTypography.labelL.copyWith(
                                color: cc.textPrimary,
                              ),
                            ),
                            Text(
                              l.type.label,
                              style: AppTypography.labelS.copyWith(
                                color: cc.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        pmask(
                          '${isLent ? '+' : '-'}$currency${l.remainingAmount.toStringAsFixed(2)}',
                        ),
                        style: AppTypography.labelM.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }
}

// ── Wallet section container ──────────────────────────────────────────────────

class _CommitmentSection extends StatelessWidget {
  const _CommitmentSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    required this.child,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return VxSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VxGlyph(icon, color: AppColors.accent),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.headingS.copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTypography.labelM.copyWith(
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: onTap, child: const Text('Ver todo')),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: c.ink(0.08)),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

// ── Recurring Transactions Card ───────────────────────────────────────────────

class _RecurringTransactionsCard extends ConsumerWidget {
  const _RecurringTransactionsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(recurringListProvider);
    final currency = ref.watch(currencySymbolProvider);
    final accounts = ref.watch(accountsProvider);
    final preview = items.take(3).toList();

    return _CommitmentSection(
      title: 'Recurrentes',
      subtitle: '${items.length} configuradas',
      icon: Icons.repeat_rounded,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const RecurringTransactionsPage()),
      ),
      child: preview.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                'Sin transacciones recurrentes. Toca "Ver todo" para agregar.',
                style: AppTypography.labelM.copyWith(
                  color: context.colors.textTertiary,
                ),
              ),
            )
          : Column(
              children: preview.map((r) {
                final cc = context.colors;
                final walletCats = ref.watch(walletCategoriesProvider);
                final cat = resolveCategory(r.category, walletCats);
                final account = accounts
                    .where((a) => a.id == r.accountId)
                    .firstOrNull;
                final isIncome = r.type == TransactionType.income.name;
                final freqShort = _freqShort(r);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      VxGlyph(cat.icon, color: cat.color, size: 34),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.merchant,
                              style: AppTypography.labelL.copyWith(
                                color: cc.textPrimary,
                              ),
                            ),
                            Text(
                              '$freqShort${account != null ? ' · ${account.name}' : ''}',
                              style: AppTypography.labelS.copyWith(
                                color: cc.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        pmask(
                          '${isIncome ? '+' : '-'}$currency${r.amount.toStringAsFixed(2)}',
                        ),
                        style: AppTypography.labelL.copyWith(
                          color: isIncome ? AppColors.positive : cc.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  String _freqShort(RecurringTransaction r) {
    final base = r.frequency.label.toLowerCase();
    final t = r.timesPerOccurrence > 1 ? ' × ${r.timesPerOccurrence}' : '';
    final d = r.weekDays;
    if (d != null) {
      const n = ['', 'L', 'M', 'X', 'J', 'V', 'S', 'D'];
      final days = d.map((i) => n[i]).join('');
      return '$base$t ($days)';
    }
    return '$base$t';
  }
}
