"""温度计与恐慌指数计算：全部指标按滚动分位映射为 0-100。"""
from __future__ import annotations

import json
import math
from datetime import datetime
from pathlib import Path

import numpy as np
import pandas as pd

from config import (DATA, RAW, SNAPSHOTS, MARKETS, MARKET_LABELS, MARKET_BENCHMARKS,
                    TEMP_WEIGHTS, TEMP_BANDS, FEAR_BANDS, QUANTILE_DAYS, MIN_HISTORY,
                    ROLL_DAYS, MA_DAYS)

ANNUAL = math.sqrt(252)
CHART_DAYS = 500


def _load(name: str, cols: list[str]) -> pd.DataFrame:
    df = pd.read_csv(RAW / name, dtype={"date": str})
    df["date"] = pd.to_datetime(df["date"]).dt.strftime("%Y-%m-%d")
    df = df.dropna(subset=["date"]).sort_values("date").reset_index(drop=True)
    for c in cols:
        df[c] = pd.to_numeric(df[c], errors="coerce")
    return df


def score_history(features: pd.DataFrame, specs: dict[str, tuple]) -> pd.DataFrame:
    """(列名, 是否反向, 分位窗口) -> 0-100 分，逐日只用当日及之前数据，无前视偏差。"""
    out = pd.DataFrame(index=features.index)
    for name, (col, invert, window) in specs.items():
        s = features[col]
        vals = []
        for i in range(len(s)):
            v = s.iloc[i]
            w = s.iloc[max(0, i - window + 1): i + 1].dropna()
            if pd.isna(v) or len(w) < MIN_HISTORY:
                vals.append(np.nan)
                continue
            p = float((w <= v).mean() * 100.0)
            vals.append(100.0 - p if invert else p)
        out[name] = vals
    return out


def equity_features(df: pd.DataFrame) -> pd.DataFrame:
    close = df["close"]
    ret = close.pct_change()
    out = pd.DataFrame({"date": df["date"], "close": close})
    out["trend_raw"] = close / close.rolling(MA_DAYS).mean() - 1.0
    out["momentum_raw"] = close / close.shift(ROLL_DAYS) - 1.0
    out["vol_raw"] = ret.rolling(ROLL_DAYS).std() * ANNUAL * 100.0
    out["breadth_raw"] = (ret > 0).rolling(ROLL_DAYS).sum() / ROLL_DAYS * 100.0
    out["fear_raw"] = out["vol_raw"]
    return out


def bond_features(df: pd.DataFrame) -> pd.DataFrame:
    y = df["10年"]
    out = pd.DataFrame({"date": df["date"], "close": y})
    # 债券价格与收益率反向：收益率低于均线 / 下行 = 债市偏热
    out["trend_raw"] = y.rolling(MA_DAYS).mean() - y
    out["momentum_raw"] = -(y - y.shift(ROLL_DAYS))
    out["vol_raw"] = y.diff().rolling(ROLL_DAYS).std() * ANNUAL
    out["breadth_raw"] = -y  # 收益率绝对水平越低，债券价格分位越高
    out["fear_raw"] = (y - y.shift(ROLL_DAYS)).abs()
    return out


TEMP_SPECS_EQ = {
    "trend": ("trend_raw", False, QUANTILE_DAYS),
    "momentum": ("momentum_raw", False, QUANTILE_DAYS),
    "lowvol": ("vol_raw", True, QUANTILE_DAYS),
    "breadth": ("breadth_raw", False, QUANTILE_DAYS),
}
TEMP_SPECS_BOND = {
    "trend": ("trend_raw", False, QUANTILE_DAYS),
    "momentum": ("momentum_raw", False, QUANTILE_DAYS),
    "lowvol": ("vol_raw", True, QUANTILE_DAYS),
    "breadth": ("breadth_raw", False, 252),
}
FEAR_SPEC = {"fear": ("fear_raw", False, QUANTILE_DAYS)}


def _weighted_temp(row: pd.Series) -> float:
    parts = [(TEMP_WEIGHTS[k], row[k]) for k in TEMP_WEIGHTS if pd.notna(row.get(k))]
    if not parts:
        return float("nan")
    weight = sum(w for w, _ in parts)
    return float(sum(w * v for w, v in parts) / weight)


def _band(value, bands):
    if pd.isna(value):
        return "数据不足"
    for cut, label in bands:
        if value < cut:
            return label
    return bands[-1][1]


def _latest_sentiment() -> dict:
    files = sorted(SNAPSHOTS.glob("*.json"))
    if not files:
        return {}
    payload = json.loads(files[-1].read_text(encoding="utf-8"))
    items = payload.get("items", {})
    def num(key):
        try:
            return float(items.get(key))
        except (TypeError, ValueError):
            return None
    up, down, flat = num("上涨"), num("下跌"), num("平盘")
    total = sum(v for v in (up, down, flat) if v is not None)
    return {
        "date": payload.get("date"),
        "up": up, "down": down, "flat": flat,
        "limit_up": num("真实涨停") or num("涨停"),
        "limit_down": num("真实跌停") or num("跌停"),
        "up_ratio": round(up / total * 100, 1) if up is not None and total else None,
        "activity": items.get("活跃度"),
        "source": payload.get("source"), "source_url": payload.get("source_url"),
    }


def _fear_frame(df: pd.DataFrame, scores: pd.DataFrame) -> pd.DataFrame:
    out = df[["date"]].copy()
    out["fear"] = scores["fear"].values
    return out


def build() -> dict:
    a_idx = _load("a_index.csv", ["close"])
    hk_idx = _load("hk_index.csv", ["close"])
    us_idx = _load("us_index.csv", ["close"])
    bond = _load("bond_cn.csv", ["1年", "10年"])
    vix = _load("vix.csv", ["close"])
    qvix = _load("qvix.csv", ["close"])

    frames: dict[str, pd.DataFrame] = {}
    for key, raw in (("a_share", a_idx), ("hk", hk_idx), ("us", us_idx), ("bond_cn", bond)):
        feat = bond_features(raw) if key == "bond_cn" else equity_features(raw)
        specs = TEMP_SPECS_BOND if key == "bond_cn" else TEMP_SPECS_EQ
        temp_scores = score_history(feat, specs)
        temp_scores["temp"] = temp_scores.apply(_weighted_temp, axis=1)
        feat = pd.concat([feat, temp_scores], axis=1)
        frames[key] = feat

    # 恐慌指数：美股 VIX 官方值；A股 QVIX 优先、滞后过多时用已实现波动率兜底；
    # 港股 / 债券使用代理波动指标，避免把代理冒充官方指数。
    vix_feat = pd.DataFrame({"date": vix["date"], "fear_raw": vix["close"]})
    vix_score = _fear_frame(vix, score_history(vix_feat, FEAR_SPEC))
    qvix_feat = pd.DataFrame({"date": qvix["date"], "fear_raw": qvix["close"]})
    qvix_score = _fear_frame(qvix, score_history(qvix_feat, FEAR_SPEC))

    for key in MARKETS:
        feat = frames[key]
        if key == "us":
            fear_src, src_date, proxy = vix_score, "CBOE 官方 VIX", False
        elif key == "a_share":
            fear_src, src_date, proxy = qvix_score, "300ETF 期权 QVIX", False
        else:
            fear_src = None
            src_date = "恒指 20 日已实现波动率（VHSI 无免费源，代理）" if key == "hk" \
                else "10 年国债收益率 20 日变动绝对值（代理）"
            proxy = True
        if fear_src is not None:
            m = feat[["date"]].merge(fear_src, on="date", how="left")
            allowed = 5 if key == "a_share" else 10
            filled = m["fear"].ffill(limit=allowed)
            fallback = score_history(feat, FEAR_SPEC)["fear"]
            feat["fear"] = filled.fillna(fallback)
            if key == "a_share" and filled.notna().any():
                last_avail = m.loc[m["fear"].notna(), "date"]
                if len(last_avail):
                    src_date = f"300ETF 期权 QVIX（数据至 {last_avail.iloc[-1]}）"
        else:
            feat["fear"] = score_history(feat, FEAR_SPEC)["fear"]
        frames[key]["_fear_source"] = src_date
        frames[key]["_fear_proxy"] = proxy

    # 汇总长表
    rows = []
    for key in MARKETS:
        f = frames[key]
        for _, r in f.iterrows():
            rows.append({
                "date": r["date"], "market": key,
                "temp": None if pd.isna(r["temp"]) else round(float(r["temp"]), 1),
                "fear": None if pd.isna(r["fear"]) else round(float(r["fear"]), 1),
                "trend": None if pd.isna(r["trend"]) else round(float(r["trend"]), 1),
                "momentum": None if pd.isna(r["momentum"]) else round(float(r["momentum"]), 1),
                "lowvol": None if pd.isna(r["lowvol"]) else round(float(r["lowvol"]), 1),
                "breadth": None if pd.isna(r["breadth"]) else round(float(r["breadth"]), 1),
            })
    long_df = pd.DataFrame(rows).sort_values(["date", "market"])
    long_df.to_csv(DATA / "scores.csv", index=False)

    latest = {"generated_at": datetime.now().isoformat(timespec="seconds"),
              "markets": {}, "history": {}}
    sentiment = _latest_sentiment()
    for key in MARKETS:
        f = frames[key]
        tail = f.dropna(subset=["temp"]).iloc[-1]
        prev = f.dropna(subset=["temp"]).iloc[-2] if len(f.dropna(subset=["temp"])) > 1 else None
        close = tail["close"]
        prev_close = prev["close"] if prev is not None else float("nan")
        change = (close / prev_close - 1) * 100 if prev is not None and prev_close else float("nan")
        hist = long_df[long_df["market"] == key].dropna(subset=["temp"]).tail(CHART_DAYS)
        latest["history"][key] = [
            {"d": r["date"], "t": r["temp"], "f": None if pd.isna(r["fear"]) else r["fear"]}
            for _, r in hist.iterrows()
        ]
        latest["markets"][key] = {
            "label": MARKET_LABELS[key],
            "benchmark": MARKET_BENCHMARKS[key],
            "temp": round(float(tail["temp"]), 1),
            "fear": None if pd.isna(tail["fear"]) else round(float(tail["fear"]), 1),
            "temp_band": _band(tail["temp"], TEMP_BANDS),
            "fear_band": _band(tail["fear"], FEAR_BANDS),
            "date": tail["date"],
            "close": None if pd.isna(close) else round(float(close), 2),
            "change": None if pd.isna(change) else round(float(change), 2),
            "components": {k: round(float(tail[k]), 1) for k in TEMP_WEIGHTS if pd.notna(tail[k])},
            "fear_source": f["_fear_source"].iloc[-1],
            "fear_proxy": bool(f["_fear_proxy"].iloc[-1]),
            "breadth": sentiment if key == "a_share" else None,
        }
    latest["weights"] = TEMP_WEIGHTS
    (DATA / "latest.json").write_text(
        json.dumps(latest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    return latest


if __name__ == "__main__":
    result = build()
    for k, v in result["markets"].items():
        print(f"{v['label']}: 温度 {v['temp']} ({v['temp_band']}), 恐慌 {v['fear']} ({v['fear_band']}), 数据至 {v['date']}")
