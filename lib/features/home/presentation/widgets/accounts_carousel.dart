import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/design_system/vx_components.dart';
import '../../../accounts/presentation/pages/account_detail_page.dart';
import '../../../accounts/presentation/pages/all_accounts_page.dart';
import '../../../accounts/presentation/widgets/account_card.dart';
import '../providers/home_provider.dart';

/// "Mis cuentas" on Inicio (hidden by default; Personalizar Inicio turns it
/// on): small versions of the Cuentas cards in a snapping row.
class AccountsCarousel extends ConsumerWidget {
  const AccountsCarousel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    const cardWidth = 200.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        VxSectionHeader(
          title: 'Mis cuentas',
          actionLabel: 'Ver todo',
          onAction: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AllAccountsPage())),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: cardWidth / kAccountCardAspect,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            physics: const BouncingScrollPhysics(),
            itemCount: accounts.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, i) => SizedBox(
              width: cardWidth,
              child: VxPressable(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        AccountDetailPage(accountId: accounts[i].id),
                  ),
                ),
                child: AccountCard(account: accounts[i], compact: true),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
