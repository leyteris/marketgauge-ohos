/** 「历史数据」Tab：分段选择器、市场图例、趋势图与对齐的数据表。 */
import { HistoryPoint, MarketData } from '../../model/MarketModels';
import { MARKET_COLORS, MARKET_KEYS, MARKET_LABELS } from '../../common/AppConstants';
import { Theme } from '../../common/Theme';
import { ChartSeries, TrendChart } from '../../components/TrendChart';

@Component
export struct HistoryTab {
  @Prop data: MarketData;
  @State field: string = 't';
  @State range: number = 120;
  @State selected: boolean[] = [true, true, true, true];

  private buildSeries(): ChartSeries[] {
    const result: ChartSeries[] = [];
    for (let i: number = 0; i < MARKET_KEYS.length; i++) {
      if (!this.selected[i]) {
        continue;
      }
      const key: string = MARKET_KEYS[i];
      const all: HistoryPoint[] | undefined = this.data.history[key];
      if (all === undefined || all.length === 0) {
        continue;
      }
      const start: number = Math.max(0, all.length - this.range);
      result.push({
        name: MARKET_LABELS[key],
        color: MARKET_COLORS[i],
        points: all.slice(start)
      });
    }
    return result;
  }

  private rangeLabel(): string {
    if (this.range >= 10000) {
      return '全部';
    }
    return '近 ' + this.range + ' 日';
  }

  private toggleMarket(index: number): void {
    const next: boolean[] = this.selected.slice();
    next[index] = !next[index];
    this.selected = next;
  }

  private recentDates(): string[] {
    const history: HistoryPoint[] = this.data.history['a_share'];
    const start: number = Math.max(0, history.length - 40);
    const result: string[] = [];
    for (let i: number = history.length - 1; i >= start; i--) {
      result.push(history[i].d);
    }
    return result;
  }

  private valueAt(key: string, date: string): number | null {
    const points: HistoryPoint[] | undefined = this.data.history[key];
    if (points === undefined) {
      return null;
    }
    for (let i: number = points.length - 1; i >= 0; i--) {
      if (points[i].d === date) {
        return this.field === 'f' ? points[i].f : points[i].t;
      }
    }
    return null;
  }

  private formatValue(value: number | null): string {
    if (value === null || value === undefined) {
      return '—';
    }
    return value.toFixed(1);
  }

  build() {
    Scroll() {
      Column({ space: Theme.MD }) {
        Text('历史数据')
          .fontSize(22)
          .fontColor(Theme.TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')

        // 指标切换 + 区间提示
        Row() {
          Row({ space: 2 }) {
            Text('温度')
              .fontSize(13)
              .fontColor(this.field === 't' ? Theme.TEXT_PRIMARY : Theme.TEXT_SECONDARY)
              .fontWeight(this.field === 't' ? FontWeight.Medium : FontWeight.Normal)
              .backgroundColor(this.field === 't' ? Theme.SURFACE : Color.Transparent)
              .padding({ left: 14, right: 14, top: 6, bottom: 6 })
              .borderRadius(Theme.RADIUS_SM)
              .onClick(() => {
                this.field = 't';
              })
            Text('恐慌')
              .fontSize(13)
              .fontColor(this.field === 'f' ? Theme.TEXT_PRIMARY : Theme.TEXT_SECONDARY)
              .fontWeight(this.field === 'f' ? FontWeight.Medium : FontWeight.Normal)
              .backgroundColor(this.field === 'f' ? Theme.SURFACE : Color.Transparent)
              .padding({ left: 14, right: 14, top: 6, bottom: 6 })
              .borderRadius(Theme.RADIUS_SM)
              .onClick(() => {
                this.field = 'f';
              })
          }
          .backgroundColor(Theme.SURFACE_SUBTLE)
          .borderRadius(Theme.RADIUS_SM)
          .padding(2)
          Blank()
          Text(this.rangeLabel())
            .fontSize(12)
            .fontColor(Theme.TEXT_SECONDARY)
        }
        .width('100%')

        // 四市场图例，可点击筛选
        Row({ space: 4 }) {
          ForEach(MARKET_KEYS, (key: string, index: number) => {
            Row({ space: 5 }) {
              Row().width(6).height(6).borderRadius(3).backgroundColor(MARKET_COLORS[index])
              Text(MARKET_LABELS[key].replace('国内 ', ''))
                .fontSize(11)
                .fontColor(this.selected[index] ? Theme.TEXT_PRIMARY : Theme.TEXT_TERTIARY)
            }
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .backgroundColor(this.selected[index] ? Theme.SURFACE : Color.Transparent)
            .border({ width: 1, color: this.selected[index] ? Theme.DIVIDER : Color.Transparent })
            .borderRadius(Theme.RADIUS_PILL)
            .opacity(this.selected[index] ? 1 : 0.7)
            .onClick(() => {
              this.toggleMarket(index);
            })
          }, (key: string) => key)
        }
        .width('100%')

        // 图表容器
        Column({ space: Theme.SM }) {
          Text((this.field === 't' ? '市场温度' : '恐慌指数') + '走势（0-100）')
            .fontSize(13)
            .fontColor(Theme.TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          TrendChart({ series: this.buildSeries(), field: this.field, chartHeight: 220 })
        }
        .width('100%')
        .padding(Theme.MD)
        .backgroundColor(Theme.SURFACE)
        .border({ width: 1, color: Theme.DIVIDER })
        .borderRadius(Theme.RADIUS_MD)

        // 区间选择
        Row() {
          Text('30日').fontSize(12).fontColor(this.range === 30 ? Theme.TEXT_PRIMARY : Theme.TEXT_SECONDARY)
            .layoutWeight(1).textAlign(TextAlign.Center)
            .backgroundColor(this.range === 30 ? Theme.SURFACE : Color.Transparent)
            .padding({ top: 5, bottom: 5 }).borderRadius(Theme.RADIUS_SM)
            .onClick(() => {
              this.range = 30;
            })
          Text('120日').fontSize(12).fontColor(this.range === 120 ? Theme.TEXT_PRIMARY : Theme.TEXT_SECONDARY)
            .layoutWeight(1).textAlign(TextAlign.Center)
            .backgroundColor(this.range === 120 ? Theme.SURFACE : Color.Transparent)
            .padding({ top: 5, bottom: 5 }).borderRadius(Theme.RADIUS_SM)
            .onClick(() => {
              this.range = 120;
            })
          Text('全部').fontSize(12).fontColor(this.range >= 10000 ? Theme.TEXT_PRIMARY : Theme.TEXT_SECONDARY)
            .layoutWeight(1).textAlign(TextAlign.Center)
            .backgroundColor(this.range >= 10000 ? Theme.SURFACE : Color.Transparent)
            .padding({ top: 5, bottom: 5 }).borderRadius(Theme.RADIUS_SM)
            .onClick(() => {
              this.range = 10000;
            })
        }
        .width('100%')
        .backgroundColor(Theme.SURFACE_SUBTLE)
        .borderRadius(Theme.RADIUS_SM)
        .padding(2)

        Text('数据表 · 近 40 个交易日')
          .fontSize(13)
          .fontColor(Theme.TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')
          .margin({ top: Theme.SM })

        this.buildTable()
      }
      .width('100%')
      .padding({ left: Theme.LG, right: Theme.LG, top: Theme.LG })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
  }

  @Builder
  buildTable() {
    Column({ space: 0 }) {
      Row() {
        Text('日期').fontSize(11).fontColor(Theme.TEXT_SECONDARY).width('25%')
        ForEach(MARKET_KEYS, (key: string) => {
          Text(MARKET_LABELS[key].replace('国内 ', ''))
            .fontSize(11)
            .fontColor(MARKET_COLORS[MARKET_KEYS.indexOf(key)])
            .layoutWeight(1)
            .textAlign(TextAlign.End)
        }, (key: string) => key)
      }
      .width('100%')
      .padding({ top: 8, bottom: 8, left: Theme.SM, right: Theme.SM })
      .backgroundColor(Theme.SURFACE_SUBTLE)

      this.buildRows()
    }
    .width('100%')
    .backgroundColor(Theme.SURFACE)
    .border({ width: 1, color: Theme.DIVIDER })
    .borderRadius(Theme.RADIUS_MD)
    .clip(true)
  }

  @Builder
  buildRows() {
    Column({ space: 0 }) {
      ForEach(this.recentDates(), (date: string, index: number) => {
        Row() {
          Text(date.slice(5)).fontSize(11).fontColor(Theme.TEXT_SECONDARY).width('25%')
          ForEach(MARKET_KEYS, (key: string) => {
            Text(this.formatValue(this.valueAt(key, date)))
              .fontSize(11)
              .fontColor(Theme.TEXT_PRIMARY)
              .layoutWeight(1)
              .textAlign(TextAlign.End)
          }, (key: string) => key)
        }
        .width('100%')
        .padding({ top: 6, bottom: 6, left: Theme.SM, right: Theme.SM })
        .backgroundColor(index % 2 === 0 ? Theme.SURFACE : Theme.SURFACE_SUBTLE)
      }, (date: string) => date)
    }
    .width('100%')
  }
}
