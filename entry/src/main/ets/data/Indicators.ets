/**
 * 温度计 / 恐慌指数计算，逐行移植 calc.py：
 * 趋势、动量、低波、广度均按过去 N 日滚动分位映射到 0-100，无前视偏差。
 */
import {
  BreadthInfo, Components, MarketData, MarketSnapshot, HistoryPoint
} from '../model/MarketModels';
import { localNow, MARKET_BENCHMARKS, MARKET_LABELS } from '../common/AppConstants';
import {
  ANNUAL, BOND_BREADTH_WINDOW, CHART_DAYS, FEAR_BANDS, MA_DAYS, MIN_HISTORY,
  QUANTILE_DAYS, ROLL_DAYS, TEMP_BANDS, TEMP_WEIGHT_BREADTH, TEMP_WEIGHT_LOWVOL,
  TEMP_WEIGHT_MOMENTUM, TEMP_WEIGHT_TREND
} from './Config';
import { BondPoint, ClosePoint, RawCache } from './RawModels';

type NullableArray = Array<number | null>;

interface Features {
  dates: string[];
  close: NullableArray;
  trendRaw: NullableArray;
  momentumRaw: NullableArray;
  volRaw: NullableArray;
  breadthRaw: NullableArray;
  fearRaw: NullableArray;
}

interface Scores {
  trend: NullableArray;
  momentum: NullableArray;
  lowvol: NullableArray;
  breadth: NullableArray;
}

interface FearMerge {
  values: NullableArray;
  lastDate: string;
}

export class Indicators {
  static build(raw: RawCache): MarketData {
    const markets: Record<string, MarketSnapshot> = {};
    const history: Record<string, HistoryPoint[]> = {};

    const aFeat: Features = Indicators.equityFeatures(raw.aIndex);
    const hkFeat: Features = Indicators.equityFeatures(raw.hkIndex);
    const usFeat: Features = Indicators.equityFeatures(raw.usIndex);
    const nasdaqFeat: Features = Indicators.equityFeatures(raw.nasdaq);
    const bondFeat: Features = Indicators.bondFeatures(raw.bond);

    const aScores: Scores = Indicators.tempScores(aFeat, false);
    const hkScores: Scores = Indicators.tempScores(hkFeat, false);
    const usScores: Scores = Indicators.tempScores(usFeat, false);
    const nasdaqScores: Scores = Indicators.tempScores(nasdaqFeat, false);
    const bondScores: Scores = Indicators.tempScores(bondFeat, true);

    // 一手恐慌源：美股 VIX、A 股 QVIX
    const vixScores: Map<string, number> = Indicators.scoreMap(
      raw.vix.map((p: ClosePoint) => p.date),
      Indicators.scoreHistory(raw.vix.map((p: ClosePoint) => p.close), false, QUANTILE_DAYS)
    );
    const vxnScores: Map<string, number> = Indicators.scoreMap(
      raw.vxn.map((p: ClosePoint) => p.date),
      Indicators.scoreHistory(raw.vxn.map((p: ClosePoint) => p.close), false, QUANTILE_DAYS)
    );
    const qvixScores: Map<string, number> = Indicators.scoreMap(
      raw.qvix.map((p: ClosePoint) => p.date),
      Indicators.scoreHistory(raw.qvix.map((p: ClosePoint) => p.close), false, QUANTILE_DAYS)
    );

    const sources: Array<[string, Features, Scores]> = [
      ['a_share', aFeat, aScores],
      ['bond_cn', bondFeat, bondScores],
      ['hk', hkFeat, hkScores],
      ['us', usFeat, usScores],
      ['nasdaq', nasdaqFeat, nasdaqScores]
    ];

    for (const item of sources) {
      const key: string = item[0];
      const feat: Features = item[1];
      const scores: Scores = item[2];
      const fallbackFear: NullableArray =
        Indicators.scoreHistory(feat.fearRaw, false, QUANTILE_DAYS);
      let fear: NullableArray;
      let fearSource: string;
      let fearProxy: boolean;

      if (key === 'us' || key === 'nasdaq') {
        const source: Map<string, number> = key === 'us' ? vixScores : vxnScores;
        const merged: FearMerge = Indicators.mergeFear(feat.dates, source, fallbackFear, 10);
        fear = merged.values;
        fearSource = key === 'us' ? 'CBOE 官方 VIX' : 'CBOE 官方 VXN';
        fearProxy = false;
      } else if (key === 'a_share') {
        const merged: FearMerge = Indicators.mergeFear(feat.dates, qvixScores, fallbackFear, 5);
        fear = merged.values;
        fearSource = merged.lastDate.length > 0
          ? '300ETF 期权 QVIX（数据至 ' + merged.lastDate + '）'
          : '300ETF 期权 QVIX';
        fearProxy = false;
      } else {
        fear = fallbackFear;
        fearProxy = true;
        fearSource = key === 'hk'
          ? '恒指 20 日已实现波动率（VHSI 无免费源，代理）'
          : '10 年国债收益率 20 日变动绝对值（代理）';
      }

      const temp: NullableArray = [];
      for (let i: number = 0; i < feat.dates.length; i++) {
        temp.push(Indicators.weightedTemp(
          scores.trend[i], scores.momentum[i], scores.lowvol[i], scores.breadth[i]
        ));
      }

      markets[key] = Indicators.latestSnapshot(
        key, feat, scores, temp, fear, fearSource, fearProxy, raw.sentiment
      );
      history[key] = Indicators.recentHistory(feat.dates, temp, fear);
    }

    const result: MarketData = {
      generated_at: localNow(),
      markets: markets,
      history: history
    };
    return result;
  }

  private static latestSnapshot(
    key: string,
    feat: Features,
    scores: Scores,
    temp: NullableArray,
    fear: NullableArray,
    fearSource: string,
    fearProxy: boolean,
    sentiment: BreadthInfo | null
  ): MarketSnapshot {
    let last: number = -1;
    let prev: number = -1;
    for (let i: number = 0; i < temp.length; i++) {
      if (temp[i] !== null) {
        prev = last;
        last = i;
      }
    }
    const close: number | null = last >= 0 ? feat.close[last] : null;
    const prevClose: number | null = prev >= 0 ? feat.close[prev] : null;
    const change: number | null = close !== null && prevClose !== null && prevClose !== 0
      ? (close / prevClose - 1) * 100 : null;
    const components: Components = {
      trend: Indicators.round1(scores.trend[last]),
      momentum: Indicators.round1(scores.momentum[last]),
      lowvol: Indicators.round1(scores.lowvol[last]),
      breadth: Indicators.round1(scores.breadth[last])
    };
    const tempValue: number = Indicators.round1(temp[last]);
    const fearValue: number | null = fear[last] === null ? null : Indicators.round1(fear[last]);
    return {
      label: MARKET_LABELS[key],
      benchmark: MARKET_BENCHMARKS[key],
      temp: tempValue,
      fear: fearValue,
      temp_band: Indicators.band(tempValue, TEMP_BANDS),
      fear_band: Indicators.band(fearValue, FEAR_BANDS),
      date: feat.dates[last],
      close: close === null ? null : Math.round(close * 100) / 100,
      change: change === null ? null : Math.round(change * 100) / 100,
      components: components,
      fear_source: fearSource,
      fear_proxy: fearProxy,
      breadth: key === 'a_share' ? sentiment : null
    };
  }

  private static recentHistory(
    dates: string[], temp: NullableArray, fear: NullableArray
  ): HistoryPoint[] {
    const rows: HistoryPoint[] = [];
    for (let i: number = 0; i < dates.length; i++) {
      if (temp[i] === null) {
        continue;
      }
      rows.push({
        d: dates[i],
        t: Indicators.round1(temp[i]),
        f: fear[i] === null ? null : Indicators.round1(fear[i])
      });
    }
    return rows.slice(Math.max(0, rows.length - CHART_DAYS));
  }

  private static equityFeatures(points: ClosePoint[]): Features {
    const dates: string[] = points.map((p: ClosePoint) => p.date);
    const close: NullableArray = points.map((p: ClosePoint) => p.close);
    const ret: NullableArray = Indicators.pctChange(close);
    const ma: NullableArray = Indicators.rollingMean(close, MA_DAYS);
    const shifted: NullableArray = Indicators.shift(close, ROLL_DAYS);
    const vol: NullableArray = Indicators.rollingStd(ret, ROLL_DAYS);
    const upRatio: NullableArray = Indicators.rollingUpRatio(ret, ROLL_DAYS);
    const trendRaw: NullableArray = [];
    const momentumRaw: NullableArray = [];
    const volRaw: NullableArray = [];
    const breadthRaw: NullableArray = [];
    for (let i: number = 0; i < close.length; i++) {
      trendRaw.push(close[i] !== null && ma[i] !== null && ma[i] !== 0
        ? (close[i] as number) / (ma[i] as number) - 1 : null);
      momentumRaw.push(close[i] !== null && shifted[i] !== null && shifted[i] !== 0
        ? (close[i] as number) / (shifted[i] as number) - 1 : null);
      volRaw.push(vol[i] === null ? null : (vol[i] as number) * ANNUAL * 100);
      breadthRaw.push(upRatio[i]);
    }
    return {
      dates: dates, close: close, trendRaw: trendRaw, momentumRaw: momentumRaw,
      volRaw: volRaw, breadthRaw: breadthRaw, fearRaw: volRaw
    };
  }

  private static bondFeatures(points: BondPoint[]): Features {
    const dates: string[] = points.map((p: BondPoint) => p.date);
    const close: NullableArray = points.map((p: BondPoint) => p.yield10);
    const ma: NullableArray = Indicators.rollingMean(close, MA_DAYS);
    const shifted: NullableArray = Indicators.shift(close, ROLL_DAYS);
    const diff: NullableArray = Indicators.diff(close);
    const vol: NullableArray = Indicators.rollingStd(diff, ROLL_DAYS);
    const trendRaw: NullableArray = [];
    const momentumRaw: NullableArray = [];
    const volRaw: NullableArray = [];
    const breadthRaw: NullableArray = [];
    const fearRaw: NullableArray = [];
    for (let i: number = 0; i < close.length; i++) {
      trendRaw.push(close[i] !== null && ma[i] !== null
        ? (ma[i] as number) - (close[i] as number) : null);
      momentumRaw.push(close[i] !== null && shifted[i] !== null
        ? -((close[i] as number) - (shifted[i] as number)) : null);
      volRaw.push(vol[i] === null ? null : (vol[i] as number) * ANNUAL);
      breadthRaw.push(close[i] === null ? null : -(close[i] as number));
      fearRaw.push(close[i] !== null && shifted[i] !== null
        ? Math.abs((close[i] as number) - (shifted[i] as number)) : null);
    }
    return {
      dates: dates, close: close, trendRaw: trendRaw, momentumRaw: momentumRaw,
      volRaw: volRaw, breadthRaw: breadthRaw, fearRaw: fearRaw
    };
  }

  private static tempScores(feat: Features, bond: boolean): Scores {
    return {
      trend: Indicators.scoreHistory(feat.trendRaw, false, QUANTILE_DAYS),
      momentum: Indicators.scoreHistory(feat.momentumRaw, false, QUANTILE_DAYS),
      lowvol: Indicators.scoreHistory(feat.volRaw, true, QUANTILE_DAYS),
      breadth: Indicators.scoreHistory(
        feat.breadthRaw, false, bond ? BOND_BREADTH_WINDOW : QUANTILE_DAYS
      )
    };
  }

  /** (w <= v).mean() * 100，反向指标取 100 - p；只用 i 之前 window 个有效样本。 */
  static scoreHistory(values: NullableArray, invert: boolean, window: number): NullableArray {
    const out: NullableArray = [];
    for (let i: number = 0; i < values.length; i++) {
      const v: number | null = values[i];
      if (v === null) {
        out.push(null);
        continue;
      }
      const start: number = Math.max(0, i - window + 1);
      let total: number = 0;
      let le: number = 0;
      for (let j: number = start; j <= i; j++) {
        const w: number | null = values[j];
        if (w === null) {
          continue;
        }
        total++;
        if (w <= (v as number)) {
          le++;
        }
      }
      if (total < MIN_HISTORY) {
        out.push(null);
        continue;
      }
      const p: number = le / total * 100;
      out.push(invert ? 100 - p : p);
    }
    return out;
  }

  private static scoreMap(dates: string[], scores: NullableArray): Map<string, number> {
    const map: Map<string, number> = new Map<string, number>();
    for (let i: number = 0; i < dates.length; i++) {
      if (scores[i] !== null) {
        map.set(dates[i], scores[i] as number);
      }
    }
    return map;
  }

  private static mergeFear(
    dates: string[], source: Map<string, number>, fallback: NullableArray, limit: number
  ): FearMerge {
    const values: NullableArray = [];
    let last: number | null = null;
    let gap: number = 0;
    let lastDate: string = '';
    for (let i: number = 0; i < dates.length; i++) {
      const v: number | undefined = source.get(dates[i]);
      if (v !== undefined) {
        last = v;
        gap = 0;
        lastDate = dates[i];
        values.push(v);
      } else if (last !== null && gap < limit) {
        gap++;
        values.push(last);
      } else {
        values.push(fallback[i]);
      }
    }
    return { values: values, lastDate: lastDate };
  }

  private static weightedTemp(
    trend: number | null, momentum: number | null, lowvol: number | null, breadth: number | null
  ): number | null {
    let sum: number = 0;
    let weight: number = 0;
    if (trend !== null) { sum += TEMP_WEIGHT_TREND * trend; weight += TEMP_WEIGHT_TREND; }
    if (momentum !== null) { sum += TEMP_WEIGHT_MOMENTUM * momentum; weight += TEMP_WEIGHT_MOMENTUM; }
    if (lowvol !== null) { sum += TEMP_WEIGHT_LOWVOL * lowvol; weight += TEMP_WEIGHT_LOWVOL; }
    if (breadth !== null) { sum += TEMP_WEIGHT_BREADTH * breadth; weight += TEMP_WEIGHT_BREADTH; }
    return weight > 0 ? sum / weight : null;
  }

  private static band(value: number | null, bands: Array<[number, string]>): string {
    if (value === null) {
      return '数据不足';
    }
    for (const item of bands) {
      if (value < item[0]) {
        return item[1];
      }
    }
    return bands[bands.length - 1][1];
  }

  private static round1(value: number | null): number {
    if (value === null) {
      return 0;
    }
    return Math.round(value * 10) / 10;
  }

  private static rollingMean(values: NullableArray, window: number): NullableArray {
    const out: NullableArray = [];
    let sum: number = 0;
    let count: number = 0;
    for (let i: number = 0; i < values.length; i++) {
      const v: number | null = values[i];
      if (v !== null) { sum += v; count++; }
      if (i >= window && values[i - window] !== null) {
        sum -= values[i - window] as number;
        count--;
      }
      out.push(i >= window - 1 && count === window ? sum / count : null);
    }
    return out;
  }

  private static rollingStd(values: NullableArray, window: number): NullableArray {
    const out: NullableArray = [];
    let sum: number = 0;
    let sumSq: number = 0;
    let count: number = 0;
    for (let i: number = 0; i < values.length; i++) {
      const v: number | null = values[i];
      if (v !== null) { sum += v; sumSq += v * v; count++; }
      if (i >= window && values[i - window] !== null) {
        const old: number = values[i - window] as number;
        sum -= old;
        sumSq -= old * old;
        count--;
      }
      if (i >= window - 1 && count === window) {
        const variance: number = (sumSq - sum * sum / window) / (window - 1);
        out.push(Math.sqrt(Math.max(0, variance)));
      } else {
        out.push(null);
      }
    }
    return out;
  }

  private static pctChange(values: NullableArray): NullableArray {
    const out: NullableArray = [];
    for (let i: number = 0; i < values.length; i++) {
      if (i === 0 || values[i] === null || values[i - 1] === null || values[i - 1] === 0) {
        out.push(null);
      } else {
        out.push((values[i] as number) / (values[i - 1] as number) - 1);
      }
    }
    return out;
  }

  private static shift(values: NullableArray, n: number): NullableArray {
    const out: NullableArray = [];
    for (let i: number = 0; i < values.length; i++) {
      out.push(i >= n ? values[i - n] : null);
    }
    return out;
  }

  private static diff(values: NullableArray): NullableArray {
    const out: NullableArray = [];
    for (let i: number = 0; i < values.length; i++) {
      if (i === 0 || values[i] === null || values[i - 1] === null) {
        out.push(null);
      } else {
        out.push((values[i] as number) - (values[i - 1] as number));
      }
    }
    return out;
  }

  private static rollingUpRatio(returns: NullableArray, window: number): NullableArray {
    const out: NullableArray = [];
    let count: number = 0;
    for (let i: number = 0; i < returns.length; i++) {
      if (returns[i] !== null && (returns[i] as number) > 0) {
        count++;
      }
      if (i >= window && returns[i - window] !== null && (returns[i - window] as number) > 0) {
        count--;
      }
      out.push(i >= window - 1 ? count / window * 100 : null);
    }
    return out;
  }
}
