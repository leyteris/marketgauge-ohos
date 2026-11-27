/** 统一 HTTP GET，带浏览器 UA、超时与 3xx 跳转跟随。 */
import { http } from '@kit.NetworkKit';
import { UA } from './Config';

export class HttpUtil {
  static async get(url: string, redirects: number = 0): Promise<string> {
    const client = http.createHttp();
    try {
      const response: http.HttpResponse = await client.request(url, {
        method: http.RequestMethod.GET,
        header: { 'User-Agent': UA, 'Accept': '*/*' },
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 12000,
        readTimeout: 25000
      });
      // 部分源（如 CBOE 旧域名）返回 307，需要跟随 Location。
      if (response.responseCode >= 300 && response.responseCode < 400 && redirects < 2) {
        const headers: Object = response.header;
        const location: Object = (headers as Record<string, Object>)['Location'] ||
          (headers as Record<string, Object>)['location'];
        if (typeof location === 'string' && location.length > 0) {
          return HttpUtil.get(location, redirects + 1);
        }
      }
      if (response.responseCode !== 200) {
        throw new Error('HTTP ' + response.responseCode);
      }
      return response.result as string;
    } finally {
      try {
        client.destroy();
      } catch (error) {
        // 忽略销毁异常
      }
    }
  }
}
