/**
 * 全局常量与格式化工具，配色沿用 Web 看板的宣纸水墨风格。
 */

export const MARKET_KEYS: string[] = ['a_share', 'bond_cn', 'hk', 'us', 'nasdaq'];

export const MARKET_LABELS: Record<string, string> = {
  'a_share': '国内 A 股',
  'bond_cn': '国内债券',
  'hk': '港股',
  'us': '美股',
  'nasdaq': '纳斯达克'
};

export const MARKET_BENCHMARKS: Record<string, string> = {
  'a_share': '沪深 300（000300）',
  'bond_cn': '中债 10 年期国债收益率',
  'hk': '恒生指数（HSI）',
  'us': '标普 500（SPX）',
  'nasdaq': '纳斯达克综合指数（IXIC）'
};

export const MARKET_COLORS: string[] = ['#8c3a32', '#5d6b62', '#8a6a3c', '#4a5b78', '#6a5a8c'];

/** 卡片上的市场标识色（比主色略亮，适配深浅底）。 */
export const MARKET_ACCENTS: Record<string, string> = {
  'a_share': '#c0564b',
  'bond_cn': '#7e9a8b',
  'hk': '#c39a5c',
  'us': '#7f93bf',
  'nasdaq': '#9a7bb8'
};

export const SETTINGS_PREF: string = 'market_thermometer_settings';

export const DISCLAIMER: string = '免责声明：以上内容基于公开数据和量化分析，仅供参考，不构成投资建议。市场有风险，投资需谨慎。任何投资决策应结合个人风险承受能力、资金状况和投资目标独立判断，必要时咨询持牌专业机构。过往表现不预示未来收益。';

export class AppColors {
  static readonly PAPER: string = '#f4f1e9';
  static readonly CARD: string = '#fbf9f3';
  static readonly LINE: string = '#ded7c7';
  static readonly INK: string = '#2e2a25';
  static readonly MUTED: string = '#7a7367';
  static readonly RED: string = '#9e3b32';
  static readonly GREEN: string = '#4a7a5c';
}

/** 温度/恐慌分档对应的文字颜色，与 render.py 的 _band_color 保持一致。 */
export function bandColor(band: string): string {
  if (band === '冰点' || band === '平静') {
    return '#4a5b78';
  }
  if (band === '偏冷' || band === '温和') {
    return '#6b7a72';
  }
  if (band === '中性' || band === '警惕') {
    return '#8a7a5c';
  }
  if (band === '偏热' || band === '紧张') {
    return '#a55c3c';
  }
  return '#9e3b32';
}

/** 深色模式下的分档色：在暗背景上保持足够对比度。 */
export function bandColorDark(band: string): string {
  if (band === '冰点' || band === '平静') {
    return '#8fb8ff';
  }
  if (band === '偏冷' || band === '温和') {
    return '#9ad3b4';
  }
  if (band === '中性' || band === '警惕') {
    return '#e8c98a';
  }
  if (band === '偏热' || band === '紧张') {
    return '#f2a07b';
  }
  return '#ff7a6e';
}

export function formatNumber(value: number | null, digits: number = 1): string {
  if (value === null || value === undefined) {
    return '—';
  }
  return value.toFixed(digits);
}

export function formatChange(value: number | null): string {
  if (value === null || value === undefined) {
    return '—';
  }
  const sign: string = value > 0 ? '+' : '';
  return sign + value.toFixed(2) + '%';
}

/** 本地时间 yyyy-MM-ddTHH:mm:ss，与 Web 端 latest.json 一致（不用 UTC 避免跨天/错时）。 */
export function localNow(): string {
  const d: Date = new Date();
  const pad = (n: number): string => n < 10 ? '0' + n : String(n);
  return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) +
    'T' + pad(d.getHours()) + ':' + pad(d.getMinutes()) + ':' + pad(d.getSeconds());
}

export function formatGeneratedAt(iso: string): string {
  if (!iso) {
    return '—';
  }
  return iso.replace('T', ' ').slice(0, 16);
}
