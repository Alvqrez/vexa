import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../home/presentation/providers/home_provider.dart';
import '../../domain/account_month.dart';

/// Back-of-card summary for one account (this month + last movement).
final accountMonthSummaryProvider =
    Provider.family<AccountMonthSummary, String>(
      (ref, accountId) => accountMonthSummary(
        ref.watch(transactionsProvider),
        accountId: accountId,
        now: DateTime.now(),
      ),
    );
