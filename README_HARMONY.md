# Market Gauge · 鸿蒙应用

应用名：**Market Gauge**（中文仍可称「市场温度计」）；Bundle ID：`com.friinn.hmos.marketgauge`。

把 `market-thermometer-web` 的抓取与计算逻辑完整移植到 HarmonyOS（ArkTS）的独立应用。**运行时不依赖 Web 项目、Python、akshare 或任何自建服务**：App 自己在每天用户首次打开时联网取数并在本地重算温度与恐慌指数。

## 工作方式

1. 每天首次打开 App，`DailyUpdater.ensureToday()` 检查上次成功更新是否为今天；不是则触发 `update()`。本地已有结果时先用 `peek()` 同步展示页面，更新只在右上角显示“更新中”状态，不再出现阻塞式全屏加载；同一天有缓存时完全不发起网络请求。
2. `DataFetchers` 并发直接请求公开数据接口（等价于 Web 端 akshare / yfinance 的底层来源），每个市场都配了自动降级链，主源失败依次切备用：
   - 沪深300：腾讯 `proxy.finance.qq.com` → 腾讯 `web.ifzq.gtimg.cn` → 东财 `1.000300`
   - 恒指：腾讯 `hkfqkline`（双域名互备）→ 东财 `100.HSI`
   - 标普500：腾讯 `usfqkline`（双域名互备）→ 东财 `100.SPX`
   - 纳斯达克综合：腾讯 `usIXIC`（双域名互备）
   - 纳指恐慌 VXN：CBOE `cdn-api` → `cdn`（自动跟随 307）
   - VIX：CBOE `cdn-api` → CBOE `cdn`（自动跟随 307）→ 东财 `100.VIX`
   - QVIX：optbbs `http` → `https`
   - 中债10年：中债官网（3 段查询）→ 东财 `171.CN10Y`
   - A股广度：乐咕主域名 → www 域名（非核心，失败只影响展示）
3. `Indicators` 按 `calc.py` 的口径重算：趋势/动量/低波/广度滚动分位、加权温度、恐慌分位与滞后兜底，输出与 Web 端 `latest.json` 相同的数据结构。
4. 结果写入应用私有目录 `filesDir/market_latest.json`，原始序列写入 `filesDir/market_cache.json`；任一源失败时沿用上次缓存，核心源全部失败时回落随包内置快照（仅作离线兜底，不是运行时依赖）。
5. 更新完成后主动推送桌面卡片；卡片自己也有每日 18:40 定时刷新。

已用 Web 项目当前数据与真实接口响应做端到端校验：温度/恐慌/收盘/分项/分档口径的移植结果与 Web 端计算逻辑一致（港股与美股因使用更近交易日的数据，数值会与旧快照略有差异）。

## 四个 Tab

- 境内：A 股、国内债券卡片（行情 / 温度 / 恐慌 / A 股广度 / 分项 / 恐慌口径）
- 境外：港股、美股、纳斯达克综合指数卡片（纳指恐慌用 CBOE 官方 VXN）
- 历史数据：温度/恐慌切换、五市场曲线筛选、30/120/全部区间、近 40 交易日数据表（Canvas 自绘）
- 设置：更新状态、各数据源成功/失败明细、手动刷新、指标口径与免责声明

桌面卡片：**田字格（2×2）布局**，四个市场各占一格，同时展示温度与恐慌数值和市场语义色；`2*2`、`2*4`、`4*4` 三种尺寸全部支持，默认 2×2。卡片背景/文字/分割线使用系统色资源，随系统深浅色自动切换；温度/恐慌分档色另有深色模式的高对比版本，`FormExtensionAbility.onConfigurationUpdate` 会在主题切换时重新推送卡片数据。卡片显示哪四个市场可在「设置 → 桌面组件」中勾选，默认显示 A股 / 港股 / 美股 / 纳斯达克（不含国内债券），选择后会自动推送到已添加的卡片。

## 视觉与安全区

- 采用鸿蒙系统资源作为背景/文字/分割线色彩（`Theme.ets`），自动适配深浅色；语义色保留红涨绿跌与四市场标识色。
- 8vp 基线网格、统一的卡片圆角与分割线；标题—数值—说明三级字号层次，数值统一右对齐，图表/表格/状态行共享同一套对齐方式。
- 底部导航做成鸿蒙 HDS 风格的**悬浮胶囊 Tab Bar**：白色/系统卡片色圆角胶囊 + 柔和投影，浮在底部安全区上方；内部用系统 `SymbolGlyph` 图标 + 文字，选中态用主题色。实现上仍用 `Tabs` 保留各页状态，原生页签置空且背景透明，自绘胶囊覆盖其上（避开真机 API 上 `TabBarSymbol` / `BottomTabBarStyle` 的 Symbol 运行时兼容问题）。
- 沉浸式窗口：`EntryAbility` 开启全屏布局并将系统栏设为透明；根容器 `expandSafeArea` 只负责把背景延伸到状态栏/导航栏，具体控件仍按组件安全区自然避让，既消除白边也不会让页签栏被手势条挤得过低。

## 目录

```
entry/src/main/ets/
  data/Config.ets          计算参数、数据源地址
  data/DataFetchers.ets    各公开接口直连与解析（无第三方库）
  data/Indicators.ets      calc.py 的 ArkTS 移植
  data/DailyUpdater.ets    每日首次打开更新、缓存与失败兜底
  data/RawModels.ets       原始序列 / 更新状态结构
  common/MarketRepository.ets  本地结果 / 内置快照读取
  common/WidgetDataBuilder.ets 卡片数据推送
  components/              指标条、市场卡片、趋势图
  pages/Index.ets          主页与四个 Tab
  pages/tabs/              四个 Tab 页面
  widget/                  服务卡片 Ability 与 UI
```

## 编译

在 DevEco Studio 中打开工程根目录直接运行；命令行示例：

```bash
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export JAVA_HOME=/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home
export PATH="$JAVA_HOME/bin:$PATH"
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw assembleHap \
  --mode module -p module=entry@default
```

产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`。真机安装需在 DevEco Studio 中配置签名；添加桌面卡片即可看到 widget。

免责声明：以上内容基于公开数据和量化分析，仅供参考，不构成投资建议。市场有风险，投资需谨慎。
