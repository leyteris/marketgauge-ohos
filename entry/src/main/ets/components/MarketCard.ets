/** 单个市场卡片：标题层级、行情、温度/恐慌指标、广度与分项，统一左对齐与数值右对齐。 */
import { MarketSnapshot } from '../model/MarketModels';
import { bandColor, formatChange, formatNumber } from '../common/AppConstants';
import { Theme } from '../common/Theme';
import { MetricRow } from './MetricRow';

interface CompItem {
  label: string;
  value: string;
}

@Component
export struct MarketCard {
  @Prop market: MarketSnapshot;

  private changeUp(): boolean {
    return this.market.change !== null && this.market.change > 0;
  }

  private changeBg(): string {
    return this.changeUp() ? Theme.UP_BG : Theme.DOWN_BG;
  }

  private changeFg(): string {
    return this.changeUp() ? Theme.UP : Theme.DOWN;
  }

  private hasBreadth(): boolean {
    return this.market.breadth !== null;
  }

  private breadthTitle(): string {
    const b = this.market.breadth;
    return b === null ? '' : '今日广度 · ' + b.date;
  }

  private breadthUpDown(): string {
    const b = this.market.breadth;
    return b === null ? '' : b.up + ' / ' + b.down;
  }

  private breadthLimits(): string {
    const b = this.market.breadth;
    return b === null ? '' : b.limit_up + ' / ' + b.limit_down;
  }

  private breadthRatio(): string {
    const b = this.market.breadth;
    return b === null ? '' : b.up_ratio.toFixed(1) + '%';
  }

  private components(): CompItem[] {
    const c = this.market.components;
    return [
      { label: '趋势', value: formatNumber(c.trend) },
      { label: '动量', value: formatNumber(c.momentum) },
      { label: '低波', value: formatNumber(c.lowvol) },
      { label: '广度', value: formatNumber(c.breadth) }
    ];
  }

  @Builder
  breadthCell(label: string, value: string) {
    Column({ space: 2 }) {
      Text(label).fontSize(10).fontColor(Theme.TEXT_TERTIARY)
      Text(value).fontSize(13).fontColor(Theme.TEXT_PRIMARY).fontWeight(FontWeight.Medium)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column({ space: 0 }) {
      // 标题区：语义色竖条 + 主标题 + 基准 + 日期
      Row({ space: Theme.SM }) {
        Column()
          .width(3)
          .height(20)
          .borderRadius(2)
          .backgroundColor(Theme.marketColor(this.market.label))
        Column({ space: 2 }) {
          Text(this.market.label)
            .fontSize(16)
            .fontColor(Theme.TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
          Text(this.market.benchmark)
            .fontSize(11)
            .fontColor(Theme.TEXT_TERTIARY)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        Text(this.market.date)
          .fontSize(11)
          .fontColor(Theme.TEXT_SECONDARY)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 行情区：大号数值 + 涨跌胶囊
      Row({ space: Theme.MD }) {
        Text(formatNumber(this.market.close, 2))
          .fontSize(26)
          .fontColor(Theme.TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
        Text(formatChange(this.market.change))
          .fontSize(12)
          .fontColor(this.changeFg())
          .backgroundColor(this.changeBg())
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(Theme.RADIUS_SM)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: Theme.MD, bottom: Theme.MD })

      Row().width('100%').height(1).backgroundColor(Theme.DIVIDER)

      Column({ space: Theme.MD }) {
        MetricRow({
          label: '市场温度',
          value: this.market.temp,
          band: this.market.temp_band,
          valueColor: bandColor(this.market.temp_band),
          fear: false
        })
        MetricRow({
          label: '恐慌指数' + (this.market.fear_proxy ? ' · 代理' : ''),
          value: this.market.fear,
          band: this.market.fear_band,
          valueColor: bandColor(this.market.fear_band),
          fear: true
        })
      }
      .width('100%')
      .padding({ top: Theme.MD })

      if (this.hasBreadth()) {
        Column({ space: Theme.SM }) {
          Text(this.breadthTitle())
            .fontSize(11)
            .fontColor(Theme.TEXT_SECONDARY)
            .width('100%')
          Row() {
            this.breadthCell('上涨 / 下跌', this.breadthUpDown())
            this.breadthCell('涨停 / 跌停', this.breadthLimits())
            this.breadthCell('上涨占比', this.breadthRatio())
          }
          .width('100%')
        }
        .width('100%')
        .padding(Theme.MD)
        .backgroundColor(Theme.SURFACE_SUBTLE)
        .borderRadius(Theme.RADIUS_SM)
        .margin({ top: Theme.MD })
      }

      Row({ space: 0 }) {
        ForEach(this.components(), (item: CompItem) => {
          Column({ space: 2 }) {
            Text(item.label).fontSize(10).fontColor(Theme.TEXT_TERTIARY)
            Text(item.value)
              .fontSize(12)
              .fontColor(Theme.TEXT_PRIMARY)
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }, (item: CompItem) => item.label)
      }
      .width('100%')
      .margin({ top: Theme.MD })

      Text('恐慌口径：' + this.market.fear_source)
        .fontSize(10)
        .fontColor(Theme.TEXT_TERTIARY)
        .lineHeight(15)
        .width('100%')
        .margin({ top: Theme.XS })
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding(Theme.LG)
    .backgroundColor(Theme.SURFACE)
    .border({ width: 1, color: Theme.DIVIDER })
    .borderRadius(Theme.RADIUS_MD)
    .shadow({ radius: 8, color: '#0F000000', offsetY: 2 })
  }
}
