# Financial rules

These are the rules every figure in Vexa follows. The code is the reference,
and each rule names the file and the tests that pin it down.

## 1. Money representation

| Layer | Representation | Why |
|---|---|---|
| Investments (new) | `Money`: integer **minor units** + ISO currency. `Quantity`: integer units at a fixed scale (BTC = 8, satoshis). `BigInt` intermediates, **half-even** rounding. | Exact arithmetic. No floating-point drift in cost basis or P/L. |
| Cash ledger | Integer **cents** (`amountCents`, `balanceCents`, … in Isar). The original `double` columns are kept untouched for audit and rollback. | Balances are sums of thousands of movements. With integer cents, 1,000 × 0.01 is exactly 10.00 (ADR-011). |

Implementation: `lib/features/investments/domain/money.dart`, tested in
`test/investments/money_test.dart`.

Cash implementation: `lib/core/money/cash_money.dart` (`toCents`,
`fromCents`, `roundCash`, `addCash`, `sumCash`; values above
`kMaxCashCents` = 9×10¹⁵ are refused) and `lib/core/data/money_migration.dart`.
Both are tested in `test/core/`.

- **Money migration v1** runs at startup. It works as follows:
  - it backfills the cents columns from the old doubles, rounding half-even
    to the cent, so `0.30000000000000004` becomes 30 cents;
  - it is additive and idempotent: only rows with null cents are touched;
  - it uses one transaction per collection;
  - it is non-blocking: mappers read `cents ?? toCentsLenient(double)`, so
    the app shows the same numbers if the migration fails;
  - its report stores counts only (rows, values adjusted, largest
    correction).
- Balance updates add integer cents. Batch writes (`addMany`, `deleteMany`)
  change each account once, by the exact integer net.
- Values cross between layers only through
  `Money.fromDouble`, which uses the shortest round-trip decimal string, so
  `0.1` becomes 10 cents and not 9.999… Going back uses
  `Money.toDouble()`, for display only.
- Adding or comparing two different currencies throws
  `CurrencyMismatchError`. Nothing converts implicitly.
- User input is normalised by `normalizeDecimalInput` (it accepts `1.234,56`
  and `1,234.56`) and parsed strictly. A value with more decimals than the
  currency allows is rejected, not rounded.

## 2. Cash ledger

- A transaction changes exactly one account's balance. **Transfers are not
  transactions**, so they never count as income or expense, and nothing is
  counted twice.
- Writes persist to Isar first, then update memory and balances, and roll
  back on failure.
- Monthly figures use calendar months in local time.
- The Home badge compares **month-to-date income** with **the same days of
  the previous month** (`incomeChangeMonthToDate`). D is clamped to the
  previous month's length. There is no figure when the previous window has
  no income. Before this change the badge compared a partial month with a
  full one, and it sat under the balance as if it measured the balance.

## 3. Investments: portfolio engine

`lib/features/investments/domain/portfolio_engine.dart`, tested in
`test/investments/portfolio_engine_test.dart`, which includes a 300-run
randomised invariant test.

| # | Rule |
|---|---|
| R1 | Deposits and withdrawals are **contributions, never returns**. `totalReturn = value − netContributions`. |
| R2 | **Weighted-average cost.** Buy fees are added to the basis; sell fees are deducted from proceeds. Realized P/L on a sale is `(proceeds − fee) − basis × qtySold/qtyHeld`. |
| R3 | Cost basis is conserved, so `realized + unrealized + income − fees = totalReturn` for market-priced accounts. Tested as an invariant. |
| R4 | Selling more than is held is **rejected and reported**, never clamped. |
| R5 | **No implicit currency conversion.** A price or entry in another currency leaves that part unvalued, and this is reported. Portfolios never add up accounts in different currencies; those accounts are listed separately. |
| R6 | Accounts that don't track cash, like a BTC wallet: a buy is an implicit contribution of cost + fee, and the net proceeds of a sale are an implicit withdrawal. |
| R7 | **Balance-snapshot accounts** like Mercado Pago: value = latest recorded balance + flows recorded after it, and the value is marked *estimated*. Yield for a period = Δbalance − net flows in that period. With no snapshot, value is estimated as contributions and the return is **unknown (null)**, never assumed to be 0. |
| R8 | An entry at the same instant as a snapshot counts as included in that snapshot. |
| R9 | Ordering: UTC timestamp, then type (deposit → buy → sell → income/fee → snapshot), then insertion order. The sort is stable. |
| R10 | A figure that cannot be computed honestly is `null`, and the UI shows "—". It is never 0. |

Valuation status is one of:

- `complete`: every holding has a value.
- `partial`: some holding has no price. Value covers the priced part, the
  return is null and the UI shows "Parcial".
- `estimated`: the value is inferred.
- `empty`: nothing has been recorded.

### Performance

The functions live in `domain/performance.dart`:

- **Modified Dietz** for money-weighted period returns.
- `annualize` refuses periods shorter than 30 days, because annualising a few
  days of crypto returns is meaningless.
- `periodYieldRate` and `averageDailyYield` serve snapshot accounts.

### Link to cash accounts (`domain/cash_link.dart`)

An investment entry can optionally move money in a Cartera account, but only
when both use the same currency. These movements adjust the balance as
**transfers**, never as income or expense, so investing does not show up as
"spending" or "income":

| Entry | Cash effect |
|---|---|
| deposit | − amount |
| withdrawal | + amount |
| buy | − (amount + fee) |
| sell | + (amount − fee) |
| income | + amount |
| fee | − amount |
| snapshot | none |

Deleting an entry reverses its cash effect. If the reversal fails, the entry
is restored. Deleting an account first shows the net reversal and asks for
confirmation. Archiving keeps everything. An entry whose removal would
invalidate later history (for example a buy that a later sale depends on)
cannot be deleted.

### Net worth (Home)

`netWorthProvider` = cash balance + the value of investment accounts **in the
app currency**. Other currencies are excluded and shown on the Investments
tab. The investment figure carries its provenance: En vivo, Desactualizado,
Estimado or Parcial.

## 4. Vexa Score

`lib/features/coach/domain/vexa_score_calculator.dart` is a pure function,
tested in `test/coach/vexa_score_calculator_test.dart`. Its behaviour is
identical to the previous provider; the calculation was extracted for
transparency, not changed.

| Factor | Weight | Rule |
|---|---|---|
| Ahorro | 25% | max(net, savings transfers) / income, against a 20% target (20% = 100). |
| Presupuesto | 25% | Average adherence over budgets with limit > 0: ≤80% used → 100, 80–100% → 100…60, >100% → 60…0. With no budgets: (1 − expenses/income), or 40 with no income. |
| Consistencia | 20% | Distinct days with records in the last 30. 12 days = 100. |
| Control de excesos | 15% | Current-month expense days above 2.5× the median day **and** above 50 lose 25 points each. Needs at least 3 days. |
| Salud general | 15% | income > 0 (+40), income ≥ expenses (+35), savings transfers > 0 (+25). |

There is no score at all without transactions.

Known limitations, kept for continuity and to be reviewed separately:

- The "above 50" threshold is in absolute currency units, so it doesn't
  scale across currencies such as JPY or MXN.
- Consistency counts any record, including income.

## 5. CSV import

Details are in [CSV_IMPORT.md](../integrations/CSV_IMPORT.md).

- Amounts are parsed from text straight to integer minor units. A value with
  more decimals than the currency allows, or beyond the ceiling, is
  **rejected, never rounded**.
- Deposits, withdrawals and transfers are **never** income or expense. In a
  Cartera account they are skipped by default, because the other side of the
  transfer is usually already recorded. In an investment account they become
  contributions (`deposit`/`withdrawal`, R1), never returns.
- Summary rows (balance, subtotal, total) are never imported.
- Investment rows go through the same validation as manual entries
  (`validateEntry`), so oversells and negative cash are rejected per row and
  reported, not clamped.
- Re-importing the same reference is blocked. A same-day, same-amount
  movement with no reference is flagged as a possible duplicate and excluded
  unless the user includes it.
- Every batch keeps every original row and can be undone. Undo removes
  exactly what that batch created.

## 6. Manual valuation (custom assets, GBM)

- A custom asset (`custom:SYMBOL`) has no market source. Its only price is
  the latest price the user entered (`PriceStore`, source `manual`). Any
  other source is ignored.
- It is shown with the **Manual** badge and its date. It is never labelled
  live, and with no manual price its value is "—" (unavailable), not 0.
- A manual price must be greater than 0 and not dated in the future. The
  quantity scale (0–8) is fixed once entries exist.
- P/L follows the same engine as every other asset: average cost, fees in
  the cost basis, realized on sell, unrealized at the manual price. This is
  pinned by an independently computed GBM case in
  `test/investments/custom_assets_test.dart`.
