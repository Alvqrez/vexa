# CSV import

The code is in `lib/features/import/`. The domain layer (`domain/`) is pure
and unit-tested, the application layer is in `data/`, and the UI is in
`presentation/import_page.dart`.

Entry points:
- **Perfil → Importar movimientos (CSV)**;
- the import icon on a Cartera account;
- **⋮ → Importar CSV** on an investment account.

## Flow

1. **Choose a file**, or paste the text.
   - Android uses the Storage Access Framework: no permission, no upload.
   - Other platforms can paste only.
2. **Inspect and detect.** The importer reads the file as follows:
   - UTF-8 with BOM, or Windows-1252/Latin-1 as fallback;
   - delimiter detected among `,` `;` tab `|`;
   - preamble lines above the header are skipped;
   - formats are ranked by header match.
3. **Map columns.** The proposal comes from Spanish and English synonyms,
   and the user can change any column. The importer detects the date order
   (DMY/MDY/YMD), the decimal style (`1,234.56` or `1.234,56`) and the sign
   convention. A live sample shows how the first rows are read.
4. **Preview and validation.** Every row gets a kind, a signed amount in
   exact minor units, issues (errors or warnings) and a duplicate status.
5. **Review.** The user can:
   - filter the rows;
   - toggle any row whose problems the user can override;
   - open a row to see the original cells and change its kind;
   - change one kind across all rows at once.
6. **Confirm.** A dialog shows the account, the count, inflows, outflows and
   the balance change.
7. **Summary.** The summary shows imported, skipped and rejected rows (with
   reasons) and offers **Deshacer**. Every batch can also be undone later
   from the history.

## Formats

| Format | Verified? | Notes |
|---|---|---|
| **Mercado Pago · Dinero liberado** (`mercadopago_release`) | ✅ Columns from the [public documentation](https://www.mercadopago.com.mx/developers/en/docs/reports/released-money/report-fields) | See the details below this table. Fixed mapping. |
| **Estado de cuenta genérico** (`generic_cash`) | Generic | Date and description, plus a signed amount, or separate *cargo*/*abono* columns. Optional type and reference. |
| **Casa de bolsa (GBM u otra)** (`generic_brokerage`) | Generic | Date, type, symbol, quantity, amount (gross, excluding fee) and optional fee/reference. |

Details of the Mercado Pago format:
- It uses `DATE`, `SOURCE_ID`, `RECORD_TYPE`, `DESCRIPTION`,
  `NET_CREDIT_AMOUNT` and `NET_DEBIT_AMOUNT`.
- Amount = credit − debit. This follows the MX documentation; the docs
  disagree between countries.
- `initial_available_balance`, `subtotal`, `total` and `available_balance`
  are summaries, not movements.
- `payout` and `withdrawal` are transfers to the user's bank. `reserve_*`,
  `mediation` and `dispute` are held funds (adjustments).
- An unknown description is classified by sign and flagged.

Not supported, because it is not publicly documented:
- the **personal-account activity export** of Mercado Pago;
- **GBM statements**.

Use the generic formats for these; the user confirms the mapping.

## Kinds and ledger effect (no double counting)

| Kind | Cartera account | Investment account |
|---|---|---|
| Ingreso, Venta, Dividendo, Interés, Rendimiento, Reembolso (+) | Income transaction | Sale → `sell`; dividend/interest/yield → `income`; income and refund are rejected (reclassify) |
| Gasto, Compra, Comisión, Reembolso (−) | Expense transaction | Purchase → `buy` (symbol and quantity required); fee → `fee` |
| Depósito, Retiro, Transferencia | **Skipped:** a transfer is neither income nor expense | `deposit` / `withdrawal`. These are contributions, never returns (R1) |
| Ajuste, Resumen | Skipped (review) | Skipped |

The user can reclassify any row, for example a deposit that really was
income.

## Duplicates

- **Same reference already imported** (any non-undone batch into the same
  account, or an investment entry's `externalRef`): excluded, and cannot be
  included.
- **Same reference twice in the file:** the second copy is excluded.
- **No reference, but the same day, amount and direction as an existing
  movement:** this is a *possible duplicate*. It is excluded by default and
  the user can include it.
- **The same file (SHA-256) imported before:** a banner shows the date of
  that import.

## Traceability

`IsarImportBatch` stores:
- the file name and its SHA-256;
- the format and the target account;
- for **every** row, its original cells, kind, outcome, reference and the id
  of the record it created.

Imported transactions are tagged `importado`, and their note names the file
and line. Investment entries use `EntrySource.csvImport` and an
`externalRef`.

## Money

- Amounts are parsed straight to integer minor units, at the currency's
  scale for investments and in cents for Cartera. They never go through
  `double`.
- Cash imports are written atomically with
  `TransactionsNotifier.addMany`. The balance changes once per account by the
  exact integer net, and undo uses `deleteMany`.
- Tests:
  - 1,000 rows of 0.10 in and out net to exactly 0;
  - 1,000 × 0.01 gives a balance of exactly 10.00.

## Tests

- `test/import/csv_domain_test.dart`: parser, values, formats and engine.
- `test/import/import_service_test.dart`: real Isar.
- `test/widgets/import_flow_test.dart`: the full UI flow, errors and
  reclassification.
