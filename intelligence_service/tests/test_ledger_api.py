import pandas as pd
import pytest
from fastapi.testclient import TestClient

from vexa_intel.api import create_app
from vexa_intel.ledger import Ledger
from conftest import FakeSource, make_series


def test_ledger_is_idempotent_and_resolves(tmp_path):
    led = Ledger(tmp_path / "l.sqlite")
    closes = make_series(60)
    as_of = closes.index[40]
    kw = dict(asset="btc", vs="usd", horizon=7, model_version="t",
              train_start=closes.index[0], train_end=closes.index[30], as_of=as_of,
              ref_close=float(closes.iloc[40]), prob_up=0.6, prob_low=0.5,
              prob_high=0.7, baseline=0.5)
    led.record(**kw)
    led.record(**kw)  # same day → ignored
    assert led.performance("btc", "usd")["total"] == 1
    assert led.resolve("btc", "usd", closes) == 1
    perf = led.performance("btc", "usd")
    assert perf["resolved"] == 1 and perf["pending"] == 0
    up = closes.iloc[47] > closes.iloc[40]
    assert perf["brier_model"] == pytest.approx((0.6 - up) ** 2)


def test_ledger_flags_degradation(tmp_path):
    led = Ledger(tmp_path / "l.sqlite")
    closes = make_series(80)
    for i in range(25):
        up = closes.iloc[i + 1] > closes.iloc[i]
        led.record(asset="btc", vs="usd", horizon=1, model_version="t",
                   train_start=closes.index[0], train_end=closes.index[0],
                   as_of=closes.index[i], ref_close=float(closes.iloc[i]),
                   prob_up=0.05 if up else 0.95,  # confidently wrong
                   prob_low=0, prob_high=1, baseline=0.5)
    led.resolve("btc", "usd", closes)
    assert led.performance("btc", "usd")["degraded"] is True


@pytest.fixture
def client(tmp_path):
    return TestClient(create_app(source=FakeSource(), data_dir=tmp_path, token=""))


def test_health(client):
    r = client.get("/v1/health")
    assert r.status_code == 200
    assert r.json()["model_version"] == "logit-v1"


def test_analysis_contract(client):
    r = client.get("/v1/assets/btc/analysis", params={"vs": "mxn"})
    assert r.status_code == 200
    body = r.json()
    assert body["vs"] == "mxn"
    assert 0 <= body["indicators"]["rsi_14"] <= 100
    assert body["trend"] in {"up", "down", "sideways", "unknown"}
    assert len(body["series"]) == 120
    assert body["stale_warning"] is None


def test_forecast_contract_and_ledger(client):
    r = client.get("/v1/assets/btc/forecast", params={"vs": "usd", "horizon_days": 7})
    assert r.status_code == 200, r.text
    f = r.json()
    assert f["prob_low"] <= f["prob_up"] <= f["prob_high"] or \
        f["prob_low"] <= f["prob_high"]
    assert f["evaluation"]["verdict"] in {
        "evidence_of_skill", "inconclusive", "no_skill", "insufficient_data"}
    assert "No es asesoría" in f["disclaimer"]
    perf = client.get("/v1/models/performance", params={"vs": "usd"}).json()
    assert perf["total"] == 1 and perf["pending"] == 1


def test_forecast_rejects_unknown_horizon(client):
    r = client.get("/v1/assets/btc/forecast", params={"horizon_days": 3})
    assert r.status_code == 422


def test_unknown_asset_404(client):
    assert client.get("/v1/assets/doge/analysis").status_code == 404


def test_performance_unknown_asset_404(client):
    assert client.get("/v1/models/performance", params={"asset": "doge"}).status_code == 404


def test_store_connections_are_closed(tmp_path):
    """Regression: connections used to leak (``with sqlite3.connect()`` does
    not close). On Windows a leaked handle makes the files undeletable."""
    import shutil
    c = TestClient(create_app(source=FakeSource(), data_dir=tmp_path / "d", token=""))
    assert c.get("/v1/assets/btc/forecast", params={"horizon_days": 7}).status_code == 200
    assert c.get("/v1/models/performance").status_code == 200
    shutil.rmtree(tmp_path / "d")  # raises PermissionError on Windows if leaked


def test_token_required_when_configured(tmp_path):
    c = TestClient(create_app(source=FakeSource(), data_dir=tmp_path, token="s3cret"))
    assert c.get("/v1/health").status_code == 200  # health stays open
    assert c.get("/v1/assets/btc/analysis").status_code == 401
    ok = c.get("/v1/assets/btc/analysis", headers={"Authorization": "Bearer s3cret"})
    assert ok.status_code == 200


def test_source_failure_serves_cached_data_with_warning(tmp_path):
    src = FakeSource()
    c = TestClient(create_app(source=src, data_dir=tmp_path, token=""))
    assert c.get("/v1/assets/btc/analysis").status_code == 200
    src.fail = True
    r = c.get("/v1/assets/btc/analysis")
    assert r.status_code == 200
    assert "offline" in r.json()["stale_warning"]


def test_no_data_at_all_is_503(tmp_path):
    c = TestClient(create_app(source=FakeSource(fail=True), data_dir=tmp_path, token=""))
    assert c.get("/v1/assets/btc/analysis").status_code == 503


def test_short_history_refuses_forecast(tmp_path):
    c = TestClient(create_app(source=FakeSource(make_series(90)), data_dir=tmp_path, token=""))
    assert c.get("/v1/assets/btc/forecast").status_code == 422
