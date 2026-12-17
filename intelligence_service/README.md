# Vexa Intelligence service

A small, self-hosted Python service that gives the Vexa app market analysis
and **probabilistic, evaluated** forecasts. It runs apart from the phone, so
models, market data and any provider key stay off the device.

> Everything this service returns is informational. It never places orders,
> and the app never acts on it automatically.

## What it does

| Endpoint | Purpose |
|---|---|
| `GET /v1/health` | Liveness, data source and model version. No auth. |
| `GET /v1/auth/check` | Confirms the bearer token is accepted (`auth_required` says whether the server enforces one). No market data. Since 1.1.0. |
| `GET /v1/assets/{asset}/analysis?vs=` | Price history plus indicators (SMA 20/50/200, EMA 12/26, RSI 14, MACD, 30-day volatility, drawdown), trend and market regime. |
| `GET /v1/assets/{asset}/forecast?vs=&horizon_days=1\|7\|30` | P(price higher after *h* days) with an uncertainty interval, the baseline rate, an out-of-sample evaluation, a cost-aware backtest and a verdict. Each forecast is recorded in the prediction ledger. |
| `GET /v1/models/performance?asset=&vs=&horizon_days=` | Live performance of past forecasts from the ledger, with a degradation flag. |

The full schema is in [docs/intelligence/API_CONTRACT.md](../docs/intelligence/API_CONTRACT.md).
The only supported asset is `btc`. The quote currency (`vs`) is any currency
CoinGecko supports, for example `mxn` or `usd`.

## How forecasts are made, and why they are usually "no skill"

- **Question:** P(close[t+h] > close[t]).
- **Baseline:** the base rate of up-moves in the training window. A model is
  only worth showing if it beats this baseline.
- **Model (`logit-v1`):** L2 logistic regression on 7 standardised,
  backward-looking features (1/5/20-day returns, RSI, relative MACD histogram,
  distance to SMA50, 20-day volatility).
- **Evaluation:** expanding-window walk-forward, starting with 180 days of
  training and stepping 30 days. Training rows whose label window reaches the
  test period are **purged**, so no future data leaks into training. Metrics
  are the Brier score and log loss, each compared to the baseline. Skill is
  `1 − Brier_model / Brier_baseline`, and its 90% interval comes from a
  moving-block bootstrap.
- **Verdict:**
  - `insufficient_data` when there are fewer than 60 test rows.
  - `evidence_of_skill` when the lower bound of the skill interval is above 0.
  - `inconclusive` when skill is positive but the interval crosses 0.
  - `no_skill` otherwise.
- **Uncertainty of today's probability:** a 10th–90th percentile band from a
  50-model bootstrap ensemble.
- **Backtest:** long-or-cash over non-overlapping *h*-day holds, charging
  `VEXA_INTEL_COST` (default 0.5%) on every entry **and** exit, compared with
  buy-and-hold over the same test window.
- **Ledger:** forecasts are stored once per (asset, vs, horizon, model, day)
  and resolved when the outcome is known. A forecast set is flagged
  `degraded` when there are at least 20 resolved forecasts and the live Brier
  score is more than 5% worse than the baseline.

For a liquid asset like BTC, expect `no_skill` or `inconclusive` most of the
time. The app shows this verdict prominently instead of hiding it. A
forecast without demonstrated skill is presented as such, not as a signal.

## Run it locally

Requires Python 3.11 or later.

```bash
cd intelligence_service
python -m venv .venv
.venv/Scripts/activate            # Windows  (macOS/Linux: source .venv/bin/activate)
pip install -r requirements.txt
uvicorn vexa_intel.api:app --port 8000
```

Then connect the app. In **Inversiones → Inteligencia → Conectar servicio**
(or the tune action in the app bar), enter the URL and, optionally, the token, and tap
**Guardar y probar conexión**. The app validates the URL, calls `/v1/health` and
`/v1/auth/check`, and stores the token in Android secure storage. As a
development fallback, you can also bake the values in at build time:

```bash
# Android emulator (10.0.2.2 is the host's loopback)
flutter run --dart-define=VEXA_INTELLIGENCE_URL=http://10.0.2.2:8000

# Physical device on the same network: bind to the LAN and use a token
VEXA_INTEL_TOKEN=change-me uvicorn vexa_intel.api:app --host 0.0.0.0 --port 8000
flutter run --dart-define=VEXA_INTELLIGENCE_URL=http://192.168.x.y:8000 \
            --dart-define=VEXA_INTELLIGENCE_TOKEN=change-me
```

Cleartext `http://` is allowed **only in debug builds**
(`android/app/src/debug/AndroidManifest.xml`). A release build needs the
service behind HTTPS, for example a reverse proxy with a certificate.

The app's URL check enforces the same rule: in release builds it refuses
`http://`, and in debug builds it accepts `http://` only for private and
loopback hosts.

If no URL is configured, the Inteligencia screen says the service is not
connected. It never shows placeholder numbers.

## Configuration (environment variables)

| Variable | Default | Meaning |
|---|---|---|
| `VEXA_INTEL_DATA_DIR` | `var` | Folder for `candles.sqlite` and `ledger.sqlite`. |
| `VEXA_INTEL_SOURCE` | `coingecko` | `coingecko` or `csv`. |
| `VEXA_INTEL_CSV_DIR` | `data` | For the `csv` source: `<asset>_<vs>.csv` files with `date,close` columns. |
| `VEXA_INTEL_COINGECKO_KEY` | none | Optional CoinGecko demo key, sent only from the server. |
| `VEXA_INTEL_TOKEN` | none | If set, every endpoint except health requires `Authorization: Bearer <token>`. |
| `VEXA_INTEL_COST` | `0.005` | Per-side transaction cost used in the backtest. |

### Market data limits

The keyless CoinGecko API allows about 5 calls per minute and serves at most
365 days of daily history
([docs](https://docs.coingecko.com/docs/keyless-public-api)). The service
stores candles in SQLite and merges them on every refresh, so usable history
grows past 365 days over time. It drops the still-forming UTC day. If the
source is unavailable it serves cached data with a `stale_warning`, and
returns 503 when it has no data at all.

## Tests

```bash
.venv/Scripts/python -m pytest -q
```

The tests cover:

- indicators, checked against hand-computed values;
- purging, verified so no training label reaches into the test window;
- metrics and the backtest cost accounting;
- ledger idempotency, resolution and degradation;
- the API contract, auth, the stale and unavailable paths;
- a regression test that SQLite connections are closed.

### Contract fixtures for the Flutter client

`test/intelligence/intelligence_api_test.dart` parses real responses of this
service. Regenerate them after any schema change:

```bash
.venv/Scripts/python scripts/export_contract_fixtures.py
```

The fixtures use a synthetic random walk, not market data.
