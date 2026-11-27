/** 「设置」Tab：分组卡片、状态行与数据源明细，遵循 8vp 网格与系统色彩。 */
import { Context } from '@kit.AbilityKit';
import { MarketData } from '../../model/MarketModels';
import {
  DISCLAIMER, formatGeneratedAt, MARKET_KEYS, MARKET_LABELS
} from '../../common/AppConstants';
import { Theme } from '../../common/Theme';
import { WidgetDataBuilder } from '../../common/WidgetDataBuilder';
import { DailyUpdater } from '../../data/DailyUpdater';
import { RawCache, SourceState } from '../../data/RawModels';

@Component
export struct SettingsTab {
  @Prop data: MarketData;
  @Prop status: RawCache | null = null;
  onRefresh: () => void = () => {};
  @State widgetMarkets: string[] = [];

  aboutToAppear(): void {
    this.widgetMarkets = WidgetDataBuilder.getMarkets(this.getContext());
  }

  private getContext(): Context {
    return this.getUIContext().getHostContext() as Context;
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 2000 });
    } catch (error) {
      // Toast 不可用时静默跳过
    }
  }

  private widgetSummary(): string {
    const names: string[] = [];
    for (const key of this.widgetMarkets) {
      names.push(MARKET_LABELS[key].replace('国内 ', ''));
    }
    return names.join('、');
  }

  private toggleWidgetMarket(key: string): void {
    const selected: number = this.widgetMarkets.indexOf(key);
    let next: string[] = [];
    if (selected >= 0) {
      if (this.widgetMarkets.length <= 1) {
        this.toast('至少保留 1 个市场');
        return;
      }
      next = this.widgetMarkets.filter((item: string) => item !== key);
    } else {
      if (this.widgetMarkets.length >= 4) {
        this.toast('最多选择 4 个市场');
        return;
      }
      next = this.widgetMarkets.slice();
      next.push(key);
    }
    const ctx: Context = this.getContext();
    this.widgetMarkets = next;
    WidgetDataBuilder.setMarkets(ctx, next);
    WidgetDataBuilder.pushToWidgets(ctx, this.data);
  }

  private cacheText(): string {
    try {
      const ctx: Context = this.getUIContext().getHostContext() as Context;
      return DailyUpdater.hasLocalCache(ctx) ? '已缓存' : '未缓存（随包快照）';
    } catch (error) {
      return '未知';
    }
  }

  @Builder
  infoRow(label: string, value: string) {
    Row({ space: Theme.SM }) {
      Text(label).fontSize(13).fontColor(Theme.TEXT_SECONDARY).layoutWeight(1)
      Text(value)
        .fontSize(13)
        .fontColor(Theme.TEXT_PRIMARY)
        .fontWeight(FontWeight.Medium)
        .textAlign(TextAlign.End)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
  }

  build() {
    Scroll() {
      Column({ space: Theme.MD }) {
        Text('设置')
          .fontSize(22)
          .fontColor(Theme.TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')

        Column({ space: Theme.SM }) {
          Text('更新状态')
            .fontSize(14)
            .fontColor(Theme.TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          this.infoRow('数据生成', formatGeneratedAt(this.data.generated_at))
          this.infoRow('行情截至', this.data.markets['a_share'].date)
          this.infoRow('历史长度', this.data.history['a_share'].length + ' 个交易日')
          this.infoRow('本地缓存', this.cacheText())
          if (this.status !== null) {
            this.infoRow('上次取数', this.status.fetchedAt.length > 0 ? this.status.fetchedAt : '—')
          }
          this.infoRow('更新方式', '每天首次打开自动更新')
          Text('失败时保留上次结果，离线时使用随包快照。')
            .fontSize(11)
            .fontColor(Theme.TEXT_TERTIARY)
            .width('100%')
          Button('立即更新数据')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .backgroundColor(Theme.UP)
            .width('100%')
            .height(40)
            .margin({ top: Theme.SM })
            .onClick(() => {
              this.onRefresh();
            })
        }
        .width('100%')
        .padding(Theme.LG)
        .backgroundColor(Theme.SURFACE)
        .border({ width: 1, color: Theme.DIVIDER })
        .borderRadius(Theme.RADIUS_MD)

        Column({ space: Theme.SM }) {
          Text('桌面组件')
            .fontSize(14)
            .fontColor(Theme.TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          Text('选择桌面卡片显示的市场（最多 4 个），默认不含国内债券。')
            .fontSize(11)
            .fontColor(Theme.TEXT_TERTIARY)
            .width('100%')
          Row({ space: 6 }) {
            ForEach(MARKET_KEYS, (key: string) => {
              Text(MARKET_LABELS[key].replace('国内 ', ''))
                .fontSize(11)
                .fontColor(this.widgetMarkets.indexOf(key) >= 0 ? Color.White : Theme.TEXT_SECONDARY)
                .backgroundColor(this.widgetMarkets.indexOf(key) >= 0 ? Theme.UP : Theme.SURFACE_SUBTLE)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(Theme.RADIUS_PILL)
                .onClick(() => {
                  this.toggleWidgetMarket(key);
                })
            }, (key: string) => key)
          }
          .width('100%')
          .margin({ top: Theme.XS })
          Text('当前显示：' + this.widgetSummary())
            .fontSize(11)
            .fontColor(Theme.TEXT_SECONDARY)
            .width('100%')
        }
        .width('100%')
        .padding(Theme.LG)
        .backgroundColor(Theme.SURFACE)
        .border({ width: 1, color: Theme.DIVIDER })
        .borderRadius(Theme.RADIUS_MD)

        if (this.status !== null && this.status.sources.length > 0) {
          Column({ space: 0 }) {
            Text('数据源')
              .fontSize(14)
              .fontColor(Theme.TEXT_PRIMARY)
              .fontWeight(FontWeight.Medium)
              .width('100%')
              .margin({ bottom: Theme.SM })
            ForEach(this.status.sources, (item: SourceState) => {
              Row({ space: Theme.SM }) {
                Row()
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor(item.ok ? Theme.DOWN : Theme.UP)
                Text(DailyUpdater.sourceLabel(item.key))
                  .fontSize(12)
                  .fontColor(Theme.TEXT_PRIMARY)
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(item.note)
                  .fontSize(10)
                  .fontColor(Theme.TEXT_TERTIARY)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('42%')
                  .textAlign(TextAlign.End)
              }
              .width('100%')
              .padding({ top: 7, bottom: 7 })
            }, (item: SourceState) => item.key)
          }
          .width('100%')
          .padding(Theme.LG)
          .backgroundColor(Theme.SURFACE)
          .border({ width: 1, color: Theme.DIVIDER })
          .borderRadius(Theme.RADIUS_MD)
        }

        Column({ space: Theme.SM }) {
          Text('指标口径')
            .fontSize(14)
            .fontColor(Theme.TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          Text('温度 = 趋势 35% + 动量 25% + 低波 20% + 广度 20%，各分项按过去 3 年滚动分位映射；债券方向与股票相反。')
            .fontSize(11)
            .fontColor(Theme.TEXT_SECONDARY)
            .lineHeight(17)
            .width('100%')
          Text('恐慌指数为波动指标的 3 年滚动分位：美股 CBOE VIX、纳斯达克 CBOE VXN、A 股 300ETF QVIX，港股与债券为代理口径。')
            .fontSize(11)
            .fontColor(Theme.TEXT_SECONDARY)
            .lineHeight(17)
            .width('100%')
        }
        .width('100%')
        .padding(Theme.LG)
        .backgroundColor(Theme.SURFACE)
        .border({ width: 1, color: Theme.DIVIDER })
        .borderRadius(Theme.RADIUS_MD)

        Text(DISCLAIMER)
          .fontSize(11)
          .fontColor(Theme.TEXT_TERTIARY)
          .lineHeight(17)
          .width('100%')
          .padding({ bottom: Theme.XL })
      }
      .width('100%')
      .padding({ left: Theme.LG, right: Theme.LG, top: Theme.LG })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
  }
}
