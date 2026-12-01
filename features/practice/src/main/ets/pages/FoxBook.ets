import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar, Routes } from '@ns/core';
import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AningFox } from '@ns/uikit';
import { StateKeys, todayKey } from '@ns/core';
import { tailsAt, tailThresholds, tailName } from '@ns/core';
import { FoxArchive, FoxEntry } from '@ns/data';

interface NewCycleParams {
  step: string;
}

@Entry({ routeName: 'FoxBook' })
@Component
struct FoxBook {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State wideFoxSize: number = 200;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  @StorageLink('foxName') foxName: string = '阿凝';
  @StorageLink('practiceHours') practiceHours: number = 0;
  @StorageLink('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('goalExamName') goalExamName: string = '';
  @StorageLink('goalExamDate') goalExamDate: string = '';
  @StorageLink('goalStartDate') goalStartDate: string = '';
  @State entries: FoxEntry[] = [];
  @State today: string = '';
  @State busy: boolean = false;
  @State showFinish: boolean = false;
  @State errorText: string = '';
  private pendingEntry: FoxEntry | undefined = undefined;
  private pendingId: number = -1;

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.today = todayKey(new Date());
    this.load().catch((e: Object): void => {
      hilog.error(0x0000, 'FoxArchive', '狐谱加载失败：%{public}s', String(e));
    });
  }

  private async load(): Promise<void> {
    this.entries = await FoxArchive.list();
  }

  private tails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  private canFinish(): boolean {
    return this.tails() === 9 || (this.goalExamDate.length > 0 && this.goalExamDate < this.today);
  }

  private rounded(hours: number): string {
    return `${Number(hours.toFixed(1))}`;
  }

  private confirmFinish(): void {
    if (this.busy || !this.canFinish()) {
      return;
    }
    this.busy = true;
    this.showFinish = true;
  }

  onBackPress(): boolean {
    if (this.showFinish) {
      this.showFinish = false;
      this.busy = false;
      return true;
    }
    return this.busy;
  }

  @Builder
  finishDialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('rgba(6,4,3,0.64)')
      Column({ space: 18 }) {
        Text('出关').fontSize(24).fontColor($r('app.color.ink'))
        Text(`${this.foxName} 会收进狐谱，修为从一尾重新开始。学习记录和假期不受影响。`)
          .fontSize(16).fontColor($r('app.color.muted')).textAlign(TextAlign.Center).lineHeight(26)
        Button('出关', { type: ButtonType.Capsule })
          .width('100%').height(48).backgroundColor($r('app.color.ink'))
          .fontColor($r('app.color.paper')).clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick((): void => {
            this.showFinish = false;
            this.finishCycle().catch((e: Object): void => {
              hilog.error(0x0000, 'FoxArchive', '出关失败：%{public}s', String(e));
              this.errorText = '出关未完成，请重试';
              this.busy = false;
            });
          })
        Button('再想想', { type: ButtonType.Capsule })
          .height(44).backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => {
            this.showFinish = false;
            this.busy = false;
          })
      }.padding(24).width('86%').borderRadius(24).backgroundColor($r('app.color.paper'))
    }.width('100%').height('100%')
  }

  private matches(saved: FoxEntry, entry: FoxEntry): boolean {
    return saved.id === this.pendingId && saved.fox_name === entry.fox_name &&
      saved.goal_name === entry.goal_name && saved.start_day === entry.start_day &&
      saved.end_day === entry.end_day && saved.hours === entry.hours &&
      saved.goal_hours === entry.goal_hours && saved.tails === entry.tails &&
      saved.complete === entry.complete && saved.archived_at === entry.archived_at;
  }

  private async finishCycle(): Promise<void> {
    try {
      this.errorText = '';
      const today: string = todayKey(new Date());
      const tails: number = this.tails();
      let entry: FoxEntry | undefined = this.pendingEntry;
      if (entry === undefined) {
        entry = {
          fox_name: this.foxName,
          goal_name: this.goalExamName.length > 0 ? this.goalExamName : '长期修行',
          start_day: this.goalStartDate.length > 0 ? this.goalStartDate : today,
          end_day: today,
          hours: this.practiceHours,
          goal_hours: this.goalTotalHours,
          tails: tails,
          complete: tails === 9 ? 1 : 0,
          archived_at: Date.now()
        };
        this.pendingId = await FoxArchive.add(entry);
        if (this.pendingId < 0) {
          this.errorText = '保存失败，修为已保留，请重试';
          return;
        }
        this.pendingEntry = entry;
      }
      const expected: FoxEntry = entry;
      this.entries = await FoxArchive.list();
      if (!this.entries.some((saved: FoxEntry): boolean => this.matches(saved, expected))) {
        this.errorText = '暂未确认归档，修为已保留，请重试';
        return;
      }
      AppStorage.setOrCreate<number>(StateKeys.PRACTICE_HOURS, 0);
      AppStorage.setOrCreate<string>(StateKeys.GOAL_START_DATE, today);
      AppStorage.setOrCreate<string>(StateKeys.GOAL_EXAM_NAME, '');
      AppStorage.setOrCreate<string>(StateKeys.GOAL_EXAM_DATE, '');
      AppStorage.setOrCreate<string>(StateKeys.DECAY_RUN_START, '');
      AppStorage.setOrCreate<number>(StateKeys.DECAY_LOST, 0);
      AppStorage.setOrCreate<boolean>(StateKeys.FOX_DIM, false);
      this.pendingEntry = undefined;
      this.pendingId = -1;
      const params: NewCycleParams = { step: 'newCycle' };
      await router.pushNamedRoute({ name: Routes.ONBOARDING, params: params });
    } finally {
      this.busy = false;
    }
  }

  @Builder
  currentFox() {
    Column({ space: 12 }) {
      AningFox({ tails: this.tails(), eyesOpen: false, foxSize: 120 })
      Text(`${this.foxName} · ${tailName(this.tails())}`).fontSize(22)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text(this.goalExamDate.length > 0 ? `${this.goalExamName} · ${this.goalExamDate}` : '长期修行')
        .fontSize(14).fontColor($r('app.color.muted'))
      Text(`修为 ${Math.floor(this.practiceHours * 10) / 10} / ${this.rounded(this.goalTotalHours)} 小时`)
        .fontSize(15).fontColor($r('app.color.ink'))
      if (this.canFinish()) {
        Button(this.tails() === 9 ? '圆满出关' : '考试已过 · 出关', { type: ButtonType.Capsule })
          .width('100%').height(52).fontSize(16)
          .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
          .enabled(!this.busy).onClick((): void => { this.confirmFinish(); })
      } else {
        Text('修满九尾或考试结束后，可以出关收入狐谱').fontSize(14)
          .fontColor($r('app.color.muted')).textAlign(TextAlign.Center).lineHeight(24)
      }
      if (this.errorText.length > 0) {
        Text(this.errorText).fontSize(14).fontColor($r('app.color.cinnabar_text'))
      }
    }.width('100%').padding(22).backgroundColor($r('app.color.card')).borderRadius(24)
  }

  private description(entry: FoxEntry): string {
    return `${entry.fox_name}，${tailName(entry.tails)}，${entry.goal_name}，` +
      `${entry.start_day} 至 ${entry.end_day}，修为 ${this.rounded(entry.hours)} 小时，` +
      `${entry.complete === 1 ? '圆满' : '出关'}`;
  }

  @Builder
  archiveCard(entry: FoxEntry) {
    Row({ space: 12 }) {
      AningFox({ tails: entry.tails, foxSize: 88, eyesOpen: false, decorated: false })
      Column({ space: 8 }) {
        Text(`${entry.fox_name} · ${tailName(entry.tails)}`).fontSize(18)
          .fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Text(entry.goal_name).fontSize(14).fontColor($r('app.color.ink'))
        Text(`${entry.start_day} — ${entry.end_day}`).fontSize(12).fontColor($r('app.color.muted'))
        Text(`修为 ${this.rounded(entry.hours)} 小时`).fontSize(14).fontColor($r('app.color.muted'))
        Text(entry.complete === 1 ? '圆满' : '出关').fontSize(12)
          .fontColor($r('app.color.cinnabar_text')).padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .border({ width: 1, color: $r('app.color.cinnabar'), radius: 4 })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding(22).backgroundColor($r('app.color.card')).borderRadius(24)
    .accessibilityGroup(true).accessibilityText(this.description(entry))
  }

  @Builder
  wideHeader() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回').onClick((): void => { router.back(); })
      Text('狐谱').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
      Blank()
      
    }.width('100%')
  }
  @Builder
  wideBody() {
    Column({ space: 28 }) {
      this.wideHeader()
      Stack() {
        Row({ space: 28 }) {
          Scroll() {
            Column({ space: 24 }) {
              this.wideCurrentFox()
            }.width('100%').padding(24)
          }.width('34%').height('100%').backgroundColor($r('app.color.card_soft')).borderRadius(32).scrollBar(BarState.Off)
            .onAreaChange((oldArea: Area, newArea: Area): void => {
              this.wideFoxSize = Math.max(120, Math.min(300, parseFloat(String(newArea.width)) - 96));
            })
          Column({ space: 20 }) {
            Text(`已收入狐谱 · ${this.entries.length} 只`).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
            Grid() {
              ForEach(this.entries, (entry: FoxEntry): void => {
                GridItem() {
                  Column({ space: 12 }) {
                    AningFox({ tails: entry.tails, foxSize: 110, eyesOpen: false, decorated: false })
                    Text(entry.fox_name).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                    Text(entry.goal_name).fontSize(14).fontColor($r('app.color.muted'))
                    Text(`${entry.start_day} — ${entry.end_day}`).fontSize(12).fontColor($r('app.color.muted'))
                    Text(`修为 ${this.rounded(entry.hours)} 小时`).fontSize(14).fontColor($r('app.color.muted'))
                    Text(entry.complete === 1 ? '圆满' : '出关').fontSize(14).fontColor($r('app.color.cinnabar_text'))
                  }.width('100%').height(300).padding(16).backgroundColor($r('app.color.card')).borderRadius(24)
                    .accessibilityGroup(true).accessibilityText(this.description(entry))
                }
              }, (entry: FoxEntry): string => `${entry.id ?? entry.archived_at}`)
              GridItem() {
                Text('等下一只阿凝').fontSize(16).fontColor($r('app.color.muted')).width('100%').height(300)
                  .textAlign(TextAlign.Center).border({ width: 1, color: $r('app.color.circle_outline'), style: BorderStyle.Dashed }).borderRadius(24)
              }
            }.columnsTemplate('1fr 1fr 1fr').columnsGap(16).rowsGap(16).width('100%').layoutWeight(1)
          }.layoutWeight(1).height('100%').padding(24).backgroundColor($r('app.color.card')).borderRadius(32)
        }.width('100%').height('100%').alignItems(VerticalAlign.Top)
      }.width('100%').layoutWeight(1)
    }.width('100%').height('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor($r('app.color.paper'))
  }

  @Builder
  wideCurrentFox() {
    Column({ space: 12 }) {
      AningFox({ tails: this.tails(), eyesOpen: false, foxSize: this.wideFoxSize })
      Text(`${this.foxName} · ${tailName(this.tails())}`).fontSize(28)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text(this.goalExamDate.length > 0 ? `${this.goalExamName} · ${this.goalExamDate}` : '长期修行')
        .fontSize(14).fontColor($r('app.color.muted'))
      Text(`修为 ${Math.floor(this.practiceHours * 10) / 10} / ${this.rounded(this.goalTotalHours)} 小时`)
        .fontSize(15).fontColor($r('app.color.ink'))
      if (this.canFinish()) {
        Button(this.tails() === 9 ? '圆满出关' : '考试已过 · 出关', { type: ButtonType.Capsule })
          .width('100%').height(52).fontSize(16)
          .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
          .enabled(!this.busy).onClick((): void => { this.confirmFinish(); })
      } else {
        Text('修满九尾或考试结束后，可以出关收入狐谱').fontSize(14)
          .fontColor($r('app.color.muted')).textAlign(TextAlign.Center).lineHeight(24)
      }
      if (this.errorText.length > 0) {
        Text(this.errorText).fontSize(14).fontColor($r('app.color.cinnabar_text'))
      }
    }.width('100%').padding(22).backgroundColor($r('app.color.card_soft')).borderRadius(24)
  }

  @Builder
  tallCurrentFox() {
    Row({ space: 28 }) {
      AningFox({ tails: this.tails(), eyesOpen: false, foxSize: 260 })
      Column({ space: 12 }) {
        Text(`${this.foxName} · ${tailName(this.tails())}`).fontSize(28)
          .fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Text(this.goalExamDate.length > 0 ? `${this.goalExamName} · ${this.goalExamDate}` : '长期修行')
          .fontSize(14).fontColor($r('app.color.muted'))
        Text(`修为 ${Math.floor(this.practiceHours * 10) / 10} / ${this.rounded(this.goalTotalHours)} 小时`)
          .fontSize(15).fontColor($r('app.color.ink'))
        if (this.canFinish()) {
          Button(this.tails() === 9 ? '圆满出关' : '考试已过 · 出关', { type: ButtonType.Capsule })
            .width('100%').height(52).fontSize(16)
            .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
            .enabled(!this.busy).onClick((): void => { this.confirmFinish(); })
        } else {
          Text('修满九尾或考试结束后，可以出关收入狐谱').fontSize(14)
            .fontColor($r('app.color.muted')).textAlign(TextAlign.Center).lineHeight(24)
        }
        if (this.errorText.length > 0) {
          Text(this.errorText).fontSize(14).fontColor($r('app.color.cinnabar_text'))
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding(28).backgroundColor($r('app.color.card_soft')).borderRadius(24)
  }

  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        this.wideHeader()
        this.tallCurrentFox()
        Text(`已收入狐谱 · ${this.entries.length} 只`).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
        Grid() {
          ForEach(this.entries, (entry: FoxEntry): void => {
            GridItem() {
              Column({ space: 12 }) {
                AningFox({ tails: entry.tails, foxSize: 110, eyesOpen: false, decorated: false })
                Text(entry.fox_name).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
                Text(entry.goal_name).fontSize(14).fontColor($r('app.color.muted'))
                Text(`${entry.start_day} — ${entry.end_day}`).fontSize(12).fontColor($r('app.color.muted'))
                Text(`修为 ${this.rounded(entry.hours)} 小时`).fontSize(14).fontColor($r('app.color.muted'))
                Text(entry.complete === 1 ? '圆满' : '出关').fontSize(14).fontColor($r('app.color.cinnabar_text'))
              }.width('100%').height(300).padding(16).backgroundColor($r('app.color.card')).borderRadius(24)
                .accessibilityGroup(true).accessibilityText(this.description(entry))
            }
          }, (entry: FoxEntry): string => `${entry.id ?? entry.archived_at}`)
          GridItem() {
            Text('等下一只阿凝').fontSize(16).fontColor($r('app.color.muted')).width('100%').height(300)
              .textAlign(TextAlign.Center).border({ width: 1, color: $r('app.color.circle_outline'), style: BorderStyle.Dashed }).borderRadius(24)
          }
        }.columnsTemplate('1fr 1fr').columnsGap(16).rowsGap(16).width('100%').height(Math.ceil((this.entries.length + 1) / 2) * 316 - 16).enableScrollInteraction(false)

      }.width('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  build() {
    if (this.wide) {
      Stack() {
        this.wideBody()
        if (this.showFinish) { this.finishDialog() }
      }.width('100%').height('100%')
    } else if (this.tall) {
      Stack() {
        this.tallBody()
        if (this.showFinish) { this.finishDialog() }
      }.width('100%').height('100%')
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    } else {
    Stack() {
      Scroll() {
        Row() {
          Column({ space: 20 }) {
            Row({ space: 8 }) {
              Button('←', { type: ButtonType.Normal }).width(44).height(44).fontSize(26)
                .backgroundColor($r('app.color.paper')).fontColor($r('app.color.ink'))
                .accessibilityText('返回').onClick((): void => { router.back(); })
              Text('狐谱').fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            }.width('100%')
            this.currentFox()
            Text('狐谱').fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
            if (this.entries.length === 0) {
              Column({ space: 12 }) {
                AningFox({ tails: 1, foxSize: 140, eyesOpen: false, decorated: false })
                Text('狐谱还空着').fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
                Text('修满九尾或考完试后，阿凝会收进这里').fontSize(14)
                  .fontColor($r('app.color.muted')).textAlign(TextAlign.Center).lineHeight(24)
              }.width('100%').padding({ top: 32, bottom: 48 })
            } else {
              ForEach(this.entries, (entry: FoxEntry): void => {
                this.archiveCard(entry)
              }, (entry: FoxEntry): string => `${entry.id ?? entry.archived_at}`)
            }
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').alignItems(HorizontalAlign.Start)
            .padding({ top: 48, left: 24, right: 24, bottom: 36 })

        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      if (this.showFinish) {
        this.finishDialog()
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
