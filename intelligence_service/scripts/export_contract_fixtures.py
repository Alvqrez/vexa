"""Regenerate the JSON fixtures the Flutter client tests parse.

    .venv/Scripts/python scripts/export_contract_fixtures.py

Uses a synthetic random walk (NOT market data) so the output is deterministic
in shape; values are meaningless and only exercise the contract.
"""
import json
import os
import sys
import tempfile
from pathlib import Path

os.environ["VEXA_INTEL_AUTOCREATE"] = "0"
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tests"))

from fastapi.testclient import TestClient  # noqa: E402

from conftest import FakeSource, make_series  # noqa: E402
from vexa_intel.api import create_app  # noqa: E402

OUT = ROOT.parent / "test" / "fixtures" / "intelligence"


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        app = create_app(source=FakeSource(make_series(n=400, seed=7)), data_dir=d)
        c = TestClient(app)
        responses = {
            "health.json": c.get("/v1/health"),
            "auth_check.json": c.get("/v1/auth/check"),
            "analysis.json": c.get("/v1/assets/btc/analysis", params={"vs": "mxn"}),
            "forecast_7d.json": c.get("/v1/assets/btc/forecast",
                                      params={"vs": "mxn", "horizon_days": 7}),
            "performance.json": c.get("/v1/models/performance",
                                      params={"asset": "btc", "vs": "mxn"}),
            "error_422.json": c.get("/v1/assets/btc/forecast",
                                    params={"vs": "mxn", "horizon_days": 3}),
            "error_404.json": c.get("/v1/assets/doge/analysis", params={"vs": "mxn"}),
        }
        for name, r in responses.items():
            body = r.json()
            if name == "analysis.json":
                body["series"] = body["series"][-10:]  # keep the fixture small
            (OUT / name).write_text(json.dumps({"status": r.status_code, "body": body},
                                               indent=2, ensure_ascii=False) + "\n",
                                    encoding="utf-8")
            print(name, r.status_code)


if __name__ == "__main__":
    main()
