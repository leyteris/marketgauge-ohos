"""把计算结果渲染为单页看板；ECharts option 在 Python 侧构造，避免手写 JS 嵌套出错。"""
from __future__ import annotations

import html
import json
from datetime import datetime

from config import ROOT, DATA, MARKETS, MARKET_LABELS, COLORS, SOURCES, TEMP_WEIGHTS

DISCLAIMER = ("免责声明：以上内容基于公开数据和量化分析，仅供参考，不构成投资建议。"
              "市场有风险，投资需谨慎。任何投资决策应结合个人风险承受能力、资金状况和"
              "投资目标独立判断，必要时咨询持牌专业机构。过往表现不预示未来收益。")


def _band_color(band: str) -> str:
    if band in ("冰点", "平静"):
        return "#4a5b78"
    if band in ("偏冷", "温和"):
        return "#6b7a72"
    if band in ("中性", "警惕"):
        return "#8a7a5c"
    if band in ("偏热", "紧张"):
        return "#a55c3c"
    return "#9e3b32"


def _card(key: str, m: dict) -> str:
    color = COLORS[key]
    breadth = m.get("breadth") or {}
    chg = m.get("change")
    chg_txt = "—" if chg is None else f"{chg:+.2f}%"
    chg_color = "#9e3b32" if (chg is not None and chg > 0) else "#4a7a5c"
    temp = m["temp"]
    fear = m.get("fear")
    b_html = ""
    if breadth:
        b_html = (
            f'<div class="breadth">今日广度 · {html.escape(str(breadth.get("date", "")))}'
            f'<span>上涨 {breadth.get("up")} / 下跌 {breadth.get("down")} · '
            f'涨停 {breadth.get("limit_up")} / 跌停 {breadth.get("limit_down")} · '
            f'上涨占比 {breadth.get("up_ratio")}%</span></div>'
        )
    comp = m.get("components", {})
    comp_txt = " · ".join(f"{k} {v}" for k, v in comp.items())
    proxy = "（代理口径）" if m.get("fear_proxy") else ""
    return f"""
    <article class="card">
      <div class="card-top"><h3>{html.escape(m['label'])}</h3><span class="bench">{html.escape(m['benchmark'])}</span></div>
      <div class="quote"><strong>{m.get('close') if m.get('close') is not None else '—'}</strong>
        <span style="color:{chg_color}">{chg_txt}</span><em>截至 {html.escape(str(m['date']))}</em></div>
      <div class="meter-label"><span>市场温度</span><b style="color:{_band_color(m['temp_band'])}">{temp}</b>
        <span class="band">{html.escape(m['temp_band'])}</span></div>
      <div class="track"><i style="left:{max(0, min(100, temp))}%"></i></div>
      <div class="meter-label sub"><span>恐慌指数{proxy}</span><b style="color:{_band_color(m['fear_band'])}">{fear if fear is not None else '—'}</b>
        <span class="band">{html.escape(m['fear_band'])}</span></div>
      <div class="track fear"><i style="left:{max(0, min(100, fear or 0))}%"></i></div>
      {b_html}
      <div class="comp">分项：{html.escape(comp_txt)}</div>
      <div class="src">恐慌口径：{html.escape(str(m['fear_source']))}</div>
    </article>"""


def _option(latest: dict, field: str, title: str) -> dict:
    series = []
    for key in MARKETS:
        points = [[p["d"], p[field]] for p in latest["history"][key] if p.get(field) is not None]
        series.append({
            "name": MARKET_LABELS[key], "type": "line", "data": points,
            "showSymbol": False, "smooth": True,
            "lineStyle": {"width": 1.6, "color": COLORS[key]},
            "itemStyle": {"color": COLORS[key]},
        })
    return {
        "animation": False,
        "tooltip": {"trigger": "axis", "backgroundColor": "#fbf9f3",
                    "borderColor": "#ded7c7", "textStyle": {"color": "#2e2a25"}},
        "legend": {"data": [MARKET_LABELS[k] for k in MARKETS], "top": 4,
                   "textStyle": {"color": "#6b6459"}},
        "grid": {"left": 44, "right": 22, "top": 44, "bottom": 34},
        "xAxis": {"type": "time", "axisLine": {"lineStyle": {"color": "#bdb6a8"}},
                  "axisLabel": {"color": "#7a7367"}},
        "yAxis": {"type": "value", "min": 0, "max": 100,
                  "axisLabel": {"color": "#7a7367"},
                  "splitLine": {"lineStyle": {"color": "#e8e3d8"}}},
        "series": series,
    }


def _table(latest: dict, field: str) -> str:
    keys = list(MARKETS)
    dates = sorted({p["d"] for k in keys for p in latest["history"][k][-60:]}, reverse=True)[:60]
    maps = {k: {p["d"]: p[field] for p in latest["history"][k]} for k in keys}
    head = "".join(f"<th>{MARKET_LABELS[k]}</th>" for k in keys)
    body = "".join(
        "<tr><td>" + d + "</td>" + "".join(
            f"<td>{maps[k][d] if maps[k].get(d) is not None else '—'}</td>" for k in keys
        ) + "</tr>" for d in dates
    )
    return f'<div class="tablewrap"><table><thead><tr><th>日期</th>{head}</tr></thead><tbody>{body}</tbody></table></div>'


def render() -> str:
    latest = json.loads((DATA / "latest.json").read_text(encoding="utf-8"))
    cards = "".join(_card(k, latest["markets"][k]) for k in MARKETS)
    generated = latest["generated_at"].replace("T", " ")[:19]
    notes = "".join(
        f'<li><b>{html.escape(MARKET_LABELS[k])}</b>：恐慌口径 {html.escape(str(latest["markets"][k]["fear_source"]))}</li>'
        for k in MARKETS
    )
    src_links = "".join(
        f'<li>{html.escape(name)} — <a href="{url}" target="_blank" rel="noopener">{html.escape(url)}</a></li>'
        for name, url in SOURCES.values()
    )
    payload = {
        "options": {
            "temp": _option(latest, "t", "市场温度"),
            "fear": _option(latest, "f", "恐慌指数"),
        }
    }
    data_js = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))

    doc = f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>四市场温度计 · 日更看板</title>
<script src="assets/echarts.min.js"></script>
<style>
  :root {{ --paper:#f4f1e9; --card:#fbf9f3; --line:#ded7c7; --ink:#2e2a25; --muted:#7a7367; --red:#9e3b32; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; background:var(--paper); color:var(--ink);
    font-family:"Songti SC","Noto Serif CJK SC",Georgia,serif; line-height:1.6; }}
  .wrap {{ max-width:1120px; margin:0 auto; padding:48px 28px 64px; }}
  header {{ border-bottom:1px solid var(--line); padding-bottom:18px; margin-bottom:28px; }}
  h1 {{ font-size:26px; font-weight:500; letter-spacing:2px; margin:0 0 6px; }}
  .meta {{ color:var(--muted); font-size:13px; }}
  .cards {{ display:grid; grid-template-columns:repeat(2,1fr); gap:16px; }}
  .card {{ background:var(--card); border:1px solid var(--line); padding:20px 22px; }}
  .card-top {{ display:flex; justify-content:space-between; align-items:baseline; }}
  .card h3 {{ margin:0; font-size:17px; font-weight:500; }}
  .bench {{ color:var(--muted); font-size:12px; }}
  .quote {{ margin:12px 0 20px; font-size:13px; color:var(--muted); }}
  .quote strong {{ font-size:22px; color:var(--ink); margin-right:8px; font-weight:500; }}
  .quote em {{ font-style:normal; margin-left:10px; }}
  .meter-label {{ display:flex; align-items:baseline; gap:10px; font-size:13px; }}
  .meter-label b {{ font-size:24px; font-weight:500; margin-left:auto; }}
  .meter-label.sub {{ margin-top:14px; }}
  .meter-label.sub b {{ font-size:18px; }}
  .band {{ color:var(--muted); font-size:12px; min-width:30px; }}
  .track {{ position:relative; height:4px; margin-top:6px;
    background:linear-gradient(90deg,#dfe4e2,#c4b19c,#9e3b32); }}
  .track.fear {{ background:linear-gradient(90deg,#dfe4e2,#b9a08c,#9e3b32); }}
  .track i {{ position:absolute; top:-3px; width:2px; height:10px; background:var(--ink); }}
  .breadth {{ margin-top:16px; padding-top:10px; border-top:1px solid var(--line);
    font-size:12px; color:var(--ink); }}
  .breadth span {{ display:block; color:var(--muted); margin-top:3px; }}
  .comp,.src {{ font-size:11px; color:var(--muted); margin-top:8px; }}
  section.charts {{ margin-top:34px; }}
  .chart-head {{ display:flex; align-items:center; justify-content:space-between;
    border-bottom:1px solid var(--line); margin-top:24px; padding-bottom:8px; }}
  .chart-head h2 {{ font-size:16px; font-weight:500; margin:0; }}
  .toggle button {{ background:none; border:1px solid var(--line); color:var(--muted);
    font-size:12px; padding:3px 12px; cursor:pointer; font-family:inherit; }}
  .toggle button.on {{ border-color:var(--red); color:var(--red); }}
  .chart {{ width:100%; height:320px; }}
  .tablewrap {{ max-height:320px; overflow:auto; }}
  table {{ width:100%; border-collapse:collapse; font-size:12px; }}
  th,td {{ text-align:right; padding:6px 10px; border-bottom:1px solid var(--line); }}
  th:first-child,td:first-child {{ text-align:left; }}
  th {{ color:var(--muted); font-weight:500; position:sticky; top:0; background:var(--card); }}
  section.notes {{ margin-top:40px; border-top:1px solid var(--line); padding-top:20px;
    font-size:12px; color:var(--muted); }}
  .notes-grid {{ display:grid; grid-template-columns:1fr 1fr; gap:30px; }}
  .notes ul {{ padding-left:18px; margin:6px 0; }}
  a {{ color:#6b5c4a; }}
  footer {{ margin-top:30px; padding-top:14px; border-top:1px solid var(--line);
    font-size:11px; color:var(--muted); }}
  @media(max-width:760px) {{ .cards,.notes-grid {{ grid-template-columns:1fr; }} }}
</style>
</head>
<body>
<div class="wrap">
  <header>
    <h1>四市场温度计 · 日更看板</h1>
    <div class="meta">A 股 / 国内债券 / 港股 / 美股 · 温度与恐慌指数 · 最近生成 {html.escape(generated)} · 日更</div>
  </header>
  <div class="cards">{cards}</div>

  <section class="charts">
    <div class="chart-head"><h2>市场温度走势（0-100，越高越热）</h2>
      <div class="toggle"><button class="on" onclick="toggleView('temp','chart',this)">图</button><button onclick="toggleView('temp','table',this)">表</button></div></div>
    <div id="tempChart" class="chart"></div>
    <div id="tempTable" style="display:none">{_table(latest, 't')}</div>

    <div class="chart-head"><h2>恐慌指数走势（0-100，越高越恐慌）</h2>
      <div class="toggle"><button class="on" onclick="toggleView('fear','chart',this)">图</button><button onclick="toggleView('fear','table',this)">表</button></div></div>
    <div id="fearChart" class="chart"></div>
    <div id="fearTable" style="display:none">{_table(latest, 'f')}</div>
  </section>

  <section class="notes">
    <div class="notes-grid">
      <div>
        <h3 style="font-size:14px;font-weight:500;color:var(--ink)">指标口径</h3>
        <ul>
          <li>温度 = 趋势 35% + 动量 25% + 低波 20% + 广度 20%，各分项按过去 3 年滚动分位映射到 0-100。</li>
          <li>趋势为收盘价相对 60 日均线的偏离；动量为 20 日涨跌幅；低波为 20 日年化波动率的反向分位；广度为 20 日上涨天数占比。</li>
          <li>债券方向与股票相反：收益率低于均线 / 下行为热，价格分位越高债市越热。</li>
          <li>恐慌指数为波动指标的 3 年滚动分位。港股 VHSI 与债市官方恐慌指数无免费开源源，使用代理口径并已标注。</li>
          <li>分位只用当日及之前数据，无前视偏差；历史不足 120 个交易日的分项不出分。</li>
        </ul>
        <h3 style="font-size:14px;font-weight:500;color:var(--ink)">各市场恐慌口径</h3>
        <ul>{notes}</ul>
      </div>
      <div>
        <h3 style="font-size:14px;font-weight:500;color:var(--ink)">开源数据源</h3>
        <ul>{src_links}</ul>
        <p>更新频率：每日一次。各市场以自身最近可用交易日为准；源站更新滞后时保留上一版快照，不补造数据。</p>
      </div>
    </div>
  </section>
  <footer>{DISCLAIMER}</footer>
</div>
<script>
var DATA = {data_js};
var tempChart = echarts.init(document.getElementById('tempChart'));
tempChart.setOption(DATA.options.temp);
var fearChart = echarts.init(document.getElementById('fearChart'));
fearChart.setOption(DATA.options.fear);
function toggleView(kind, view, btn) {{
  document.getElementById(kind + 'Chart').style.display = (view === 'chart') ? 'block' : 'none';
  document.getElementById(kind + 'Table').style.display = (view === 'table') ? 'block' : 'none';
  var buttons = btn.parentNode.getElementsByTagName('button');
  for (var i = 0; i < buttons.length; i++) {{
    buttons[i].className = (buttons[i].innerHTML === (view === 'chart' ? '图' : '表')) ? 'on' : '';
  }}
  if (view === 'chart') {{
    (kind === 'temp' ? tempChart : fearChart).resize();
  }}
}}
window.addEventListener('resize', function () {{
  tempChart.resize();
  fearChart.resize();
}});
</script>
</body>
</html>
"""
    out = ROOT / "index.html"
    out.write_text(doc, encoding="utf-8")
    return str(out)


if __name__ == "__main__":
    print(render())
