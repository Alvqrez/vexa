# Security and privacy review

Scope: the Flutter app (Android is the supported platform) and the optional
self-hosted Intelligence service. Reviewed on branch `feat/vexa-evolution`.
Each item gives what was checked, what was found, and what was done.

## 1. Secrets and credentials

| Item | Finding | Status |
|---|---|---|
| Third-party API keys in the app | None. CoinGecko is used without a key; any market-data key for the Intelligence service lives in the server's environment (`VEXA_INTEL_COINGECKO_KEY`). | ✅ |
| Intelligence token | Entered at runtime and stored only in platform secure storage (Android Keystore through `flutter_secure_storage`, `encryptedSharedPreferences`). It never goes into `vexa_prefs.json`. The `--dart-define` route remains for development builds. | ✅ `intelligence_settings.dart`, tested |
| Token in URLs | URLs with `user:pass@` or a query/fragment are rejected, so a token cannot end up in a URL or in logs. | ✅ `validateServiceUrl` |
| Token comparison on the server | `secrets.compare_digest` (constant time). 401 responses do not echo the token. | ✅ pytest `test_unauthorized_response_does_not_echo_the_token` |
| PIN and password | Salted SHA-256 in secure storage (existing `LocalAuthService`). | ⚠️ Not changed in this work. A slow KDF (PBKDF2, Argon2) would be stronger against offline attacks on a rooted device. Recommended follow-up. |

## 2. Network

- **Release builds are HTTPS-only.** `usesCleartextTraffic` is enabled
  only in `android/app/src/debug/AndroidManifest.xml`, for a local
  development service. The URL validator rejects `http://` in release builds
  (`ServiceUrlProblem.cleartextNotAllowed`). In debug builds it accepts
  `http://` only for loopback, RFC 1918, link-local and `.local` hosts.
- Transport errors are classified as timeout, unreachable, TLS or other, so
  the UI shows an accurate message and never a fabricated result.
- The HTTP layer (`core/network/http_lite*.dart`) sends no cookies and keeps
  no credentials beyond the explicit `Authorization` header to the user's
  own service. `NetworkException.detail` never contains headers or bodies.
- No scraping, no automated logins and no invented endpoints. Mercado Pago
  and GBM offer no personal-account APIs; see
  [integrations](../integrations/README.md).

## 3. Imported files (CSV)

- **Local only.** The file is read through Android's Storage Access
  Framework (`ACTION_OPEN_DOCUMENT`) via the app's own channel in
  `MainActivity.kt`. No storage permission is requested, no third-party
  plugin is used, and the bytes are never uploaded.
- **Not retained.** The page drops the bytes after parsing. The batch keeps
  the parsed rows and the file's SHA-256, for traceability, undo and
  re-import detection.
- **Validated.** The importer enforces:
  - a size cap of 5 MB, enforced both in Kotlin and in Dart;
  - at most 20,000 rows, 200 columns and 10,000 characters per field;
  - rejection of binary content (NUL bytes, for example from XLSX or PDF);
  - strict amount parsing: more decimals than the currency allows, or more
    than the ceiling of 9×10¹⁵ minor units, means rejection, never rounding;
  - impossible dates (31/02) are rejected;
  - control characters are stripped from imported text.
- **Writes are explicit and reversible.** Nothing is written before the
  review and confirmation steps. Cash imports go in one Isar transaction.
  Investment imports are validated entry by entry against the account
  history, so oversells are rejected rather than clamped. Every batch can be
  undone.
- CSV formula injection (`=cmd…`) does not apply: the app does not export
  imported text to spreadsheets. If a CSV export of transactions is added
  later, escape cells that start with `= + - @`.

## 4. Data at rest

- Isar and `vexa_prefs.json` live in the app's private storage.
- ⚠️ **Android auto-backup is enabled by default** (`allowBackup` is not
  set). That means app data can be copied to the user's Google account
  backup, which Google encrypts, so it leaves the device. Turning backup off
  also removes restore when changing phones. It is a product decision and was
  **not changed**. Recommendation: set `android:allowBackup="false"`, or add
  `dataExtractionRules` that exclude the Isar directory and `vexa_prefs.json`,
  and give users an explicit export/import instead.
- The Isar database is not encrypted (Isar 3 has no encryption). It is
  protected by Android's per-app sandbox.

## 5. Logging

- `debugPrint` calls report error categories and identifiers. A review found
  no log of tokens, passwords, PINs or full financial records. Two existing
  messages include a single amount (`LoansNotifier.addPayment: invalid
  amount`) or a subscription name. `debugPrint` is stripped from release
  output only partially, so these are low risk; future work should avoid
  amounts in logs.
- The money migration logs counts only, and its report stores counts only.

## 6. Financial safety rules (verified in code and tests)

- No automated trading or payments. Investment features are informational.
  Forecasts are probabilities with their own track record, and the API never
  returns buy/sell fields (pytest
  `test_forecast_is_probabilistic_not_a_trade_signal`).
- Manual prices are labelled "Manual" with their date and are never
  presented as live market data (`QuoteFreshness.manual`, tested). A custom
  asset can only take manual prices.
- No fabricated data. Unknown values render "—". The Intelligence screen
  shows a "not connected" state when no URL is configured, and a failed
  connection check is never reported as success (tested).

## 7. Supply chain

- No new Dart or Gradle dependency was added in this work. `file_picker` was
  evaluated and rejected: v11 applies the Kotlin Gradle Plugin, which this
  Flutter no longer builds in plugins, and v8 requires an older compile SDK.
  A 100-line native channel replaced it.
- Python: no new runtime dependency.

## Open recommendations

1. Decide the backup policy (section 4).
2. Use a slow KDF for the PIN and password.
3. Encrypt sensitive prefs, or move them into secure storage, if more
   personal data is added.
4. Keep `intelligence_service` behind HTTPS when it is reachable beyond the
   LAN.
