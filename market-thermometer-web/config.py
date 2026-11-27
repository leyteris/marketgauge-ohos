"""市场温度计看板：路径、指标口径与配色配置。"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "data"
RAW = DATA / "raw"
SNAPSHOTS = DATA / "snapshots"
ASSETS = ROOT / "assets"

for d in (DATA, RAW, SNAPSHOTS, ASSETS):
    d.mkdir(parents=True, exist_ok=True)

# 分位计算窗口与滚动指标窗口
QUANTILE_DAYS = 756          # 约 3 年交易日
MIN_HISTORY = 120            # 少于该样本数不出分
ROLL_DAYS = 20               # 约 1 个月
MA_DAYS = 60                 # 约 1 季度

MARKETS = ["a_share", "bond_cn", "hk", "us"]
MARKET_LABELS = {
    "a_share": "国内 A 股",
    "bond_cn": "国内债券",
    "hk": "港股",
    "us": "美股",
}
MARKET_BENCHMARKS = {
    "a_share": "沪深 300（000300）",
    "bond_cn": "中债 10 年期国债收益率",
    "hk": "恒生指数（HSI）",
    "us": "标普 500（SPX）",
}

# 温度计权重：趋势 / 动量 / 低波 / 广度（或债券的价格分位反向）
TEMP_WEIGHTS = {"trend": 0.35, "momentum": 0.25, "lowvol": 0.20, "breadth": 0.20}

# 温度与恐慌状态分档
TEMP_BANDS = [(20, "冰点"), (40, "偏冷"), (60, "中性"), (80, "偏热"), (101, "过热")]
FEAR_BANDS = [(20, "平静"), (40, "温和"), (60, "警惕"), (80, "紧张"), (101, "恐慌")]

# 宣纸水墨配色：浅底、墨字、克制的红
COLORS = {
    "a_share": "#8c3a32",
    "bond_cn": "#5d6b62",
    "hk": "#8a6a3c",
    "us": "#4a5b78",
}

SOURCES = {
    "a_index": ("新浪财经 / akshare", "https://finance.sina.com.cn/"),
    "a_sentiment": ("乐咕乐股 / akshare", "https://legulegu.com/"),
    "qvix": ("上交所 300ETF 期权 QVIX / akshare", "https://www.sse.com.cn/"),
    "hk_index": ("Yahoo Finance ^HSI", "https://finance.yahoo.com/quote/%5EHSI/"),
    "us_index": ("Yahoo Finance ^GSPC", "https://finance.yahoo.com/quote/%5EGSPC/"),
    "vix": ("CBOE 官方 VIX 历史", "https://cdn.cboe.com/api/global/us_indices/daily_prices/VIX_History.csv"),
    "bond": ("中国债券信息网 / akshare", "https://yield.chinabond.com.cn/"),
}
