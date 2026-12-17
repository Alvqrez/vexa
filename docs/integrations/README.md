# Integrations: what is real and what is not

Researched December 2026. Every claim links to its source. **Nothing in the
app assumes an API capability that isn't listed here as verified.**

| Provider | Status in Vexa | Data path |
|---|---|---|
| Mercado Pago (yield account) | ✅ Supported, manual | Balance snapshots and flows entered by the user |
| Bitcoin | ✅ Supported | Manual trades; price from CoinGecko (live, cached, with a stale fallback) |
| GBM | ⏳ Architecture ready, not enabled | None. The chip appears disabled with an explanation |
| CoinGecko | ✅ Used for BTC prices and history | Keyless public API, from the app and from the service |

## Mercado Pago

- **Finding:** there is no public API to read a *personal* account's balance
  or yield. Mercado Pago's developer platform is aimed at sellers and
  integrators (payments, checkout, reports of a merchant account's money
  movements), not at personal "Cuenta remunerada" yield data.
  Sources:
  [Reports](https://www.mercadopago.com.ar/developers/es/docs/checkout-api/additional-content/reports/introduction)
  and
  [All-transactions report](https://www.mercadopago.com.ar/developers/es/docs/checkout-api/additional-content/reports/account-money/introduction).
  Product background:
  [Vanguardia, Mexico](https://vanguardia.com.mx/informacion/ganancias-de-15-con-mercado-pago-todo-lo-que-debes-saber-sobre-este-producto-de-inversion-en-mexico-NG12508511).
- **Design:** the account is a *balance-snapshot* account (rule R7). The user
  records deposits and withdrawals and, from time to time, the balance shown
  in the Mercado Pago app. Yield is computed as Δbalance − net flows between
  snapshots. Vexa never infers a rate it hasn't observed.
- **Not built, on purpose:** scraping, credential capture, or reusing a
  seller access token for personal data. Each would put the user's account
  at risk and break the provider's terms.
- **Implemented: CSV import.** The "Dinero liberado" (released money)
  report has a fixed mapping based on Mercado Pago's
  [published field list](https://www.mercadopago.com.mx/developers/en/docs/reports/released-money/report-fields).
  The personal-account activity export is not publicly documented, so it goes
  through the generic statement mapping. See
  [CSV_IMPORT.md](CSV_IMPORT.md).

## GBM (Grupo Bursátil Mexicano)

- **Finding:** no public developer API was found.
  Source:
  [OpenBankingTracker: GBM](https://www.openbankingtracker.com/provider/gbm-grupo-bursatil-mexicano-sa-de-cv/apis).
- **Design:** `InvestmentInstitution.gbm` exists, with `tracksCash = true`
  and market pricing, so a brokerage account with cash and positions is
  modelled correctly once GBM assets can be priced.
- **Enabled, with manual valuation.**
  1. **Custom assets:** the user defines the ticker, name, class, venue
     (BMV, BIVA, SIC, other) and quantity scale.
  2. **Manual and historical prices:** each price is dated and stored in the
     price store with source `manual`. It is shown with the "Manual" badge
     and its date, and never as live data.
  3. **CSV import** of movements through the generic brokerage mapping. GBM
     does not publish its statement layout, so the user confirms the column
     mapping.
  4. **P/L** comes from the same portfolio engine as every other asset.
- **BMV/SIC price data: findings.** Real-time and delayed BMV data is a
  licensed product. BMV sells it through its
  [Market Data](https://www.bmv.com.mx/en/Grupo_BMV/Market_Data) offering
  and through vendors such as
  [LSEG](https://www.lseg.com/en/data-analytics/financial-data/exchange-data/mexican-stock-exchange)
  and ICE. API vendors that cover BMV, such as
  [Twelve Data](https://twelvedata.com/exchanges/XMEX), require an account
  key and plan, so the key would have to live on a server (for example the
  Intelligence service), never in the app. Scraper-based "APIs" were
  rejected. No source is integrated until there is a lawful, keyed
  server-side one; the `PriceSource` seam is ready for it.

## CoinGecko

- Keyless public API: about **5 calls per minute** per IP, at most **365
  days** of daily history.
  Sources:
  [keyless API](https://docs.coingecko.com/docs/keyless-public-api),
  [errors and rate limits](https://docs.coingecko.com/docs/errors-and-rate-limits),
  [pricing](https://coingecko.com/api/pricing).
- **App** (`lib/features/investments/data/market_data/market_data.dart`):
  - `/simple/price` and `/coins/{id}/market_chart`.
  - A 3-minute TTL cache with request coalescing.
  - Every quote is stored in Isar (`IsarPricePoint`).
  - When the API fails or rate-limits, the last stored price is shown as
    **Desactualizado** with its age, or as "Sin datos" if none exists.
  - No API key ships in the app.
- **Service** (`intelligence_service/vexa_intel/data.py`): candles are
  merged into SQLite so history grows beyond 365 days. An optional demo key
  is read from the server environment only.

## Adding a provider

1. Verify the capability in official documentation and add it to this file
   with a source.
2. Implement `MarketDataSource` (prices) or an importer that produces
   `InvestmentEntry` rows with `source` and `externalRef`.
3. Label data provenance in the UI (`DataProvenance`).
4. Add contract tests with captured responses.
5. Never store third-party credentials in the Flutter client. If a token is
   needed, it lives on a server the user controls.
