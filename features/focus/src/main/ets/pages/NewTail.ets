import { hilog } from '@kit.PerformanceAnalysisKit';
import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { isTablet } from '@ns/core';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar, Routes } from '@ns/core';
import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { SoundPlayer } from '@ns/core';
import { AningFox } from '@ns/uikit';
import { tailName } from '@ns/core';
import { SessionResult, loadLastSession } from '@ns/core';

@Entry({ routeName: 'NewTail' })
@Component
struct NewTail {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State viewportWidth: number = 1440;
  @State viewportHeight: number = 0;
  @StorageProp('darkMode') darkMode: boolean = false;
  @State result: SessionResult | undefined = undefined;
  @State visibleTails: number = 1;
  @State glowOpacity: number = 0;
  @State textOpacity: number = 0;
  private glowTimer: number = -1;
  private bloomTimer: number = -1;
  private textTimer: number = -1;

  private context: common.UIAbilityContext | undefined = undefined;
  private statusTimer: number = -1;

  aboutToAppear(): void {
    this.context = getContext(this) as common.UIAbilityContext;
    this.scheduleStatusBar();
    const result: SessionResult | undefined = loadLastSession();
    this.result = result;
    if (result === undefined) {
      return;
    }
    this.visibleTails = result.tailsBefore;
    this.glowTimer = setTimeout(() => {
      animateTo({ duration: 2400, curve: Curve.EaseOut }, () => {
        // 光晕仅以极低透明度出现，避免变成实心金色圆盘。
        this.glowOpacity = 0.08;
      });
    }, 200);
    this.bloomTimer = setTimeout(() => {
      this.visibleTails = result.tailsAfter;
    }, 400);
    this.textTimer = setTimeout(() => {
      SoundPlayer.playChime(getContext(this));
      animateTo({ duration: 800, curve: Curve.EaseOut }, () => {
        this.textOpacity = 1;
      });
    }, 1900);
  }

  aboutToDisappear(): void {
    clearTimeout(this.statusTimer);
    applyStatusBar(getContext(this), this.darkMode);
    clearTimeout(this.glowTimer);
    clearTimeout(this.bloomTimer);
    clearTimeout(this.textTimer);
  }

  private tailNumber(): string {
    const result: SessionResult | undefined = this.result;
    return tailName(result === undefined ? 1 : result.tailsAfter).replace('尾', '');
  }

  private hours(): number {
    const result: SessionResult | undefined = this.result;
    return result === undefined ? 0 : Math.round(result.practiceHoursAfter);
  }

  onPageShow(): void {
    this.scheduleStatusBar();
  }

  onPageHide(): void {
    clearTimeout(this.statusTimer);
    applyStatusBar(getContext(this), this.darkMode);
  }

  private scheduleStatusBar(): void {
    clearTimeout(this.statusTimer);
    // 等待页面挂载及上一页的窗口恢复操作完成。
    this.statusTimer = setTimeout((): void => {
      applyStatusBar(getContext(this), true);
    }, 0);
  }

  private tailSegments: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9];

  @Builder
  wideBody(): void {
    Scroll() {
      Row({ space: 48 }) {
        Stack() {
          Circle().width('100%').height('100%').fill($r('app.color.night_gold'))
            .blur(64).opacity(this.glowOpacity).hitTestBehavior(HitTestMode.None)
          Stack() {
            AningFox({ foxSize: Math.min(410, (this.viewportWidth - 192) * 0.35), night: true, tails: this.visibleTails, eyesOpen: false, growTail: true })
          }.width('78%').aspectRatio(1).backgroundColor($r('app.color.night_card')).borderRadius(220)
            .border({ width: 1, color: $r('app.color.night_line') })
        }.width('49%').aspectRatio(1).constraintSize({ maxWidth: 600, maxHeight: 600 })
        Column({ space: 18 }) {
          if (this.result !== undefined) {
            Column({ space: 18 }) {
              Text(`第 ${this.tailNumber()} 尾`).fontSize(16).letterSpacing(4)
                .fontColor($r('app.color.night_gold'))
              Text(`修得第${this.tailNumber()}尾`).fontSize(64).fontWeight(FontWeight.Bold).letterSpacing(8)
                .fontColor($r('app.color.night_text'))
              Text(`与阿凝静坐 ${this.hours()} 小时`).fontSize(18).fontColor($r('app.color.night_muted'))
              Row({ space: 6 }) {
                ForEach(this.tailSegments, (segment: number) => {
                  Column().height(6).layoutWeight(1).borderRadius(3)
                    .backgroundColor(segment < this.visibleTails ? $r('app.color.night_text') :
                      (segment === this.visibleTails ? $r('app.color.night_gold') : $r('app.color.night_line')))
                }, (segment: number): string => segment.toString())
              }.width('100%').margin({ top: 10 }).accessibilityText(`已修得 ${this.visibleTails} 尾`)
            }.width('100%').alignItems(HorizontalAlign.Start).opacity(this.textOpacity)
            Button('收下纪念卡', { type: ButtonType.Capsule }).width('100%').height(60).margin({ top: 36 })
              .backgroundColor($r('app.color.night_text')).fontColor($r('app.color.night'))
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => { router.replaceNamedRoute({ name: Routes.MEMORY_CARD }).catch((e: Object): void => {
                  hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
                }); })
            Button('去狐谱看看', { type: ButtonType.Capsule }).width('100%').height(56)
              .backgroundColor($r('app.color.night_card')).fontColor($r('app.color.night_text'))
              .border({ width: 1, color: $r('app.color.night_line') }).enabled(this.result.tailsAfter === 9)
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => { router.replaceNamedRoute({ name: Routes.FOX_BOOK }).catch((e: Object): void => {
                  hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
                }); })
          } else {
            Text('暂无新尾记录').fontColor($r('app.color.night_muted'))
          }
          Button('完成', { type: ButtonType.Capsule }).width('100%').height(52)
            .backgroundColor(Color.Transparent).fontColor($r('app.color.night_muted'))
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { router.back(); })
        }.layoutWeight(1).constraintSize({ maxWidth: 440 }).alignItems(HorizontalAlign.Start)
      }.width('100%').height(Math.max(this.viewportHeight, 760))
        .padding({ top: 56, bottom: 56, left: 96, right: 96 }).justifyContent(FlexAlign.Center)
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  @Builder
  tallBody(): void {
    Scroll() {
      Column({ space: 28 }) {
        Stack() {
          Circle().width('100%').height('100%').fill($r('app.color.night_gold'))
            .blur(64).opacity(this.glowOpacity).hitTestBehavior(HitTestMode.None)
          Stack() {
            AningFox({ foxSize: 448, night: true, tails: this.visibleTails, eyesOpen: false, growTail: true })
          }.width(480).height(480).backgroundColor($r('app.color.night_card')).borderRadius(220)
            .border({ width: 1, color: $r('app.color.night_line') })
        }.width(620).height(620)
        Column({ space: 18 }) {
          if (this.result !== undefined) {
            Column({ space: 18 }) {
              Text(`第 ${this.tailNumber()} 尾`).fontSize(16).letterSpacing(4)
                .fontColor($r('app.color.night_gold'))
              Text(`修得第${this.tailNumber()}尾`).fontSize(64).fontWeight(FontWeight.Bold).letterSpacing(8)
                .fontColor($r('app.color.night_text'))
              Text(`与阿凝静坐 ${this.hours()} 小时`).fontSize(18).fontColor($r('app.color.night_muted'))
              Row({ space: 6 }) {
                ForEach(this.tailSegments, (segment: number): void => {
                  Column().height(6).layoutWeight(1).borderRadius(3)
                    .backgroundColor(segment < this.visibleTails ? $r('app.color.night_text') :
                      (segment === this.visibleTails ? $r('app.color.night_gold') : $r('app.color.night_line')))
                }, (segment: number): string => segment.toString())
              }.width('100%').margin({ top: 10 }).accessibilityText(`已修得 ${this.visibleTails} 尾`)
            }.width('100%').alignItems(HorizontalAlign.Center).opacity(this.textOpacity)
            Blank().layoutWeight(1)
            Row({ space: 14 }) {
            Button('收下纪念卡', { type: ButtonType.Capsule }).layoutWeight(1).height(60)
              .backgroundColor($r('app.color.night_text')).fontColor($r('app.color.night'))
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => { router.replaceNamedRoute({ name: Routes.MEMORY_CARD }).catch((e: Object): void => {
                  hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
                }); })
            Button('去狐谱看看', { type: ButtonType.Capsule }).layoutWeight(1).height(56)
              .backgroundColor($r('app.color.night_card')).fontColor($r('app.color.night_text'))
              .border({ width: 1, color: $r('app.color.night_line') }).enabled(this.result.tailsAfter === 9)
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => { router.replaceNamedRoute({ name: Routes.FOX_BOOK }).catch((e: Object): void => {
                  hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
                }); })
            }.width('100%')
          } else {
            Text('暂无新尾记录').fontColor($r('app.color.night_muted'))
          }
          Button('完成', { type: ButtonType.Capsule }).width('100%').height(52)
            .backgroundColor(Color.Transparent).fontColor($r('app.color.night_muted'))
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { router.back(); })
        }.width('100%').layoutWeight(1).alignItems(HorizontalAlign.Center)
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
          Column() {
            Blank()
            if (this.result !== undefined) {
              Stack() {
                Column().width(isTablet() && this.viewportHeight > 0 && this.viewportHeight <= 700 ? 280 : 420)
                  .aspectRatio(1).borderRadius(210)
                  .radialGradient({ center: ['50%', '50%'], radius: 210,
                  colors: [['rgba(205,174,115,0.10)', 0], ['rgba(205,174,115,0.04)', 0.55],
                  ['rgba(205,174,115,0)', 1]] })
                  .opacity(this.glowOpacity).hitTestBehavior(HitTestMode.None)
                AningFox({ foxSize: isTablet() && this.viewportHeight > 0 && this.viewportHeight <= 700 ? 200 : 300, night: true, tails: this.visibleTails, eyesOpen: false, growTail: true })
              }.width(isTablet() && this.viewportHeight > 0 && this.viewportHeight <= 700 ? 200 : 300).aspectRatio(1)
              Column() {
                Text(`第 ${this.tailNumber()} 尾`).fontSize(13).letterSpacing(6)
                  .fontColor($r('app.color.night_gold'))
                Text(`修得第${this.tailNumber()}尾`).fontSize(30).fontWeight(FontWeight.Medium)
                  .letterSpacing(4).fontColor($r('app.color.night_text')).margin({ top: 10 })
                Text(`与阿凝静坐 ${this.hours()} 小时`).fontSize(14)
                  .fontColor($r('app.color.night_muted')).margin({ top: 12 })
              }.margin({ top: 26 }).opacity(this.textOpacity)
              Blank()
              Button('收下纪念卡', { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor($r('app.color.night_text'))
                .fontColor($r('app.color.night')).clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick(() => router.replaceNamedRoute({ name: Routes.MEMORY_CARD }))
              if ((this.result?.tailsAfter ?? 0) === 9) {
                Button('去狐谱看看', { type: ButtonType.Capsule })
                  .width('100%').height(56).backgroundColor($r('app.color.night_text'))
                  .fontColor($r('app.color.night')).clickEffect({ level: ClickEffectLevel.LIGHT })
                  .margin({ top: 12 })
                  .onClick(() => router.replaceNamedRoute({ name: Routes.FOX_BOOK }))
              }
              Button('完成', { type: ButtonType.Capsule }).height(56).width('100%')
                .backgroundColor($r('app.color.night_text')).fontColor($r('app.color.night'))
                .margin({ top: 12 })
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => router.back())
            } else {
              Text('暂无新尾记录').fontColor($r('app.color.night_muted'))
              Blank()
              Button('完成', { type: ButtonType.Capsule }).height(56).width('100%')
                .backgroundColor($r('app.color.night_text')).fontColor($r('app.color.night'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => router.back())
            }
          }.width('100%').constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).height(isTablet() ? Math.max(this.viewportHeight, this.viewportHeight <= 700 ? 620 : 720) : this.viewportHeight).padding({ left: 28, right: 28, bottom: 40 }).clip(!isTablet())
        }.width('100%').justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
        .onAreaChange((_oldArea: Area, area: Area): void => {
        this.viewportHeight = Number(area.height);
      })
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.night'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
