/** 「境内」Tab：A 股 + 国内债券。 */
import { MarketData } from '../../model/MarketModels';
import { formatGeneratedAt } from '../../common/AppConstants';
import { Theme } from '../../common/Theme';
import { MarketCard } from '../../components/MarketCard';

@Component
export struct DomesticTab {
  @Prop data: MarketData;

  build() {
    Scroll() {
      Column({ space: Theme.MD }) {
        Text('境内市场')
          .fontSize(22)
          .fontColor(Theme.TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')
        Text('A 股 / 国内债券 · 温度与恐慌指数')
          .fontSize(12)
          .fontColor(Theme.TEXT_SECONDARY)
          .lineHeight(18)
          .width('100%')
          .margin({ bottom: Theme.XS })

        if (this.data.markets['a_share'] !== undefined) {
          MarketCard({ market: this.data.markets['a_share'] })
        }
        if (this.data.markets['bond_cn'] !== undefined) {
          MarketCard({ market: this.data.markets['bond_cn'] })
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
