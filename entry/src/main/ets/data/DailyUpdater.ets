/**
 * 日更调度：每天首次打开时直接联网抓取并本地重算；
 * 任一数据源失败时沿用上次缓存，全部失败时回落内置快照，保证离线可用。
 */
import { Context } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { BreadthInfo, HistoryPoint, MarketData } from '../model/MarketModels';
import { MarketRepository } from '../common/MarketRepository';
import { localNow } from '../common/AppConstants';
import { CACHE_VERSION, SOURCE_LABELS } from './Config';
import { DataFetchers } from './DataFetchers';
import { Indicators } from './Indicators';
import { BondPoint, ClosePoint, DailyResult, RawCache, SourceState } from './RawModels';

const CACHE_FILE: string = 'market_cache.json';
const LATEST_FILE: string = 'market_latest.json';
const SEED_FILE: string = 'market_seed.json';
const STATE_PREF: string = 'market_thermometer_state';
const STATE_DATE_KEY: string = 'last_success_date';

interface Outcome {
  key: string;
  ok: boolean;
  note: string;
  close: ClosePoint[];
  bond: BondPoint[];
  sentiment: BreadthInfo | null;
}

export class DailyUpdater {
  /** 同步读取本地已有结果：有缓存时页面无需进入阻塞加载态。 */
  static peek(context: Context): DailyResult | null {
    const latest: MarketData | null = DailyUpdater.readLatest(context);
    if (latest !== null) {
      const cache: RawCache | null = DailyUpdater.readCache(context);
      // 只要算好的结果在，就先展示，绝不让用户看全屏加载框。
      return { data: latest, status: cache !== null ? cache : DailyUpdater.emptyCache() };
    }
    return null;
  }

  /** 已有数据且今天已成功更新过时返回 false，避免同一天重复拉取。 */
  static needsUpdate(context: Context): boolean {
    const today: string = DailyUpdater.today();
    const latest: MarketData | null = DailyUpdater.readLatest(context);
    // 本地没有算好的结果（只有随包快照）时，即使是新安装也必须拉取一次。
    if (latest === null) {
      return true;
    }
    // 本地缓存的数据就是今天生成的：同一天不再重复拉取。
    if (latest.generated_at.length >= 10 &&
        latest.generated_at.substring(0, 10) === today) {
      return false;
    }
    // 轻量标记兜底：即使大缓存文件读取异常，也不要在同一天重复拉取。
    try {
      const store = preferences.getPreferencesSync(context, { name: STATE_PREF });
      const markedDate: string = store.getSync(STATE_DATE_KEY, '') as string;
      if (markedDate === today && latest !== null) {
        return false;
      }
    } catch (error) {
      // 标记不可用时回退到缓存文件判断
    }
    const cache: RawCache | null = DailyUpdater.readCache(context);
    if (cache === null || cache.lastSuccessDate !== today ||
        cache.version !== CACHE_VERSION) {
      return true;
    }
    return latest === null;
  }

  private static markSuccess(context: Context, date: string): void {
    try {
      const store = preferences.getPreferencesSync(context, { name: STATE_PREF });
      store.putSync(STATE_DATE_KEY, date);
      store.flushSync();
    } catch (error) {
      // 标记写入失败不影响缓存文件
    }
  }

  static async ensureToday(context: Context): Promise<DailyResult> {
    const cache: RawCache | null = DailyUpdater.readCache(context);
    const latest: MarketData | null = DailyUpdater.readLatest(context);
    if (cache !== null && cache.lastSuccessDate === DailyUpdater.today() &&
        cache.version === CACHE_VERSION && latest !== null) {
      return { data: latest, status: cache };
    }
    try {
      return await DailyUpdater.update(context);
    } catch (error) {
      if (latest !== null) {
        return { data: latest, status: cache !== null ? cache : DailyUpdater.emptyCache() };
      }
      // 缓存明细还在但结果文件丢了：用缓存重算并补写结果文件。
      if (cache !== null && cache.aIndex.length > 0) {
        try {
          const rebuilt: MarketData = Indicators.build(cache);
          try {
            DailyUpdater.writeJson(context, LATEST_FILE, rebuilt);
          } catch (error2) {
            // 补写失败仍返回内存结果
          }
          return { data: rebuilt, status: cache };
        } catch (error3) {
          // 重算失败继续走随包快照
        }
      }
      // 注意：随包快照不写入本地缓存文件，否则会被误判为“今天已更新”，导致不再重试拉取。
      return {
        data: MarketRepository.loadBundled(context),
        status: cache !== null ? cache : DailyUpdater.emptyCache()
      };
    }
  }

  /** 手动或每日首次更新：并发抓取所有源，合并缓存后重算。 */
  static async update(context: Context): Promise<DailyResult> {
    // 优先本地缓存；首次安装则使用随包原始行情作为种子，
    // 这样即使部分数据源在设备上连不通，也能完成计算并落盘缓存。
    const old: RawCache = DailyUpdater.readCache(context) || DailyUpdater.loadSeed(context);

    const outcomes: Outcome[] = await Promise.all([
      DailyUpdater.closeOutcome('a_index', DataFetchers.fetchAIndex()),
      DailyUpdater.closeOutcome('hk_index', DataFetchers.fetchHkIndex()),
      DailyUpdater.closeOutcome('us_index', DataFetchers.fetchUsIndex()),
      DailyUpdater.closeOutcome('nasdaq', DataFetchers.fetchNasdaqIndex()),
      DailyUpdater.bondOutcome(DataFetchers.fetchBond()),
      DailyUpdater.closeOutcome('vix', DataFetchers.fetchVix()),
      DailyUpdater.closeOutcome('vxn', DataFetchers.fetchVxn()),
      DailyUpdater.closeOutcome('qvix', DataFetchers.fetchQvix()),
      DailyUpdater.sentimentOutcome(DataFetchers.fetchSentiment())
    ]);

    const fresh: RawCache = DailyUpdater.emptyCache();
    fresh.aIndex = DailyUpdater.pickClose(outcomes, 'a_index', old.aIndex);
    fresh.hkIndex = DailyUpdater.pickClose(outcomes, 'hk_index', old.hkIndex);
    fresh.usIndex = DailyUpdater.pickClose(outcomes, 'us_index', old.usIndex);
    fresh.nasdaq = DailyUpdater.pickClose(outcomes, 'nasdaq', old.nasdaq);
    fresh.bond = DailyUpdater.pickBond(outcomes, old.bond);
    fresh.vix = DailyUpdater.pickClose(outcomes, 'vix', old.vix);
    fresh.vxn = DailyUpdater.pickClose(outcomes, 'vxn', old.vxn);
    fresh.qvix = DailyUpdater.pickClose(outcomes, 'qvix', old.qvix);
    fresh.sentiment = DailyUpdater.pickSentiment(outcomes, old.sentiment);
    fresh.sources = outcomes.map((o: Outcome): SourceState => ({
      key: o.key, ok: o.ok, note: o.note
    }));
    fresh.fetchedAt = localNow().replace('T', ' ');
    fresh.lastSuccessDate = DailyUpdater.today();

    if (fresh.aIndex.length === 0 || fresh.hkIndex.length === 0 ||
        fresh.usIndex.length === 0 || fresh.nasdaq.length === 0 ||
        fresh.bond.length === 0) {
      throw new Error('核心行情数据不可用');
    }

    const data: MarketData = Indicators.build(fresh);
    try {
      DailyUpdater.writeJson(context, CACHE_FILE, fresh);
    } catch (error) {
      // 原始缓存写失败不影响结果缓存
    }
    try {
      DailyUpdater.writeJson(context, LATEST_FILE, data);
    } catch (error) {
      // 极端情况下写完整结果失败，退而写精简版，保证下次冷启动有缓存
      try {
        DailyUpdater.writeJson(context, LATEST_FILE, DailyUpdater.slim(data));
      } catch (error2) {
        // 仍失败则本次只在内存展示
      }
    }
    DailyUpdater.markSuccess(context, fresh.lastSuccessDate);
    return { data: data, status: fresh };
  }

  /** 供设置页显示：本地是否已有计算结果缓存。 */
  static hasLocalCache(context: Context): boolean {
    return DailyUpdater.readLatest(context) !== null;
  }

  static sourceLabel(key: string): string {
    const label: string | undefined = SOURCE_LABELS[key];
    return label === undefined ? key : label;
  }

  private static async closeOutcome(
    key: string, promise: Promise<ClosePoint[]>
  ): Promise<Outcome> {
    try {
      const points: ClosePoint[] = await promise;
      return {
        key: key, ok: true, note: points.length > 0 ? '至 ' + points[points.length - 1].date : '空数据',
        close: points, bond: [], sentiment: null
      };
    } catch (error) {
      return {
        key: key, ok: false, note: (error as Error).message,
        close: [], bond: [], sentiment: null
      };
    }
  }

  private static async bondOutcome(promise: Promise<BondPoint[]>): Promise<Outcome> {
    try {
      const points: BondPoint[] = await promise;
      return {
        key: 'bond', ok: true,
        note: points.length > 0 ? '至 ' + points[points.length - 1].date : '空数据',
        close: [], bond: points, sentiment: null
      };
    } catch (error) {
      return {
        key: 'bond', ok: false, note: (error as Error).message,
        close: [], bond: [], sentiment: null
      };
    }
  }

  private static async sentimentOutcome(
    promise: Promise<BreadthInfo | null>
  ): Promise<Outcome> {
    try {
      const info: BreadthInfo | null = await promise;
      return {
        key: 'sentiment', ok: true,
        note: info ? '上涨 ' + info.up + ' / 下跌 ' + info.down : '无数据',
        close: [], bond: [], sentiment: info
      };
    } catch (error) {
      return {
        key: 'sentiment', ok: false, note: (error as Error).message,
        close: [], bond: [], sentiment: null
      };
    }
  }

  private static pickClose(outcomes: Outcome[], key: string, old: ClosePoint[]): ClosePoint[] {
    let fresh: ClosePoint[] = [];
    for (const o of outcomes) {
      if (o.key === key && o.ok) {
        fresh = o.close;
      }
    }
    return DataFetchers.mergeClose(old.concat(fresh));
  }

  private static pickBond(outcomes: Outcome[], old: BondPoint[]): BondPoint[] {
    let fresh: BondPoint[] = [];
    for (const o of outcomes) {
      if (o.key === 'bond' && o.ok) {
        fresh = o.bond;
      }
    }
    return DataFetchers.mergeBond(old.concat(fresh));
  }

  private static pickSentiment(
    outcomes: Outcome[], old: BreadthInfo | null
  ): BreadthInfo | null {
    for (const o of outcomes) {
      if (o.key === 'sentiment' && o.ok && o.sentiment !== null) {
        return o.sentiment;
      }
    }
    return old;
  }

  /** 随包原始行情种子：仅首次安装、本地无缓存时使用。 */
  private static loadSeed(context: Context): RawCache {
    try {
      const raw: Uint8Array = context.resourceManager.getRawFileContentSync(SEED_FILE);
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      const seed = JSON.parse(decoder.decodeToString(raw)) as RawCache;
      if (!seed || !seed.aIndex || !seed.hkIndex || !seed.usIndex || !seed.bond) {
        return DailyUpdater.emptyCache();
      }
      seed.version = CACHE_VERSION;
      seed.nasdaq = seed.nasdaq ? seed.nasdaq : [];
      seed.vxn = seed.vxn ? seed.vxn : [];
      seed.sources = [];
      seed.sentiment = null;
      seed.fetchedAt = '';
      seed.lastSuccessDate = '';
      return seed;
    } catch (error) {
      return DailyUpdater.emptyCache();
    }
  }

  private static readCache(context: Context): RawCache | null {
    try {
      const text: string = fileIo.readTextSync(DailyUpdater.path(context, CACHE_FILE));
      const cache = JSON.parse(text) as RawCache;
      if (!cache || !Array.isArray(cache.aIndex) || !Array.isArray(cache.hkIndex) ||
          !Array.isArray(cache.usIndex) || !Array.isArray(cache.bond) ||
          !Array.isArray(cache.vix) || !Array.isArray(cache.qvix) ||
          !Array.isArray(cache.sources)) {
        return null;
      }
      if (!cache.nasdaq) {
        cache.nasdaq = [];
      }
      if (!cache.vxn) {
        cache.vxn = [];
      }
      return cache;
    } catch (error) {
      return null;
    }
  }

  private static readLatest(context: Context): MarketData | null {
    try {
      const text: string = fileIo.readTextSync(DailyUpdater.path(context, LATEST_FILE));
      return MarketRepository.parse(text);
    } catch (error) {
      return null;
    }
  }

  private static writeJson(context: Context, name: string, value: Object): void {
    const path: string = DailyUpdater.path(context, name);
    const bytes: Uint8Array = new util.TextEncoder().encodeInto(JSON.stringify(value));
    const file = fileIo.openSync(path,
      fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    try {
      // 分块写入：每块拷贝进独立 Uint8Array，避免 buffer.slice 在某些情况下写入异常；
      // writeSync 可能只写部分字节，必须按实际写入量推进。
      let written: number = 0;
      while (written < bytes.byteLength) {
        const size: number = Math.min(4096, bytes.byteLength - written);
        const chunk: Uint8Array = new Uint8Array(size);
        chunk.set(bytes.subarray(written, written + size));
        const count: number = fileIo.writeSync(file.fd, chunk.buffer);
        if (count <= 0) {
          throw new Error('写入缓存失败');
        }
        written += count;
      }
    } finally {
      fileIo.closeSync(file);
    }
    // 回读校验：确保落盘的是完整合法 JSON，否则下一轮会被当成“无缓存”。
    JSON.parse(fileIo.readTextSync(path));
  }

  /** 完整结果写失败时的精简版：保留四个市场与最近 60 日历史。 */
  private static slim(data: MarketData): MarketData {
    const history: Record<string, HistoryPoint[]> = {};
    for (const key of Object.keys(data.history)) {
      const points: HistoryPoint[] = data.history[key];
      history[key] = points.slice(Math.max(0, points.length - 60));
    }
    return {
      generated_at: data.generated_at,
      markets: data.markets,
      history: history
    };
  }

  private static path(context: Context, name: string): string {
    const dir: string = context.filesDir;
    return dir.endsWith('/') ? dir + name : dir + '/' + name;
  }

  private static today(): string {
    const now: Date = new Date();
    const month: number = now.getMonth() + 1;
    const day: number = now.getDate();
    return now.getFullYear() + '-' + (month < 10 ? '0' + month : '' + month) +
      '-' + (day < 10 ? '0' + day : '' + day);
  }

  private static emptyCache(): RawCache {
    return {
      version: CACHE_VERSION,
      aIndex: [], hkIndex: [], usIndex: [], nasdaq: [], bond: [], vix: [], vxn: [], qvix: [],
      sentiment: null, sources: [], fetchedAt: '', lastSuccessDate: ''
    };
  }
}
