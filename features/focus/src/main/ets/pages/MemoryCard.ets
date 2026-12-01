import { LineIcon } from '@ns/uikit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { isTablet } from '@ns/core';
import { applyStatusBar } from '@ns/core';
import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { snapshotToFile, saveToAlbum, share } from '../CardExport';
import { AningFox } from '@ns/uikit';
import { tailName, StateKeys } from '@ns/core';
import { SessionResult, loadLastSession } from '@ns/core';

@Entry({ routeName: 'MemoryCard' })
@Component
struct MemoryCard {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State viewportWidth: number = 1440;
  @State viewportHeight: number = 0;
  @StorageProp('darkMode') darkMode: boolean = false;
  @State result: SessionResult | undefined = undefined;
  @State dateLabel: string = '';
  @State busy: boolean = false;

  private context: common.UIAbilityContext | undefined = undefined;
  private statusTimer: number = -1;

  aboutToAppear(): void {
    this.context = getContext(this) as common.UIAbilityContext;
    this.scheduleStatusBar();
    this.result = loadLastSession();
    const date: Date = new Date();
    const month: number = date.getMonth() + 1;
    const day: number = date.getDate();
    this.dateLabel = `${date.getFullYear()}.${month < 10 ? '0' : ''}${month}.${day < 10 ? '0' : ''}${day}`;
  }

  aboutToDisappear(): void {
    clearTimeout(this.statusTimer);
    applyStatusBar(getContext(this), this.darkMode);
  }

  private isFirstCard(): boolean {
    const result: SessionResult | undefined = this.result;
    return result !== undefined && result.firstSession === true && result.tailsAfter === 1;
  }

  private foxDisplayName(): string {
    const name: string = (AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝').trim();
    return name.length > 0 ? name : '阿凝';
  }

  private sealTopLeft(): string {
    return this.isFirstCard() ? '成' : this.tailNumber();
  }

  private sealTopRight(): string {
    return this.isFirstCard() ? '初' : '得';
  }

  private sealBottomLeft(): string {
    return this.isFirstCard() ? '契' : '尾';
  }

  private sealBottomRight(): string {
    return this.isFirstCard() ? '见' : '第';
  }

  private sealAccessibility(): string {
    return this.isFirstCard() ? '初见成契' : `得第${this.tailNumber()}尾`;
  }

  private cardSubtitle(): string {
    if (this.isFirstCard()) {
      return `第一次和${this.foxDisplayName()}静坐的纪念。可以存进相册，也可以发给一起备考的人。`;
    }
    return `每长出一条尾巴，${this.foxDisplayName()}都会留一张卡。可以存进相册，也可以发给一起备考的人。`;
  }

  private tailNumber(): string {
    const result: SessionResult | undefined = this.result;
    return tailName(result === undefined ? 1 : result.tailsAfter).replace('尾', '');
  }

  private caption(): string {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) { return ''; }
    if (this.isFirstCard()) {
      return `与${this.foxDisplayName()}初次静坐 ${result.minutes} 分钟，修行自此始。`;
    }
    return `与${this.foxDisplayName()}静坐${Math.max(1, Math.round(result.practiceHoursAfter))}小时，修得第${this.tailNumber()}尾。`;
  }

  @Builder
  sealCharacter(value: string) {
    Text(value).width(25).height(25).fontSize(19).fontWeight(900)
      .fontColor($r('app.color.memo_cinnabar')).textAlign(TextAlign.Center)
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

  @Builder
  wideBody(): void {
    Scroll() {
      Row({ space: 96 }) {
        if (this.result !== undefined) {
          Column() {
              Column() {
                Row() {
                  Text(this.dateLabel).fontSize(12).letterSpacing(1).fontColor($r('app.color.memo_muted'))
                  Blank()
                  Column() {
                    Row() {
                      this.sealCharacter(this.sealTopLeft())
                      this.sealCharacter(this.sealTopRight())
                    }
                    Row() {
                      this.sealCharacter(this.sealBottomLeft())
                      this.sealCharacter(this.sealBottomRight())
                    }
                  }.width(66).height(66).padding(5).justifyContent(FlexAlign.Center)
                    .border({ width: 2.5, color: $r('app.color.memo_cinnabar') }).borderRadius(7)
                    .rotate({ angle: -4 }).accessibilityText(this.sealAccessibility())
                }.width('100%').alignItems(VerticalAlign.Top)
                AningFox({ foxSize: 210, eyesOpen: false, tails: this.result.tailsAfter })
                  .alignSelf(ItemAlign.Center).margin({ top: -14 })
                Text(this.caption()).fontSize(16).fontWeight(FontWeight.Medium).lineHeight(26)
                  .fontColor($r('app.color.memo_ink')).width('100%')
                Row() {
                  Text('凝神').fontSize(16).fontWeight(FontWeight.Bold).letterSpacing(4)
                    .fontColor($r('app.color.memo_ink'))
                  Blank()
                  Text('和白狐一起静坐自习').fontSize(11).fontColor($r('app.color.memo_muted'))
                }.width('100%').padding({ top: 12 }).margin({ top: 16 })
                  .border({ width: { top: 1 }, color: $r('app.color.memo_line') })
              }.width('100%').padding({ top: 26, left: 26, right: 26, bottom: 20 })
                .backgroundColor($r('app.color.memo_paper')).borderRadius(18).id('memoryCard')

          }.width(330).flexShrink(0)
          Column({ space: 14 }) {
            Text('一张纪念卡').fontSize(28).fontWeight(FontWeight.Bold).letterSpacing(4)
              .fontColor($r('app.color.night_text'))
            Text(this.cardSubtitle())
              .fontSize(15).lineHeight(26).fontColor($r('app.color.night_muted')).margin({ bottom: 24 })
              Column({ space: 12 }) {
                SaveButton({ icon: SaveIconStyle.FULL_FILLED, text: SaveDescription.SAVE_IMAGE,
                  buttonType: ButtonType.Capsule })
                  .width('100%').height(56).backgroundColor($r('app.color.memo_paper'))
                  .fontColor($r('app.color.memo_ink')).iconColor($r('app.color.memo_ink'))
                  .onClick(async (event: ClickEvent, result: SaveButtonOnClickResult): Promise<void> => {
                  if (this.busy) {
                    return;
                  }
                  if (result !== SaveButtonOnClickResult.SUCCESS) {
                    promptAction.showToast({ message: '没有获得保存权限' });
                    return;
                  }
                  this.busy = true;
                  try {
                    const context: common.UIAbilityContext | undefined = this.context;
                    if (context === undefined) {
                      throw new Error('UIAbilityContext is unavailable');
                    }
                    const path: string = await snapshotToFile(context, 'memoryCard');
                    const saved: boolean = await saveToAlbum(context, path);
                    promptAction.showToast({ message: saved ? '已保存到相册' : '保存失败，请重试' });
                  } catch (e) {
                    hilog.error(0x0000, 'Focus', '纪念卡操作失败：%{public}s', String(e));
                    promptAction.showToast({ message: '保存失败，请重试' });
                  } finally {
                    this.busy = false;
                  }
                })
                Button({ type: ButtonType.Capsule }) {
                  Row({ space: 10 }) {
                    LineIcon({ d: 'M12 15V3 M7 8L12 3L17 8 M5 13V19Q5 21 7 21H17Q19 21 19 19V13',
                      iconSize: 18, color: $r('app.color.memo_ink') })
                    Text('分享').fontSize(17).fontColor($r('app.color.memo_ink'))
                  }
                }.width('100%').height(60)
                  .backgroundColor($r('app.color.memo_paper')).fontColor($r('app.color.memo_ink'))
                  .enabled(!this.busy)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(async (): Promise<void> => {
                  if (this.busy) {
                    return;
                  }
                  this.busy = true;
                  try {
                    const context: common.UIAbilityContext | undefined = this.context;
                    if (context === undefined) {
                      throw new Error('UIAbilityContext is unavailable');
                    }
                    const path: string = await snapshotToFile(context, 'memoryCard');
                    await share(context, path);
                  } catch (e) {
                    hilog.error(0x0000, 'Focus', '纪念卡操作失败：%{public}s', String(e));
                    promptAction.showToast({ message: '分享失败，请重试' });
                  } finally {
                    this.busy = false;
                  }
                })
              }.width('100%')
              Row() {
                Button('完成', { type: ButtonType.Capsule }).width('100%').height(56)
                  .backgroundColor(Color.Transparent).fontColor($r('app.color.night_text'))
                  .border({ width: 1, color: $r('app.color.night_muted') })
                  .enabled(!this.busy)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { router.back(); })
              }.width('100%')

          }.width(300).alignItems(HorizontalAlign.Start)
        } else {
          Column({ space: 24 }) {
            Text('暂无纪念卡记录').fontColor($r('app.color.night_muted'))
            Button('完成').width(300).height(56).backgroundColor($r('app.color.night_text'))
              .fontColor($r('app.color.night')).onClick((): void => { router.back(); })
          }
        }
      }.width('100%').height(Math.max(this.viewportHeight, 680)).justifyContent(FlexAlign.Center)
        .padding({ top: 56, bottom: 56, left: 96, right: 96 })
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  @Builder
  tallBody(): void {
    Scroll() {
      Column({ space: 32 }) {
        if (this.result !== undefined) {
          Column() {
              Column() {
                Row() {
                  Text(this.dateLabel).fontSize(12).letterSpacing(1).fontColor($r('app.color.memo_muted'))
                  Blank()
                  Column() {
                    Row() {
                      this.sealCharacter(this.sealTopLeft())
                      this.sealCharacter(this.sealTopRight())
                    }
                    Row() {
                      this.sealCharacter(this.sealBottomLeft())
                      this.sealCharacter(this.sealBottomRight())
                    }
                  }.width(66).height(66).padding(5).justifyContent(FlexAlign.Center)
                    .border({ width: 2.5, color: $r('app.color.memo_cinnabar') }).borderRadius(7)
                    .rotate({ angle: -4 }).accessibilityText(this.sealAccessibility())
                }.width('100%').alignItems(VerticalAlign.Top)
                AningFox({ foxSize: 210, eyesOpen: false, tails: this.result.tailsAfter })
                  .alignSelf(ItemAlign.Center).margin({ top: -14 })
                Text(this.caption()).fontSize(16).fontWeight(FontWeight.Medium).lineHeight(26)
                  .fontColor($r('app.color.memo_ink')).width('100%')
                Row() {
                  Text('凝神').fontSize(16).fontWeight(FontWeight.Bold).letterSpacing(4)
                    .fontColor($r('app.color.memo_ink'))
                  Blank()
                  Text('和白狐一起静坐自习').fontSize(11).fontColor($r('app.color.memo_muted'))
                }.width('100%').padding({ top: 12 }).margin({ top: 16 })
                  .border({ width: { top: 1 }, color: $r('app.color.memo_line') })
              }.width('100%').padding({ top: 26, left: 26, right: 26, bottom: 20 })
                .backgroundColor($r('app.color.memo_paper')).borderRadius(18).id('memoryCard')

          }.width(330).flexShrink(0)
          Column({ space: 14 }) {
            Text('一张纪念卡').fontSize(28).fontWeight(FontWeight.Bold).letterSpacing(4)
              .fontColor($r('app.color.night_text'))
            Text(this.cardSubtitle())
              .fontSize(15).lineHeight(26).fontColor($r('app.color.night_muted')).margin({ bottom: 24 })
              Row({ space: 14 }) {
                Row() {
                SaveButton({ icon: SaveIconStyle.FULL_FILLED, text: SaveDescription.SAVE_IMAGE,
                  buttonType: ButtonType.Capsule })
                  .width('100%').height(56).backgroundColor($r('app.color.memo_paper'))
                  .fontColor($r('app.color.memo_ink')).iconColor($r('app.color.memo_ink'))
                  .onClick(async (event: ClickEvent, result: SaveButtonOnClickResult): Promise<void> => {
                  if (this.busy) {
                    return;
                  }
                  if (result !== SaveButtonOnClickResult.SUCCESS) {
                    promptAction.showToast({ message: '没有获得保存权限' });
                    return;
                  }
                  this.busy = true;
                  try {
                    const context: common.UIAbilityContext | undefined = this.context;
                    if (context === undefined) {
                      throw new Error('UIAbilityContext is unavailable');
                    }
                    const path: string = await snapshotToFile(context, 'memoryCard');
                    const saved: boolean = await saveToAlbum(context, path);
                    promptAction.showToast({ message: saved ? '已保存到相册' : '保存失败，请重试' });
                  } catch (e) {
                    hilog.error(0x0000, 'Focus', '纪念卡操作失败：%{public}s', String(e));
                    promptAction.showToast({ message: '保存失败，请重试' });
                  } finally {
                    this.busy = false;
                  }
                })
                }.layoutWeight(1)
                Button('完成', { type: ButtonType.Capsule }).layoutWeight(1).height(56)
                  .backgroundColor(Color.Transparent).fontColor($r('app.color.night_text'))
                  .border({ width: 1, color: $r('app.color.night_muted') })
                  .enabled(!this.busy)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { router.back(); })
              }.width('100%')
                Button({ type: ButtonType.Capsule }) {
                  Row({ space: 10 }) {
                    LineIcon({ d: 'M12 15V3 M7 8L12 3L17 8 M5 13V19Q5 21 7 21H17Q19 21 19 19V13',
                      iconSize: 18, color: $r('app.color.memo_ink') })
                    Text('分享').fontSize(17).fontColor($r('app.color.memo_ink'))
                  }
                }.width('100%').height(60)
                  .backgroundColor($r('app.color.memo_paper')).fontColor($r('app.color.memo_ink'))
                  .enabled(!this.busy)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(async (): Promise<void> => {
                  if (this.busy) {
                    return;
                  }
                  this.busy = true;
                  try {
                    const context: common.UIAbilityContext | undefined = this.context;
                    if (context === undefined) {
                      throw new Error('UIAbilityContext is unavailable');
                    }
                    const path: string = await snapshotToFile(context, 'memoryCard');
                    await share(context, path);
                  } catch (e) {
                    hilog.error(0x0000, 'Focus', '纪念卡操作失败：%{public}s', String(e));
                    promptAction.showToast({ message: '分享失败，请重试' });
                  } finally {
                    this.busy = false;
                  }
                })
              }.width('100%')


        } else {
          Column({ space: 24 }) {
            Text('暂无纪念卡记录').fontColor($r('app.color.night_muted'))
            Button('完成').width(300).height(56).backgroundColor($r('app.color.night_text'))
              .fontColor($r('app.color.night')).onClick((): void => { router.back(); })
          }
        }
      }.width('100%').height(Math.max(this.viewportHeight, 1100)).justifyContent(FlexAlign.Center)
        .padding({ top: 64, bottom: 56, left: 56, right: 56 })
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
        Stack() {
          Column({ space: 22 }) {
            if (this.result !== undefined) {
              Column() {
                Row() {
                  Text(this.dateLabel).fontSize(12).letterSpacing(1).fontColor($r('app.color.memo_muted'))
                  Blank()
                  Column() {
                    Row() {
                      this.sealCharacter(this.sealTopLeft())
                      this.sealCharacter(this.sealTopRight())
                    }
                    Row() {
                      this.sealCharacter(this.sealBottomLeft())
                      this.sealCharacter(this.sealBottomRight())
                    }
                  }.width(66).height(66).padding(5).justifyContent(FlexAlign.Center)
                    .border({ width: 2.5, color: $r('app.color.memo_cinnabar') }).borderRadius(7)
                    .rotate({ angle: -4 }).accessibilityText(this.sealAccessibility())
                }.width('100%').alignItems(VerticalAlign.Top)
                AningFox({ foxSize: 210, eyesOpen: false, tails: this.result.tailsAfter })
                  .alignSelf(ItemAlign.Center).margin({ top: -14 })
                Text(this.caption()).fontSize(16).fontWeight(FontWeight.Medium).lineHeight(26)
                  .fontColor($r('app.color.memo_ink')).width('100%')
                Row() {
                  Text('凝神').fontSize(16).fontWeight(FontWeight.Bold).letterSpacing(4)
                    .fontColor($r('app.color.memo_ink'))
                  Blank()
                  Text('和白狐一起静坐自习').fontSize(11).fontColor($r('app.color.memo_muted'))
                }.width('100%').padding({ top: 12 }).margin({ top: 16 })
                  .border({ width: { top: 1 }, color: $r('app.color.memo_line') })
              }.width('100%').padding({ top: 26, left: 26, right: 26, bottom: 20 })
                .backgroundColor($r('app.color.memo_paper')).borderRadius(18).id('memoryCard')
              Row({ space: 12 }) {
                SaveButton({ icon: SaveIconStyle.FULL_FILLED, text: SaveDescription.SAVE_IMAGE,
                  buttonType: ButtonType.Capsule })
                  .width('48%').height(56).backgroundColor($r('app.color.memo_paper'))
                  .fontColor($r('app.color.memo_ink')).iconColor($r('app.color.memo_ink'))
                  .onClick(async (event: ClickEvent, result: SaveButtonOnClickResult): Promise<void> => {
                  if (this.busy) {
                    return;
                  }
                  if (result !== SaveButtonOnClickResult.SUCCESS) {
                    promptAction.showToast({ message: '没有获得保存权限' });
                    return;
                  }
                  this.busy = true;
                  try {
                    const context: common.UIAbilityContext | undefined = this.context;
                    if (context === undefined) {
                      throw new Error('UIAbilityContext is unavailable');
                    }
                    const path: string = await snapshotToFile(context, 'memoryCard');
                    const saved: boolean = await saveToAlbum(context, path);
                    promptAction.showToast({ message: saved ? '已保存到相册' : '保存失败，请重试' });
                  } catch (e) {
                    promptAction.showToast({ message: '保存失败，请重试' });
                  } finally {
                    this.busy = false;
                  }
                })
                Button('分享', { type: ButtonType.Capsule }).layoutWeight(1).height(56)
                  .backgroundColor($r('app.color.memo_paper')).fontColor($r('app.color.memo_ink'))
                  .enabled(!this.busy)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(async (): Promise<void> => {
                  if (this.busy) {
                    return;
                  }
                  this.busy = true;
                  try {
                    const context: common.UIAbilityContext | undefined = this.context;
                    if (context === undefined) {
                      throw new Error('UIAbilityContext is unavailable');
                    }
                    const path: string = await snapshotToFile(context, 'memoryCard');
                    await share(context, path);
                  } catch (e) {
                    promptAction.showToast({ message: '分享失败，请重试' });
                  } finally {
                    this.busy = false;
                  }
                })
              }.width('100%')
              Row() {
                Button('完成', { type: ButtonType.Capsule }).width('100%').height(56)
                  .backgroundColor(Color.Transparent).fontColor($r('app.color.night_text'))
                  .border({ width: 1, color: $r('app.color.night_muted') })
                  .enabled(!this.busy)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => router.back())
              }.width('100%')
            } else {
              Text('暂无纪念卡记录').fontColor($r('app.color.night_muted'))
              Button('完成', { type: ButtonType.Capsule }).width('100%').height(56)
                .backgroundColor($r('app.color.night_text')).fontColor($r('app.color.night'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => router.back())
            }
          }.width('100%').constraintSize({ maxWidth: 330 })
            .justifyContent(FlexAlign.Center)
        }.width('100%').height(isTablet() ? Math.max(this.viewportHeight, 680) : this.viewportHeight).padding(24)
      }.width('100%').height('100%').scrollBar(BarState.Off)
        .onAreaChange((_oldArea: Area, area: Area): void => {
        this.viewportHeight = Number(area.height);
      })
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.night'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
