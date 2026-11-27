/** 温度/恐慌指标行：左标签、右数值与分档、下方刻度条，三行严格对齐。 */
import { Theme } from '../common/Theme';

@Component
export struct MetricRow {
  @Prop label: string = '';
  @Prop value: number | null = null;
  @Prop band: string = '';
  @Prop valueColor: ResourceColor = Theme.TEXT_PRIMARY;
  @Prop fear: boolean = false;

  private percent(): string {
    if (this.value === null) {
      return '0%';
    }
    const v: number = Math.max(0, Math.min(100, this.value));
    return v + '%';
  }

  build() {
    Column({ space: Theme.XS }) {
      Row() {
        Text(this.label)
          .fontSize(12)
          .fontColor(Theme.TEXT_SECONDARY)
          .width(92)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Blank()
        Text(this.value === null ? '—' : this.value.toFixed(1))
          .fontSize(18)
          .fontColor(this.valueColor)
          .fontWeight(FontWeight.Medium)
          .width(52)
          .textAlign(TextAlign.End)
        Text(this.band)
          .fontSize(11)
          .fontColor(this.valueColor)
          .width(36)
          .textAlign(TextAlign.End)
          .margin({ left: Theme.SM })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Stack({ alignContent: Alignment.TopStart }) {
        Row()
          .width('100%')
          .height(4)
          .borderRadius(2)
          .linearGradient({
            angle: 90,
            colors: this.fear
              ? [['#e8e4dc', 0], ['#c7a98c', 0.6], ['#8e3b2e', 1]]
              : [['#e8e4dc', 0], ['#d9b08c', 0.5], ['#a4372e', 1]]
          })
        Column()
          .width(3)
          .height(12)
          .borderRadius(2)
          .backgroundColor(Theme.TEXT_PRIMARY)
          .position({ x: this.percent(), y: -4 })
      }
      .width('100%')
      .height(12)
    }
    .width('100%')
  }
}
