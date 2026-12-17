import numpy as np
import pandas as pd
import pytest

from vexa_intel import indicators as ind
from conftest import make_series

# StockCharts' published RSI(14) worked example (Wilder smoothing).
WILDER = [44.34, 44.09, 44.15, 43.61, 44.33, 44.83, 45.10, 45.42, 45.84, 46.08,
          45.89, 46.03, 45.61, 46.28, 46.28, 46.00, 46.03, 46.41, 46.22, 45.64]


def s(values):
    return pd.Series(values, index=pd.date_range("2025-01-01", periods=len(values),
                                                 freq="D", tz="UTC"), dtype=float)


def test_sma_exact():
    out = ind.sma(s([1, 2, 3, 4, 5]), 3)
    assert out.isna().sum() == 2
    assert out.iloc[-1] == pytest.approx(4.0)


def test_ema_recursion_and_warmup_mask():
    x = s([10, 11, 12, 13, 14, 15])
    out = ind.ema(x, 3)
    alpha = 2 / 4
    manual = [10.0]
    for v in [11, 12, 13, 14, 15]:
        manual.append(alpha * v + (1 - alpha) * manual[-1])
    assert out.iloc[:2].isna().all()
    assert out.iloc[-1] == pytest.approx(manual[-1])


def test_rsi_matches_published_wilder_example():
    """Hand-computed from the StockCharts series with exact arithmetic:
    avg gain = 3.34/14, avg loss = 1.40/14 → RSI 70.4641; next close 46.00
    (−0.28) → 66.2499. StockCharts prints 70.53 / 66.32 because its worksheet
    rounds RS to two decimals; we deliberately do not round intermediates."""
    out = ind.rsi(s(WILDER), 14)
    assert out.iloc[:14].isna().all()
    assert out.iloc[14] == pytest.approx(100 - 100 / (1 + 3.34 / 1.40), abs=1e-9)
    assert out.iloc[14] == pytest.approx(70.53, abs=0.1)  # published, rounded
    g, l = (3.34 / 14 * 13) / 14, (1.40 / 14 * 13 + 0.28) / 14
    assert out.iloc[15] == pytest.approx(100 - 100 / (1 + g / l), abs=1e-9)
    assert out.iloc[15] == pytest.approx(66.32, abs=0.1)


def test_rsi_extremes():
    assert ind.rsi(s(range(1, 40)), 14).iloc[-1] == pytest.approx(100.0)
    assert ind.rsi(s(range(40, 1, -1)), 14).iloc[-1] == pytest.approx(0.0)


def test_macd_components_are_consistent():
    x = make_series(200)
    m = ind.macd(x)
    expected = ind.ema(x, 12) - ind.ema(x, 26)
    pd.testing.assert_series_equal(m["macd"], expected, check_names=False)
    valid = m.dropna()
    assert np.allclose(valid["hist"], valid["macd"] - valid["signal"])


def test_volatility_zero_for_constant_growth():
    x = s([100 * 1.01 ** i for i in range(60)])
    assert ind.realized_volatility(x, 30).iloc[-1] == pytest.approx(0.0, abs=1e-12)


def test_volatility_is_annualised():
    x = make_series(2000, vol=0.02, drift=0.0)
    vol = ind.realized_volatility(x, 1999).iloc[-1]
    assert vol == pytest.approx(0.02 * np.sqrt(365), rel=0.1)


def test_drawdown():
    x = s([100, 120, 90, 130, 117])
    assert ind.max_drawdown(x) == pytest.approx(-0.25)
    assert ind.drawdown(x).iloc[-1] == pytest.approx(117 / 130 - 1)


def test_pct_change_requires_history():
    x = s([100, 110])
    assert ind.pct_change_over(x, 1) == pytest.approx(0.1)
    assert ind.pct_change_over(x, 5) is None


def test_trend_labels():
    assert ind.trend_label(s([100 * 1.01 ** i for i in range(120)])) == "up"
    assert ind.trend_label(s([100 * 0.99 ** i for i in range(120)])) == "down"
    assert ind.trend_label(s([100] * 120)) == "sideways"
    assert ind.trend_label(s([100] * 20)) == "unknown"


def test_regime_reports_its_inputs():
    r = ind.market_regime(make_series(300))
    assert r["label"] in {"bull_calm", "bull_volatile", "bear_calm", "bear_volatile"}
    assert 0 <= r["volatility_percentile"] <= 1
    assert "media de 200" in r["explanation"]


def test_indicators_have_no_lookahead():
    """Value at t must be identical whether or not later data exists."""
    full = make_series(300)
    k = 250
    cut = full.iloc[:k]
    for fn in (lambda x: ind.sma(x, 50), lambda x: ind.ema(x, 26),
               lambda x: ind.rsi(x, 14), lambda x: ind.macd(x)["hist"],
               lambda x: ind.realized_volatility(x, 30), ind.drawdown):
        assert fn(cut).iloc[-1] == pytest.approx(fn(full).iloc[k - 1])
