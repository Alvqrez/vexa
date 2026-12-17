import os

# Never build the module-level app (it would touch ./var and the network).
os.environ["VEXA_INTEL_AUTOCREATE"] = "0"

import numpy as np
import pandas as pd
import pytest


def make_series(n=400, seed=1, drift=0.0005, vol=0.03, end=None):
    """Synthetic geometric random walk of daily closes (completed days only)."""
    rng = np.random.default_rng(seed)
    end = end or (pd.Timestamp.now(tz="UTC").floor("D") - pd.Timedelta(days=1))
    idx = pd.date_range(end=end, periods=n, freq="D", tz="UTC")
    rets = rng.normal(drift, vol, n)
    return pd.Series(100 * np.exp(np.cumsum(rets)), index=idx, name="close")


class FakeSource:
    name = "fake"

    def __init__(self, series=None, fail=False):
        self.series = series if series is not None else make_series()
        self.fail = fail
        self.calls = 0

    def daily_closes(self, asset, vs, days=365):
        from vexa_intel.data import DataUnavailable
        self.calls += 1
        if self.fail:
            raise DataUnavailable("offline (test)")
        return self.series


@pytest.fixture
def series():
    return make_series()
