# Evolution plan and architecture decisions

Context: [AUDIT.md](AUDIT.md). The rules are in
[FINANCIAL_RULES.md](FINANCIAL_RULES.md) and the visual system is in
[DESIGN_SYSTEM.md](DESIGN_SYSTEM.md).

## Status

| Stage | Status |
|---|---|
| 1 Discovery | ✅ Done (AUDIT.md) |
| 2 Architecture plan | ✅ Done (this file) |
| 3 Design system | ✅ Done: tokens, bundled fonts, `vx_components` |
| 4 Core redesign | 🟡 Partial: navigation, Plan tab, Home hero with net worth, Investments and Intelligence screens. The other screens got tokens, fonts and background only. |
| 5 Investment domain | ✅ Mercado Pago (snapshots) and Bitcoin. GBM is architecture-ready but disabled ([integrations](../integrations/README.md)). |
| 6 Market data | ✅ CoinGecko source, TTL cache, coalescing, Isar price store, stale fallback |
| 7 Intelligence service | ✅ FastAPI service, indicators, evaluated probabilistic forecasts, ledger ([README](../../intelligence_service/README.md)) |
| 8 Flutter integration | ✅ Typed client, contract tests against real server output |
| 9 Validation | ✅ `flutter analyze` clean, Flutter and pytest suites passing, debug APK built |

### Finalization phase

| Area | Status |
|---|---|
| Exact cash money (integer cents + migration v1) | ✅ ADR-011 |
| CSV import (Mercado Pago "Dinero liberado", generic statement, generic brokerage; preview, duplicates, undo) | ✅ [CSV_IMPORT.md](../integrations/CSV_IMPORT.md), ADR-012/013 |
| GBM: custom assets, manual valuations, P/L | ✅ Enabled. No live BMV prices (licensed data, see [integrations](../integrations/README.md)) |
| Intelligence: runtime configuration, URL validation, health/auth check, error kinds | ✅ |
| Platform-neutral HTTP (`http_lite`) | ✅ No `dart:io` in features |
| Flutter web | ❌ Blocked by Isar (ADR-010) |
| Theme cleanup: `ink()` tint token, radii on `AppRadii`, indigo off-palette colors | ✅ Token level. Exceptions are in DESIGN_SYSTEM.md |
| Structural redesign of the 8 remaining screens | ❌ Not done (see below) |
| Security review | ✅ [SECURITY_REVIEW.md](../security/SECURITY_REVIEW.md) |

## Not done, or only partly done

- **Live BMV/SIC prices.** They need a licensed, server-side data
  contract. Custom assets are valued manually until then.
- **Provider-specific GBM or Mercado Pago personal-account CSV formats.**
  These are not publicly documented; the generic mappings cover them.
- **Flutter web** (ADR-010).
- **Structural redesign of the remaining screens:**
  - Cartera, Coach, Presupuesto and Metas internals;
  - Calendar, Loans, Subscriptions;
  - Profile and Settings.
- **Light mode.** Translucent white tints moved to the theme-aware `ink()`
  token, and the hardcoded colors found were fixed. A screen-by-screen visual
  pass on a device has not been done.
- Micro radii (2–4 px bars and dots) and splash shapes stay literal by
  design.

## ADRs

### ADR-001: Exact money in the new domain

Investments use integer minor units with an ISO currency, quantities at a
fixed scale, `BigInt` intermediates and half-even rounding. Cost basis and P/L
compound over many trades, and floating-point drift is unacceptable there.
There is no `decimal` dependency; the code needed is small and fully tested.

### ADR-002: Additive Isar collections only

`IsarInvestmentAccount`, `IsarInvestmentEntry` and `IsarPricePoint` were
added, and no existing schema changed. SHA1 checks confirmed that the 8
legacy `.g.dart` files are byte-identical, so existing user data opens
untouched.

### ADR-003: Investment cash links are transfers

An entry may move money in a Cartera account through `adjustBalance`, but it
never creates an income or expense transaction. Investing doesn't change
"spending", and the net-worth total stays correct.

### ADR-004: Keep the legacy `double` ledger for now

Migrating every amount touches all features and stored data in a production
app used daily. It needs its own plan: a dual-write period, a verification
report and a reversible migration. The bridge is `Money.fromDouble`, using the
shortest round-trip string.

### ADR-005: Balance-snapshot model for Mercado Pago

There is no public personal-account API. Rather than invent a rate or scrape
the app, the user records balances, and yield is Δbalance − flows. With no
snapshot, the return is unknown rather than zero.

### ADR-006: Intelligence runs as a separate Python service

The brief asked for pandas and scikit-learn, and models plus market data
shouldn't live on the phone. The client is configured at compile time
(`--dart-define`). Unconfigured builds show a "not connected" state, never
placeholder figures.

### ADR-007: Forecasts must earn their place

Every forecast ships with:

- its baseline and an uncertainty band;
- a purged walk-forward evaluation with a skill interval and a verdict;
- a backtest net of costs;
- a live ledger with a degradation flag.

The UI leads with the verdict. "No skill" is a valid, displayed result, not
something to hide.

### ADR-008: Navigation is five tabs, with Plan merging Presupuesto and Metas

Adding Inversiones without pushing anything behind a "More" menu meant
merging two closely related planning screens. Both are embedded unchanged
and kept alive with `IndexedStack`. Tab indices are centralised in `AppTab`.

### ADR-009: Bundle fonts

Geist and Geist Mono are bundled under the OFL licence. This removes the
`google_fonts` runtime fetch that failed in release (A1), gives deterministic
typography, and drops a dependency.

### ADR-010: Flutter web is not a supported target

Isar 3 has no web backend: `isar_flutter_libs` is FFI-only and Isar's own
web support was never released for 3.x. `flutter build web` fails for that
reason, not because of app code. The network layer is already
platform-neutral (`http_lite` with conditional imports). A web build would
need a storage abstraction with a web implementation, such as IndexedDB or
SQLite-wasm. That is a project of its own, and silently shipping a web build
without persistence would lose user data. Android is the supported platform.

### ADR-011: Integer cents for the cash ledger (supersedes ADR-004)

Cents columns were added next to the existing doubles, which are kept as the
pre-migration record. Migration v1 backfills them idempotently, one
transaction per collection, with a report. Mappers fall back to the double
when cents are null, so a failed migration never changes what the user sees.
All balance arithmetic is integer.

### ADR-012: Own Storage Access Framework channel instead of `file_picker`

`file_picker` 11 applies the Kotlin Gradle plugin, which Flutter 3.44 no
longer compiles in plugins. Version 8 requires an older compile SDK. A small
`MethodChannel` (`vexa/document_picker` in `MainActivity.kt`) opens
`ACTION_OPEN_DOCUMENT` instead. It needs no permission and no dependency,
enforces a 5 MB cap, and reports errors with typed codes. Other platforms use
paste.

### ADR-013: CSV import is local, reviewed and reversible

Parsing, mapping, validation and duplicate detection run on the device in
pure Dart (`features/import/domain`). Nothing is written until the user
confirms the reviewed preview. Each batch (`IsarImportBatch`) records the
file hash and every original row with its outcome, which gives traceability
and undo. Formats are only provider-specific when the provider publishes
the layout (Mercado Pago "Dinero liberado"). Everything else uses a generic
mapping that the user confirms.
