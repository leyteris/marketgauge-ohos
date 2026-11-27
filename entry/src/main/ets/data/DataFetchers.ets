/**
 * 开源行情抓取：每个市场配置多数据源，主源失败自动依次降级；
 * 不依赖 akshare / pandas / yfinance，也不依赖任何自建 Web 服务。
 */
import { BreadthInfo } from '../model/MarketModels';
import {
  URL_BOND, URL_EASTMONEY_KLINE, URL_QVIX, URL_QVIX_HTTPS, URL_SENTIMENT,
  URL_SENTIMENT_ALT, URL_TENCENT_HK, URL_TENCENT_KLINE, URL_TENCENT_KLINE_WEB,
  URL_TENCENT_US, URL_VIX, URL_VIX_ALT, URL_VXN, URL_VXN_ALT
} from './Config';
import { HttpUtil } from './HttpUtil';
import { BondPoint, ClosePoint } from './RawModels';

type CloseFetcher = () => Promise<ClosePoint[]>;
type BondFetcher = () => Promise<BondPoint[]>;

interface TencentRoot {
  data: Record<string, TencentNode>;
}
interface TencentNode {
  day?: string[][];
  qfqday?: string[][];
  hfqday?: string[][];
}
interface EastmoneyData {
  klines?: string[];
}
interface EastmoneyRoot {
  data?: EastmoneyData;
}

export class DataFetchers {
  /** 依次尝试多个同类数据源，返回第一个样本量足够的。 */
  private static async firstClose(fetchers: CloseFetcher[], min: number): Promise<ClosePoint[]> {
    let lastError: string = '所有数据源不可用';
    for (const fetcher of fetchers) {
      try {
        const points: ClosePoint[] = await fetcher();
        if (points.length >= min) {
          return points;
        }
        lastError = '样本不足：' + points.length;
      } catch (error) {
        lastError = (error as Error).message;
      }
    }
    throw new Error(lastError);
  }

  private static async firstBond(fetchers: BondFetcher[], min: number): Promise<BondPoint[]> {
    let lastError: string = '所有数据源不可用';
    for (const fetcher of fetchers) {
      try {
        const points: BondPoint[] = await fetcher();
        if (points.length >= min) {
          return points;
        }
        lastError = '样本不足：' + points.length;
      } catch (error) {
        lastError = (error as Error).message;
      }
    }
    throw new Error(lastError);
  }

  // ---------------- 沪深 300 ----------------

  static async fetchAIndex(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchTencentKline(URL_TENCENT_KLINE),
      () => DataFetchers.fetchTencentKline(URL_TENCENT_KLINE_WEB),
      () => DataFetchers.fetchEastmoneyClose('1.000300')
    ], 500);
  }

  /** 腾讯日 K：每页 640 条，向前翻两页覆盖 3 年分位窗口。 */
  private static async fetchTencentKline(host: string): Promise<ClosePoint[]> {
    const points: ClosePoint[] = [];
    let end: string = '';
    for (let page: number = 0; page < 2; page++) {
      const url: string = host +
        '?_var=kline_day&param=sh000300,day,,' + end + ',640,&r=0.75';
      const text: string = await HttpUtil.get(url);
      const at: number = text.indexOf('={');
      if (at < 0) {
        throw new Error('腾讯日 K 返回格式异常');
      }
      const root = JSON.parse(text.substring(at + 1)) as TencentRoot;
      const node: TencentNode | undefined = root.data ? root.data['sh000300'] : undefined;
      const rows: string[][] | undefined = node ? (node.day || node.qfqday || node.hfqday) : undefined;
      if (!rows || rows.length === 0) {
        break;
      }
      for (const row of rows) {
        if (row.length < 3) {
          continue;
        }
        const date: string = DataFetchers.normalizeDate(row[0]);
        const close: number = Number(row[2]);
        if (date.length > 0 && close > 0) {
          points.push({ date: date, close: close });
        }
      }
      end = row0(rows);
    }
    return DataFetchers.mergeClose(points);
  }

  // ---------------- 恒指 / 标普 ----------------

  static async fetchHkIndex(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchOverseasTencent(URL_TENCENT_HK, 'hkHSI'),
      () => DataFetchers.fetchOverseasTencent('https://proxy.finance.qq.com/ifzqgtimg/appstock/app/hkfqkline/get', 'hkHSI'),
      () => DataFetchers.fetchEastmoneyClose('100.HSI')
    ], 500);
  }

  static async fetchUsIndex(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchOverseasTencent(URL_TENCENT_US, 'usINX'),
      () => DataFetchers.fetchOverseasTencent('https://proxy.finance.qq.com/ifzqgtimg/appstock/app/usfqkline/get', 'usINX'),
      () => DataFetchers.fetchEastmoneyClose('100.SPX')
    ], 500);
  }

  /** 纳斯达克综合指数：腾讯 usIXIC，双域名互备。 */
  static async fetchNasdaqIndex(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchOverseasTencent(URL_TENCENT_US, 'usIXIC'),
      () => DataFetchers.fetchOverseasTencent(
        'https://proxy.finance.qq.com/ifzqgtimg/appstock/app/usfqkline/get', 'usIXIC'
      )
    ], 500);
  }

  private static async fetchOverseasTencent(host: string, code: string): Promise<ClosePoint[]> {
    const text: string = await HttpUtil.get(host + '?param=' + code + ',day,,,1300,qfq');
    const at: number = text.indexOf('{');
    if (at < 0) {
      throw new Error('腾讯海外指数返回格式异常');
    }
    const root = JSON.parse(text.substring(at)) as TencentRoot;
    const node: TencentNode | undefined = root.data ? root.data[code] : undefined;
    const rows: string[][] | undefined = node ? (node.day || node.qfqday || node.hfqday) : undefined;
    if (!rows || rows.length === 0) {
      throw new Error('腾讯海外指数缺少数据');
    }
    const points: ClosePoint[] = [];
    for (const row of rows) {
      if (row.length < 3) {
        continue;
      }
      const date: string = DataFetchers.normalizeDate(row[0]);
      const close: number = Number(row[2]);
      if (date.length > 0 && close > 0) {
        points.push({ date: date, close: close });
      }
    }
    return DataFetchers.mergeClose(points);
  }

  /** 东方财富日 K：各市场统一兜底（f51=日期, f53=收盘/收益率）。 */
  private static async fetchEastmoneyClose(secid: string): Promise<ClosePoint[]> {
    const url: string = URL_EASTMONEY_KLINE +
      '?secid=' + secid +
      '&klt=101&fqt=0&lmt=1300&end=20500000' +
      '&fields1=f1,f2,f3,f4,f5,f6,f7,f8&fields2=f51,f53' +
      '&ut=f057cbcbce2a86e2866ab8877db1d059';
    const text: string = await HttpUtil.get(url);
    const root = JSON.parse(text) as EastmoneyRoot;
    if (!root.data || !root.data.klines || root.data.klines.length === 0) {
      throw new Error('东方财富未返回数据');
    }
    const points: ClosePoint[] = [];
    for (const line of root.data.klines) {
      const parts: string[] = line.split(',');
      if (parts.length < 2) {
        continue;
      }
      const date: string = DataFetchers.normalizeDate(parts[0]);
      const close: number = Number(parts[1]);
      if (date.length > 0 && close > 0) {
        points.push({ date: date, close: close });
      }
    }
    return DataFetchers.mergeClose(points);
  }

  // ---------------- VIX ----------------

  static async fetchVix(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchVixCsv(URL_VIX),
      () => DataFetchers.fetchVixCsv(URL_VIX_ALT),
      () => DataFetchers.fetchEastmoneyClose('100.VIX')
    ], 1000);
  }

  private static async fetchVixCsv(url: string): Promise<ClosePoint[]> {
    const text: string = await HttpUtil.get(url);
    const lines: string[] = text.split(/\r?\n/);
    const points: ClosePoint[] = [];
    for (let i: number = 1; i < lines.length; i++) {
      const fields: string[] = lines[i].split(',');
      if (fields.length < 5) {
        continue;
      }
      const date: string = DataFetchers.normalizeDate(fields[0]);
      const close: number = Number(fields[4]);
      if (date.length > 0 && close > 0) {
        points.push({ date: date, close: close });
      }
    }
    return DataFetchers.mergeClose(points);
  }

  /** CBOE 官方 VXN（纳斯达克 100 波动率指数），作为纳指的恐慌口径。 */
  static async fetchVxn(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchVixCsv(URL_VXN),
      () => DataFetchers.fetchVixCsv(URL_VXN_ALT)
    ], 1000);
  }

  // ---------------- QVIX ----------------

  static async fetchQvix(): Promise<ClosePoint[]> {
    return DataFetchers.firstClose([
      () => DataFetchers.fetchQvixCsv(URL_QVIX),
      () => DataFetchers.fetchQvixCsv(URL_QVIX_HTTPS)
    ], 500);
  }

  /** k.csv 含多个品种，300ETF 收盘在第 13 列（与 akshare 一致）。 */
  private static async fetchQvixCsv(url: string): Promise<ClosePoint[]> {
    const text: string = await HttpUtil.get(url);
    const lines: string[] = text.split(/\r?\n/);
    const points: ClosePoint[] = [];
    for (let i: number = 1; i < lines.length; i++) {
      const fields: string[] = lines[i].split(',');
      if (fields.length < 13) {
        continue;
      }
      const date: string = DataFetchers.normalizeDate(fields[0]);
      const close: number = Number(fields[12]);
      if (date.length > 0 && close > 0) {
        points.push({ date: date, close: close });
      }
    }
    return DataFetchers.mergeClose(points);
  }

  // ---------------- 中债收益率 ----------------

  static async fetchBond(): Promise<BondPoint[]> {
    return DataFetchers.firstBond([
      () => DataFetchers.fetchBondChinabond(),
      async () => {
        const close: ClosePoint[] = await DataFetchers.fetchEastmoneyClose('171.CN10Y');
        const result: BondPoint[] = [];
        for (const p of close) {
          result.push({ date: p.date, yield10: p.close });
        }
        return result;
      }
    ], 200);
  }

  /** 中债：单次查询上限约 1 年，分 3 段抓取后合并（与 fetch.py 一致）。 */
  private static async fetchBondChinabond(): Promise<BondPoint[]> {
    const points: BondPoint[] = [];
    const today: Date = new Date();
    for (let i: number = 0; i < 3; i++) {
      const end: Date = new Date(today.getTime());
      end.setDate(end.getDate() - 365 * i);
      const start: Date = new Date(end.getTime());
      start.setDate(start.getDate() - 360);
      const url: string = URL_BOND +
        '?startDate=' + DataFetchers.ymd(start) +
        '&endDate=' + DataFetchers.ymd(end) +
        '&gjqx=0&qxId=ycqx&locale=cn_ZH';
      const html: string = await HttpUtil.get(url);
      const tableRe: RegExp = /<table[\s\S]*?<\/table>/gi;
      const tables: string[] = [];
      let tableMatch: RegExpExecArray | null = null;
      while ((tableMatch = tableRe.exec(html)) !== null) {
        tables.push(tableMatch[0]);
      }
      if (tables.length < 2) {
        throw new Error('中债页面结构变化');
      }
      const rows: string[][] = DataFetchers.tableCells(tables[1]);
      for (const row of rows) {
        if (row.length < 9 || row[0].replace(/\s+/g, '') !== '中债国债收益率曲线') {
          continue;
        }
        const date: string = DataFetchers.normalizeDate(row[1]);
        const yield10: number = Number(row[8]);
        if (date.length > 0 && yield10 > 0) {
          points.push({ date: date, yield10: yield10 });
        }
      }
    }
    return DataFetchers.mergeBond(points);
  }

  // ---------------- A 股广度 ----------------

  static async fetchSentiment(): Promise<BreadthInfo | null> {
    let lastError: string = '';
    for (const url of [URL_SENTIMENT, URL_SENTIMENT_ALT]) {
      try {
        const html: string = await HttpUtil.get(url);
        return DataFetchers.parseSentiment(html);
      } catch (error) {
        lastError = (error as Error).message;
      }
    }
    throw new Error(lastError.length > 0 ? lastError : '乐咕数据源不可用');
  }

  private static parseSentiment(html: string): BreadthInfo {
    const tableMatch: RegExpExecArray | null = /<table[\s\S]*?<\/table>/i.exec(html);
    if (!tableMatch) {
      throw new Error('乐咕页面结构变化');
    }
    const rows: string[][] = DataFetchers.tableCells(tableMatch[0]);
    const items: Map<string, string> = new Map<string, string>();
    for (const row of rows) {
      for (let i: number = 0; i + 1 < row.length; i += 2) {
        items.set(row[i], row[i + 1]);
      }
    }
    const up: number = Number(items.get('上涨'));
    const down: number = Number(items.get('下跌'));
    const flat: number = Number(items.get('平盘'));
    const total: number = up + down + flat;
    const activityMatch: RegExpExecArray | null =
      /metric-activity[\s\S]*?([\d.]+)\s*%/.exec(html);
    const dateMatch: RegExpExecArray | null =
      /market-activity-meta[\s\S]*?(\d{4}-\d{2}-\d{2})/.exec(html);
    const result: BreadthInfo = {
      date: dateMatch ? dateMatch[1] : '',
      up: up, down: down, flat: flat,
      limit_up: Number(items.get('真实涨停')) || Number(items.get('涨停')),
      limit_down: Number(items.get('真实跌停')) || Number(items.get('跌停')),
      up_ratio: total > 0 ? Math.round(up / total * 1000) / 10 : 0,
      activity: activityMatch ? activityMatch[1] + '%' : '',
      source: '乐咕乐股 / akshare',
      source_url: 'https://legulegu.com/'
    };
    return result;
  }

  // ---------------- 工具 ----------------

  /** 合并新旧序列：同日以新数据为准，按日期升序。 */
  static mergeClose(points: ClosePoint[]): ClosePoint[] {
    const map: Map<string, number> = new Map<string, number>();
    for (const p of points) {
      if (p.close > 0) {
        map.set(p.date, p.close);
      }
    }
    const dates: string[] = [];
    map.forEach((value: number, key: string) => {
      dates.push(key);
    });
    dates.sort();
    const result: ClosePoint[] = [];
    for (const date of dates) {
      result.push({ date: date, close: map.get(date) as number });
    }
    return result;
  }

  static mergeBond(points: BondPoint[]): BondPoint[] {
    const map: Map<string, number> = new Map<string, number>();
    for (const p of points) {
      if (p.yield10 > 0) {
        map.set(p.date, p.yield10);
      }
    }
    const dates: string[] = [];
    map.forEach((value: number, key: string) => {
      dates.push(key);
    });
    dates.sort();
    const result: BondPoint[] = [];
    for (const date of dates) {
      result.push({ date: date, yield10: map.get(date) as number });
    }
    return result;
  }

  private static tableCells(tableHtml: string): string[][] {
    const rows: string[][] = [];
    const rowRe: RegExp = /<tr[^>]*>[\s\S]*?<\/tr>/gi;
    const cellRe: RegExp = /<t[dh][^>]*>([\s\S]*?)<\/t[dh]>/gi;
    let rowMatch: RegExpExecArray | null = null;
    while ((rowMatch = rowRe.exec(tableHtml)) !== null) {
      const cells: string[] = [];
      let cellMatch: RegExpExecArray | null = null;
      cellRe.lastIndex = 0;
      while ((cellMatch = cellRe.exec(rowMatch[0])) !== null) {
        cells.push(DataFetchers.clean(cellMatch[1]));
      }
      rows.push(cells);
    }
    return rows;
  }

  private static clean(text: string): string {
    return text.replace(/<[^>]*>/g, '')
      .replace(/&nbsp;?/g, ' ')
      .replace(/&amp;/g, '&')
      .replace(/\s+/g, ' ')
      .trim();
  }

  private static normalizeDate(raw: string): string {
    const s: string = raw.trim();
    let parts: string[] = [];
    if (/^\d{4}\/\d{1,2}\/\d{1,2}$/.test(s)) {
      parts = s.split('/');
    } else if (/^\d{2}\/\d{2}\/\d{4}$/.test(s)) {
      parts = s.split('/');
      return parts[2] + '-' + pad(parts[0]) + '-' + pad(parts[1]);
    } else if (/^\d{4}-\d{1,2}-\d{1,2}$/.test(s)) {
      parts = s.split('-');
    } else {
      return '';
    }
    return parts[0] + '-' + pad(parts[1]) + '-' + pad(parts[2]);
  }

  private static ymd(date: Date): string {
    return date.getFullYear() + '-' + pad(String(date.getMonth() + 1)) +
      '-' + pad(String(date.getDate()));
  }
}

function pad(value: string): string {
  const v: number = Number(value);
  if (isNaN(v)) {
    return value;
  }
  return v < 10 ? '0' + v : String(v);
}

function row0(rows: string[][]): string {
  return rows.length > 0 && rows[0].length > 0 ? rows[0][0] : '';
}
