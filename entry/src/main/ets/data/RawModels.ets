/** 原始行情缓存结构（落盘在应用 filesDir，不依赖任何 Web 服务）。 */
import { BreadthInfo, MarketData } from '../model/MarketModels';

export interface ClosePoint {
  date: string;
  close: number;
}

export interface BondPoint {
  date: string;
  yield10: number;
}

export interface SourceState {
  key: string;
  ok: boolean;
  note: string;
}

export interface RawCache {
  version: string;
  aIndex: ClosePoint[];
  hkIndex: ClosePoint[];
  usIndex: ClosePoint[];
  nasdaq: ClosePoint[];
  bond: BondPoint[];
  vix: ClosePoint[];
  vxn: ClosePoint[];
  qvix: ClosePoint[];
  sentiment: BreadthInfo | null;
  sources: SourceState[];
  fetchedAt: string;
  lastSuccessDate: string;
}

export interface DailyResult {
  data: MarketData;
  status: RawCache;
}
