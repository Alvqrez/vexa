"""Probabilistic direction model with leakage-safe walk-forward evaluation.

Question answered: P(close[t + h] > close[t]) for a horizon of h days.

Design choices (deliberately simple and auditable)
---------------------------------------------------
* Baseline: the historical base rate of up-moves in the training window. Any
  model must beat this to be worth showing.
* Model: L2-regularised logistic regression on a handful of standardised,
  backward-looking features. Coefficients are interpretable.
* Evaluation: expanding-window walk-forward. Training rows whose label window
  overlaps the test period are PURGED (t + h must be < first test index), so
  no future information leaks into training.
* Uncertainty: a bootstrap ensemble gives an interval for the probability;
  a block bootstrap of out-of-sample errors gives an interval for skill.
* Strategy check: long-or-cash on non-overlapping h-day holds, net of a
  per-trade cost, compared with buy-and-hold over the same test window.

Nothing here claims to time the market. The API reports whether the model
shows *evidence* of skill over the baseline; most of the time, for liquid
assets, it will not — and the client says so.
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np
import pandas as pd
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

from . import indicators as ind

MODEL_VERSION = "logit-v1"
FEATURES = ["ret_1", "ret_5", "ret_20", "rsi_14", "macd_hist_rel", "dist_sma50", "vol_20"]
EPS = 1e-6


def build_features(close: pd.Series) -> pd.DataFrame:
    """Feature matrix where row t uses only closes at or before t."""
    m = ind.macd(close)
    df = pd.DataFrame(index=close.index)
    df["ret_1"] = close.pct_change(1)
    df["ret_5"] = close.pct_change(5)
    df["ret_20"] = close.pct_change(20)
    df["rsi_14"] = ind.rsi(close, 14) / 100.0
    df["macd_hist_rel"] = m["hist"] / close
    df["dist_sma50"] = close / ind.sma(close, 50) - 1.0
    df["vol_20"] = ind.realized_volatility(close, 20)
    return df


def build_target(close: pd.Series, horizon: int) -> pd.Series:
    """1.0 if the close h days ahead is higher, else 0.0; NaN where unknown."""
    future = close.shift(-horizon)
    y = (future > close).astype(float)
    y[future.isna()] = np.nan
    return y


def brier(p: np.ndarray, y: np.ndarray) -> float:
    return float(np.mean((p - y) ** 2))


def log_loss(p: np.ndarray, y: np.ndarray) -> float:
    p = np.clip(p, EPS, 1 - EPS)
    return float(-np.mean(y * np.log(p) + (1 - y) * np.log(1 - p)))


def calibration_table(p: np.ndarray, y: np.ndarray, bins: int = 5) -> list[dict]:
    edges = np.linspace(0, 1, bins + 1)
    out = []
    for lo, hi in zip(edges[:-1], edges[1:]):
        mask = (p >= lo) & (p < hi if hi < 1 else p <= hi)
        if mask.sum() == 0:
            continue
        out.append(
            {
                "bin_low": float(lo),
                "bin_high": float(hi),
                "mean_predicted": float(p[mask].mean()),
                "observed_frequency": float(y[mask].mean()),
                "count": int(mask.sum()),
            }
        )
    return out


def _fit(X: np.ndarray, y: np.ndarray):
    model = make_pipeline(StandardScaler(), LogisticRegression(C=0.5, max_iter=500))
    model.fit(X, y)
    return model


@dataclass
class WalkForwardResult:
    horizon: int
    n_test: int
    test_start: pd.Timestamp | None
    test_end: pd.Timestamp | None
    p_model: np.ndarray
    p_baseline: np.ndarray
    y: np.ndarray
    test_index: pd.DatetimeIndex
    brier_model: float
    brier_baseline: float
    log_loss_model: float
    log_loss_baseline: float
    accuracy: float
    skill: float  # 1 − brier_model / brier_baseline  (>0 = better than baseline)
    skill_ci: tuple[float, float]
    calibration: list[dict] = field(default_factory=list)

    @property
    def verdict(self) -> str:
        lo, hi = self.skill_ci
        if self.n_test < 60:
            return "insufficient_data"
        if lo > 0:
            return "evidence_of_skill"
        if self.skill > 0:
            return "inconclusive"
        return "no_skill"


def purged_folds(pos: np.ndarray, horizon: int, min_train: int, step: int):
    """Yields (train_mask, test_mask) over labelled rows.

    ``pos[i]`` is row i's position in the raw daily series. A training row at
    position t has a label that depends on the close at t + horizon, so it is
    only admissible if t + horizon < first test position. This purge is what
    prevents look-ahead leakage when horizons overlap the train/test boundary.
    """
    n = len(pos)
    rows = np.arange(n)
    start = min_train
    while start < n:
        test_mask = (rows >= start) & (rows < start + step)
        train_mask = pos + horizon < pos[start]
        yield train_mask, test_mask
        start += step


def walk_forward(
    close: pd.Series,
    horizon: int,
    min_train: int = 180,
    step: int = 30,
    seed: int = 7,
) -> WalkForwardResult:
    """Expanding-window walk-forward with purging.

    For each fold starting at test index s:
      train rows: t with t + horizon < s   (labels fully known before s)
      test rows : s ≤ t < s + step         (labels resolved, never used to fit)
    """
    X_all = build_features(close)
    y_all = build_target(close, horizon)
    data = X_all.join(y_all.rename("y")).dropna()
    idx = data.index
    X = data[FEATURES].to_numpy()
    y = data["y"].to_numpy()
    positions = {ts: i for i, ts in enumerate(close.index)}
    pos = np.array([positions[ts] for ts in idx])  # position in the raw series

    p_model, p_base, y_test, t_index = [], [], [], []
    for train_mask, test_mask in purged_folds(pos, horizon, min_train, step):
        if train_mask.sum() < 60 or len(np.unique(y[train_mask])) < 2:
            continue
        model = _fit(X[train_mask], y[train_mask])
        base_rate = float(y[train_mask].mean())
        p_model.append(model.predict_proba(X[test_mask])[:, 1])
        p_base.append(np.full(test_mask.sum(), base_rate))
        y_test.append(y[test_mask])
        t_index.extend(idx[test_mask])

    if not p_model:
        empty = np.array([])
        return WalkForwardResult(
            horizon, 0, None, None, empty, empty, empty, pd.DatetimeIndex([]),
            float("nan"), float("nan"), float("nan"), float("nan"), float("nan"),
            float("nan"), (float("nan"), float("nan")),
        )

    pm = np.concatenate(p_model)
    pb = np.concatenate(p_base)
    yt = np.concatenate(y_test)
    bm, bb = brier(pm, yt), brier(pb, yt)
    skill = 1 - bm / bb if bb > 0 else float("nan")
    ci = _block_bootstrap_skill(pm, pb, yt, block=max(horizon, 5), seed=seed)
    return WalkForwardResult(
        horizon=horizon,
        n_test=len(yt),
        test_start=t_index[0],
        test_end=t_index[-1],
        p_model=pm,
        p_baseline=pb,
        y=yt,
        test_index=pd.DatetimeIndex(t_index),
        brier_model=bm,
        brier_baseline=bb,
        log_loss_model=log_loss(pm, yt),
        log_loss_baseline=log_loss(pb, yt),
        accuracy=float(np.mean((pm > 0.5) == (yt == 1))),
        skill=skill,
        skill_ci=ci,
        calibration=calibration_table(pm, yt),
    )


def _block_bootstrap_skill(
    pm: np.ndarray, pb: np.ndarray, y: np.ndarray, block: int, seed: int, n: int = 400
) -> tuple[float, float]:
    """90 % interval of Brier skill via a moving-block bootstrap (errors on
    overlapping horizons are autocorrelated, so rows are resampled in blocks)."""
    rng = np.random.default_rng(seed)
    m = len(y)
    if m < block * 2:
        return (float("nan"), float("nan"))
    em, eb = (pm - y) ** 2, (pb - y) ** 2
    starts_max = m - block
    skills = []
    for _ in range(n):
        starts = rng.integers(0, starts_max + 1, size=int(np.ceil(m / block)))
        sel = np.concatenate([np.arange(s, s + block) for s in starts])[:m]
        b = eb[sel].mean()
        if b > 0:
            skills.append(1 - em[sel].mean() / b)
    if not skills:
        return (float("nan"), float("nan"))
    lo, hi = np.percentile(skills, [5, 95])
    return (float(lo), float(hi))


def backtest_long_cash(
    close: pd.Series,
    probs: pd.Series,
    horizon: int,
    cost: float = 0.005,
    threshold: float = 0.5,
) -> dict:
    """Long when P(up) > threshold else cash, holding non-overlapping h-day
    blocks. ``cost`` is charged on every entry AND exit (round trip = 2×cost).

    Compared with buy-and-hold over exactly the same dates.
    """
    probs = probs.dropna()
    if probs.empty:
        return {"strategy_return": None, "buy_hold_return": None, "trades": 0}
    dates = probs.index[::horizon]
    equity, in_market, trades = 1.0, False, 0
    for t in dates:
        pos = close.index.get_loc(t)
        if pos + horizon >= len(close):
            break
        want = probs.loc[t] > threshold
        if want != in_market:
            equity *= 1 - cost
            trades += 1
            in_market = want
        if in_market:
            equity *= close.iloc[pos + horizon] / close.iloc[pos]
    if in_market:
        equity *= 1 - cost
        trades += 1
    first = close.index.get_loc(dates[0])
    last = min(first + horizon * len(dates), len(close) - 1)
    bh = float(close.iloc[last] / close.iloc[first] - 1)
    return {
        "strategy_return": float(equity - 1),
        "buy_hold_return": bh,
        "trades": trades,
        "cost_per_trade": cost,
    }


def predict_now(
    close: pd.Series, horizon: int, n_boot: int = 50, seed: int = 11
) -> dict:
    """Fit on all labelled history (purged by construction: the last
    ``horizon`` rows have no label) and predict for the latest row.
    Returns the point estimate and a bootstrap-ensemble 10–90 % interval."""
    X_all = build_features(close)
    y_all = build_target(close, horizon)
    train = X_all.join(y_all.rename("y")).dropna()
    latest = X_all.iloc[[-1]]
    if train.empty or latest[FEATURES].isna().any(axis=None):
        raise ValueError("insufficient history for features")
    X, y = train[FEATURES].to_numpy(), train["y"].to_numpy()
    model = _fit(X, y)
    x_now = latest[FEATURES].to_numpy()
    p = float(model.predict_proba(x_now)[0, 1])

    rng = np.random.default_rng(seed)
    boots = []
    for _ in range(n_boot):
        sel = rng.integers(0, len(y), size=len(y))
        if len(np.unique(y[sel])) < 2:
            continue
        boots.append(float(_fit(X[sel], y[sel]).predict_proba(x_now)[0, 1]))
    lo, hi = (np.percentile(boots, [10, 90]) if boots else (p, p))

    coefs = model[-1].coef_[0]
    return {
        "prob_up": p,
        "prob_interval": [float(lo), float(hi)],
        "baseline_prob_up": float(y.mean()),
        "train_start": train.index[0],
        "train_end": train.index[-1],
        "n_train": int(len(y)),
        "coefficients": {f: float(c) for f, c in zip(FEATURES, coefs)},
    }
