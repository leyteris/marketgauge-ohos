# Market Gauge · HarmonyOS App

**Market Gauge** is a HarmonyOS ArkTS app that ports the data fetching and indicator calculation from `market-thermometer-web` on-device. **No runtime dependency on the web project, Python, akshare, or any backend service**: the app fetches public market data on the first launch of each day and recomputes temperature and fear scores locally.

- App name: **Market Gauge**
- Bundle ID: `com.friinn.hmos.marketgauge`
- Version: `1.0.5` (`versionCode 1000005`)
- Stack: HarmonyOS ArkTS, declarative ArkUI, preferences + file cache, FormExtensionAbility widget

## Features

### Four tabs

| Tab | Content |
|---|---|
| Domestic | China A-shares (CSI 300) and China bonds: quote, temperature, fear, A-share breadth, components, fear methodology |
| Global | Hang Seng, S&P 500, and **Nasdaq Composite**: temperature and fear (Nasdaq fear uses CBOE VXN) |
| History | Temperature/fear switch, five-market series filter, 30/120/all ranges, 40-day data table drawn with Canvas |
| Settings | Update status, per-source success/failure details, manual refresh, **which four markets appear on the widget**, methodology, disclaimer |

### Desktop widget

- 2×2 grid layout; `2*2`, `2*4`, and `4*4` are all supported (default 2×2)
- Four cells, each showing temperature and fear; configurable in Settings, defaulting to **A-shares / Hang Seng / S&P 500 / Nasdaq** (China bonds excluded)
- Background, text, and dividers use system color resources and follow light/dark mode; band colors have high-contrast dark variants
- Pushed by the app after each update and on system theme changes

### Data and updates

- Fetches only on the first launch of a day; no network request when a fresh cache exists
- With a cache, the UI renders synchronously first and background updates only show a small “Updating” indicator in the header — no blocking splash
- Every source has a fallback chain (Tencent dual hosts / Eastmoney / CBOE alternate hosts / optbbs HTTPS / Legulegu alternate domain, etc.)
- A failing source keeps the previous data; if all core sources fail, the bundled snapshot is used
- Results are written to `filesDir/market_latest.json`, raw series to `filesDir/market_cache.json`, with a cache version and read-back verification

Methodology follows the web project: temperature = trend 35% + momentum 25% + low volatility 20% + breadth 20%, each mapped through a 3-year rolling percentile. Fear is a rolling percentile of a volatility measure (QVIX, VIX, and VXN are first-party sources; Hang Seng and bonds use proxy measures).

## Layout

```
entry/src/main/ets/
  data/        fetchers, fallback chains, indicators, daily update scheduler
  common/      design tokens, data repository, widget data bridge
  components/  market card, metric row, trend chart
  pages/       home and four tabs
  widget/      form extension ability and widget UI
assets/icons/  SVG sources for the app icon and splash branding
```

More details: [README_HARMONY.md](README_HARMONY.md) (Chinese) and [market-thermometer-web/README.md](market-thermometer-web/README.md).

## Build and run

1. Open the project root in DevEco Studio.
2. Because the bundle ID changed, regenerate signing: `File > Project Structure > Project > Signing Configs` → enable **Automatically generate signature**. Old signing material was bound to the previous bundleName and has been cleared from `build-profile.json5`.
3. Enable developer mode and USB/wireless debugging on the device, then Run.

Command-line build (produces an unsigned HAP; device installation still requires signing):

```bash
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export JAVA_HOME=/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home
export PATH="$JAVA_HOME/bin:$PATH"
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw assembleHap \
  --mode module -p module=entry@default
```

> The bundle ID changed, so the system treats this as a new app. The old installation will not be overwritten; uninstall it manually once the new version is verified.

## Disclaimer

The content is based on public data and quantitative analysis for reference only. It is not investment advice. Markets carry risk; invest with caution.
