/**
 * 数据读取：优先应用本地重算结果（filesDir），失败时回落随包内置快照。
 * 主应用与桌面卡片共用此入口；整个链路不依赖任何 Web 服务。
 */
import { Context } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { MarketData } from '../model/MarketModels';
import { MARKET_KEYS } from './AppConstants';

const LATEST_FILE: string = 'market_latest.json';
const RAW_FILE: string = 'market_data.json';

export class MarketRepository {
  static load(context: Context): MarketData {
    try {
      const dir: string = context.filesDir;
      const path: string = dir.endsWith('/') ? dir + LATEST_FILE : dir + '/' + LATEST_FILE;
      return MarketRepository.parse(fileIo.readTextSync(path));
    } catch (error) {
      return MarketRepository.loadBundled(context);
    }
  }

  static loadBundled(context: Context): MarketData {
    try {
      const raw: Uint8Array = context.resourceManager.getRawFileContentSync(RAW_FILE);
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', { ignoreBOM: true });
      return MarketRepository.parse(decoder.decodeToString(raw));
    } catch (error) {
      throw new Error('内置数据读取失败');
    }
  }

  static parse(text: string): MarketData {
    let data: MarketData;
    try {
      data = JSON.parse(text) as MarketData;
    } catch (error) {
      throw new Error('数据不是合法的 JSON');
    }
    if (!data || !data.markets || !data.history) {
      throw new Error('数据结构不符合市场温度计格式');
    }
    for (const key of MARKET_KEYS) {
      const market = data.markets[key];
      if (!market || typeof market.label !== 'string' || typeof market.temp !== 'number' ||
          !market.components || !data.history[key]) {
        throw new Error('市场数据不完整：' + key);
      }
    }
    return data;
  }
}
