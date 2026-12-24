import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar } from '@ns/core';
import { router, promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { todayKey } from '@ns/core';
import { LeaveBook, leaveDates } from '@ns/data';

@Entry({ routeName: 'Leave' })
@Component
struct Leave {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  @State balance: number = 0;
  @State count: number = 1;
  @State tomorrow: boolean = false;
  @State today: string = '';
  @State upcoming: string[] = [];
  @State busy: boolean = true;
  private weekdays: string[] = ['日', '一', '二', '三', '四', '五', '六'];

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.load().catch((e: Object): void => {
      this.log(e);
    });
  }

  private log(e: Object): void {
    hilog.error(0x0000, 'LeaveBook', '请假页面处理失败：%{public}s', String(e));
    this.busy = false;
  }

  private async load(): Promise<void> {
    this.busy = true;
    await LeaveBook.refundStudiedLeave();
    this.today = todayKey(new Date());
    this.balance = await LeaveBook.available();
    this.count = Math.max(1, Math.min(this.count, this.balance));
    this.upcoming = leaveDates().filter((day: string): boolean => day >= this.today);
    this.busy = false;
  }

  private dateFor(day: string): Date {
    const parts: string[] = day.split('-');
    return new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
  }

  private dateLabel(day: string): string {
    const date: Date = this.dateFor(day);
    return `${date.getMonth() + 1} 月 ${date.getDate()} 日`;
  }

  private rowLabel(day: string): string {
    return `${this.dateLabel(day)} · 周${this.weekdays[this.dateFor(day).getDay()]}`;
  }

  private async request(): Promise<void> {
    if (this.busy || this.balance === 0) {
      return;
    }
    this.busy = true;
    try {
      const start: Date = new Date();
      if (this.tomorrow) {
        start.setDate(start.getDate() + 1);
      }
      const before: string[] = leaveDates();
      if (await LeaveBook.requestLeave(todayKey(start), this.count)) {
        const added: string[] = leaveDates().filter((day: string): boolean => before.indexOf(day) < 0);
        if (added.length > 0) {
          promptAction.showToast({ message: `已请假到 ${this.dateLabel(added[added.length - 1])}` });
        }
      } else {
        promptAction.showToast({ message: '可用假期不足，请重新选择' });
      }
      await this.load();
    } catch (e) {
      this.log(e);
    } finally {
      this.busy = false;
    }
  }

  private cancel(day: string): void {
    if (this.busy) {
      return;
    }
    LeaveBook.cancelLeave(day);
    this.load().catch((e: Object): void => {
      this.log(e);
    });
  }

  @Builder
  segment(label: string, tomorrow: boolean) {
    Button(label, { type: ButtonType.Normal })
      .layoutWeight(1).height(44).borderRadius(12).fontSize(15)
      .backgroundColor(this.tomorrow === tomorrow ? $r('app.color.ink') : $r('app.color.card_soft'))
      .fontColor(this.tomorrow === tomorrow ? $r('app.color.on_ink') : $r('app.color.muted'))
      .accessibilityText(`${label}${this.tomorrow === tomorrow ? '，已选中' : ''}`)
      .enabled(!this.busy)
      .onClick(() => {
        this.tomorrow = tomorrow;
      })
  }

  private plannedDates(): string[] {
    const dates: string[] = [];
    if (this.today.length === 0) { return dates; }
    const start: Date = this.dateFor(this.today);
    if (this.tomorrow) { start.setDate(start.getDate() + 1); }
    const existing: string[] = leaveDates();
    while (dates.length < this.count) {
      const day: string = todayKey(start);
      if (existing.indexOf(day) < 0) { dates.push(day); }
      start.setDate(start.getDate() + 1);
    }
    return dates;
  }
  @Builder
  wideHeader() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回').onClick((): void => { router.back(); })
      Text('假期请假').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
      Blank()
      
    }.width('100%')
  }
  @Builder
  wideBody() {
    Column({ space: 28 }) {
      this.wideHeader()
      Row({ space: 24 }) {
        Column() {
            Column({ space: 12 }) {
              Text('可请假').fontSize(14).fontColor($r('app.color.on_ink_muted'))
              Text(`${this.balance} 天`).fontSize(72).fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.on_ink'))
              Text('每学满 10 小时换 1 天假，最多存 7 天。请假那天不算断签，也不会让尾巴变暗。')
                .fontSize(14).lineHeight(24).fontColor($r('app.color.on_ink_muted'))
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.ink')).borderRadius(24)
        }.width('26%')
        Scroll() {
            Column({ space: 20 }) {
              Text('从哪天开始').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              Row({ space: 4 }) {
                this.segment('今天', false)
                this.segment('明天', true)
              }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(16)
              Row({ space: 20 }) {
                Text('请假天数').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                Button('−', { type: ButtonType.Normal }).width(48).height(48).borderRadius(12)
                  .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink')).fontSize(22)
                  .accessibilityText('减少一天假期').stateEffect(false)
                  .opacity(this.count > 1 && !this.busy ? 1 : 0.4)
                  .enabled(this.count > 1 && !this.busy)
                  .onClick((): void => {
                  if (this.busy || this.count <= 1) { return; }
                  this.count = Math.max(1, this.count - 1);
                })
                Text(`${this.count}`).fontSize(20).fontColor($r('app.color.ink'))
                  .accessibilityText(`${this.count} 天`)
                Button('+', { type: ButtonType.Normal }).width(48).height(48).borderRadius(12)
                  .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink')).fontSize(22)
                  .accessibilityText('增加一天假期').stateEffect(false)
                  .opacity(this.count < this.balance && !this.busy ? 1 : 0.4)
                  .enabled(this.count < this.balance && !this.busy)
                  .onClick((): void => {
                  if (this.busy || this.count >= this.balance) { return; }
                  this.count = Math.min(this.balance, this.count + 1);
                })
              }.width('100%')
              Text('这几天').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.plannedDates(), (day: string): void => {
                  Text(this.rowLabel(day)).fontSize(13).fontColor($r('app.color.muted')).padding(10)
                    .backgroundColor($r('app.color.card_soft')).borderRadius(12).margin(4)
                }, (day: string): string => day)
              }.width('100%')
              Button(this.busy ? '正在提交…' : `请 ${this.count} 天假`, { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                .stateEffect(false).opacity(this.balance > 0 && !this.busy ? 1 : 0.4)
                .accessibilityText(this.busy ? '正在提交请假' :
                  (this.balance > 0 ? `请 ${this.count} 天假` : '没有可用假期'))
                .enabled(this.balance > 0 && !this.busy)
                .onClick((): void => {
                this.request().catch((e: Object): void => {
                  this.log(e);
                });
              })
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
        }.layoutWeight(1).height('100%').scrollBar(BarState.Off).align(Alignment.Top)
        Scroll() {
            Column({ space: 8 }) {
              Text('已请的假期').fontSize(16).fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink')).margin({ bottom: 8 })
              if (this.upcoming.length === 0) {
                Text('还没有请假').fontSize(14).fontColor($r('app.color.muted')).padding({ top: 12, bottom: 12 })
              } else {
                ForEach(this.upcoming, (day: string): void => {
                  Row({ space: 12 }) {
                    Text(this.rowLabel(day)).fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                    if (day > this.today) {
                      Button('取消', { type: ButtonType.Normal }).height(48)
                        .backgroundColor($r('app.color.card')).fontColor($r('app.color.cinnabar_text'))
                        .accessibilityText(`取消 ${this.dateLabel(day)} 的假期`).enabled(!this.busy)
                        .onClick((): void => {
                        this.cancel(day);
                      })
                    } else {
                      Text('今天').fontSize(14).fontColor($r('app.color.muted'))
                    }
                  }.width('100%').constraintSize({ minHeight: 48 })
                  Divider().color($r('app.color.line'))
                }, (day: string): string => day)
              }
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
        }.width('30%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      }.width('100%').layoutWeight(1).alignItems(VerticalAlign.Top)
    }.width('100%').height('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor($r('app.color.paper'))
  }


  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 28 }) {
        this.wideHeader()
        Column({ space: 24 }) {
          Column() {
            Row({ space: 24 }) {
              Text('可请假').fontSize(14).fontColor($r('app.color.on_ink_muted'))
              Text(`${this.balance} 天`).fontSize(60).fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.on_ink'))
              Text('每学满 10 小时换 1 天假，最多存 7 天。请假那天不算断签，也不会让尾巴变暗。')
                .layoutWeight(1).fontSize(14).lineHeight(24).fontColor($r('app.color.on_ink_muted'))
            }.width('100%').alignItems(VerticalAlign.Center).padding(28)
              .backgroundColor($r('app.color.ink')).borderRadius(24)
          }.width('100%')
          Column() {
            Column({ space: 20 }) {
              Text('从哪天开始').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              Row({ space: 4 }) {
                this.segment('今天', false)
                this.segment('明天', true)
              }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(16)
              Row({ space: 20 }) {
                Text('请假天数').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                Button('−', { type: ButtonType.Normal }).width(48).height(48).borderRadius(12)
                  .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink')).fontSize(22)
                  .accessibilityText('减少一天假期').stateEffect(false)
                  .opacity(this.count > 1 && !this.busy ? 1 : 0.4)
                  .enabled(this.count > 1 && !this.busy)
                  .onClick((): void => {
                  if (this.busy || this.count <= 1) { return; }
                  this.count = Math.max(1, this.count - 1);
                })
                Text(`${this.count}`).fontSize(20).fontColor($r('app.color.ink'))
                  .accessibilityText(`${this.count} 天`)
                Button('+', { type: ButtonType.Normal }).width(48).height(48).borderRadius(12)
                  .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink')).fontSize(22)
                  .accessibilityText('增加一天假期').stateEffect(false)
                  .opacity(this.count < this.balance && !this.busy ? 1 : 0.4)
                  .enabled(this.count < this.balance && !this.busy)
                  .onClick((): void => {
                  if (this.busy || this.count >= this.balance) { return; }
                  this.count = Math.min(this.balance, this.count + 1);
                })
              }.width('100%')
              Text('这几天').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.plannedDates(), (day: string): void => {
                  Text(this.rowLabel(day)).fontSize(13).fontColor($r('app.color.muted')).padding(10)
                    .backgroundColor($r('app.color.card_soft')).borderRadius(12).margin(4)
                }, (day: string): string => day)
              }.width('100%')
              Button(this.busy ? '正在提交…' : `请 ${this.count} 天假`, { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                .stateEffect(false).opacity(this.balance > 0 && !this.busy ? 1 : 0.4)
                .accessibilityText(this.busy ? '正在提交请假' :
                  (this.balance > 0 ? `请 ${this.count} 天假` : '没有可用假期'))
                .enabled(this.balance > 0 && !this.busy)
                .onClick((): void => {
                this.request().catch((e: Object): void => {
                  this.log(e);
                });
              })
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
          }.width('100%')
          Column() {
            Column({ space: 8 }) {
              Text('已请的假期').fontSize(16).fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink')).margin({ bottom: 8 })
              if (this.upcoming.length === 0) {
                Text('还没有请假').fontSize(14).fontColor($r('app.color.muted')).padding({ top: 12, bottom: 12 })
              } else {
                ForEach(this.upcoming, (day: string): void => {
                  Row({ space: 12 }) {
                    Text(this.rowLabel(day)).fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                    if (day > this.today) {
                      Button('取消', { type: ButtonType.Normal }).height(48)
                        .backgroundColor($r('app.color.card')).fontColor($r('app.color.cinnabar_text'))
                        .accessibilityText(`取消 ${this.dateLabel(day)} 的假期`).enabled(!this.busy)
                        .onClick((): void => {
                        this.cancel(day);
                      })
                    } else {
                      Text('今天').fontSize(14).fontColor($r('app.color.muted'))
                    }
                  }.width('100%').constraintSize({ minHeight: 48 })
                  Divider().color($r('app.color.line'))
                }, (day: string): string => day)
              }
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
          }.width('100%')
        }.width('100%')
      }.width('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
    }.width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor($r('app.color.paper'))
  }

  build() {
    if (this.wide) {
      this.wideBody()
    } else if (this.tall) {
      this.tallBody()
    } else {
    Stack() {
      Scroll() {
        Row() {
          Column({ space: 20 }) {
            Row({ space: 8 }) {
              Button('←', { type: ButtonType.Normal }).width(48).height(48).fontSize(26)
                .backgroundColor($r('app.color.paper')).fontColor($r('app.color.ink'))
                .accessibilityText('返回').onClick(() => {
                router.back();
              })
              Text('假期请假').fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            }.width('100%')
            Column({ space: 12 }) {
              Text('可请假').fontSize(14).fontColor($r('app.color.muted'))
              Text(`${this.balance} 天`).fontSize(36).fontWeight(300)
                .fontColor($r('app.color.ink'))
              Text('每学满 10 小时换 1 天假，最多存 7 天。请假那天不算断签，也不会让尾巴变暗。')
                .fontSize(14).lineHeight(24).fontColor($r('app.color.muted'))
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
            Column({ space: 20 }) {
              Text('从哪天开始').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              Row({ space: 4 }) {
                this.segment('今天', false)
                this.segment('明天', true)
              }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(16)
              Row({ space: 20 }) {
                Text('请假天数').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                Button('−', { type: ButtonType.Normal }).width(48).height(48).borderRadius(12)
                  .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink')).fontSize(22)
                  .accessibilityText('减少一天假期').stateEffect(false)
                  .opacity(this.count > 1 && !this.busy ? 1 : 0.4)
                  .enabled(this.count > 1 && !this.busy)
                  .onClick(() => {
                  if (this.busy || this.count <= 1) { return; }
                  this.count = Math.max(1, this.count - 1);
                })
                Text(`${this.count}`).fontSize(20).fontColor($r('app.color.ink'))
                  .accessibilityText(`${this.count} 天`)
                Button('+', { type: ButtonType.Normal }).width(48).height(48).borderRadius(12)
                  .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink')).fontSize(22)
                  .accessibilityText('增加一天假期').stateEffect(false)
                  .opacity(this.count < this.balance && !this.busy ? 1 : 0.4)
                  .enabled(this.count < this.balance && !this.busy)
                  .onClick(() => {
                  if (this.busy || this.count >= this.balance) { return; }
                  this.count = Math.min(this.balance, this.count + 1);
                })
              }.width('100%')
              Button(this.busy ? '正在提交…' : `请 ${this.count} 天假`, { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                .stateEffect(false).opacity(this.balance > 0 && !this.busy ? 1 : 0.4)
                .accessibilityText(this.busy ? '正在提交请假' :
                  (this.balance > 0 ? `请 ${this.count} 天假` : '没有可用假期'))
                .enabled(this.balance > 0 && !this.busy)
                .onClick(() => {
                this.request().catch((e: Object): void => {
                  this.log(e);
                });
              })
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
            Column({ space: 8 }) {
              Text('已请的假期').fontSize(16).fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink')).margin({ bottom: 8 })
              if (this.upcoming.length === 0) {
                Text('还没有请假').fontSize(14).fontColor($r('app.color.muted')).padding({ top: 12, bottom: 12 })
              } else {
                ForEach(this.upcoming, (day: string) => {
                  Row({ space: 12 }) {
                    Text(this.rowLabel(day)).fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                    if (day > this.today) {
                      Button('取消', { type: ButtonType.Normal }).height(48)
                        .backgroundColor($r('app.color.card')).fontColor($r('app.color.cinnabar_text'))
                        .accessibilityText(`取消 ${this.dateLabel(day)} 的假期`).enabled(!this.busy)
                        .onClick(() => {
                        this.cancel(day);
                      })
                    } else {
                      Text('今天').fontSize(14).fontColor($r('app.color.muted'))
                    }
                  }.width('100%').constraintSize({ minHeight: 48 })
                  Divider().color($r('app.color.line'))
                }, (day: string): string => day)
              }
            }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').alignItems(HorizontalAlign.Start)
            .padding({ top: 48, left: 24, right: 24, bottom: 36 })

        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
