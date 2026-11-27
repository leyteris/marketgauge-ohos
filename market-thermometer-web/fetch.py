"""开源数据抓取：全部落到本地 CSV / JSON，失败时保留上一版快照。"""
from __future__ import annotations

import io
import json
from datetime import date, datetime, timedelta
from pathlib import Path

import akshare as ak
import pandas as pd
import requests
import yfinance as yf

from config import RAW, SNAPSHOTS, SOURCES

REQUEST_TIMEOUT = 40


def _merge_csv(path: Path, df: pd.DataFrame, date_col: str = "date") -> pd.DataFrame:
    """与本地历史合并、去重、按日期升序，保证日更只追加不回退。"""
    df = df.copy()
    if date_col not in df.columns:
        raise ValueError(f"missing date column: {date_col}")
    df[date_col] = pd.to_datetime(df[date_col]).dt.strftime("%Y-%m-%d")
    df = df.dropna(subset=[date_col]).drop_duplicates(subset=[date_col], keep="last")
    if path.exists():
        old = pd.read_csv(path, dtype={date_col: str})
        df = pd.concat([old, df], ignore_index=True)
        df = df.drop_duplicates(subset=[date_col], keep="last")
    df = df.sort_values(date_col).reset_index(drop=True)
    df.to_csv(path, index=False)
    return df


def fetch_a_index() -> tuple[int, str]:
    df = ak.index_zh_daily_sina(symbol="sh000300")
    out = _merge_csv(RAW / "a_index.csv", df)
    return len(out), f"至 {out['date'].iloc[-1]}"


def fetch_qvix() -> tuple[int, str]:
    df = ak.index_option_300etf_qvix().dropna(subset=["close"])
    out = _merge_csv(RAW / "qvix.csv", df)
    return len(out), f"至 {out['date'].iloc[-1]}"


def fetch_a_sentiment() -> tuple[str, str]:
    df = ak.stock_market_activity_legu()
    items = {str(k): v for k, v in zip(df["item"], df["value"])}
    raw_date = str(items.get("统计日期", ""))
    day = raw_date[:10] if len(raw_date) >= 10 else date.today().isoformat()
    payload = {
        "date": day,
        "items": items,
        "source": SOURCES["a_sentiment"][0],
        "source_url": SOURCES["a_sentiment"][1],
        "fetched_at": datetime.now().isoformat(timespec="seconds"),
    }
    path = SNAPSHOTS / f"{day}.json"
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    return day, f"上涨 {items.get('上涨')} / 下跌 {items.get('下跌')}"


def _fetch_yahoo(symbol: str, filename: str) -> tuple[int, str]:
    hist = yf.Ticker(symbol).history(period="5y", auto_adjust=False, interval="1d")
    if hist.empty:
        raise RuntimeError("empty history")
    df = hist.reset_index()[["Date", "Open", "High", "Low", "Close"]]
    df = df.rename(columns={"Date": "date", "Open": "open", "High": "high",
                            "Low": "low", "Close": "close"})
    out = _merge_csv(RAW / filename, df)
    return len(out), f"至 {out['date'].iloc[-1]}"


def fetch_hk_index() -> tuple[int, str]:
    return _fetch_yahoo("^HSI", "hk_index.csv")


def fetch_us_index() -> tuple[int, str]:
    return _fetch_yahoo("^GSPC", "us_index.csv")


def fetch_vix() -> tuple[int, str]:
    r = requests.get(SOURCES["vix"][1], timeout=REQUEST_TIMEOUT)
    r.raise_for_status()
    df = pd.read_csv(io.StringIO(r.text))
    df["date"] = pd.to_datetime(df["DATE"], format="%m/%d/%Y").dt.strftime("%Y-%m-%d")
    df = df.rename(columns={"OPEN": "open", "HIGH": "high", "LOW": "low", "CLOSE": "close"})
    out = _merge_csv(RAW / "vix.csv", df[["date", "open", "high", "low", "close"]])
    return len(out), f"至 {out['date'].iloc[-1]}"


def fetch_bond() -> tuple[int, str]:
    """中债接口单次查询上限约 1 年，分 3 段抓取后合并。"""
    frames = []
    today = date.today()
    for i in range(3):
        end = today - timedelta(days=365 * i)
        start = end - timedelta(days=360)
        df = ak.bond_china_yield(
            start_date=start.strftime("%Y%m%d"),
            end_date=end.strftime("%Y%m%d"),
        )
        gov = df[df["曲线名称"] == "中债国债收益率曲线"]
        if not gov.empty:
            frames.append(gov[["日期", "1年", "3年", "5年", "10年", "30年"]])
    if not frames:
        raise RuntimeError("no government yield curve data")
    merged = pd.concat(frames, ignore_index=True).rename(columns={"日期": "date"})
    out = _merge_csv(RAW / "bond_cn.csv", merged)
    return len(out), f"至 {out['date'].iloc[-1]}"


FETCHERS = {
    "a_index": fetch_a_index,
    "a_sentiment": fetch_a_sentiment,
    "qvix": fetch_qvix,
    "hk_index": fetch_hk_index,
    "us_index": fetch_us_index,
    "vix": fetch_vix,
    "bond": fetch_bond,
}


def run_fetch() -> dict:
    log = {"fetched_at": datetime.now().isoformat(timespec="seconds"), "sources": {}}
    for key, fn in FETCHERS.items():
        try:
            detail, note = fn()
            log["sources"][key] = {"ok": True, "detail": detail, "note": note,
                                   "source": SOURCES[key][0], "url": SOURCES[key][1]}
            print(f"[OK] {key}: {note}")
        except Exception as exc:  # 单个源失败不影响其余源
            msg = f"{type(exc).__name__}: {str(exc)[:180]}"
            log["sources"][key] = {"ok": False, "error": msg,
                                   "source": SOURCES[key][0], "url": SOURCES[key][1]}
            print(f"[FAIL] {key}: {msg}")
    (RAW.parent / "fetch_log.json").write_text(
        json.dumps(log, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    return log


if __name__ == "__main__":
    run_fetch()
