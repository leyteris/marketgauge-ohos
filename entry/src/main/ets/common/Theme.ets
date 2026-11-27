/**
 * UI 设计令牌：遵循鸿蒙系统的色彩、间距与圆角规范。
 * 背景与文字优先使用系统资源，自动适配浅色/深色模式；
 * 红涨绿跌与市场分项色保留为语义色。
 */
export class Theme {
  // 8vp 基线网格
  static readonly XS: number = 4;
  static readonly SM: number = 8;
  static readonly MD: number = 12;
  static readonly LG: number = 16;
  static readonly XL: number = 24;

  static readonly RADIUS_SM: number = 8;
  static readonly RADIUS_MD: number = 12;
  static readonly RADIUS_PILL: number = 20;

  static readonly BG: Resource = $r('sys.color.ohos_id_color_background');
  static readonly SURFACE: Resource = $r('sys.color.comp_background_list_card');
  static readonly SURFACE_SUBTLE: Resource = $r('sys.color.comp_background_gray');
  static readonly TEXT_PRIMARY: Resource = $r('sys.color.ohos_id_color_text_primary');
  static readonly TEXT_SECONDARY: Resource = $r('sys.color.ohos_id_color_text_secondary');
  static readonly TEXT_TERTIARY: Resource = $r('sys.color.ohos_id_color_text_tertiary');
  static readonly DIVIDER: Resource = $r('sys.color.ohos_id_divider_color');

  static readonly UP: string = '#B34236';
  static readonly DOWN: string = '#2E7D5B';
  static readonly UP_BG: string = '#FBEDEA';
  static readonly DOWN_BG: string = '#E8F4EE';

  static marketColor(label: string | undefined): string {
    if (!label) {
      return '#4A5B78';
    }
    if (label.indexOf('A 股') >= 0) {
      return '#8C3A32';
    }
    if (label.indexOf('债券') >= 0) {
      return '#5D6B62';
    }
    if (label.indexOf('港股') >= 0) {
      return '#8A6A3C';
    }
    return '#4A5B78';
  }
}
