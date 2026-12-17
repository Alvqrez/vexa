"""Prediction ledger: every served forecast is recorded and later scored
against what actually happened. This is how the service measures whether its
predictions are useful in production, not only in backtests.
"""
from __future__ import annotations

import sqlite3
from collections.abc import Iterator
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path

import pandas as pd

SCHEMA = """
CREATE TABLE IF NOT EXISTS predictions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  asset TEXT NOT NULL,
  vs TEXT NOT NULL,
  horizon_days INTEGER NOT NULL,
  model_version TEXT NOT NULL,
  train_start TEXT NOT NULL,
  train_end TEXT NOT NULL,
  as_of TEXT NOT NULL,              -- last completed candle used (UTC day)
  predicted_at TEXT NOT NULL,       -- wall-clock time of the request (UTC)
  ref_close REAL NOT NULL,
  prob_up REAL NOT NULL,
  prob_low REAL NOT NULL,
  prob_high REAL NOT NULL,
  baseline_prob REAL NOT NULL,
  resolved_at TEXT,
  outcome_close REAL,
  outcome_up INTEGER,
  brier REAL,
  brier_baseline REAL,
  UNIQUE (asset, vs, horizon_days, model_version, as_of)
);
"""


class Ledger:
    def __init__(self, path: str | Path):
        self._path = str(path)
        with self._conn() as c:
            c.executescript(SCHEMA)

    @contextmanager
    def _conn(self) -> Iterator[sqlite3.Connection]:
        """Commit (or roll back) and always close: ``with sqlite3.connect()``
        alone only manages the transaction and leaks the connection."""
        conn = sqlite3.connect(self._path)
        conn.row_factory = sqlite3.Row
        try:
            with conn:
                yield conn
        finally:
            conn.close()

    def record(self, *, asset: str, vs: str, horizon: int, model_version: str,
               train_start: pd.Timestamp, train_end: pd.Timestamp,
               as_of: pd.Timestamp, ref_close: float, prob_up: float,
               prob_low: float, prob_high: float, baseline: float) -> None:
        """Idempotent per (asset, vs, horizon, model, as_of): repeated requests
        on the same day do not inflate the sample."""
        with self._conn() as c:
            c.execute(
                "INSERT OR IGNORE INTO predictions (asset, vs, horizon_days,"
                " model_version, train_start, train_end, as_of, predicted_at,"
                " ref_close, prob_up, prob_low, prob_high, baseline_prob)"
                " VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (asset, vs, horizon, model_version, _day(train_start), _day(train_end),
                 _day(as_of), datetime.now(timezone.utc).isoformat(), ref_close,
                 prob_up, prob_low, prob_high, baseline),
            )

    def resolve(self, asset: str, vs: str, closes: pd.Series) -> int:
        """Scores every pending prediction whose horizon has elapsed."""
        by_day = {ts.strftime("%Y-%m-%d"): float(v) for ts, v in closes.items()}
        resolved = 0
        with self._conn() as c:
            pending = c.execute(
                "SELECT * FROM predictions WHERE asset=? AND vs=? AND resolved_at IS NULL",
                (asset, vs),
            ).fetchall()
            for row in pending:
                target_day = (pd.Timestamp(row["as_of"]) +
                              pd.Timedelta(days=row["horizon_days"])).strftime("%Y-%m-%d")
                outcome = by_day.get(target_day)
                if outcome is None:
                    continue
                up = 1 if outcome > row["ref_close"] else 0
                c.execute(
                    "UPDATE predictions SET resolved_at=?, outcome_close=?, outcome_up=?,"
                    " brier=?, brier_baseline=? WHERE id=?",
                    (datetime.now(timezone.utc).isoformat(), outcome, up,
                     (row["prob_up"] - up) ** 2, (row["baseline_prob"] - up) ** 2,
                     row["id"]),
                )
                resolved += 1
        return resolved

    def performance(self, asset: str, vs: str, horizon: int | None = None,
                    last_n: int = 60) -> dict:
        q = "SELECT * FROM predictions WHERE asset=? AND vs=?"
        args: list = [asset, vs]
        if horizon is not None:
            q += " AND horizon_days=?"
            args.append(horizon)
        with self._conn() as c:
            rows = [dict(r) for r in c.execute(q + " ORDER BY as_of", args).fetchall()]
        done = [r for r in rows if r["resolved_at"]]
        recent = done[-last_n:]
        out = {
            "total": len(rows),
            "resolved": len(done),
            "pending": len(rows) - len(done),
            "brier_model": None, "brier_baseline": None, "hit_rate": None,
            "skill": None, "degraded": None,
        }
        if recent:
            bm = sum(r["brier"] for r in recent) / len(recent)
            bb = sum(r["brier_baseline"] for r in recent) / len(recent)
            hits = sum(1 for r in recent if (r["prob_up"] > 0.5) == bool(r["outcome_up"]))
            out.update({
                "brier_model": bm,
                "brier_baseline": bb,
                "hit_rate": hits / len(recent),
                "skill": (1 - bm / bb) if bb > 0 else None,
                # Degradation flag: live errors worse than the naive baseline
                # by >5 % over a meaningful sample.
                "degraded": bool(len(recent) >= 20 and bb > 0 and bm > bb * 1.05),
                "window": len(recent),
            })
        return out


def _day(ts: pd.Timestamp) -> str:
    return pd.Timestamp(ts).strftime("%Y-%m-%d")
