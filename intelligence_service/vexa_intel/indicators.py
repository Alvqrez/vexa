"""Technical indicators — pure functions over a daily close series.

Conventions
-----------
* Input: ``pd.Series`` of closes indexed by a UTC ``DatetimeIndex``, sorted
  ascending, one row per day.
* Every value at index ``t`` uses data at or before ``t`` only (no look-ahead),
  so indicators can be used directly as model features.
* Crypto trades every day, so annualisation uses 365 periods.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

PERIODS_PER_YEAR = 365


def sma(close: pd.Series, window: int) -> pd.Series:
    """Simple moving average; NaN until ``window`` observations exist."""
    return close.rolling(window=window, min_periods=window).mean()


def ema(close: pd.Series, span: int) -> pd.Series:
    """Exponential moving average, alpha = 2 / (span + 1), recursive form
    (``adjust=False``), seeded with the first observation. Values before
    ``span`` observations are masked as NaN because they are dominated by
    the seed."""
    out = close.ewm(span=span, adjust=False).mean()
    out.iloc[: span - 1] = np.nan
    return out


def rsi(close: pd.Series, window: int = 14) -> pd.Series:
    """Wilder's RSI.

    Average gain/loss are seeded with the simple mean of the first ``window``
    changes, then smoothed with Wilder's recursion
    ``avg_t = (avg_{t-1} * (n - 1) + x_t) / n``.
    RSI = 100 − 100 / (1 + avg_gain / avg_loss); 100 when there are no losses.
    """
    delta = close.diff()
    gain = delta.clip(lower=0.0)
    loss = -delta.clip(upper=0.0)

    values = np.full(len(close), np.nan)
    if len(close) <= window:
        return pd.Series(values, index=close.index)

    avg_gain = gain.iloc[1 : window + 1].mean()
    avg_loss = loss.iloc[1 : window + 1].mean()

    def _rsi(g: float, l: float) -> float:
        if l == 0.0:
            return 100.0 if g > 0 else 50.0
        return 100.0 - 100.0 / (1.0 + g / l)

    values[window] = _rsi(avg_gain, avg_loss)
    for i in range(window + 1, len(close)):
        avg_gain = (avg_gain * (window - 1) + gain.iloc[i]) / window
        avg_loss = (avg_loss * (window - 1) + loss.iloc[i]) / window
        values[i] = _rsi(avg_gain, avg_loss)
    return pd.Series(values, index=close.index)


def macd(
    close: pd.Series, fast: int = 12, slow: int = 26, signal: int = 9
) -> pd.DataFrame:
    """MACD line (EMA fast − EMA slow), signal (EMA of MACD), histogram."""
    line = ema(close, fast) - ema(close, slow)
    sig = line.ewm(span=signal, adjust=False).mean()
    # Mask the signal until it has `signal` valid MACD observations.
    valid = line.notna().cumsum()
    sig[valid < signal] = np.nan
    return pd.DataFrame({"macd": line, "signal": sig, "hist": line - sig})


def log_returns(close: pd.Series) -> pd.Series:
    return np.log(close / close.shift(1))


def realized_volatility(close: pd.Series, window: int = 30) -> pd.Series:
    """Annualised realised volatility: stdev of daily log returns × √365."""
    return log_returns(close).rolling(window, min_periods=window).std(
        ddof=1
    ) * np.sqrt(PERIODS_PER_YEAR)


def drawdown(close: pd.Series) -> pd.Series:
    """Drawdown from the running peak (0 at a peak, negative below it)."""
    peak = close.cummax()
    return close / peak - 1.0


def max_drawdown(close: pd.Series) -> float:
    """Most negative drawdown over the series (e.g. −0.53 = −53 %)."""
    if close.empty:
        return float("nan")
    return float(drawdown(close).min())


def pct_change_over(close: pd.Series, days: int) -> float | None:
    """Return over the last ``days`` rows; None if not enough history."""
    if len(close) <= days:
        return None
    return float(close.iloc[-1] / close.iloc[-1 - days] - 1.0)


def trend_label(close: pd.Series, window: int = 50, band: float = 0.02) -> str:
    """Rule-based trend from price vs. SMA and the SMA's 10-day slope.

    up       — price > SMA·(1+band) and the SMA is rising
    down     — price < SMA·(1−band) and the SMA is falling
    sideways — otherwise (or insufficient data → 'unknown')
    """
    s = sma(close, window)
    if len(close) < window + 10 or np.isnan(s.iloc[-1]) or np.isnan(s.iloc[-11]):
        return "unknown"
    price, now, before = close.iloc[-1], s.iloc[-1], s.iloc[-11]
    if price > now * (1 + band) and now > before:
        return "up"
    if price < now * (1 - band) and now < before:
        return "down"
    return "sideways"


def market_regime(close: pd.Series) -> dict:
    """Two-axis regime: direction (price vs. 200-day SMA, or 50-day when
    history is short) × volatility (current 30-day vol vs. its own history).

    Returns a label plus the numbers behind it, so the client can explain the
    classification instead of showing an opaque tag.
    """
    long_window = 200 if len(close) >= 230 else 50
    s = sma(close, long_window)
    vol = realized_volatility(close, 30).dropna()
    if np.isnan(s.iloc[-1]) or vol.empty:
        return {"label": "unknown", "explanation": "Historial insuficiente"}

    above = bool(close.iloc[-1] > s.iloc[-1])
    vol_now = float(vol.iloc[-1])
    vol_pct = float((vol <= vol_now).mean())  # percentile within own history
    high_vol = vol_pct >= 0.7
    direction = "bull" if above else "bear"
    volatility = "volatile" if high_vol else "calm"
    return {
        "label": f"{direction}_{volatility}",
        "direction": direction,
        "volatility": volatility,
        "sma_window": long_window,
        "price_vs_sma": float(close.iloc[-1] / s.iloc[-1] - 1.0),
        "volatility_30d": vol_now,
        "volatility_percentile": vol_pct,
        "explanation": (
            f"Precio {'sobre' if above else 'bajo'} su media de {long_window} días; "
            f"volatilidad en el percentil {round(vol_pct * 100)} de su historial."
        ),
    }
