/**
 * 与 market-thermometer-web/data/latest.json 对应的数据模型。
 */

export interface Components {
  trend: number;
  momentum: number;
  lowvol: number;
  breadth: number;
}

export interface BreadthInfo {
  date: string;
  up: number;
  down: number;
  flat: number;
  limit_up: number;
  limit_down: number;
  up_ratio: number;
  activity: string;
  source: string;
  source_url: string;
}

export interface MarketSnapshot {
  label: string;
  benchmark: string;
  temp: number;
  fear: number | null;
  temp_band: string;
  fear_band: string;
  date: string;
  close: number | null;
  change: number | null;
  components: Components;
  fear_source: string;
  fear_proxy: boolean;
  breadth: BreadthInfo | null;
}

export interface HistoryPoint {
  d: string;
  t: number | null;
  f: number | null;
}

export interface MarketData {
  generated_at: string;
  markets: Record<string, MarketSnapshot>;
  history: Record<string, HistoryPoint[]>;
}

export type DataChangedCallback = (data: MarketData) => void;
export type RefreshCallback = (url: string) => Promise<void>;
