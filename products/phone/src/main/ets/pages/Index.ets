import { LineIcon } from '@ns/uikit';
import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY, BREAKPOINT_KEY, BREAKPOINT_SM, BREAKPOINT_LG } from '@ns/core';
// 注册各功能模块里的命名路由页面
import '@ns/focus/src/main/ets/pages/Focus';
import '@ns/focus/src/main/ets/pages/Done';
import '@ns/focus/src/main/ets/pages/Rest';
import '@ns/focus/src/main/ets/pages/NewTail';
import '@ns/focus/src/main/ets/pages/MemoryCard';
import '@ns/practice/src/main/ets/pages/FoxBook';
import '@ns/practice/src/main/ets/pages/Leave';
import '@ns/practice/src/main/ets/pages/Decor';
import '@ns/report/src/main/ets/pages/Report';
import '@ns/settings/src/main/ets/pages/Policy';
import '@ns/settings/src/main/ets/pages/Onboarding';
import '@ns/shop/src/main/ets/pages/Shop';
import '@ns/companion/src/main/ets/pages/CompanionPage';
import '@ns/companion/src/main/ets/pages/CompanionWeeklyPage';
import { Stones, WidgetSync, CompanionStore } from '@ns/data';
import { StudyStore } from '@ns/data';
import { FoxArchive } from '@ns/data';
import { applyStatusBar, Routes } from '@ns/core';
import { router } from '@kit.ArkUI';
import { PracticeView } from '@ns/practice';
import { MeView } from '@ns/settings';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { LeaveBook } from '@ns/data';
import { initAppState, resetTodayIfNewDay, StateKeys, todayKey } from '@ns/core';
import { HomeView } from '@ns/home';

initAppState();

interface TabItem {
  title: string;
}

@Entry
@Component
struct Index {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @StorageProp(StateKeys.STONES) stones: number = 0;
  @StorageProp(BREAKPOINT_KEY) breakpoint: string = BREAKPOINT_SM;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  @StorageLink('pendingFocus') @Watch('consumePendingFocus') pendingFocus: boolean = false;
  @StorageLink('pendingCompanion') @Watch('consumePendingCompanion') pendingCompanion: boolean = false;
  @State ready: boolean = false;

  private consumePendingCompanion(): void {
    if (!this.ready || !this.pendingCompanion ||
      AppStorage.get<boolean>(StateKeys.ONBOARDED) !== true) { return; }
    this.pendingCompanion = false;
    const current: router.RouterState = router.getState();
    if (current.name === 'Companion' || current.path === 'pages/CompanionPage') { return; }
    router.pushNamedRoute({ name: Routes.COMPANION }).catch((e: Object): void => {
      hilog.error(0x0000, 'Index', '打开案前同桌失败：%{public}s', String(e));
    });
  }

  private consumePendingFocus(): void {
    // 等待初始化和引导；热启动由 StorageLink 变化触发。
    if (!this.ready || !this.pendingFocus ||
      AppStorage.get<boolean>(StateKeys.ONBOARDED) !== true) { return; }
    this.pendingFocus = false;
    const current: router.RouterState = router.getState();
    if (current.name === 'Focus' || current.path === 'pages/Focus') { return; }
    router.pushNamedRoute({ name: Routes.FOCUS }).catch((e: Object): void => {
      hilog.error(0x0000, 'Index', '打开专注页失败：%{public}s', String(e));
    });
  }
  private starting: boolean = false;

  @State currentIndex: number = 0;
  @State pickerVisible: boolean = false;
  private tabsController: TabsController = new TabsController();
  private tabs: TabItem[] = [{ title: '学习' }, { title: '修行' }, { title: '我的' }];

  onBackPress(): boolean {
    if (this.pickerVisible) {
      this.pickerVisible = false;
      return true;
    }
    return false;
  }

  @Builder
  tabBar(index: number, title: string) {
    Column({ space: 6 }) {
      Text(title)
        .fontSize(14)
        .fontWeight(this.currentIndex === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentIndex === index ? $r('app.color.ink') : $r('app.color.muted'))
      // 选中的标签下方一条短墨线；不用小红点
      Row()
        .width(16)
        .height(2)
        .borderRadius(1)
        .backgroundColor(this.currentIndex === index ? $r('app.color.ink') : Color.Transparent)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  private async startApp(): Promise<void> {
    if (this.starting) { return; }
    this.starting = true;
    await StudyStore.init(getContext(this));
    await FoxArchive.init(getContext(this));
    resetTodayIfNewDay();
    await WidgetSync.push(getContext(this));
    if (AppStorage.get<boolean>(StateKeys.ONBOARDED) !== true) {
      router.replaceNamedRoute({ name: Routes.ONBOARDING });
    } else {
      await LeaveBook.refundStudiedLeave();
      await LeaveBook.checkIdleDecay(todayKey(new Date()));
      // 灵石上线时给每位用户一次开张礼（只发一次）
      Stones.grantWelcome();
      CompanionStore.load(getContext(this));
      await WidgetSync.push(getContext(this));
      this.ready = true;
      this.consumePendingFocus();
      this.consumePendingCompanion();
    }
    this.starting = false;
  }

  private startAppSafely(): void {
    this.startApp().catch((e: Object): void => {
      this.starting = false;
      hilog.error(0x0000, 'Index', '启动失败：%{public}s', String(e));
    });
  }

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.startAppSafely();
  }

  private selectTab(index: number): void {
    this.currentIndex = index;
    this.tabsController.changeIndex(index);
  }

  @Builder
  wideSidebar(): void {
    Column({ space: 12 }) {
      Stack() {
        LineIcon({ d: 'M7 12 L11 3 L17 11 Z M33 12 L29 3 L23 11 Z M6 11 L34 11 L21.5 30 Q20 32 18.5 30 Z',
          iconSize: 30, box: 40, color: $r('app.color.on_ink'), filled: true })
        LineIcon({ d: 'M20 13 Q21.5 16 20 19 Q18.5 16 20 13 Z', iconSize: 30, box: 40,
          color: $r('app.color.cinnabar'), filled: true })
      }.width(48).height(48).borderRadius(14).backgroundColor($r('app.color.ink')).margin({ bottom: 28 })
      ForEach(this.tabs, (item: TabItem, index: number): void => {
        Button({ type: ButtonType.Normal }) {
          Column({ space: 6 }) {
            LineIcon({
              d: index === 0 ?
                'M4 5.5 C4 4.7 4.7 4 5.5 4 H11 V20 H5.5 C4.7 20 4 19.3 4 18.5 Z M20 5.5 C20 4.7 19.3 4 18.5 4 H13 V20 H18.5 C19.3 20 20 19.3 20 18.5 Z' :
                (index === 1 ? 'M12 20 C7.5 20 4 17.6 4 14.5 C6.6 14.5 9 15.5 12 18 C15 15.5 17.4 14.5 20 14.5 C20 17.6 16.5 20 12 20 Z M12 18 C10 15.8 9 13.4 9 10.8 C9 8 10.2 5.6 12 4 C13.8 5.6 15 8 15 10.8 C15 13.4 14 15.8 12 18 Z' :
                  'M15.8 8.5 C15.8 10.6 14.1 12.3 12 12.3 C9.9 12.3 8.2 10.6 8.2 8.5 C8.2 6.4 9.9 4.7 12 4.7 C14.1 4.7 15.8 6.4 15.8 8.5 Z M4.5 20 C5.4 16.4 8.4 14.4 12 14.4 C15.6 14.4 18.6 16.4 19.5 20'),
              iconSize: 24,
              color: this.currentIndex === index ? $r('app.color.on_ink') : $r('app.color.muted')
            })
            Text(item.title).fontSize(14)
              .fontColor(this.currentIndex === index ? $r('app.color.on_ink') : $r('app.color.muted'))
          }
        }.width(72).height(72).borderRadius(20)
          .backgroundColor(this.currentIndex === index ? $r('app.color.ink') : $r('app.color.paper'))
          .accessibilityText(`${item.title}${this.currentIndex === index ? '，已选中' : ''}`)
          .onClick((): void => { this.selectTab(index); })
      }, (item: TabItem): string => item.title)
      Blank()
      LineIcon({ d: 'M12 3 L20 12 L12 21 L4 12 Z', iconSize: 20, color: $r('app.color.stone_text') })
      Text(`${this.stones}`).fontSize(13).fontColor($r('app.color.stone_text'))
      Text('灵石').fontSize(12).fontColor($r('app.color.muted'))
    }.width(104).height('100%').padding({ top: 36, bottom: 32 })
      .border({ width: { right: 1 }, color: $r('app.color.line') })
  }

  build() {
    Stack() {
      if (this.ready) {
        if (this.wide || this.tall) {
        Row() {
          this.wideSidebar()
          Tabs({ controller: this.tabsController, index: this.currentIndex }) {
            TabContent() {
              HomeView({ pickerVisible: $pickerVisible, onOpenPractice: (): void => { this.selectTab(1); } })
            }
            TabContent() { PracticeView() }
            TabContent() { MeView() }
          }.layoutWeight(1).height('100%').barHeight(0).scrollable(false).animationDuration(0)
            .onChange((index: number): void => { this.currentIndex = index; })
        }.width('100%').height('100%')
        } else {
        Tabs({ barPosition: this.breakpoint === BREAKPOINT_LG ? BarPosition.Start : BarPosition.End, controller: this.tabsController, index: this.currentIndex }) {
          TabContent() {
            HomeView({ pickerVisible: $pickerVisible, onOpenPractice: () => {
              this.currentIndex = 1;
              this.tabsController.changeIndex(1);
            } })
          }
          .tabBar(this.tabBar(0, this.tabs[0].title))

          TabContent() {
            PracticeView()
          }
          .tabBar(this.tabBar(1, this.tabs[1].title))

          TabContent() {
            MeView()
          }
          .tabBar(this.tabBar(2, this.tabs[2].title))
        }
        .vertical(this.breakpoint === BREAKPOINT_LG)
        .barWidth(this.breakpoint === BREAKPOINT_LG ? 96 : '100%')
        // 侧栏时三个标签聚在中间，不平分整列高度
        .barHeight(this.breakpoint === BREAKPOINT_LG ? 264 : 76)
        .barBackgroundColor($r('app.color.paper'))
        .divider({ strokeWidth: 1, color: $r('app.color.line') })
        .scrollable(false)
        .animationDuration(0)

        .onChange((index: number) => {
          this.currentIndex = index;
        })
        }
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}

