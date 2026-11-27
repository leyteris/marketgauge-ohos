/** 桌面卡片：田字格布局，四个市场由设置页配置；背景/文字使用系统色资源。 */
import { bandColor, bandColorDark } from '../../common/AppConstants';

const storage: LocalStorage = new LocalStorage();

@Entry(storage)
@Component
struct WidgetCard {
  @LocalStorageProp('dark') dark: string = '0';
  @LocalStorageProp('generatedAt') generatedAt: string = '';
  @LocalStorageProp('m0Name') m0Name: string = '';
  @LocalStorageProp('m0Temp') m0Temp: string = '—';
  @LocalStorageProp('m0Fear') m0Fear: string = '—';
  @LocalStorageProp('m0TempBand') m0TempBand: string = '';
  @LocalStorageProp('m0FearBand') m0FearBand: string = '';
  @LocalStorageProp('m0Accent') m0Accent: string = '#8c3a32';
  @LocalStorageProp('m1Name') m1Name: string = '';
  @LocalStorageProp('m1Temp') m1Temp: string = '—';
  @LocalStorageProp('m1Fear') m1Fear: string = '—';
  @LocalStorageProp('m1TempBand') m1TempBand: string = '';
  @LocalStorageProp('m1FearBand') m1FearBand: string = '';
  @LocalStorageProp('m1Accent') m1Accent: string = '#5d6b62';
  @LocalStorageProp('m2Name') m2Name: string = '';
  @LocalStorageProp('m2Temp') m2Temp: string = '—';
  @LocalStorageProp('m2Fear') m2Fear: string = '—';
  @LocalStorageProp('m2TempBand') m2TempBand: string = '';
  @LocalStorageProp('m2FearBand') m2FearBand: string = '';
  @LocalStorageProp('m2Accent') m2Accent: string = '#8a6a3c';
  @LocalStorageProp('m3Name') m3Name: string = '';
  @LocalStorageProp('m3Temp') m3Temp: string = '—';
  @LocalStorageProp('m3Fear') m3Fear: string = '—';
  @LocalStorageProp('m3TempBand') m3TempBand: string = '';
  @LocalStorageProp('m3FearBand') m3FearBand: string = '';
  @LocalStorageProp('m3Accent') m3Accent: string = '#4a5b78';

  build() {
    Column({ space: 0 }) {
      Row() {
        Text('Market Gauge')
          .fontSize(11)
          .fontColor($r('sys.color.ohos_id_color_text_primary'))
          .fontWeight(FontWeight.Medium)
        Text(this.generatedAt.slice(5))
          .fontSize(8)
          .fontColor($r('sys.color.ohos_id_color_text_secondary'))
      }
      .width('100%')
      .height(18)
      .justifyContent(FlexAlign.SpaceBetween)
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 4 })

      Column({ space: 4 }) {
        Row({ space: 4 }) {
          WidgetMarketCell({
            name: this.m0Name, temp: this.m0Temp, fear: this.m0Fear,
            tempBand: this.m0TempBand, fearBand: this.m0FearBand,
            accent: this.m0Accent, dark: this.dark
          }).layoutWeight(1)
          WidgetMarketCell({
            name: this.m1Name, temp: this.m1Temp, fear: this.m1Fear,
            tempBand: this.m1TempBand, fearBand: this.m1FearBand,
            accent: this.m1Accent, dark: this.dark
          }).layoutWeight(1)
        }
        .width('100%')
        .height('50%')

        Row({ space: 4 }) {
          WidgetMarketCell({
            name: this.m2Name, temp: this.m2Temp, fear: this.m2Fear,
            tempBand: this.m2TempBand, fearBand: this.m2FearBand,
            accent: this.m2Accent, dark: this.dark
          }).layoutWeight(1)
          WidgetMarketCell({
            name: this.m3Name, temp: this.m3Temp, fear: this.m3Fear,
            tempBand: this.m3TempBand, fearBand: this.m3FearBand,
            accent: this.m3Accent, dark: this.dark
          }).layoutWeight(1)
        }
        .width('100%')
        .height('50%')
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding(8)
    .backgroundColor($r('sys.color.ohos_id_color_background'))
  }
}

@Component
struct WidgetMarketCell {
  @Prop name: string = '';
  @Prop temp: string = '';
  @Prop fear: string = '';
  @Prop tempBand: string = '';
  @Prop fearBand: string = '';
  @Prop accent: string = '#8c3a32';
  @Prop dark: string = '0';

  build() {
    Column({ space: 2 }) {
      Row({ space: 3 }) {
        Row().width(4).height(4).borderRadius(2).backgroundColor(this.accent)
        Text(this.name)
          .fontSize(9)
          .fontColor($r('sys.color.ohos_id_color_text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')

      Row() {
        Text(this.temp)
          .fontSize(14)
          .fontColor(this.dark === '1' ? bandColorDark(this.tempBand) : bandColor(this.tempBand))
          .fontWeight(FontWeight.Medium)
        Text('温').fontSize(7).fontColor($r('sys.color.ohos_id_color_text_secondary')).margin({ left: 2 })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)

      Row() {
        Text(this.fear)
          .fontSize(11)
          .fontColor(this.dark === '1' ? bandColorDark(this.fearBand) : bandColor(this.fearBand))
          .fontWeight(FontWeight.Medium)
        Text('恐').fontSize(7).fontColor($r('sys.color.ohos_id_color_text_secondary')).margin({ left: 2 })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
    }
    .width('100%')
    .height('100%')
    .padding(5)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('sys.color.comp_background_list_card'))
    .border({ width: 1, color: $r('sys.color.ohos_id_divider_color') })
    .borderRadius(6)
  }
}
