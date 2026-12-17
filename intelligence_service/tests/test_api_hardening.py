"""Auth, input validation, caching and honesty guarantees of the HTTP API."""
import pytest
from fastapi.testclient import TestClient

from vexa_intel import modeling
from vexa_intel.api import API_VERSION, DISCLAIMER, create_app
from conftest import FakeSource

TOKEN = "s3cret-token"
AUTH = {"Authorization": f"Bearer {TOKEN}"}

PROTECTED = [
    ("/v1/auth/check", {}),
    ("/v1/assets/btc/analysis", {"vs": "usd"}),
    ("/v1/assets/btc/forecast", {"vs": "usd", "horizon_days": 7}),
    ("/v1/models/performance", {"asset": "btc", "vs": "usd"}),
]


@pytest.fixture
def secured(tmp_path):
    return TestClient(create_app(source=FakeSource(), data_dir=tmp_path, token=TOKEN))


@pytest.fixture
def open_client(tmp_path):
    return TestClient(create_app(source=FakeSource(), data_dir=tmp_path, token=""))


@pytest.mark.parametrize("path,params", PROTECTED)
def test_every_data_endpoint_requires_the_token(secured, path, params):
    assert secured.get(path, params=params).status_code == 401
    bad = {"Authorization": "Bearer wrong"}
    assert secured.get(path, params=params, headers=bad).status_code == 401
    # Wrong scheme / raw token are rejected too.
    assert secured.get(path, params=params,
                       headers={"Authorization": TOKEN}).status_code == 401
    assert secured.get(path, params=params, headers=AUTH).status_code == 200


def test_unauthorized_response_does_not_echo_the_token(secured):
    r = secured.get("/v1/assets/btc/analysis",
                    headers={"Authorization": "Bearer guess"})
    assert "guess" not in r.text and TOKEN not in r.text


def test_health_is_open_and_versioned(secured):
    r = secured.get("/v1/health")
    assert r.status_code == 200
    body = r.json()
    assert body == {"status": "ok", "version": API_VERSION,
                    "data_source": "fake", "model_version": modeling.MODEL_VERSION}


def test_auth_check_reports_whether_auth_is_required(secured, open_client):
    assert secured.get("/v1/auth/check", headers=AUTH).json() == {
        "status": "ok", "auth_required": True}
    assert open_client.get("/v1/auth/check").json() == {
        "status": "ok", "auth_required": False}


def test_auth_check_never_touches_market_data(tmp_path):
    src = FakeSource()
    c = TestClient(create_app(source=src, data_dir=tmp_path, token=""))
    c.get("/v1/auth/check")
    c.get("/v1/health")
    assert src.calls == 0


@pytest.mark.parametrize("vs", ["us", "usdollar"])
def test_vs_currency_length_is_validated(open_client, vs):
    assert open_client.get("/v1/assets/btc/analysis",
                           params={"vs": vs}).status_code == 422


@pytest.mark.parametrize("horizon", [0, 2, 365, -7])
def test_only_supported_horizons(open_client, horizon):
    r = open_client.get("/v1/assets/btc/forecast", params={"horizon_days": horizon})
    assert r.status_code == 422


def test_unsupported_asset_is_404_with_detail(open_client):
    r = open_client.get("/v1/assets/doge/forecast", params={"horizon_days": 7})
    assert r.status_code == 404
    assert "doge" in r.json()["detail"]


def test_forecast_is_cached_per_completed_day(open_client, monkeypatch):
    calls = {"n": 0}
    real = modeling.walk_forward

    def counting(*a, **kw):
        calls["n"] += 1
        return real(*a, **kw)

    monkeypatch.setattr(modeling, "walk_forward", counting)
    for _ in range(3):
        assert open_client.get("/v1/assets/btc/forecast",
                               params={"horizon_days": 7}).status_code == 200
    assert calls["n"] == 1
    open_client.get("/v1/assets/btc/forecast", params={"horizon_days": 30})
    assert calls["n"] == 2  # different horizon → own entry


def test_ledger_records_one_forecast_per_day(open_client):
    for _ in range(3):
        open_client.get("/v1/assets/btc/forecast", params={"horizon_days": 7})
    perf = open_client.get("/v1/models/performance").json()
    assert perf["total"] == 1


def test_performance_filters_by_horizon(open_client):
    open_client.get("/v1/assets/btc/forecast", params={"horizon_days": 7})
    open_client.get("/v1/assets/btc/forecast", params={"horizon_days": 30})
    all_h = open_client.get("/v1/models/performance").json()
    h7 = open_client.get("/v1/models/performance", params={"horizon_days": 7}).json()
    h1 = open_client.get("/v1/models/performance", params={"horizon_days": 1}).json()
    assert all_h["total"] == 2
    assert h7["total"] == 1 and h7["horizon_days"] == 7
    assert h1["total"] == 0
    # No resolved predictions → no fabricated scores.
    assert h1["brier_model"] is None and h1["hit_rate"] is None


def test_forecast_is_probabilistic_not_a_trade_signal(open_client):
    f = open_client.get("/v1/assets/btc/forecast", params={"horizon_days": 7}).json()
    assert f["disclaimer"] == DISCLAIMER
    assert 0.0 <= f["prob_up"] <= 1.0
    assert 0.0 <= f["prob_low"] <= f["prob_high"] <= 1.0
    # No action fields, and no free text telling the user to trade.
    # ("buy_hold_return" is the passive benchmark, not an instruction.)
    for key in ("action", "recommendation", "signal", "advice"):
        assert key not in f
    strings = [v.lower() for v in f.values() if isinstance(v, str)]
    for word in ("compra", "vende", "buy now", "sell now", "recomend"):
        assert not any(word in s for s in strings), word
    # The baseline is always reported so the probability is never shown alone.
    assert f["baseline_prob_up"] is not None
    assert f["evaluation"]["n_test"] >= 0


def test_performance_survives_market_data_outage(tmp_path):
    src = FakeSource()
    c = TestClient(create_app(source=src, data_dir=tmp_path, token=""))
    c.get("/v1/assets/btc/forecast", params={"horizon_days": 7})
    src.fail = True
    r = c.get("/v1/models/performance")
    assert r.status_code == 200
    assert r.json()["total"] == 1
