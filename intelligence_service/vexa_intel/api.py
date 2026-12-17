"""Vexa Intelligence HTTP API (FastAPI).

Contract: docs/intelligence/API_CONTRACT.md (also served live at /docs).
All responses are informational. The service never places orders and never
returns buy/sell instructions.
"""
from __future__ import annotations

import math
import os
import secrets
from pathlib import Path
from typing import Literal

import pandas as pd
from fastapi import Depends, FastAPI, Header, HTTPException, Query
from pydantic import BaseModel

from . import indicators as ind
from . import modeling
from .data import (SUPPORTED_ASSETS, CandleStore, CoinGeckoSource, CsvSource,
                   DailySource, DataUnavailable, load_history)
from .ledger import Ledger

API_VERSION = "1.1.0"
HORIZONS = (1, 7, 30)
DISCLAIMER = (
    "Estimación estadística basada en datos históricos. No es asesoría "
    "financiera ni garantiza resultados. Los mercados pueden comportarse de "
    "forma distinta a su historia."
)


def _f(x) -> float | None:
    """JSON-safe float: NaN/inf → None (never serialise fake numbers)."""
    if x is None:
        return None
    x = float(x)
    return None if math.isnan(x) or math.isinf(x) else x


# ── Schemas ──────────────────────────────────────────────────────────────────

class AuthCheck(BaseModel):
    status: str
    auth_required: bool


class Health(BaseModel):
    status: str
    version: str
    data_source: str
    model_version: str


class PricePoint(BaseModel):
    t: str
    close: float


class Macd(BaseModel):
    macd: float | None
    signal: float | None
    hist: float | None


class Indicators(BaseModel):
    sma_20: float | None
    sma_50: float | None
    sma_200: float | None
    ema_12: float | None
    ema_26: float | None
    rsi_14: float | None
    macd: Macd
    volatility_30d: float | None
    max_drawdown: float | None
    current_drawdown: float | None
    change_1d: float | None
    change_7d: float | None
    change_30d: float | None


class Regime(BaseModel):
    label: str
    explanation: str
    direction: str | None = None
    volatility: str | None = None
    price_vs_sma: float | None = None
    volatility_percentile: float | None = None


class Analysis(BaseModel):
    asset: str
    vs: str
    as_of: str
    last_close: float
    data_points: int
    history_start: str
    stale_warning: str | None
    indicators: Indicators
    trend: str
    regime: Regime
    series: list[PricePoint]


class Evaluation(BaseModel):
    n_test: int
    test_start: str | None
    test_end: str | None
    brier_model: float | None
    brier_baseline: float | None
    log_loss_model: float | None
    log_loss_baseline: float | None
    accuracy: float | None
    skill: float | None
    skill_ci_low: float | None
    skill_ci_high: float | None
    verdict: Literal["evidence_of_skill", "inconclusive", "no_skill", "insufficient_data"]
    calibration: list[dict]


class Backtest(BaseModel):
    strategy_return: float | None
    buy_hold_return: float | None
    trades: int
    cost_per_trade: float | None = None


class Forecast(BaseModel):
    asset: str
    vs: str
    horizon_days: int
    model_version: str
    as_of: str
    train_start: str
    train_end: str
    n_train: int
    prob_up: float
    prob_low: float
    prob_high: float
    baseline_prob_up: float
    coefficients: dict[str, float]
    evaluation: Evaluation
    backtest: Backtest
    stale_warning: str | None
    disclaimer: str


class LivePerformance(BaseModel):
    asset: str
    vs: str
    horizon_days: int | None
    total: int
    resolved: int
    pending: int
    brier_model: float | None
    brier_baseline: float | None
    hit_rate: float | None
    skill: float | None
    degraded: bool | None
    window: int | None = None


# ── App factory ──────────────────────────────────────────────────────────────

def create_app(source: DailySource | None = None, data_dir: str | Path | None = None,
               token: str | None = None) -> FastAPI:
    data_dir = Path(data_dir or os.environ.get("VEXA_INTEL_DATA_DIR", "var"))
    data_dir.mkdir(parents=True, exist_ok=True)
    if source is None:
        if os.environ.get("VEXA_INTEL_SOURCE", "coingecko") == "csv":
            source = CsvSource(os.environ.get("VEXA_INTEL_CSV_DIR", "data"))
        else:
            source = CoinGeckoSource(api_key=os.environ.get("VEXA_INTEL_COINGECKO_KEY"))
    token = token if token is not None else os.environ.get("VEXA_INTEL_TOKEN")
    cost = float(os.environ.get("VEXA_INTEL_COST", "0.005"))

    store = CandleStore(data_dir / "candles.sqlite")
    ledger = Ledger(data_dir / "ledger.sqlite")
    app = FastAPI(title="Vexa Intelligence", version=API_VERSION)

    def auth(authorization: str | None = Header(default=None)) -> None:
        if not token:
            return
        expected = f"Bearer {token}"
        if not authorization or not secrets.compare_digest(authorization, expected):
            raise HTTPException(status_code=401, detail="unauthorized")

    def history(asset: str, vs: str) -> tuple[pd.Series, str | None]:
        if asset not in SUPPORTED_ASSETS:
            raise HTTPException(404, f"unsupported asset {asset!r}")
        try:
            return load_history(source, store, asset, vs)
        except DataUnavailable as e:
            raise HTTPException(503, f"market data unavailable: {e}") from e

    # Forecasts are deterministic for a given history, so cache per last
    # completed day. Bounded to avoid unbounded growth.
    forecast_cache: dict[tuple, tuple] = {}

    def compute_forecast(asset: str, vs: str, horizon: int, closes: pd.Series):
        key = (asset, vs, horizon, closes.index[-1], len(closes))
        if key not in forecast_cache:
            wf = modeling.walk_forward(closes, horizon)
            now = modeling.predict_now(closes, horizon)
            bt = {"strategy_return": None, "buy_hold_return": None, "trades": 0}
            if wf.n_test:
                probs = pd.Series(wf.p_model, index=wf.test_index)
                bt = modeling.backtest_long_cash(closes, probs, horizon, cost=cost)
            if len(forecast_cache) > 64:
                forecast_cache.clear()
            forecast_cache[key] = (wf, now, bt)
        return forecast_cache[key]

    @app.get("/v1/health", response_model=Health)
    def health() -> Health:
        return Health(status="ok", version=API_VERSION, data_source=source.name,
                      model_version=modeling.MODEL_VERSION)

    @app.get("/v1/auth/check", response_model=AuthCheck,
             dependencies=[Depends(auth)])
    def auth_check() -> AuthCheck:
        """Cheap authenticated probe for the app's "Probar conexión": it
        touches no market data, so it answers fast and never hits the
        upstream provider."""
        return AuthCheck(status="ok", auth_required=bool(token))

    @app.get("/v1/assets/{asset}/analysis", response_model=Analysis,
             dependencies=[Depends(auth)])
    def analysis(asset: str, vs: str = Query("usd", min_length=3, max_length=4)) -> Analysis:
        closes, warning = history(asset, vs.lower())
        m = ind.macd(closes)
        last = closes.index[-1]
        tail = closes.iloc[-120:]
        return Analysis(
            asset=asset, vs=vs.lower(), as_of=last.strftime("%Y-%m-%d"),
            last_close=float(closes.iloc[-1]), data_points=len(closes),
            history_start=closes.index[0].strftime("%Y-%m-%d"),
            stale_warning=warning,
            indicators=Indicators(
                sma_20=_f(ind.sma(closes, 20).iloc[-1]),
                sma_50=_f(ind.sma(closes, 50).iloc[-1]),
                sma_200=_f(ind.sma(closes, 200).iloc[-1]),
                ema_12=_f(ind.ema(closes, 12).iloc[-1]),
                ema_26=_f(ind.ema(closes, 26).iloc[-1]),
                rsi_14=_f(ind.rsi(closes, 14).iloc[-1]),
                macd=Macd(macd=_f(m["macd"].iloc[-1]), signal=_f(m["signal"].iloc[-1]),
                          hist=_f(m["hist"].iloc[-1])),
                volatility_30d=_f(ind.realized_volatility(closes, 30).iloc[-1]),
                max_drawdown=_f(ind.max_drawdown(closes)),
                current_drawdown=_f(ind.drawdown(closes).iloc[-1]),
                change_1d=_f(ind.pct_change_over(closes, 1)),
                change_7d=_f(ind.pct_change_over(closes, 7)),
                change_30d=_f(ind.pct_change_over(closes, 30)),
            ),
            trend=ind.trend_label(closes),
            regime=Regime(**{k: v for k, v in ind.market_regime(closes).items()
                             if k in Regime.model_fields}),
            series=[PricePoint(t=t.strftime("%Y-%m-%d"), close=float(v))
                    for t, v in tail.items()],
        )

    @app.get("/v1/assets/{asset}/forecast", response_model=Forecast,
             dependencies=[Depends(auth)])
    def forecast(asset: str, vs: str = Query("usd", min_length=3, max_length=4),
                 horizon_days: int = Query(7)) -> Forecast:
        if horizon_days not in HORIZONS:
            raise HTTPException(422, f"horizon_days must be one of {HORIZONS}")
        vs = vs.lower()
        closes, warning = history(asset, vs)
        if len(closes) < 120:
            raise HTTPException(422, "insufficient history (need ≥120 daily closes)")
        ledger.resolve(asset, vs, closes)
        try:
            wf, now, bt = compute_forecast(asset, vs, horizon_days, closes)
        except ValueError as e:
            raise HTTPException(422, str(e)) from e

        ledger.record(asset=asset, vs=vs, horizon=horizon_days,
                      model_version=modeling.MODEL_VERSION,
                      train_start=now["train_start"], train_end=now["train_end"],
                      as_of=closes.index[-1], ref_close=float(closes.iloc[-1]),
                      prob_up=now["prob_up"], prob_low=now["prob_interval"][0],
                      prob_high=now["prob_interval"][1], baseline=now["baseline_prob_up"])

        return Forecast(
            asset=asset, vs=vs, horizon_days=horizon_days,
            model_version=modeling.MODEL_VERSION,
            as_of=closes.index[-1].strftime("%Y-%m-%d"),
            train_start=now["train_start"].strftime("%Y-%m-%d"),
            train_end=now["train_end"].strftime("%Y-%m-%d"),
            n_train=now["n_train"],
            prob_up=now["prob_up"], prob_low=now["prob_interval"][0],
            prob_high=now["prob_interval"][1],
            baseline_prob_up=now["baseline_prob_up"],
            coefficients=now["coefficients"],
            evaluation=Evaluation(
                n_test=wf.n_test,
                test_start=wf.test_start.strftime("%Y-%m-%d") if wf.test_start is not None else None,
                test_end=wf.test_end.strftime("%Y-%m-%d") if wf.test_end is not None else None,
                brier_model=_f(wf.brier_model), brier_baseline=_f(wf.brier_baseline),
                log_loss_model=_f(wf.log_loss_model), log_loss_baseline=_f(wf.log_loss_baseline),
                accuracy=_f(wf.accuracy), skill=_f(wf.skill),
                skill_ci_low=_f(wf.skill_ci[0]), skill_ci_high=_f(wf.skill_ci[1]),
                verdict=wf.verdict, calibration=wf.calibration,
            ),
            backtest=Backtest(**{k: (_f(v) if isinstance(v, float) else v) for k, v in bt.items()}),
            stale_warning=warning,
            disclaimer=DISCLAIMER,
        )

    @app.get("/v1/models/performance", response_model=LivePerformance,
             dependencies=[Depends(auth)])
    def performance(asset: str = "btc", vs: str = "usd",
                    horizon_days: int | None = None) -> LivePerformance:
        vs = vs.lower()
        if asset not in SUPPORTED_ASSETS:
            raise HTTPException(404, f"unsupported asset {asset!r}")
        try:
            closes, _ = load_history(source, store, asset, vs)
            ledger.resolve(asset, vs, closes)
        except DataUnavailable:
            pass  # report what is already resolved
        p = ledger.performance(asset, vs, horizon_days)
        return LivePerformance(asset=asset, vs=vs, horizon_days=horizon_days, **p)

    return app


app = create_app() if os.environ.get("VEXA_INTEL_AUTOCREATE", "1") == "1" else None
