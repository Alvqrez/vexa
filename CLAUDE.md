# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

`vexa_finance` ("Vexa") is a personal-finance Flutter app (Android, iOS, Web, Windows, macOS, Linux), in production and used daily. It tracks accounts, transactions, budgets, goals, loans and subscriptions, and layers analytics on top: a financial "Coach" with a local insights engine, a 0–100 Vexa Score, cashflow projections, and a financial calendar. It also tracks investments (Mercado Pago yield accounts via balance snapshots, Bitcoin with CoinGecko prices) and can connect to an optional, self-hosted Python intelligence service (`intelligence_service/`). The UI is in Spanish; the default locale is `es`.

Key docs: `docs/architecture/{AUDIT,EVOLUTION_PLAN,FINANCIAL_RULES,DESIGN_SYSTEM}.md`, `docs/integrations/{README,CSV_IMPORT}.md` (verified provider capabilities, CSV import), `docs/intelligence/API_CONTRACT.md`, `docs/security/SECURITY_REVIEW.md`.

## Common Commands

```bash
flutter pub get          # Install dependencies
flutter run              # Run on connected device/emulator
flutter test             # Run all tests
flutter test test/financial_calculations_test.dart  # Run a single test file
flutter analyze          # Static analysis / lint
dart run build_runner build --delete-conflicting-outputs  # Regenerate Isar *.g.dart after model changes
flutter build apk        # Build Android APK
flutter build web        # Build web version

# Intelligence service (optional, Python 3.11+)
cd intelligence_service && python -m venv .venv && .venv/Scripts/pip install -r requirements.txt
.venv/Scripts/python -m pytest -q                         # service tests
.venv/Scripts/python scripts/export_contract_fixtures.py  # refresh Flutter contract fixtures
uvicorn vexa_intel.api:app --port 8000                    # run; app: --dart-define=VEXA_INTELLIGENCE_URL=http://10.0.2.2:8000
```

## Architecture

Feature-first layout under `lib/features/<feature>/{domain,presentation}`, with cross-cutting code in `lib/core/` and `lib/shared/`.

- **State management:** Riverpod (`StateNotifierProvider` for mutable collections, `Provider` for derived/computed values). The financial brain lives in `lib/features/home/presentation/providers/home_provider.dart` (accounts, transactions, balances, transfers, monthly stats, prediction).
- **Persistence:** [Isar](https://isar.dev) local DB. Entity schemas live in `lib/core/data/isar/` (each `isar_*.dart` has a generated `*.g.dart`). `lib/core/data/isar_service.dart` opens the DB; `core/providers/isar_provider.dart` exposes it. Domain models (`features/**/domain/models`) are plain Dart; each provider converts to/from its `Isar*` row. Some flags (e.g. account `isSavings`, monthly savings tally) are stored via `local_prefs_service.dart` — a lightweight JSON key-value store (`vexa_prefs.json`, atomic tmp+rename writes, in-memory cache) used to avoid Isar schema migrations.
- **Entry point:** `lib/main.dart` opens Isar with a timeout + retry screen and purges debug seed data on first release launch, then mounts `app.dart` inside a `ProviderScope`. `app.dart` watches `subscriptionAutoProcessProvider` so due subscriptions are charged automatically.
- **Navigation:** `features/shell/presentation/pages/main_shell.dart` hosts 5 tabs — Inicio · Cuentas · Invertir · Plan · Coach (Plan = Presupuesto + Metas + Compromisos behind a segmented control). The bar (`shared/widgets/app_bottom_nav.dart`) is a floating glass capsule with a separate "+" quick-add circle placed by the shell. Navigate only via `AppTab` constants and `planSectionProvider` (`lib/shared/navigation/app_tabs.dart`); ask the shell for quick add / transfer with `requestShell`; end tab scroll content with `NavBarClearance` (includes the system inset).
- **Design system ("liquid glass"):** `lib/shared/design_system/` — `vx_glass.dart` (VxBackdrop, VxGlass with roles card/control/chrome, VxPressable, VxSheetSurface, VxGrain), `vx_motion.dart` (VxOdometer, VxSparkline, VxPaceBar, VxRing, VxArcGauge, VxEntrance) and `vx_components.dart` (VxSurface, VxAmount, VxDelta, VxProvenanceBadge, VxSegmented, …) on tokens in `core/theme` and `AppRadii`. Blur depth follows Ajustes › Calidad visual (`visualQualityProvider`: Alto/Medio/Bajo, `core/providers/appearance_provider.dart`, also the Inicio cover photo). Fonts (Manrope for all UI text and figures, Geist Mono for tickers) are bundled in `assets/fonts`. Accent = Ion blue (historical token name `emerald*`); green/red only for signed money. Label data provenance (Manual / En vivo / Estimado / Desactualizado / Demo / Sin datos); show "—" for unknown values, never 0. See `docs/architecture/DESIGN_SYSTEM.md`.
- **Investments** (`lib/features/investments`): pure domain (`money.dart` exact minor units + `Quantity`, `portfolio_engine.dart` rules R1–R10, `performance.dart`, `cash_link.dart`), Isar repository, `market_data/` (CoinGecko, TTL cache, Isar price store, stale fallback). Investment cash links adjust Cartera balances as transfers, never income/expense.
- **Intelligence** (`lib/features/intelligence`): typed client for the Python service. Configured at runtime from the screen's connection sheet (URL in `LocalPrefs`, token in `flutter_secure_storage`; `intelligence_settings.dart`), with `--dart-define` (`VEXA_INTELLIGENCE_URL`, `VEXA_INTELLIGENCE_TOKEN`) as a development fallback. `validateServiceUrl` rejects `http://` on public hosts, and always in release builds (Android release is HTTPS-only). Unconfigured builds show a "not connected" state; `checkConnection()` = `/v1/health` + `/v1/auth/check`.
- **CSV import** (`lib/features/import`): pure `domain/` (RFC 4180 parser with limits, exact amount/date parsers, formats: Mercado Pago "Dinero liberado", generic statement, generic brokerage; preview/duplicate engine), `data/import_service.dart` (commits to Cartera via `TransactionsNotifier.addMany` or to an investment account via `addEntry`; every batch stored in `IsarImportBatch` and undoable). Files are picked through the app's own Android SAF channel `vexa/document_picker` (`MainActivity.kt`; no `file_picker`), processed locally and not retained. See `docs/integrations/CSV_IMPORT.md`.
- **Custom assets** (GBM/BMV): user-defined `custom:` assets (`IsarCustomAsset`) valued only with manual prices (`PriceStore`, source `manual`, `QuoteFreshness.manual`) — never shown as live data.
- **Networking:** use `core/network/http_lite.dart` (`platformHttpGet`, conditional io/web import, `NetworkException` with a failure kind). Do not import `dart:io` in feature code.
- **Web:** `flutter build web` does not work because Isar 3 has no web backend (ADR-010 in `EVOLUTION_PLAN.md`). Android is the supported target.
- **Money-moving automation:** subscription charges (`subscriptions/.../subscription_processor_provider.dart`), loan origination/payment transactions (`loans_provider.dart`), and savings transfers all create real `Transaction`s and adjust account balances. Writes follow a fail-safe order: persist to Isar first, then mutate in-memory state/balances, with rollback on failure.

## Conventions

- Financial calculations must be mathematically correct and guard against division by zero, empty data, and partial months. Insights/score factors return nothing rather than showing misleading figures when data is insufficient.
- After editing any `lib/core/data/isar/isar_*.dart` model, regenerate code with `build_runner` (see commands). `build.yaml` scopes isar_generator to `lib/core/data/isar/**` because its analyzer cannot parse extension types used elsewhere; keep Isar models in that folder. Schema changes must be additive (new collections/fields) so existing user data opens untouched.
- **Never use Dart null-aware collection elements (`[?x]`, `{?k: v}`) anywhere under `lib/`** — isar_generator's parser rejects them and `build_runner` fails. Use `if (x != null) x` instead.
- Money is exact: the cash ledger stores integer cents (`core/money/cash_money.dart`: `toCents`, `fromCents`, `addCash`, `sumCash`); investments use `Money`/`Quantity`. Never sum raw doubles for balances. See `FINANCIAL_RULES.md` § Money.
- Colors come from `context.colors` (`VexaColors`); for translucent foreground tints use `c.ink(alpha)` (works in light and dark), not `Colors.white.withValues`. Radii come from `AppRadii` (exceptions in `DESIGN_SYSTEM.md`).
- Tests use real Isar (`test/helpers/test_isar.dart`) and the real shell (`test/helpers/app_harness.dart`); wait with `pumpUntil`, not fixed pump counts.
- Pure calculations live in `domain/` and are unit-tested (e.g. `computeVexaScore`, `incomeChangeMonthToDate`, `valueAccount`). Don't compute financial figures inside widgets or providers.
- Use `Haptics` (never `HapticFeedback` directly) and respect `animationsEnabledProvider` / `AppMotion.enabled`.
- No third-party API keys in the client; no automated financial actions — investment features are informational and user-controlled.
- Run `flutter analyze` (must be clean) and `flutter test` before committing.

## Dependencies

Defined in `pubspec.yaml`: `flutter_riverpod`, `isar` (+ `isar_flutter_libs`), `path_provider`, `intl`, `fl_chart`, `uuid`, `image_picker`, `flutter_secure_storage`, `crypto`, `flutter_local_notifications`, `timezone`, and `flutter_lints` (dev). Run `flutter pub get` after any change to `pubspec.yaml`. Note: local key-value prefs use a custom JSON file (see Architecture), not `shared_preferences`. `google_fonts` was removed (fonts are bundled). HTTP goes through `core/network/http_lite.dart` (`dart:io` `HttpClient` on native, `fetch` on web) — no `http`/`dio` dependency. The Python service's dependencies are in `intelligence_service/requirements.txt`.

## Linting

The project uses `flutter_lints` via `analysis_options.yaml`. Run `flutter analyze` to catch issues before committing.
