# Vexa Intelligence — API contract (v1)

- **Server:** `intelligence_service/vexa_intel/api.py`. The Pydantic models
  there are the source of truth.
- **Client:** `lib/features/intelligence/data/intelligence_api.dart`.
- **Contract tests:** `test/intelligence/intelligence_api_test.dart` parses
  real server output from `test/fixtures/intelligence/`. Regenerate the
  fixtures with `intelligence_service/scripts/export_contract_fixtures.py`.

## Conventions

- JSON over HTTP GET. Dates are `YYYY-MM-DD` strings for completed UTC days.
- Ratios are fractions: `0.052` means 5.2%. RSI is on a 0–100 scale.
- Any value that cannot be computed is `null`, never `0`. The client renders
  `null` as "—".
- The `vs` currency is lower-case in requests and responses.
- Auth: when the server has `VEXA_INTEL_TOKEN` set, every endpoint except
  `/v1/health` requires `Authorization: Bearer <token>`. The token
  authorises access to the user's own service instance only. No third-party
  credential is ever sent to, or stored in, the app.

## Errors

| Status | Body | Client kind |
|---|---|---|
| 401 / 403 | `{"detail": "unauthorized"}` | `unauthorized` |
| 404 | `{"detail": "unsupported asset 'x'"}` | `invalidRequest` (shows detail) |
| 422 | `{"detail": "..."}` (bad horizon, history too short) | `invalidRequest` (shows detail) |
| 503 | `{"detail": "market data unavailable: ..."}` | `unavailable` |
| other | — | `badResponse` |
| socket / timeout | — | `network` |

If no service URL is configured, every call fails with `notConfigured`
without touching the network. The URL is set at runtime in the app's
connection sheet, or with `--dart-define=VEXA_INTELLIGENCE_URL` in
development.

The client also classifies transport failures:

| Transport failure | Kind |
|---|---|
| timeout (30 s) | `timeout` |
| connection refused, DNS failure, no route | `network` |
| TLS/certificate failure | `insecureConnection` |

**URL validation** (client side, before saving):
- only `http` and `https`;
- a host is required;
- no credentials, query or fragment in the URL;
- `http://` is accepted only for loopback, RFC 1918, link-local and `.local`
  hosts;
- in release builds, `http://` is never accepted, because Android release is
  HTTPS-only.

## `GET /v1/health`

```json
{"status": "ok", "version": "1.1.0", "data_source": "coingecko", "model_version": "logit-v1"}
```

Requires no authentication. `status` is required; a body without it is
`badResponse`.

## `GET /v1/auth/check` (since 1.1.0)

```json
{"status": "ok", "auth_required": true}
```

Authenticated like every data endpoint, and it touches no market data. The
app uses it after `/v1/health` to tell "reachable" apart from "reachable and
the token works":
- `401` means the token was rejected;
- `404` means a 1.0 service; the app reports authentication as "not
  verified".

## `GET /v1/assets/{asset}/analysis?vs=mxn`

```jsonc
{
  "asset": "btc", "vs": "mxn",
  "as_of": "2026-12-11",            // last completed day used
  "last_close": 1834567.12,
  "data_points": 400,
  "history_start": "2025-11-07",
  "stale_warning": null,            // string when the source failed and cache was served
  "indicators": {
    "sma_20": 0.0, "sma_50": 0.0, "sma_200": null,   // null if history too short
    "ema_12": 0.0, "ema_26": 0.0,
    "rsi_14": 38.26,
    "macd": {"macd": 0.0, "signal": 0.0, "hist": 0.0},
    "volatility_30d": 0.546,        // annualised (√365), fraction
    "max_drawdown": -0.699,         // fraction, ≤ 0
    "current_drawdown": -0.660,
    "change_1d": -0.023, "change_7d": -0.059, "change_30d": -0.131
  },
  "trend": "up | down | sideways | unknown",
  "regime": {
    "label": "bull_calm | bull_volatile | bear_calm | bear_volatile | unknown",
    "explanation": "texto en español",
    "direction": "bull | bear", "volatility": "calm | volatile",
    "price_vs_sma": -0.0996, "volatility_percentile": 0.64
  },
  "series": [{"t": "2026-12-02", "close": 38.29}]    // daily closes
}
```

## `GET /v1/assets/{asset}/forecast?vs=mxn&horizon_days=7`

`horizon_days` must be 1, 7 or 30. Any other value returns 422, as does a
history too short to evaluate.

```jsonc
{
  "asset": "btc", "vs": "mxn", "horizon_days": 7,
  "model_version": "logit-v1",
  "as_of": "2026-12-11",
  "train_start": "2025-12-26", "train_end": "2026-12-04", "n_train": 344,
  "prob_up": 0.4798,                // P(close[as_of + h] > close[as_of])
  "prob_low": 0.4355, "prob_high": 0.5261,   // 10–90 % bootstrap band
  "baseline_prob_up": 0.4564,       // base rate of up-moves in training
  "coefficients": {"ret_1": -0.017, "...": 0.0},
  "evaluation": {                    // out-of-sample, purged walk-forward
    "n_test": 164, "test_start": "2026-06-24", "test_end": "2026-12-04",
    "brier_model": 0.324, "brier_baseline": 0.270,
    "log_loss_model": 0.861, "log_loss_baseline": 0.735,
    "accuracy": 0.396,
    "skill": -0.198,                 // 1 − brier_model / brier_baseline
    "skill_ci_low": -0.284, "skill_ci_high": -0.133,   // 90 % block bootstrap
    "verdict": "evidence_of_skill | inconclusive | no_skill | insufficient_data",
    "calibration": [{"bin_low": 0.4, "bin_high": 0.6, "mean_predicted": 0.5,
                     "observed_frequency": 0.45, "count": 80}]
  },
  "backtest": {                      // long-or-cash, non-overlapping holds
    "strategy_return": -0.276, "buy_hold_return": -0.036,
    "trades": 4, "cost_per_trade": 0.005          // charged on entry AND exit
  },
  "stale_warning": null,
  "disclaimer": "Estimación estadística basada en datos históricos. No es asesoría financiera…"
}
```

**Client obligations.** The app must:

- show `prob_low` and `prob_high` and the baseline next to `prob_up`;
- show the verdict;
- show the backtest net of costs next to buy-and-hold;
- show the disclaimer.

It must never present `prob_up` alone, or as a recommendation to trade.

## `GET /v1/models/performance?asset=btc&vs=mxn[&horizon_days=7]`

Resolves any matured forecasts first, then reports on the last 60 resolved
forecasts.

```jsonc
{
  "asset": "btc", "vs": "mxn", "horizon_days": null,
  "total": 12, "resolved": 5, "pending": 7,
  "brier_model": 0.25, "brier_baseline": 0.24,   // null until something resolves
  "hit_rate": 0.6, "skill": -0.04,
  "degraded": false,                // ≥ 20 resolved and model Brier > baseline × 1.05
  "window": 5
}
```

## Versioning

Breaking changes go under a new path prefix (`/v2`). Adding fields is
backward-compatible, because the client ignores unknown fields and treats a
missing field as `null`. `model_version` changes whenever features, model or
training procedure change. Ledger rows are keyed by `model_version`, so a new
model's live track record starts from zero.
