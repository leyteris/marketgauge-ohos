/**
 * 主页面：四个 Tab（境内 / 境外 / 历史数据 / 设置）。
 * 底部导航采用 Tabs + 自定义页签（SymbolGlyph + 文字，系统默认 56vp），
 * 沉浸式背景通过 expandSafeArea 延伸，内容由组件安全区自动避让系统栏。
 */
import { Context } from '@kit.AbilityKit';
import { MarketData } from '../model/MarketModels';
import { formatGeneratedAt } from '../common/AppConstants';
import { Theme } from '../common/Theme';
import { WidgetDataBuilder } from '../common/WidgetDataBuilder';
import { MarketRepository } from '../common/MarketRepository';
import { DailyUpdater } from '../data/DailyUpdater';
import { DailyResult, RawCache } from '../data/RawModels';
import { DomesticTab } from './tabs/DomesticTab';
import { OverseasTab } from './tabs/OverseasTab';
import { HistoryTab } from './tabs/HistoryTab';
import { SettingsTab } from './tabs/SettingsTab';

@Entry
@Component
struct Index {
  @StorageProp('topAvoidPx') topAvoidPx: number = 0;
  @StorageProp('bottomAvoidPx') bottomAvoidPx: number = 0;
  @State data: MarketData | null = null;
  @State status: RawCache | null = null;
  @State currentTab: number = 0;
  @State loading: boolean = true;
  @State refreshing: boolean = false;
  @State error: string = '';
  private controller: TabsController = new TabsController();

  aboutToAppear(): void {
    this.start(false);
  }

  private getContext(): Context {
    return this.getUIContext().getHostContext() as Context;
  }

  private start(force: boolean): void {
    const ctx: Context = this.getContext();
    if (!force) {
      const cached: DailyResult | null = DailyUpdater.peek(ctx);
      if (cached !== null) {
        this.data = cached.data;
        this.status = cached.status;
        this.loading = false;
        WidgetDataBuilder.pushToWidgets(ctx, cached.data);
      } else {
        // 文件缓存不可用时，同步使用随包快照先把页面填起来，绝不进入全屏加载态。
        try {
          this.data = MarketRepository.loadBundled(ctx);
          this.status = null;
          this.loading = false;
        } catch (error) {
          this.error = (error as Error).message;
        }
      }
    }
    if (!force && this.data !== null && !DailyUpdater.needsUpdate(ctx)) {
      this.refreshing = false;
      return;
    }
    this.refreshing = true;
    this.error = '';
    const task: Promise<DailyResult> = force
      ? DailyUpdater.update(ctx) : DailyUpdater.ensureToday(ctx);
    task.then((result: DailyResult) => {
      this.data = result.data;
      this.status = result.status;
      this.loading = false;
      this.refreshing = false;
      WidgetDataBuilder.pushToWidgets(ctx, result.data);
    }, (error: Error) => {
      this.error = error.message;
      this.refreshing = false;
      this.loading = this.data === null;
      if (force && this.data !== null) {
        this.toast('更新失败，已保留原数据');
      }
    });
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 2200 });
    } catch (error) {
      // Toast 不可用时静默跳过
    }
  }

  private topPadding(): number {
    return this.getUIContext().px2vp(this.topAvoidPx);
  }

  private bottomPadding(): number {
    return this.getUIContext().px2vp(this.bottomAvoidPx);
  }

  private tabIcon(index: number): Resource {
    if (index === 0) {
      return $r('sys.symbol.building_fill');
    }
    if (index === 1) {
      return $r('sys.symbol.worldclock');
    }
    if (index === 2) {
      return $r('sys.symbol.clock');
    }
    return $r('sys.symbol.gearshape');
  }

  @Builder
  emptyTab() {
    Column().width(0).height(0)
  }

  @Builder
  tabItem(title: string, index: number) {
    Column({ space: 3 }) {
      SymbolGlyph(this.tabIcon(index))
        .fontSize(22)
        .fontColor([this.currentTab === index ? Theme.UP : Theme.TEXT_SECONDARY])
      Text(title)
        .fontSize(11)
        .fontColor(this.currentTab === index ? Theme.UP : Theme.TEXT_SECONDARY)
        .fontWeight(this.currentTab === index ? FontWeight.Medium : FontWeight.Normal)
    }
    .width(56)
    .height(46)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.currentTab = index;
      this.controller.changeIndex(index);
    })
  }

  build() {
    Column() {
      if (this.loading && this.data === null) {
        Column({ space: Theme.MD }) {
          LoadingProgress().width(44).height(44).color(Theme.UP)
          Text('正在获取行情并计算温度…')
            .fontSize(13)
            .fontColor(Theme.TEXT_SECONDARY)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.data !== null) {
        Column({ space: 6 }) {
          Row() {
            Column({ space: 2 }) {
              Text('Market Gauge')
                .fontSize(22)
                .fontColor(Theme.TEXT_PRIMARY)
                .fontWeight(FontWeight.Medium)
              Text('A 股 / 债券 / 港股 / 美股 / 纳斯达克 · 日更')
                .fontSize(11)
                .fontColor(Theme.TEXT_SECONDARY)
            }
            .alignItems(HorizontalAlign.Start)
            Blank()
            if (this.refreshing) {
              Row({ space: 4 }) {
                LoadingProgress().width(12).height(12).color(Theme.UP)
                Text('更新中')
                  .fontSize(10)
                  .fontColor(Theme.TEXT_SECONDARY)
              }
              .alignItems(VerticalAlign.Center)
              .margin({ right: Theme.SM })
            }
            Column({ space: 2 }) {
              Text('数据生成')
                .fontSize(10)
                .fontColor(Theme.TEXT_TERTIARY)
              Text(formatGeneratedAt(this.data.generated_at).slice(5))
                .fontSize(12)
                .fontColor(Theme.TEXT_PRIMARY)
                .fontWeight(FontWeight.Medium)
            }
            .padding({ left: Theme.MD, right: Theme.MD, top: 6, bottom: 6 })
            .backgroundColor(Theme.SURFACE)
            .border({ width: 1, color: Theme.DIVIDER })
            .borderRadius(Theme.RADIUS_SM)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding({ left: Theme.LG, right: Theme.LG, top: Theme.MD, bottom: Theme.MD })
        .backgroundColor(Theme.SURFACE)
        .border({ width: { bottom: 1 }, color: Theme.DIVIDER })

        // 悬浮胶囊 Tab Bar：Tabs 保留页面状态，原生页签留空透明，
        // 自绘胶囊浮在底部安全区上方（鸿蒙 HDS 悬浮页签视觉）。
        Stack({ alignContent: Alignment.Bottom }) {
          Tabs({ barPosition: BarPosition.End, controller: this.controller }) {
            TabContent() {
              DomesticTab({ data: this.data })
            }.tabBar(this.emptyTab())

            TabContent() {
              OverseasTab({ data: this.data })
            }.tabBar(this.emptyTab())

            TabContent() {
              HistoryTab({ data: this.data })
            }.tabBar(this.emptyTab())

            TabContent() {
              SettingsTab({
                data: this.data,
                status: this.status,
                onRefresh: () => {
                  this.start(true);
                  this.toast('正在更新数据');
                }
              })
            }.tabBar(this.emptyTab())
          }
          .width('100%')
          .height('100%')
          .barHeight(72)
          .barBackgroundColor(Color.Transparent)
          .onChange((index: number) => {
            this.currentTab = index;
          })

          Row() {
            Row() {
              this.tabItem('境内', 0)
              this.tabItem('境外', 1)
              this.tabItem('历史', 2)
              this.tabItem('设置', 3)
            }
            .width('100%')
            .height(58)
            .justifyContent(FlexAlign.SpaceAround)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 8, right: 8 })
            .backgroundColor(Theme.SURFACE)
            .borderRadius(32)
            .shadow({ radius: 24, color: '#26000000', offsetY: 6 })
          }
          .width('100%')
          .padding({ left: 24, right: 24, bottom: Theme.MD })
          .hitTestBehavior(HitTestMode.Transparent)
        }
        .width('100%')
        .layoutWeight(1)
      } else {
        Column({ space: Theme.MD }) {
          Text('数据加载失败')
            .fontSize(18)
            .fontColor(Theme.TEXT_PRIMARY)
          Text(this.error)
            .fontSize(12)
            .fontColor(Theme.TEXT_SECONDARY)
          Button('重试')
            .fontSize(14)
            .fontColor(Color.White)
            .backgroundColor(Theme.UP)
            .onClick(() => {
              this.start(false);
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.BG)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .padding({ top: this.topPadding(), bottom: this.bottomPadding() })
  }
}
