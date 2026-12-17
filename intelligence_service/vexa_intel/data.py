"""Market data sources and the local candle store.

Sources are isolated behind ``DailySource``. Candles are cached in SQLite and
merged incrementally, so the usable history grows beyond what a single
provider call returns (CoinGecko keyless serves at most 365 days).
"""
from __future__ import annotations

import sqlite3
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path
from typing import Protocol

import httpx
import pandas as pd

SUPPORTED_ASSETS = {"btc": "bitcoin"}


class DataUnavailable(Exception):
    """Raised when a source cannot provide data (network, limits, unknown id)."""


class DailySource(Protocol):
    name: str

    def daily_closes(self, asset: str, vs: str, days: int) -> pd.Series: ...


class CoinGeckoSource:
    """Keyless CoinGecko daily closes. A demo key, if configured, is read from
    the SERVER environment only and never sent to or stored in clients."""

    name = "coingecko"

    def __init__(self, api_key: str | None = None, timeout: float = 15.0,
                 base_url: str = "https://api.coingecko.com/api/v3",
                 client: httpx.Client | None = None):
        self._key = api_key
        self._base = base_url
        self._client = client or httpx.Client(
            timeout=timeout, headers={"User-Agent": "VexaIntelligence/1.0"}
        )

    def daily_closes(self, asset: str, vs: str, days: int = 365) -> pd.Series:
        cg_id = SUPPORTED_ASSETS.get(asset)
        if cg_id is None:
            raise DataUnavailable(f"unsupported asset {asset!r}")
        params = {"vs_currency": vs.lower(), "days": str(min(days, 365)), "interval": "daily"}
        headers = {"x-cg-demo-api-key": self._key} if self._key else {}
        try:
            r = self._client.get(f"{self._base}/coins/{cg_id}/market_chart",
                                 params=params, headers=headers)
        except httpx.HTTPError as e:
            raise DataUnavailable(f"network error: {e}") from e
        if r.status_code == 429:
            raise DataUnavailable("rate limited by CoinGecko (HTTP 429)")
        if r.status_code != 200:
            raise DataUnavailable(f"CoinGecko HTTP {r.status_code}")
        prices = r.json().get("prices") or []
        return _to_daily_series(prices)


class CsvSource:
    """Offline source: ``<dir>/<asset>_<vs>.csv`` with columns date,close."""

    name = "csv"

    def __init__(self, directory: str | Path):
        self._dir = Path(directory)

    def daily_closes(self, asset: str, vs: str, days: int = 10_000) -> pd.Series:
        path = self._dir / f"{asset}_{vs.lower()}.csv"
        if not path.exists():
            raise DataUnavailable(f"missing {path.name}")
        df = pd.read_csv(path)
        s = pd.Series(df["close"].astype(float).to_numpy(),
                      index=pd.to_datetime(df["date"], utc=True))
        return _normalise(s).iloc[-days:]


def _to_daily_series(points: list) -> pd.Series:
    rows = [(p[0], p[1]) for p in points if isinstance(p, list) and len(p) >= 2 and p[1]]
    if not rows:
        raise DataUnavailable("empty price series")
    s = pd.Series([r[1] for r in rows],
                  index=pd.to_datetime([r[0] for r in rows], unit="ms", utc=True))
    return _normalise(s)


def _normalise(s: pd.Series) -> pd.Series:
    """One close per UTC calendar day (last observation wins), sorted."""
    s = s[s > 0].sort_index()
    s.index = s.index.floor("D")
    s = s[~s.index.duplicated(keep="last")]
    s.name = "close"
    return s.astype(float)


class CandleStore:
    """SQLite cache of daily closes keyed by (asset, vs, day)."""

    def __init__(self, path: str | Path):
        self._path = str(path)
        with self._conn() as c:
            c.execute(
                "CREATE TABLE IF NOT EXISTS candles (asset TEXT, vs TEXT, day TEXT,"
                " close REAL NOT NULL, source TEXT, PRIMARY KEY (asset, vs, day))"
            )

    @contextmanager
    def _conn(self) -> Iterator[sqlite3.Connection]:
        """Commit (or roll back) and always close: ``with sqlite3.connect()``
        alone only manages the transaction and leaks the connection."""
        conn = sqlite3.connect(self._path)
        try:
            with conn:
                yield conn
        finally:
            conn.close()

    def upsert(self, asset: str, vs: str, series: pd.Series, source: str) -> None:
        rows = [(asset, vs.lower(), ts.strftime("%Y-%m-%d"), float(v), source)
                for ts, v in series.items()]
        with self._conn() as c:
            c.executemany("INSERT OR REPLACE INTO candles VALUES (?,?,?,?,?)", rows)

    def load(self, asset: str, vs: str) -> pd.Series:
        with self._conn() as c:
            rows = c.execute(
                "SELECT day, close FROM candles WHERE asset=? AND vs=? ORDER BY day",
                (asset, vs.lower()),
            ).fetchall()
        if not rows:
            return pd.Series(dtype=float, name="close")
        return pd.Series([r[1] for r in rows],
                         index=pd.to_datetime([r[0] for r in rows], utc=True),
                         name="close")


def load_history(source: DailySource, store: CandleStore, asset: str, vs: str,
                 days: int = 365) -> tuple[pd.Series, str | None]:
    """Refresh from the source when possible and return the merged stored
    history plus a warning when the source failed (stale data)."""
    warning = None
    try:
        fresh = source.daily_closes(asset, vs, days)
        store.upsert(asset, vs, fresh, source.name)
    except DataUnavailable as e:
        warning = str(e)
    series = store.load(asset, vs)
    if series.empty:
        raise DataUnavailable(warning or "no data")
    # The current UTC day's candle is still forming — drop it so indicators
    # and labels only use completed days.
    today = pd.Timestamp.now(tz="UTC").floor("D")
    series = series[series.index < today]
    return series, warning
