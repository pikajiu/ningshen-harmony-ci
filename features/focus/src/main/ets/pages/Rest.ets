import { tailsAt, tailThresholds } from '@ns/core';
import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { isTablet } from '@ns/core';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { router, window } from '@kit.ArkUI';
import { AningFox } from '@ns/uikit';
import { StateKeys } from '@ns/core';
import { formatClock } from '../FocusSession';
import { Haptics } from '@ns/core';
import { SoundPlayer } from '@ns/core';
import { applyStatusBar } from '@ns/core';

@Entry({ routeName: 'Rest' })
@Component
struct Rest {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State viewportWidth: number = 1440;
  @State viewportHeight: number = 0;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  @State remaining: number = 0;
  @State finished: boolean = false;
  private pageVisible: boolean = false;
  private alive: boolean = false;
  private deadline: number = 0;
  private timer: number = -1;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  aboutToAppear(): void {
    this.alive = true;
    const minutes: number = AppStorage.get<number>(StateKeys.BREAK_MINUTES) ?? 5;
    this.remaining = (minutes === 0 || minutes === 10 ? minutes : 5) * 60;
    this.deadline = Date.now() + this.remaining * 1000;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.tick();
    if (!this.finished) {
      clearInterval(this.timer);
      this.timer = setInterval((): void => { this.tick(); }, 250);
    }
    this.syncWindow();
  }

  onPageHide(): void {
    this.pageVisible = false;
    clearInterval(this.timer);
    this.syncWindow();
  }

  aboutToDisappear(): void {
    this.alive = false;
    clearInterval(this.timer);
    this.syncWindow();
  }

  private syncWindow(): void {
    window.getLastWindow(getContext(this)).then((win: window.Window): void => {
      win.setWindowKeepScreenOn(this.alive && this.pageVisible && !this.finished).catch(() => {});
    }).catch(() => {});
  }

  private tick(): void {
    if (!this.alive || !this.pageVisible || this.finished) { return; }
    // 使用截止时间计算，切到后台再回来也不会延长休息。
    this.remaining = Math.max(0, Math.ceil((this.deadline - Date.now()) / 1000));
    if (this.remaining === 0) {
      this.finished = true;
      clearInterval(this.timer);
      SoundPlayer.playChime(getContext(this));
      Haptics.light();
      this.syncWindow();
    }
  }

  @StorageProp('breakMinutes') breakMinutes: number = 5;
  @StorageProp('practiceHours') practiceHours: number = 0;
  @StorageProp('goalTotalHours') goalTotalHours: number = 500;

  private restTotalSeconds(): number {
    return (this.breakMinutes === 0 || this.breakMinutes === 10 ? this.breakMinutes : 5) * 60;
  }

  @Builder
  wideBody(): void {
    Scroll() {
      Row({ space: 64 }) {
        Stack() {
          Circle().width('100%').height('100%').fill($r('app.color.card_soft'))
          Progress({ value: Math.max(0, this.restTotalSeconds() - this.remaining),
            total: Math.max(1, this.restTotalSeconds()), type: ProgressType.Ring })
            .width('100%').height('100%').color($r('app.color.report_heat_3'))
            .backgroundColor($r('app.color.line')).style({ strokeWidth: 4 })
            .accessibilityText('休息进度')
          AningFox({ eyesOpen: false, breathing: true, foxSize: Math.min(400, (this.viewportWidth - 192) * 0.38),
            tails: tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours)) })
        }.width('46%').aspectRatio(1).constraintSize({ maxWidth: 480, maxHeight: 480 })
        Column({ space: 22 }) {
          Text(this.finished ? '休息好了' : '休息一下').fontSize(16).letterSpacing(2)
            .fontColor($r('app.color.muted'))
          Text(formatClock(this.remaining)).fontSize(160).minFontSize(72).maxFontSize(160)
            .maxLines(1).fontWeight(300).fontFeature('"tnum" on').fontColor($r('app.color.ink'))
          Text('阿凝也伸个懒腰').fontSize(24).letterSpacing(2).fontColor($r('app.color.ink'))
          Button('再学一轮').width('100%').height(60).margin({ top: 28 })
            .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
            .enabled(this.finished).clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => { router.back({ url: 'pages/Index' }); })
          Button('提前结束').width('100%').height(56)
            .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
            .border({ width: 1, color: $r('app.color.line') }).enabled(!this.finished)
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { router.back(); })
        }.layoutWeight(1).constraintSize({ maxWidth: 460 }).alignItems(HorizontalAlign.Start)
      }.width('100%').height(Math.max(this.viewportHeight, 700))
        .padding({ top: 56, bottom: 56, left: 96, right: 96 }).justifyContent(FlexAlign.Center)
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  @Builder
  tallBody(): void {
    Scroll() {
      Column({ space: 32 }) {
        Stack() {
          Circle().width('100%').height('100%').fill($r('app.color.card_soft'))
          Progress({ value: Math.max(0, this.restTotalSeconds() - this.remaining),
            total: Math.max(1, this.restTotalSeconds()), type: ProgressType.Ring })
            .width('100%').height('100%').color($r('app.color.report_heat_3'))
            .backgroundColor($r('app.color.line')).style({ strokeWidth: 4 })
            .accessibilityText('休息进度')
          AningFox({ eyesOpen: false, breathing: true, foxSize: 440,
            tails: tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours)) })
        }.width(520).height(520)
        Column({ space: 22 }) {
          Text(this.finished ? '休息好了' : '休息一下').fontSize(16).letterSpacing(2)
            .fontColor($r('app.color.muted'))
          Text(formatClock(this.remaining)).fontSize(160).minFontSize(72).maxFontSize(160)
            .maxLines(1).fontWeight(300).fontFeature('"tnum" on').fontColor($r('app.color.ink'))
          Text('阿凝也伸个懒腰').fontSize(24).letterSpacing(2).fontColor($r('app.color.ink'))
        }.width('100%').alignItems(HorizontalAlign.Center)
        Blank().layoutWeight(1)
        Row({ space: 14 }) {
          Button('再学一轮').layoutWeight(1).height(60)
            .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
            .enabled(this.finished).clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => { router.back({ url: 'pages/Index' }); })
          Button('提前结束').layoutWeight(1).height(56)
            .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
            .border({ width: 1, color: $r('app.color.line') }).enabled(!this.finished)
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { router.back(); })
        }.width('100%')
      }.width('100%').height(Math.max(this.viewportHeight, 1200))
        .padding({ top: 64, bottom: 56, left: 56, right: 56 }).justifyContent(FlexAlign.Center)
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  build() {
    Stack() {
      if (this.wide) {
        this.wideBody()
      } else if (this.tall) {
        this.tallBody()
      } else {
      Scroll() {
        Row() {
          Column({ space: 20 }) {
            Blank()
            AningFox({ eyesOpen: false, breathing: true, foxSize: 240 })
            Text(this.finished ? '休息好了' : formatClock(this.remaining))
              .fontSize(48).fontWeight(300).fontFeature('"tnum" on').fontColor($r('app.color.ink'))
            Text('阿凝也伸个懒腰').fontSize(16).fontColor($r('app.color.muted'))
            Blank()
            if (this.finished) {
              Button('再学一轮').width('100%').height(56)
                .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick(() => router.back({ url: 'pages/Index' }))
            } else {
              Button('提前结束').width('100%').height(56)
                .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => router.back())
            }
          }.width('100%').constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).height(isTablet() ? Math.max(this.viewportHeight, 720) : this.viewportHeight).padding({ top: 64, left: 24, right: 24, bottom: 36 })
        }.width('100%').justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
        .onAreaChange((_oldArea: Area, area: Area): void => {
        this.viewportHeight = Number(area.height);
      })
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
