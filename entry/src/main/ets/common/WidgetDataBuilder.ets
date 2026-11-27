/**
 * 桌面卡片数据桥接：formId 登记、展示市场配置、扁平化数据推送。
 * 默认展示除国内债券外的四个市场，可在设置页修改。
 */
import { common, ConfigurationConstant, Context } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { formBindingData, formProvider } from '@kit.FormKit';
import { MarketData } from '../model/MarketModels';
import {
  formatGeneratedAt, MARKET_ACCENTS, MARKET_KEYS
} from './AppConstants';

const WIDGET_PREF: string = 'market_thermometer_widget';
const FORM_IDS_KEY: string = 'form_ids';
const MARKETS_KEY: string = 'markets';
const DEFAULT_MARKETS: string[] = ['a_share', 'hk', 'us', 'nasdaq'];

/** 卡片只接受扁平的 string 键值。 */
export interface WidgetFormData {
  dark: string;
  generatedAt: string;
  m0Name: string;
  m0Temp: string;
  m0Fear: string;
  m0TempBand: string;
  m0FearBand: string;
  m0Accent: string;
  m1Name: string;
  m1Temp: string;
  m1Fear: string;
  m1TempBand: string;
  m1FearBand: string;
  m1Accent: string;
  m2Name: string;
  m2Temp: string;
  m2Fear: string;
  m2TempBand: string;
  m2FearBand: string;
  m2Accent: string;
  m3Name: string;
  m3Temp: string;
  m3Fear: string;
  m3TempBand: string;
  m3FearBand: string;
  m3Accent: string;
}

export class WidgetDataBuilder {
  static defaultMarkets(): string[] {
    return DEFAULT_MARKETS.slice();
  }

  static registerForm(context: Context, formId: string): void {
    const ids: string[] = WidgetDataBuilder.readIds(context);
    if (ids.indexOf(formId) < 0) {
      ids.push(formId);
      WidgetDataBuilder.writeIds(context, ids);
    }
  }

  static unregisterForm(context: Context, formId: string): void {
    const ids: string[] = WidgetDataBuilder.readIds(context);
    const next: string[] = ids.filter((id: string) => id !== formId);
    if (next.length !== ids.length) {
      WidgetDataBuilder.writeIds(context, next);
    }
  }

  /** 读取卡片展示的市场，非法配置回退默认值。 */
  static getMarkets(context: Context): string[] {
    try {
      const store = preferences.getPreferencesSync(context, { name: WIDGET_PREF });
      const raw: string = store.getSync(MARKETS_KEY, JSON.stringify(DEFAULT_MARKETS)) as string;
      const parsed: string[] = JSON.parse(raw) as string[];
      if (parsed.length < 1 || parsed.length > 4) {
        return WidgetDataBuilder.defaultMarkets();
      }
      for (const key of parsed) {
        if (MARKET_KEYS.indexOf(key) < 0 || parsed.indexOf(key) !== parsed.lastIndexOf(key)) {
          return WidgetDataBuilder.defaultMarkets();
        }
      }
      return parsed;
    } catch (error) {
      return WidgetDataBuilder.defaultMarkets();
    }
  }

  static setMarkets(context: Context, markets: string[]): void {
    try {
      const store = preferences.getPreferencesSync(context, { name: WIDGET_PREF });
      store.putSync(MARKETS_KEY, JSON.stringify(markets));
      store.flushSync();
    } catch (error) {
      // 偏好不可用时忽略
    }
  }

  /** 系统当前是否为深色模式。 */
  static isDark(context: Context): boolean {
    try {
      const ctx: common.UIAbilityContext = context as common.UIAbilityContext;
      return ctx.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } catch (error) {
      return false;
    }
  }

  static buildForContext(context: Context, data: MarketData): WidgetFormData {
    return WidgetDataBuilder.build(data, WidgetDataBuilder.isDark(context), WidgetDataBuilder.getMarkets(context));
  }

  static build(data: MarketData, dark: boolean, selected: string[]): WidgetFormData {
    const keys: string[] = WidgetDataBuilder.normalizeMarkets(data, selected);
    const result: WidgetFormData = {
      dark: dark ? '1' : '0',
      generatedAt: formatGeneratedAt(data.generated_at),
      m0Name: '', m0Temp: '—', m0Fear: '—', m0TempBand: '', m0FearBand: '', m0Accent: '#8c3a32',
      m1Name: '', m1Temp: '—', m1Fear: '—', m1TempBand: '', m1FearBand: '', m1Accent: '#5d6b62',
      m2Name: '', m2Temp: '—', m2Fear: '—', m2TempBand: '', m2FearBand: '', m2Accent: '#8a6a3c',
      m3Name: '', m3Temp: '—', m3Fear: '—', m3TempBand: '', m3FearBand: '', m3Accent: '#4a5b78'
    };
    for (let i: number = 0; i < 4; i++) {
      const key: string = keys[i];
      const market = data.markets[key];
      const name: string = market.label.replace('国内 ', '');
      const temp: string = market.temp.toFixed(1);
      const fear: string = market.fear === null ? '—' : market.fear.toFixed(1);
      const accent: string = MARKET_ACCENTS[key] ? MARKET_ACCENTS[key] : '#8c3a32';
      if (i === 0) {
        result.m0Name = name; result.m0Temp = temp; result.m0Fear = fear;
        result.m0TempBand = market.temp_band; result.m0FearBand = market.fear_band; result.m0Accent = accent;
      } else if (i === 1) {
        result.m1Name = name; result.m1Temp = temp; result.m1Fear = fear;
        result.m1TempBand = market.temp_band; result.m1FearBand = market.fear_band; result.m1Accent = accent;
      } else if (i === 2) {
        result.m2Name = name; result.m2Temp = temp; result.m2Fear = fear;
        result.m2TempBand = market.temp_band; result.m2FearBand = market.fear_band; result.m2Accent = accent;
      } else {
        result.m3Name = name; result.m3Temp = temp; result.m3Fear = fear;
        result.m3TempBand = market.temp_band; result.m3FearBand = market.fear_band; result.m3Accent = accent;
      }
    }
    return result;
  }

  /** 选中的市场必须在当前数据里存在；不足四个时用其它市场补齐。 */
  private static normalizeMarkets(data: MarketData, selected: string[]): string[] {
    const available: string[] = MARKET_KEYS.filter((key: string) => data.markets[key] !== undefined);
    const result: string[] = [];
    for (const key of selected) {
      if (result.length >= 4) {
        break;
      }
      if (available.indexOf(key) >= 0 && result.indexOf(key) < 0) {
        result.push(key);
      }
    }
    for (const key of available) {
      if (result.length >= 4) {
        break;
      }
      if (result.indexOf(key) < 0) {
        result.push(key);
      }
    }
    while (result.length < 4 && available.length > 0) {
      result.push(available[0]);
    }
    return result;
  }

  static pushToWidgets(context: Context, data: MarketData): void {
    try {
      const ids: string[] = WidgetDataBuilder.readIds(context);
      if (ids.length === 0) {
        return;
      }
      const binding: formBindingData.FormBindingData =
        formBindingData.createFormBindingData(WidgetDataBuilder.buildForContext(context, data));
      for (const id of ids) {
        formProvider.updateForm(id, binding).catch(() => {
          // 卡片可能已被移除，忽略更新失败
        });
      }
    } catch (error) {
      // 没有卡片或偏好不可用时静默跳过
    }
  }

  private static readIds(context: Context): string[] {
    try {
      const store = preferences.getPreferencesSync(context, { name: WIDGET_PREF });
      const raw: string = store.getSync(FORM_IDS_KEY, '[]') as string;
      const parsed: string[] = JSON.parse(raw) as string[];
      return parsed ? parsed : [];
    } catch (error) {
      return [];
    }
  }

  private static writeIds(context: Context, ids: string[]): void {
    try {
      const store = preferences.getPreferencesSync(context, { name: WIDGET_PREF });
      store.putSync(FORM_IDS_KEY, JSON.stringify(ids));
      store.flushSync();
    } catch (error) {
      // 卡片进程偏好不可用时忽略
    }
  }
}
