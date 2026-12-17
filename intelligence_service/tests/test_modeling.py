import numpy as np
import pandas as pd
import pytest

from vexa_intel import modeling
from conftest import make_series


def test_features_have_no_lookahead():
    full = make_series(300)
    k = 260
    a = modeling.build_features(full.iloc[:k]).iloc[-1]
    b = modeling.build_features(full).iloc[k - 1]
    pd.testing.assert_series_equal(a, b, check_names=False)


def test_target_is_future_direction_and_unknown_at_the_end():
    x = pd.Series([1.0, 2.0, 1.5, 3.0],
                  index=pd.date_range("2025-01-01", periods=4, tz="UTC"))
    y = modeling.build_target(x, 1)
    assert list(y.iloc[:3]) == [1.0, 0.0, 1.0]
    assert np.isnan(y.iloc[3])


@pytest.mark.parametrize("horizon", [1, 7, 30])
def test_purged_folds_never_train_on_overlapping_labels(horizon):
    pos = np.arange(500)
    folds = list(modeling.purged_folds(pos, horizon, min_train=180, step=30))
    assert folds
    for train, test in folds:
        assert train.any() and test.any()
        last_train = pos[train].max()
        first_test = pos[test].min()
        # The training label at t looks at t + horizon: must be before test.
        assert last_train + horizon < first_test
        assert not (train & test).any()


def test_purge_handles_gaps_in_positions():
    pos = np.array(list(range(0, 300)) + list(range(320, 500)))  # missing days
    for train, test in modeling.purged_folds(pos, 7, 180, 30):
        if train.any():
            assert pos[train].max() + 7 < pos[test].min()


def test_random_walk_shows_no_evidence_of_skill():
    wf = modeling.walk_forward(make_series(700, seed=3), horizon=7)
    assert wf.n_test > 0
    assert wf.verdict != "evidence_of_skill"


def test_predictable_series_is_detected():
    """Deterministic up/down alternation is learnable from ret_1 → skill."""
    n = 500
    idx = pd.date_range(end="2025-12-01", periods=n, freq="D", tz="UTC")
    rng = np.random.default_rng(0)
    steps = np.where(np.arange(n) % 2 == 0, 0.012, -0.008) + rng.normal(0, 0.001, n)
    close = pd.Series(100 * np.exp(np.cumsum(steps)), index=idx)
    wf = modeling.walk_forward(close, horizon=1)
    assert wf.skill > 0.5
    assert wf.verdict == "evidence_of_skill"


def test_metrics():
    p = np.array([0.8, 0.2])
    y = np.array([1.0, 0.0])
    assert modeling.brier(p, y) == pytest.approx(0.04)
    assert modeling.log_loss(np.array([1.0, 0.0]), y) < 1e-5  # clipped, finite


def test_backtest_costs_reduce_returns():
    x = make_series(200, seed=5)
    probs = pd.Series(0.9, index=x.index[30:150])
    free = modeling.backtest_long_cash(x, probs, 7, cost=0.0)
    paid = modeling.backtest_long_cash(x, probs, 7, cost=0.01)
    assert free["strategy_return"] == pytest.approx(free["buy_hold_return"])
    assert free["trades"] == 2  # one entry, one exit
    assert paid["strategy_return"] == pytest.approx(
        (1 + free["strategy_return"]) * 0.99 ** 2 - 1)


def test_predict_now_returns_interval_around_estimate():
    out = modeling.predict_now(make_series(400), horizon=7, n_boot=20)
    lo, hi = out["prob_interval"]
    assert 0 <= lo <= hi <= 1
    assert 0 <= out["prob_up"] <= 1
    assert set(out["coefficients"]) == set(modeling.FEATURES)
