/** 与 market-thermometer-web/config.py、calc.py 保持一致的计算参数与数据源。 */

/** 缓存结构/数据源版本：升级后与旧缓存不一致会强制刷新一次。 */
export const CACHE_VERSION: string = '3';

export const QUANTILE_DAYS: number = 756;   // 约 3 年交易日
export const MIN_HISTORY: number = 120;     // 少于该样本数不出分
export const ROLL_DAYS: number = 20;
export const MA_DAYS: number = 60;
export const BOND_BREADTH_WINDOW: number = 252;
export const CHART_DAYS: number = 500;
export const ANNUAL: number = Math.sqrt(252);

export const TEMP_WEIGHT_TREND: number = 0.35;
export const TEMP_WEIGHT_MOMENTUM: number = 0.25;
export const TEMP_WEIGHT_LOWVOL: number = 0.20;
export const TEMP_WEIGHT_BREADTH: number = 0.20;

export const TEMP_BANDS: Array<[number, string]> = [
  [20, '冰点'], [40, '偏冷'], [60, '中性'], [80, '偏热'], [101, '过热']
];
export const FEAR_BANDS: Array<[number, string]> = [
  [20, '平静'], [40, '温和'], [60, '警惕'], [80, '紧张'], [101, '恐慌']
];

export const SOURCE_LABELS: Record<string, string> = {
  'a_index': '沪深 300 日线（腾讯/东财）',
  'hk_index': '恒生指数（腾讯/东财）',
  'us_index': '标普 500（腾讯/东财）',
  'nasdaq': '纳斯达克综合指数（腾讯）',
  'vxn': 'CBOE 官方 VXN',
  'bond': '中债 10 年国债收益率',
  'vix': 'CBOE 官方 VIX',
  'qvix': '300ETF 期权 QVIX',
  'sentiment': 'A 股涨跌家数（乐咕乐股）'
};

export const UA: string = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) ' +
  'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/114.0.0.0 Safari/537.36';

export const URL_TENCENT_KLINE: string =
  'https://proxy.finance.qq.com/ifzqgtimg/appstock/app/newfqkline/get';
export const URL_TENCENT_KLINE_WEB: string =
  'https://web.ifzq.gtimg.cn/appstock/app/newfqkline/get';
export const URL_EASTMONEY_KLINE: string =
  'https://push2his.eastmoney.com/api/qt/stock/kline/get';
export const URL_TENCENT_HK: string = 'https://web.ifzq.gtimg.cn/appstock/app/hkfqkline/get';
export const URL_TENCENT_US: string = 'https://web.ifzq.gtimg.cn/appstock/app/usfqkline/get';
export const URL_VIX: string =
  'https://cdn-api.cboe.com/api/global/us_indices/daily_prices/VIX_History.csv';
export const URL_VIX_ALT: string =
  'https://cdn.cboe.com/api/global/us_indices/daily_prices/VIX_History.csv';
export const URL_VXN: string =
  'https://cdn-api.cboe.com/api/global/us_indices/daily_prices/VXN_History.csv';
export const URL_VXN_ALT: string =
  'https://cdn.cboe.com/api/global/us_indices/daily_prices/VXN_History.csv';
export const URL_QVIX: string = 'http://1.optbbs.com/d/csv/d/k.csv';
export const URL_QVIX_HTTPS: string = 'https://1.optbbs.com/d/csv/d/k.csv';
export const URL_BOND: string = 'https://yield.chinabond.com.cn/cbweb-pbc-web/pbc/historyQuery';
export const URL_SENTIMENT: string = 'https://legulegu.com/stockdata/market-activity';
export const URL_SENTIMENT_ALT: string = 'https://www.legulegu.com/stockdata/market-activity';
