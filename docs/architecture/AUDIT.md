# Audit of the codebase before the evolution (branch `feat/vexa-evolution`)

This audit is the state of `main` at commit `3205861`, verified by reading the
code and running the tools, not taken from the README.

## Baseline

- Flutter 3.44 / Dart ^3.12, Riverpod 2.6, Isar 3.1, fl_chart.
- About 54k lines of Dart in 140 files, in a feature-first layout.
- `flutter analyze` was clean and **57 tests** passed.

## What works well, and was preserved

- **Cash ledger** (`home_provider.dart`):
  - Transfers are kept apart from transactions, so nothing is counted twice.
  - Writes persist first, then update memory, with rollback on failure.
  - Account balance adjustments are centralised.
- **`InsightsEngine`** is pure, with `nowOverride` for tests.
- The **privacy layer** ("Ocultar montos", `maskMoney`), the **`Haptics`
  gateway** that respects the user's setting, and **atomic local prefs**
  (temporary file plus rename).
- A careful startup: Isar opens with a timeout and a retry screen, and debug
  seed data is purged on the first release launch.

## Findings

| # | Finding | Severity | Resolution |
|---|---|---|---|
| A1 | The release `AndroidManifest` had no `INTERNET` permission, so `google_fonts` could not download fonts and release builds fell back to Roboto. | Medium (visual) | Fonts bundled; `google_fonts` removed; `INTERNET` added, now needed for prices. |
| A2 | `test/financial_calculations_test.dart` is tautological: it imports no production code and re-implements formulas inline. | High (false confidence) | Kept but known. Real tests now cover the new domain, the Vexa Score, income change and the API client. |
| A3 | The Vexa Score was computed inside a provider, with no tests. | Medium | Extracted to `computeVexaScore` without changing behaviour, then tested and documented. |
| A4 | The Home badge "+x% vs el mes anterior" sat under the **balance** but measured **income**, and compared a partial month with a full one. | Medium (misleading) | Now compares the same day-span and is labelled "Ingresos". `incomeChangeMonthToDate` is tested. |
| A5 | All money is `double` in the legacy layer. | Medium | New domain uses exact minor units. Legacy migration deferred (ADR-004). |
| A6 | 19 copy-pasted "glow orb" page backgrounds. | Low (maintainability) | Replaced by `VxPageBackground`. |
| A7 | No investments domain, no network layer, no market data. | — | Built (see the evolution plan). |
| A8 | Navigation used literal indices across 5 files. | Low | `AppTab` constants and `planSectionProvider`. |
| A9 | The floating nav bar ignored the system inset, so on Android 15+ edge-to-edge it could overlap the gesture area. | Low/Medium | Docked bar on the inset; `NavBarClearance`. |
| A10 | `BalanceDisplay` was unused and carried the same misleading label as A4. | Low | Removed. |
| A11 | `widget_test.dart` pumps the whole app without an Isar override, so it only checks that the app builds. | Low | Still known. |

## Security and privacy review

- **Data at rest:** Isar and the prefs JSON live in the app sandbox. The new
  collections hold no credentials.
- **Credentials:**
  - No third-party key exists in the client.
  - The optional `VEXA_INTELLIGENCE_TOKEN` is a compile-time define. It only
    authorises the user's own service instance, and its limits are
    documented.
  - The CoinGecko key, if any, is held by the server only.
- **Network:**
  - HTTPS to CoinGecko.
  - Cleartext is allowed in **debug builds only**, for a local service.
- **Logging:** no amounts or identifiers are logged by the new code.
- **Automation:** none. Investment features are informational, and every
  cash movement they cause is user-initiated and reversible.
- **Mock data:** none is shipped. The `Demo` provenance badge exists for
  development fixtures only.
