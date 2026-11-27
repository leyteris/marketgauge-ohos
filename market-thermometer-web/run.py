"""日更入口：抓取 -> 计算 -> 渲染，一步完成。"""
from __future__ import annotations

import json
from datetime import datetime

from calc import build
from fetch import run_fetch
from render import render
from config import DATA


def main() -> None:
    print(f"=== 市场温度计日更 {datetime.now().isoformat(timespec='seconds')} ===")
    log = run_fetch()
    latest = build()
    page = render()

    summary = {
        "run_at": datetime.now().isoformat(timespec="seconds"),
        "generated_at": latest["generated_at"],
        "failed_sources": [k for k, v in log["sources"].items() if not v["ok"]],
        "page": page,
        "markets": {
            k: {"temp": v["temp"], "fear": v["fear"], "date": v["date"]}
            for k, v in latest["markets"].items()
        },
    }
    (DATA / "run_log.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print("=== 结果 ===")
    for k, v in latest["markets"].items():
        print(f"{v['label']}: 温度 {v['temp']}（{v['temp_band']}）  "
              f"恐慌 {v['fear']}（{v['fear_band']}）  数据至 {v['date']}")
    if summary["failed_sources"]:
        print("以下数据源本次失败，已沿用本地缓存：" + "、".join(summary["failed_sources"]))
    print(f"看板：{page}")


if __name__ == "__main__":
    main()
