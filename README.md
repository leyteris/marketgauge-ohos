# Market Gauge（市场温度计）· 鸿蒙应用

**Market Gauge** 是一个 HarmonyOS ArkTS 应用，把 `market-thermometer-web` 的数据抓取与指标计算逻辑完整移植到端侧。**运行时不依赖 Web 项目、Python、akshare 或任何自建服务**：App 自己在每天用户首次打开时联网取数，并在本地重算温度与恐慌指数。

- 应用名：**Market Gauge**（中文可称「市场温度计」）
- Bundle ID：`com.friinn.hmos.marketgauge`
- 版本：`1.0.5`（`versionCode 1000005`）
- 技术栈：HarmonyOS API 12+/ArkTS、ArkUI 声明式 UI、Preference + 文件系统缓存、FormExtensionAbility 桌面卡片

## 功能

### 四个 Tab

| Tab | 内容 |
|---|---|
| 境内 | 国内 A 股、国内债券：行情、市场温度、恐慌指数、A 股涨跌广度、四项分项、恐慌口径 |
| 境外 | 港股、美股、**纳斯达克综合指数**：温度与恐慌（纳指恐慌用 CBOE 官方 VXN） |
| 历史数据 | 温度/恐慌切换、五市场曲线筛选、30/120/全部区间、近 40 交易日数据表（Canvas 自绘） |
| 设置 | 更新状态、各数据源成功/失败明细、手动刷新、**桌面组件显示哪四个市场**、指标口径、免责声明 |

### 桌面 Widget

- 田字格 2×2 布局，`2*2` / `2*4` / `4*4` 三种尺寸均支持，默认 2×2
- 四个市场各一格，展示温度与恐慌；显示哪四个市场可在设置里勾选，默认 **A股 / 港股 / 美股 / 纳斯达克**（不含国内债券）
- 背景/文字/分割线使用系统色资源，自动跟随深浅色；分档色有深色高对比版本
- 主应用更新后主动推送；系统主题切换时也会重新推送

### 数据与更新

- 每天首次打开才拉取；当天已有缓存则完全不联网
- 有缓存时页面先用缓存同步渲染，更新只在右上角显示“更新中”，不再有全屏阻塞
- 每个数据源配自动降级链（腾讯双域名 / 东财 / CBOE 备用域名 / optbbs HTTPS / 乐咕备用域名等）
- 单源失败沿用上次数据；核心源全部失败时回退随包内置快照
- 结果落盘 `filesDir/market_latest.json`，原始序列落盘 `filesDir/market_cache.json`，带缓存版本与写入回读校验

指标口径沿用 Web 端：温度 = 趋势 35% + 动量 25% + 低波 20% + 广度 20%，各分项按 3 年滚动分位映射；恐慌指数为波动指标的滚动分位（A 股 QVIX、美股 VIX、纳指 VXN 为一手源，港股与债券为代理口径）。

## 目录

```
entry/src/main/ets/
  data/        数据源抓取、降级链、指标计算、日更调度
  common/      设计令牌、数据仓库、卡片数据桥接
  components/  市场卡片、指标条、趋势图
  pages/       主页与四个 Tab
  widget/      服务卡片 Ability 与 UI
assets/icons/  图标与启动页 SVG 源文件
```

详细设计与实现说明见 [README_HARMONY.md](README_HARMONY.md)；Web 端原始实现见 [market-thermometer-web/README.md](market-thermometer-web/README.md)。

## 编译与运行

1. 用 DevEco Studio 打开工程根目录。
2. 由于 Bundle ID 已变更，需要重新自动签名：`File > Project Structure > Project > Signing Configs` → 勾选 **Automatically generate signature**。旧签名材料绑定的是旧 bundleName，已在 `build-profile.json5` 中清空。
3. 真机/模拟器开启开发者模式与 USB/无线调试后直接 Run。

命令行编译（产出未签名 HAP，装机仍需签名）：

```bash
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export JAVA_HOME=/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home
export PATH="$JAVA_HOME/bin:$PATH"
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw assembleHap \
  --mode module -p module=entry@default
```

> Bundle ID 变了，系统会把它当成新应用；旧版「市场温度计」不会覆盖，确认后可手动卸载。

## 免责声明

以上内容基于公开数据和量化分析，仅供参考，不构成投资建议。市场有风险，投资需谨慎。
