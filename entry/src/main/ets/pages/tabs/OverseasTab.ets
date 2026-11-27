/** 「境外」Tab：港股 + 美股。 */
import { MarketData } from '../../model/MarketModels';
import { formatGeneratedAt } from '../../common/AppConstants';
import { Theme } from '../../common/Theme';
import { MarketCard } from '../../components/MarketCard';

@Component
export struct OverseasTab {
  @Prop data: MarketData;

  build() {
    Scroll() {
      Column({ space: Theme.MD }) {
        Text('境外市场')
          .fontSize(22)
          .fontColor(Theme.TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')
        Text('港股 / 美股 / 纳斯达克 · 温度与恐慌指数')
          .fontSize(12)
          .fontColor(Theme.TEXT_SECONDARY)
          .lineHeight(18)
          .width('100%')
          .margin({ bottom: Theme.XS })

        if (this.data.markets['hk'] !== undefined) {
          MarketCard({ market: this.data.markets['hk'] })
        }
        if (this.data.markets['us'] !== undefined) {
          MarketCard({ market: this.data.markets['us'] })
        }
        if (this.data.markets['nasdaq'] !== undefined) {
          MarketCard({ market: this.data.markets['nasdaq'] })
        }

        Text('数据生成：' + formatGeneratedAt(this.data.generated_at))
          .fontSize(11)
          .fontColor(Theme.TEXT_TERTIARY)
          .width('100%')
          .margin({ top: Theme.XS, bottom: Theme.LG })
      }
      .width('100%')
      .padding({ left: Theme.LG, right: Theme.LG, top: Theme.LG })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
  }
}
