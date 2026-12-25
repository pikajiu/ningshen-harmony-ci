import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { promptAction, router } from '@kit.ArkUI';
import { AningFox } from '@ns/uikit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { formatHours, hoursToNextTail, tailName, tailThresholds, tailsAt, todayKey, Routes } from '@ns/core';
import { DayTotal, LeaveBook, StudyStore } from '@ns/data';

interface PracticeTileParams {
  title: string;
  subtitle: string;
}

@Component
export struct PracticeView {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State wideFoxSize: number = 200;
  @StorageLink('practiceHours') practiceHours: number = 0;
  @StorageLink('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('goalExamName') goalExamName: string = '';
  @StorageLink('goalExamDate') goalExamDate: string = '';
  @StorageLink('dailyGoalHours') dailyGoalHours: number = 4;
  @StorageLink('todayMinutes') @Watch('refreshStudyProgress') todayMinutes: number = 0;
  @StorageLink('foxName') foxName: string = '阿凝';
  @StorageLink('stones') stones: number = 0;
  @StorageLink('foxDim') foxDim: boolean = false;
  @StorageLink('leaveUsedDays') @Watch('refreshLeave') leaveUsedDays: number = 0;
  @StorageProp('companionPaired') companionPaired: boolean = false;
  @StorageProp('partnerNickname') partnerNickname: string = '';
  @State leaveAvailable: number = 0;
  @State averageDailyHours: number = 0;
  @State currentDay: string = todayKey(new Date());
  private navigationPending: boolean = false;
  private refreshVersion: number = 0;
  private nodes: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9];
  private numerals: string[] = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

  aboutToAppear(): void {
    this.refreshStudyProgress();
  }

  private refreshStudyProgress(): void {
    this.refreshLeave();
    this.refreshExamPlan();
  }

  private refreshExamPlan(): void {
    const end: Date = new Date();
    this.currentDay = todayKey(end);
    const start: Date = new Date(end.getFullYear(), end.getMonth(), end.getDate());
    start.setDate(start.getDate() - 6);
    const version: number = ++this.refreshVersion;
    StudyStore.range(todayKey(start), this.currentDay).then((days: DayTotal[]): void => {
      if (version !== this.refreshVersion) { return; }
      let minutes: number = 0;
      for (let i: number = 0; i < days.length; i++) {
        minutes += days[i].minutes;
      }
      // 未学习的日期也计入七日均值。
      this.averageDailyHours = minutes / 7 / 60;
    }).catch((e: Object): void => {
      if (version === this.refreshVersion) { this.averageDailyHours = 0; }
      hilog.error(0x0000, 'PracticeView', '读取七日学习时长失败：%{public}s', String(e));
    });
  }

  // 学完一次或请假、取消假期后，可请天数会变，跟着刷新
  refreshLeave(): void {
    LeaveBook.available().then((days: number): void => {
      this.leaveAvailable = days;
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'LeaveBook', '读取假期失败：%{public}s', String(e));
    });
  }

  private tails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  private openRoute(name: string): void {
    if (this.navigationPending) { return; }
    this.navigationPending = true;
    router.pushNamedRoute({ name: name }).catch((e: Object): void => {
      this.navigationPending = false;
      hilog.error(0x0000, 'PracticeView', '打开页面失败：%{public}s', String(e));
      promptAction.showToast({ message: '页面打开失败，请重试' });
    });
  }

  private daysLeft(): number {
    const parts: string[] = this.goalExamDate.split('-');
    if (parts.length !== 3) {
      return -1;
    }
    const end: Date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
    if (Number.isNaN(end.getTime()) || end.getFullYear() !== Number(parts[0]) ||
      end.getMonth() !== Number(parts[1]) - 1 || end.getDate() !== Number(parts[2])) {
      return -1;
    }
    const today: string[] = this.currentDay.split('-');
    const start: number = Date.UTC(Number(today[0]), Number(today[1]) - 1, Number(today[2]));
    const exam: number = Date.UTC(end.getFullYear(), end.getMonth(), end.getDate());
    return Math.max(0, Math.round((exam - start) / 86400000));
  }

  private headerText(): string {
    return this.daysLeft() < 0 ? '长期修行' :
      `${this.goalExamName.length > 0 ? this.goalExamName : '考试'} · 离考试 ${this.daysLeft()} 天`;
  }

  private nextThreshold(): string {
    const thresholds: number[] = tailThresholds(this.goalTotalHours);
    return `${thresholds[Math.min(this.tails(), 8)]}`;
  }

  private estimateText(): string {
    if (this.tails() === 9) {
      return '已修满九尾';
    }
    const target: string = `第${this.numerals[this.tails() + 1]}尾`;
    if (this.dailyGoalHours <= 0) {
      return `${target} · 待定每日目标`;
    }
    const days: number = Math.ceil(hoursToNextTail(this.practiceHours,
      tailThresholds(this.goalTotalHours)) / this.dailyGoalHours);
    const date: Date = new Date();
    date.setDate(date.getDate() + days);
    return `${target} · 预计 ${date.getMonth() + 1} 月 ${date.getDate()} 日`;
  }

  private paceText(): string {
    const days: number = this.daysLeft();
    if (days < 0) {
      return '慢慢修行，不急。';
    }
    if (this.tails() === 9) {
      return '九尾已满，安心备考';
    }
    if (days === 0) {
      return '考试日期已到，慢慢修行，不急。';
    }
    const remaining: number = Math.max(0, this.goalTotalHours - this.practiceHours);
    if (this.averageDailyHours >= 0.05 && this.averageDailyHours * days >= remaining) {
      return `按最近每天 ${formatHours(this.averageDailyHours)}，考前能修满九尾`;
    }
    return `考前修满九尾，每天要学 ${formatHours(remaining / days)}`;
  }

  @Builder
  tile(p: PracticeTileParams) {
    Column({ space: 6 }) {
      Text(p.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text(p.subtitle).fontSize(12).fontColor($r('app.color.muted'))
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .height(68)
    .justifyContent(FlexAlign.Center)
    .padding({ left: 16, right: 10 })
    .borderRadius(16)
    .backgroundColor($r('app.color.card'))
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (p.title === '学习报告') {
        this.openRoute(Routes.REPORT);
      } else if (p.title === '狐谱') {
        this.openRoute(Routes.FOX_BOOK);
      } else if (p.title === '假期') {
        this.openRoute(Routes.LEAVE);
      } else if (p.title === '书斋商店') {
        this.openRoute(Routes.SHOP);
      } else if (p.title === '案前同桌') {
        this.openRoute(Routes.COMPANION);
      } else {
        promptAction.showToast({ message: `${p.title}：开发中` });
      }
    })
  }

  @Builder
  wideTile(p: PracticeTileParams) {
    Column({ space: 16 }) {
      LineIcon({ d: p.title === '学习报告' ? 'M5 20 V11 M12 20 V5 M19 20 V14' :
        (p.title === '假期' ? 'M4 5 H20 V20 H4 Z M4 10 H20 M9 3 V7 M15 3 V7' :
        (p.title === '书斋商店' ? 'M12 3 L20 12 L12 21 L4 12 Z' : 'M6 4 H18 V20 H8 Q6 20 6 18 Z M6 16 H18')),
        iconSize: 22, color: $r('app.color.ink') })
      Blank()
      Text(p.title).fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Text(p.subtitle).fontSize(14).fontColor($r('app.color.muted'))
    }.alignItems(HorizontalAlign.Start).layoutWeight(1).height('100%').padding(24)
      .backgroundColor($r('app.color.card')).borderRadius(24)
      .accessibilityText(`${p.title}，${p.subtitle}`)
      .onClick((): void => {
        if (p.title === '学习报告') { this.openRoute(Routes.REPORT); }
        else if (p.title === '假期') { this.openRoute(Routes.LEAVE); }
        else if (p.title === '书斋商店') { this.openRoute(Routes.SHOP); }
        else { this.openRoute(Routes.FOX_BOOK); }
      })
  }

  @Builder
  wideBody() {
    Row({ space: 28 }) {
      Column({ space: 16 }) {
        Row() {
          Text('修行').fontSize(40).letterSpacing(6).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank()
          Text(this.headerText()).fontSize(15).fontColor($r('app.color.muted'))
        }.width('100%')
        Blank()
        Stack() {
          Circle().width('100%').height('100%').fill($r('app.color.paper')).stroke($r('app.color.circle_outline')).strokeWidth(1)
          AningFox({ tails: this.tails(), foxSize: this.wideFoxSize, eyesOpen: false, breathing: true, dim: this.foxDim })
        }.width('100%').constraintSize({ maxWidth: 420 }).aspectRatio(1)
          .onAreaChange((oldArea: Area, newArea: Area): void => {
            this.wideFoxSize = Math.max(120, Math.min(384, parseFloat(String(newArea.width)) - 24));
          })
        Blank()
        Row() {
          Text(`${this.foxName} · ${tailName(this.tails())}`).fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Blank()
          Text(this.estimateText()).fontSize(14).fontColor($r('app.color.muted'))
        }.width('100%')
        Row({ space: 6 }) {
          ForEach(this.nodes, (node: number): void => {
            Column({ space: 8 }) {
              Row().width('100%').height(8).borderRadius(4).backgroundColor(node <= this.tails() ? $r('app.color.ink') :
                (node === this.tails() + 1 ? $r('app.color.report_heat_2') : $r('app.color.circle_outline')))
              Text(tailName(node)).fontSize(12).fontColor($r('app.color.muted'))
            }.layoutWeight(1)
          }, (node: number): string => `${node}`)
        }.width('100%')
      }.layoutWeight(1).height('100%').padding(32).backgroundColor($r('app.color.card_soft')).borderRadius(32)
      Column({ space: 20 }) {
        Column({ space: 16 }) {
          Text('修为').fontSize(14).fontColor($r('app.color.on_ink_muted'))
          Text(`${Math.floor(this.practiceHours * 10) / 10} / ${this.goalTotalHours} 小时`)
            .fontSize(38).fontWeight(FontWeight.Bold).fontColor($r('app.color.on_ink'))
          Progress({ value: Math.min(100, this.practiceHours / Math.max(1, this.goalTotalHours) * 100), total: 100 })
            .color($r('app.color.night_gold')).backgroundColor($r('app.color.body_secondary')).width('100%')
          Text(this.paceText()).fontSize(14).fontColor($r('app.color.on_ink_muted')).lineHeight(24)
        }.width('100%').alignItems(HorizontalAlign.Start).padding(30).backgroundColor($r('app.color.ink')).borderRadius(28)
        Row({ space: 16 }) {
          this.wideTile({ title: '学习报告', subtitle: `今天 ${formatHours(this.todayMinutes / 60)}` })
          this.wideTile({ title: '假期', subtitle: `还有 ${this.leaveAvailable} 天可请` })
        }.width('100%').layoutWeight(1)
        Row({ space: 16 }) {
          this.wideTile({ title: '书斋商店', subtitle: `灵石 ${this.stones}` })
          this.wideTile({ title: '狐谱', subtitle: this.tails() === 9 ? '可以出关了' : '修满后收进这里' })
        }.width('100%').layoutWeight(1)
        Row({ space: 16 }) {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text('案前同桌').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Text(this.companionPaired ? `与 ${this.partnerNickname || '同桌'} 静坐` : '邀一位熟人跨端共修')
                .fontSize(13).fontColor($r('app.color.muted'))
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text('›').fontSize(20).fontColor($r('app.color.muted'))
          }
            .width('100%').height(68).padding({ left: 20, right: 20 })
            .borderRadius(20).backgroundColor($r('app.color.card'))
            .onClick((): void => { this.openRoute(Routes.COMPANION); })
        }.width('100%')
      }.width('38%').constraintSize({ maxWidth: 452 }).height('100%')
    }.width('100%').height('100%').padding({ top: 40, bottom: 40, left: 48, right: 48 })
      .backgroundColor($r('app.color.paper'))
      .onVisibleAreaChange([0], (visible: boolean): void => {
        if (visible) { this.navigationPending = false; this.refreshStudyProgress(); }
      })
  }

  @Builder
  tallTile(p: PracticeTileParams) {
    Row({ space: 18 }) {
      LineIcon({ d: p.title === '学习报告' ? 'M5 20 V11 M12 20 V5 M19 20 V14' :
        (p.title === '假期' ? 'M4 5 H20 V20 H4 Z M4 10 H20 M9 3 V7 M15 3 V7' :
        (p.title === '书斋商店' ? 'M12 3 L20 12 L12 21 L4 12 Z' : 'M6 4 H18 V20 H8 Q6 20 6 18 Z M6 16 H18')),
        iconSize: 22, color: $r('app.color.ink') })
      Column({ space: 6 }) {
        Text(p.title).fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Text(p.subtitle).fontSize(14).fontColor($r('app.color.muted'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.layoutWeight(1).height(108).padding(20)
      .backgroundColor($r('app.color.card')).borderRadius(24)
      .accessibilityText(`${p.title}，${p.subtitle}`)
      .onClick((): void => {
      if (p.title === '学习报告') { this.openRoute(Routes.REPORT); }
      else if (p.title === '假期') { this.openRoute(Routes.LEAVE); }
      else if (p.title === '书斋商店') { this.openRoute(Routes.SHOP); }
      else { this.openRoute(Routes.FOX_BOOK); }
    })
  }

  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        Column({ space: 16 }) {
          Row() {
            Text('修行').fontSize(40).letterSpacing(6).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Blank()
            Text(this.headerText()).fontSize(15).fontColor($r('app.color.muted'))
          }.width('100%')
          Stack() {
            Circle().width('100%').height('100%').fill($r('app.color.paper')).stroke($r('app.color.circle_outline')).strokeWidth(1)
            AningFox({ tails: this.tails(), foxSize: this.wideFoxSize, eyesOpen: false, breathing: true, dim: this.foxDim })
          }.width('100%').constraintSize({ maxWidth: 420 }).aspectRatio(1)
            .onAreaChange((oldArea: Area, newArea: Area): void => {
            this.wideFoxSize = Math.max(120, Math.min(384, parseFloat(String(newArea.width)) - 24));
          })
          Row() {
            Text(`${this.foxName} · ${tailName(this.tails())}`).fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Blank()
            Text(this.estimateText()).fontSize(14).fontColor($r('app.color.muted'))
          }.width('100%')
          Row({ space: 6 }) {
            ForEach(this.nodes, (node: number): void => {
              Column({ space: 8 }) {
                Row().width('100%').height(8).borderRadius(4).backgroundColor(node <= this.tails() ? $r('app.color.ink') :
                (node === this.tails() + 1 ? $r('app.color.report_heat_2') : $r('app.color.circle_outline')))
                Text(tailName(node)).fontSize(12).fontColor($r('app.color.muted'))
              }.layoutWeight(1)
            }, (node: number): string => `${node}`)
          }.width('100%')
        }.width('100%').padding(32).backgroundColor($r('app.color.card_soft')).borderRadius(32)
        Row({ space: 28 }) {
          Column({ space: 8 }) {
            Text('修为').fontSize(14).fontColor($r('app.color.on_ink_muted'))
            Text(`${Math.floor(this.practiceHours * 10) / 10} / ${this.goalTotalHours} 小时`)
              .fontSize(30).fontWeight(FontWeight.Bold).fontColor($r('app.color.on_ink'))
          }.width('46%').alignItems(HorizontalAlign.Start)
          Column({ space: 12 }) {
            Progress({ value: Math.min(100, this.practiceHours / Math.max(1, this.goalTotalHours) * 100), total: 100 })
              .color($r('app.color.night_gold')).backgroundColor($r('app.color.body_secondary')).width('100%')
            Text(this.paceText()).fontSize(14).fontColor($r('app.color.on_ink_muted')).lineHeight(24)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').padding(28).backgroundColor($r('app.color.ink')).borderRadius(28)
        Row({ space: 16 }) {
          this.tallTile({ title: '学习报告', subtitle: `今天 ${formatHours(this.todayMinutes / 60)}` })
          this.tallTile({ title: '假期', subtitle: `还有 ${this.leaveAvailable} 天可请` })
        }.width('100%').height(108)
        Row({ space: 16 }) {
          this.tallTile({ title: '书斋商店', subtitle: `灵石 ${this.stones}` })
          this.tallTile({ title: '狐谱', subtitle: this.tails() === 9 ? '可以出关了' : '修满后收进这里' })
        }.width('100%').height(108)
        Row({ space: 12 }) {
          Column({ space: 4 }) {
            Text('案前同桌').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Text(this.companionPaired ? `与 ${this.partnerNickname || '同桌'} 静坐` : '邀一位熟人跨端共修')
              .fontSize(14).fontColor($r('app.color.muted'))
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text('›').fontSize(20).fontColor($r('app.color.muted'))
        }
          .width('100%').height(76).padding({ left: 24, right: 24 })
          .borderRadius(24).backgroundColor($r('app.color.card'))
          .onClick((): void => { this.openRoute(Routes.COMPANION); })

      }.width('100%').padding({ top: 44, left: 48, right: 48, bottom: 48 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .onVisibleAreaChange([0], (visible: boolean): void => {
        if (visible) { this.navigationPending = false; this.refreshStudyProgress(); }
      })
      .backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  build() {
    if (this.wide) {
      this.wideBody()
    } else if (this.tall) {
      this.tallBody()
    } else {
    Scroll() {
      Row() {
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            Text('修行').fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Blank()
            Text(this.headerText()).fontSize(12).fontColor($r('app.color.muted')).maxLines(2)
          }.width('100%')
          Stack({ alignContent: Alignment.Center }) {
            Column().width(180).height(180).borderRadius(90).backgroundColor($r('app.color.card_soft'))
              .border({ width: 1.5, color: $r('app.color.line') })
            Row().width(180).height(1).backgroundColor($r('app.color.line')).translate({ y: 90 })
            AningFox({ tails: this.tails(), foxSize: 190, eyesOpen: false, breathing: true, dim: this.foxDim })
              .translate({ y: 10 })
          }.width('100%').height(200)
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              Text(`${this.foxName} · ${tailName(this.tails())}`)
                .fontSize(17).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              Blank()
              Text(`修为 ${Math.floor(this.practiceHours * 10) / 10} / ${this.nextThreshold()} 小时`)
                .fontSize(12).fontColor($r('app.color.muted'))
            }.width('100%')
            Row() {
              ForEach(this.nodes, (node: number) => {
                Column().width(node === this.tails() + 1 ? 14 : 10).height(node === this.tails() + 1 ? 14 : 10)
                  .borderRadius(node === this.tails() + 1 ? 7 : 5)
                  .backgroundColor(node <= this.tails() ? $r('app.color.ink') : $r('app.color.paper'))
                  .border({ width: node === this.tails() + 1 ? 2 : 1,
                  color: node <= this.tails() + 1 ? $r('app.color.ink') : $r('app.color.line') })
                if (node < 9) {
                  Row().layoutWeight(1).height(2)
                    .backgroundColor(node < this.tails() ? $r('app.color.ink') : $r('app.color.line'))
                }
              }, (node: number) => node.toString())
            }.width('100%').height(18).accessibilityText(`已修成${tailName(this.tails())}，${this.estimateText()}`)
            Row() {
              Text('一尾').fontSize(12).fontColor($r('app.color.muted'))
              Blank()
              Text(this.estimateText()).fontSize(12).fontColor($r('app.color.muted'))
              Blank()
              Text('九尾').fontSize(12).fontColor($r('app.color.muted'))
            }.width('100%')
            Text(this.paceText()).fontSize(13).fontColor($r('app.color.muted'))
              .width('100%').padding(10).borderRadius(12).backgroundColor($r('app.color.card_soft'))
          }.width('100%')
          Column({ space: 10 }) {
            Row({ space: 10 }) {
              this.tile({ title: '学习报告', subtitle: `今天 ${formatHours(this.todayMinutes / 60)}` })
              this.tile({ title: '假期', subtitle: `还有 ${this.leaveAvailable} 天可请` })
            }.width('100%')
            Row({ space: 10 }) {
              this.tile({ title: '书斋商店', subtitle: `灵石 ${this.stones}` })
              this.tile({ title: '狐谱', subtitle: this.tails() === 9 ? '可以出关了' : '修满后收进这里' })
            }.width('100%')
            Row() {
              this.tile({
                title: '案前同桌',
                subtitle: this.companionPaired ? `与 ${this.partnerNickname || '同桌'} 并坐` : '邀熟人跨端共修'
              })
            }.width('100%')
          }.width('100%')
        }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').padding({ top: 40, left: 24, right: 24, bottom: 16 })
      }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
    }.width('100%').height('100%').scrollBar(BarState.Off).backgroundColor($r('app.color.paper'))
      .onVisibleAreaChange([0], (visible: boolean): void => {
      if (visible) { this.navigationPending = false; this.refreshStudyProgress(); }
    })
    }
  }
}
