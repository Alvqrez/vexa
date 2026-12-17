import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'isar/isar_transaction.dart';
import 'isar/isar_account.dart';
import 'isar/isar_wallet_category.dart';
import 'isar/isar_subcategory.dart';
import 'isar/isar_subscription.dart';
import 'isar/isar_financial_goal.dart';
import 'isar/isar_budget_item.dart';
import 'isar/isar_loan.dart';
import 'isar/isar_investment_account.dart';
import 'isar/isar_investment_entry.dart';
import 'isar/isar_price_point.dart';
import 'isar/isar_custom_asset.dart';
import 'isar/isar_import_batch.dart';

export 'isar/isar_transaction.dart';
export 'isar/isar_account.dart';
export 'isar/isar_wallet_category.dart';
export 'isar/isar_subcategory.dart';
export 'isar/isar_subscription.dart';
export 'isar/isar_financial_goal.dart';
export 'isar/isar_budget_item.dart';
export 'isar/isar_loan.dart';
export 'isar/isar_investment_account.dart';
export 'isar/isar_investment_entry.dart';
export 'isar/isar_price_point.dart';
export 'isar/isar_custom_asset.dart';
export 'isar/isar_import_batch.dart';

/// Every collection the app opens. Shared with tests so they exercise the
/// real schema set.
const kIsarSchemas = [
  IsarTransactionSchema,
  IsarAccountSchema,
  IsarWalletCategorySchema,
  IsarSubcategorySchema,
  IsarSubscriptionSchema,
  IsarFinancialGoalSchema,
  IsarBudgetItemSchema,
  IsarLoanSchema,
  // v2 — investments (additive: new collections only, existing data untouched)
  IsarInvestmentAccountSchema,
  IsarInvestmentEntrySchema,
  IsarPricePointSchema,
  // v3 — custom assets (GBM/BMV) and CSV import batches (new collections)
  IsarCustomAssetSchema,
  IsarImportBatchSchema,
];

Future<Isar> openIsar() async {
  final dir = await getApplicationDocumentsDirectory();
  return Isar.open(kIsarSchemas, directory: dir.path, name: 'vexa_finance');
}
