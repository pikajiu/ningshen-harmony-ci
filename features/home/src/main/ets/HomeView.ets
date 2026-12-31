import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY, isTablet } from '@ns/core';
import { CONTENT_MAX_WIDTH, LineIcon } from '@ns/uikit';
import { promptAction, router } from '@kit.ArkUI';
import { AningFox } from '@ns/uikit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { todayKey, Routes, SoundPlayer } from '@ns/core';
import { DayTotal, StudyStore, CompanionSync, partnerStateLabel } from '@ns/data';
import { PickerSheet } from './PickerSheet';
import { formatHours, hoursToNextTail, tailName, tailThresholds, tailsAt, MAX_TAILS, foxTouchLine, Haptics } from '@ns/core';

interface GoalStepParams {
  step: string;
}

const WEEKDAYS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

/** 首页（学习）：今天的进度 + 开始按钮 + 角落里的阿凝 */
@Component
export struct HomeView {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @StorageLink('subjects') savedSubjects: string = '["行测","申论","英语","数学"]';
  @StorageLink('customMinutes') customMinutes: number = 90;
  @StorageLink('whiteNoise') whiteNoise: string = 'off';
  @State addingSubject: boolean = false;
  @State newSubject: string = '';
  @State customVisible: boolean = false;
  @State weekDays: DayTotal[] = [];
  @State weekFailed: boolean = false;
  @State wideContentWidth: number = 1336;
  @State wideContentHeight: number = 960;
  private durations: number[] = [25, 45, 60];
  onOpenPractice: () => void = () => {};
  @Link pickerVisible: boolean;
  private routePending: boolean = false;
  @State averageDailyHours: number = 0;
  @State currentDay: string = todayKey(new Date());
  @State contentHeight: number = 0;
  @State tallWeekHeight: number = 280;
  @StorageLink('goalExamName') goalExamName: string = '';
  @StorageLink('goalExamDate') goalExamDate: string = '';
  @StorageLink('practiceHours') practiceHours: number = 0;
  @StorageLink('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('dailyGoalHours') dailyGoalHours: number = 4;
  @StorageLink('todayMinutes') @Watch('refreshExamPlan') todayMinutes: number = 0;
  @StorageLink('subject') subject: string = '行测';
  @StorageLink('pomodoroMinutes') pomodoroMinutes: number = 25;
  @StorageLink('foxName') foxName: string = '阿凝';
  @StorageProp('companionConsented') companionConsented: boolean = false;
  @StorageProp('companionPaired') companionPaired: boolean = false;
  @StorageProp('partnerNickname') partnerNickname: string = '';
  @StorageProp('partnerState') partnerState: string = 'offline';
  @StorageProp('partnerElapsed') partnerElapsed: number = 0;
  @State foxNoteIndex: number = -1;
  @State foxScale: number = 1;
  private examSegments: number[] = [0, 1, 2, 3, 4, 5, 6, 7, 8];
  private refreshVersion: number = 0;

  aboutToAppear(): void {
    this.refreshExamPlan();
  }

  private companionCapsuleText(): string {
    if (!this.companionPaired) {
      return '案前同桌 · 邀熟人共修';
    }
    const name: string = this.partnerNickname.length > 0 ? this.partnerNickname : '同桌';
    return `${name} · ${partnerStateLabel(this.partnerState, this.partnerElapsed)}`;
  }

  @Builder
  companionCapsule() {
    Row() {
      Row({ space: 6 }) {
        Text(this.companionCapsuleText())
          .fontSize(12)
          .fontColor($r('app.color.ink'))
          .maxLines(1)
        Text('›')
          .fontSize(13)
          .fontColor($r('app.color.muted'))
      }
        .height(34)
        .padding({ left: 12, right: 10 })
        .borderRadius(17)
        .backgroundColor($r('app.color.card_soft'))
    }
      .constraintSize({ minHeight: 48 })
      .alignItems(VerticalAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .accessibilityText(this.companionCapsuleText())
      .onClick((): void => {
        this.openRoute(Routes.COMPANION);
      })
  }

  private refreshExamPlan(): void {
    if (this.companionConsented) {
      CompanionSync.refresh(getContext(this)).catch((): void => {});
    }
    const end: Date = new Date();
    this.currentDay = todayKey(end);
    this.refreshWeek(end);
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
      hilog.error(0x0000, 'HomeView', '读取七日学习时长失败：%{public}s', String(e));
    });
  }

  private examDate(): Date | undefined {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(this.goalExamDate)) { return undefined; }
    const parts: string[] = this.goalExamDate.split('-');
    const date: Date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
    return Number.isFinite(date.getTime()) && todayKey(date) === this.goalExamDate ? date : undefined;
  }

  private examDaysLeft(): number {
    const date: Date | undefined = this.examDate();
    if (date === undefined) { return -1; }
    const parts: string[] = this.currentDay.split('-');
    // 按自然日计算，避免夏令时与当天时刻影响。
    const start: number = Date.UTC(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
    const end: number = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate());
    return Math.round((end - start) / 86400000);
  }

  private showExamCard(): boolean {
    return this.goalExamName.trim().length > 0 && this.examDaysLeft() >= 0;
  }

  private examTitle(): string {
    const date: Date | undefined = this.examDate();
    return date === undefined ? '' : `${this.goalExamName} · ${date.getMonth() + 1}月${date.getDate()}日`;
  }

  private projectionText(): string {
    const days: number = this.examDaysLeft();
    if (days <= 0) { return ''; }
    if (this.tails() >= MAX_TAILS) { return '九尾已满，安心备考'; }
    const remaining: number = Math.max(0, this.goalTotalHours - this.practiceHours);
    if (this.averageDailyHours >= 0.05 && this.averageDailyHours * days >= remaining) {
      return `按最近每天 ${formatHours(this.averageDailyHours)}，考前能修满九尾`;
    }
    return `考前修满九尾，每天要学 ${formatHours(remaining / days)}`;
  }

  private examAccessibilityText(): string {
    const countdown: string = this.examDaysLeft() === 0 ? '今天考试，阿凝陪你，稳稳发挥' :
      `还有 ${this.examDaysLeft()} 天，${this.projectionText()}`;
    return `${this.examTitle()}，${countdown}，当前${tailName(this.tails())}`;
  }

  @Builder
  examCard() {
    Column({ space: 6 }) {
      Text(this.examTitle())
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
      if (this.examDaysLeft() === 0) {
        Text('今天考试')
          .fontSize(28)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.cinnabar_text'))
        Text('阿凝陪你，稳稳发挥')
          .fontSize(13)
          .fontColor($r('app.color.muted'))
          .lineHeight(20)
      } else {
        Row({ space: 8 }) {
          Text('还有').fontSize(14).fontColor($r('app.color.muted'))
          Text(`${this.examDaysLeft()}`)
            .fontSize(40)
            .fontWeight(300)
            .fontColor($r('app.color.cinnabar_text'))
            .fontFeature('"tnum" on')
          Text('天').fontSize(14).fontColor($r('app.color.muted'))
        }
      }
      Row({ space: 4 }) {
        ForEach(this.examSegments, (segment: number) => {
          Row()
            .layoutWeight(1)
            .height(6)
            .borderRadius(3)
            .backgroundColor(segment < this.tails() ? $r('app.color.ink') :
              (segment === this.tails() ? $r('app.color.gold') : $r('app.color.line')))
            .opacity(segment === this.tails() ? 0.5 : 1)
        }, (segment: number): string => `${segment}`)
      }.width('100%')
      if (this.examDaysLeft() > 0) {
        Text(this.projectionText())
          .fontSize(13)
          .fontColor($r('app.color.muted'))
          .lineHeight(20)
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ top: 16, bottom: 16, left: 20, right: 20 })
    .backgroundColor($r('app.color.card'))
    .borderRadius(24)
    .margin({ top: 12, bottom: 12 })
    .accessibilityGroup(true)
    .accessibilityText(this.examAccessibilityText())
  }

  private dateText(): string {
    const d: Date = new Date();
    return `${d.getMonth() + 1} 月 ${d.getDate()} 日 · ${WEEKDAYS[d.getDay()]}`;
  }

  private tails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  private nextText(): string {
    const t: number = this.tails();
    if (t >= MAX_TAILS) {
      return '已修满九尾';
    }
    const need: number = hoursToNextTail(this.practiceHours, tailThresholds(this.goalTotalHours));
    // 例如：“离第四尾还差 45 小时”
    return `离第${tailName(t + 1)}还差 ${formatHours(need)}`;
  }

  private todayRatio(): number {
    const goalMinutes: number = this.dailyGoalHours * 60;
    if (goalMinutes <= 0) {
      return 0;
    }
    return Math.min(1, this.todayMinutes / goalMinutes);
  }

  private subjects(): string[] {
    const names: string[] = [];
    try {
      const parsed: Object = JSON.parse(this.savedSubjects);
      if (Array.isArray(parsed)) {
        const values: Object[] = parsed as Object[];
        for (let i: number = 0; i < values.length; i++) {
          const value: Object = values[i];
          if (typeof value === 'string' && value.trim().length > 0 && names.indexOf(value) < 0) {
            names.push(value);
          }
        }
      }
    } catch (e) {
      hilog.error(0x0000, 'HomeView', '读取科目失败：%{public}s', String(e));
    }
    if (names.length === 0) { names.push('行测', '申论', '英语', '数学'); }
    if (this.subject.length > 0 && names.indexOf(this.subject) < 0) { names.push(this.subject); }
    return names;
  }

  private addSubject(): void {
    const name: string = this.newSubject.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入科目名称' });
      return;
    }
    const names: string[] = this.subjects();
    if (names.indexOf(name) < 0) { names.push(name); }
    this.savedSubjects = JSON.stringify(names);
    this.subject = name;
    this.newSubject = '';
    this.addingSubject = false;
  }

  private greeting(): string {
    const hour: number = new Date().getHours();
    return `${hour < 5 ? '夜深了' : hour < 11 ? '早上好' :(hour < 14 ? '中午好' : (hour < 18 ? '下午好' : '晚上好'))}，接着修行吧`;
  }

  private noiseName(): string {
    return SoundPlayer.noiseLabel(this.whiteNoise, '白噪音：关');
  }

  private cycleNoise(): void {
    this.whiteNoise = SoundPlayer.nextNoise(this.whiteNoise);
  }

  private openRoute(name: string): void {
    if (this.routePending) { return; }
    this.routePending = true;
    router.pushNamedRoute({ name: name }).catch((e: Object): void => {
      hilog.error(0x0000, 'HomeView', '打开页面失败：%{public}s', String(e));
      this.routePending = false;
      promptAction.showToast({ message: '页面打开失败，请重试' });
    });
  }

  private openGoalSetup(): void {
    if (this.routePending) { return; }
    this.routePending = true;
    const params: GoalStepParams = { step: 'goal' };
    router.pushNamedRoute({ name: Routes.ONBOARDING, params: params }).catch((e: Object): void => {
      hilog.error(0x0000, 'HomeView', '打开目标设置失败：%{public}s', String(e));
      this.routePending = false;
      promptAction.showToast({ message: '目标设置打开失败，请重试' });
    });
  }

  private touchFox(): void {
    this.foxNoteIndex = this.foxNoteIndex + 1;
    Haptics.light();
    animateTo({ duration: 140, curve: Curve.EaseOut }, (): void => {
      this.foxScale = 1.05;
    });
    setTimeout((): void => {
      animateTo({ duration: 220, curve: Curve.EaseInOut }, (): void => {
        this.foxScale = 1;
      });
    }, 150);
  }

  private weekVersion: number = 0;

  private refreshWeek(now: Date): void {
    const start: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    start.setDate(start.getDate() - (start.getDay() + 6) % 7);
    const end: Date = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 6);
    const version: number = ++this.weekVersion;
    StudyStore.range(todayKey(start), todayKey(end)).then((days: DayTotal[]): void => {
      if (version !== this.weekVersion) { return; }
      this.weekDays = days;
      this.weekFailed = days.length !== 7;
    }).catch((e: Object): void => {
      if (version === this.weekVersion) { this.weekDays = []; this.weekFailed = true; }
      hilog.error(0x0000, 'HomeView', '读取本周学习时长失败：%{public}s', String(e));
    });
  }

  private barHeight(minutes: number): number {
    let max: number = Math.max(60, this.dailyGoalHours * 60);
    for (let i: number = 0; i < this.weekDays.length; i++) {
      max = Math.max(max, this.weekDays[i].minutes);
    }
    return minutes <= 0 ? 0 : Math.max(2, Math.min(140, minutes / max * 140));
  }

  private rightWidth(): number {
    return Math.min(408, (this.wideContentWidth - 96 - 28) * 0.4);
  }

  private panelPadding(): number {
    return this.wideContentWidth < 1200 ? 24 : 44;
  }

  private panelInnerWidth(): number {
    return this.wideContentWidth - 96 - 28 - this.rightWidth() - this.panelPadding() * 2;
  }

  private foxDiameter(): number {
    return Math.min(320, this.panelInnerWidth());
  }

  @Builder
  widePicker(): void {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center, justifyContent: FlexAlign.Center }) {
      Column({ space: 16 }) {
        Text('学什么').fontSize(14).fontColor($r('app.color.muted'))
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.subjects(), (name: string): void => {
            Button(name).height(44).borderRadius(22).margin({ right: 10, bottom: 8 })
              .fontSize(15).fontColor(this.subject === name ? $r('app.color.on_ink') : $r('app.color.ink'))
              .backgroundColor(this.subject === name ? $r('app.color.ink') : $r('app.color.card'))
              .border({ width: 1, color: $r('app.color.line') })
              .accessibilityText(`${name}${this.subject === name ? '，已选中' : ''}`)
              .onClick((): void => { this.subject = name; })
          }, (name: string): string => name)
          Button('+ 新科目').height(48).fontColor($r('app.color.muted'))
            .backgroundColor($r('app.color.paper')).border({ width: 1, color: $r('app.color.subject_outline'), style: BorderStyle.Dashed })
            .onClick((): void => { this.addingSubject = !this.addingSubject; })
        }.width('100%')
        if (this.addingSubject) {
          Row({ space: 8 }) {
            TextInput({ placeholder: '输入新科目', text: this.newSubject }).height(48).layoutWeight(1).maxLength(12)
              .fontColor($r('app.color.ink')).backgroundColor($r('app.color.card'))
              .onChange((value: string): void => { this.newSubject = value; }).onSubmit((): void => this.addSubject())
            Button('添加').height(48).fontColor($r('app.color.on_ink')).backgroundColor($r('app.color.ink'))
              .onClick((): void => this.addSubject())
          }
        }
        Text('学多久').fontSize(14).fontColor($r('app.color.muted'))
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.durations, (minutes: number): void => {
            Button(`${minutes} 分`).height(44).margin({ right: 10, bottom: 8 })
              .fontColor(this.pomodoroMinutes === minutes ? $r('app.color.on_ink') : $r('app.color.ink'))
              .backgroundColor(this.pomodoroMinutes === minutes ? $r('app.color.ink') : $r('app.color.card'))
              .accessibilityText(`${minutes} 分钟${this.pomodoroMinutes === minutes ? '，已选中' : ''}`)
              .onClick((): void => { this.pomodoroMinutes = minutes; this.customVisible = false; })
          }, (minutes: number): string => `${minutes}`)
          Button(`自定义 ${this.customMinutes}`).height(44).margin({ right: 10, bottom: 8 })
            .fontColor(this.pomodoroMinutes > 0 && this.durations.indexOf(this.pomodoroMinutes) < 0 ? $r('app.color.on_ink') : $r('app.color.ink'))
            .backgroundColor(this.pomodoroMinutes > 0 && this.durations.indexOf(this.pomodoroMinutes) < 0 ? $r('app.color.ink') : $r('app.color.card'))
            .accessibilityText(`自定义 ${this.customMinutes} 分钟${this.pomodoroMinutes > 0 && this.durations.indexOf(this.pomodoroMinutes) < 0 ? '，已选中' : ''}`)
            .onClick((): void => { this.pomodoroMinutes = this.customMinutes; this.customVisible = !this.customVisible; })
          Button('不限时').height(44)
            .fontColor(this.pomodoroMinutes === 0 ? $r('app.color.on_ink') : $r('app.color.ink'))
            .backgroundColor(this.pomodoroMinutes === 0 ? $r('app.color.ink') : $r('app.color.card'))
            .accessibilityText(this.pomodoroMinutes === 0 ? '不限时，已选中' : '不限时')
            .onClick((): void => { this.pomodoroMinutes = 0; this.customVisible = false; })
        }.width('100%')
        if (this.customVisible) {
          Slider({ value: this.customMinutes, min: 10, max: 120, step: 5 })
            .selectedColor($r('app.color.ink')).trackColor($r('app.color.line'))
            .accessibilityText(`自定义时长，${this.customMinutes} 分钟`)
            .onChange((value: number): void => {
              this.customMinutes = Math.max(10, Math.min(120, Math.round(value / 5) * 5));
              this.pomodoroMinutes = this.customMinutes;
            })
        }
      }.width(this.wideContentWidth < 1200 ? '100%' : Math.max(1, this.panelInnerWidth() - 216))
        .margin({ right: this.wideContentWidth < 1200 ? 0 : 28, bottom: this.wideContentWidth < 1200 ? 16 : 0 })
        .alignItems(HorizontalAlign.Start)
      Button({ type: ButtonType.Circle }) {
        Column({ space: 4 }) {
          Text('开始').fontSize(30).fontWeight(FontWeight.Bold).letterSpacing(6).fontColor($r('app.color.on_ink'))
          Text(this.pomodoroMinutes === 0 ? '正计时' : `${this.pomodoroMinutes} 分钟`)
            .fontSize(14).fontColor($r('app.color.on_ink_muted'))
        }
      }.width(140).height(140).backgroundColor($r('app.color.ink'))
        .accessibilityText('开始专注').onClick((): void => this.openRoute(Routes.FOCUS))
    }.width('100%').padding(24).borderRadius(28).backgroundColor($r('app.color.paper'))
  }

  @Builder
  wideToday(): void {
    Column({ space: 14 }) {
      Text('今天已专注').fontSize(14).fontColor($r('app.color.muted'))
      Text(formatHours(this.todayMinutes / 60)).fontSize(54).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Progress({ value: this.todayRatio() * 100, total: 100, type: ProgressType.Linear })
        .width('100%').color($r('app.color.ink')).backgroundColor($r('app.color.card_soft'))
      Row() {
        Text(`每日目标 ${formatHours(this.dailyGoalHours)}`).fontSize(13).fontColor($r('app.color.muted'))
        Blank()
        Text(`${Math.round(this.todayRatio() * 100)}%`).fontSize(13).fontColor($r('app.color.muted'))
      }.width('100%')
    }.width('100%').padding({ top: 28, bottom: 28, left: 30, right: 30 })
      .alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.card')).borderRadius(28)
  }

  @Builder
  wideExam(): void {
    Column({ space: 14 }) {
      Row() {
        Text(this.goalExamName).fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        Text(this.goalExamDate).fontSize(13).fontColor($r('app.color.muted'))
      }.width('100%')
      if (this.examDaysLeft() === 0) {
        Text('今天考试').fontSize(36).fontWeight(FontWeight.Bold).fontColor($r('app.color.cinnabar_text'))
        Text('阿凝陪你，稳稳发挥').fontSize(13).fontColor($r('app.color.muted'))
      } else {
        Row({ space: 10 }) {
          Text('还有').fontSize(15).fontColor($r('app.color.muted'))
          Text(`${this.examDaysLeft()}`).fontSize(56).fontWeight(FontWeight.Bold).fontColor($r('app.color.cinnabar_text'))
          Text('天').fontSize(15).fontColor($r('app.color.muted'))
        }
      }
      Row({ space: 5 }) {
        ForEach(this.examSegments, (segment: number): void => {
          Row().layoutWeight(1).height(6).borderRadius(3)
            .backgroundColor(segment < this.tails() ? $r('app.color.ink') :
              (segment === this.tails() ? $r('app.color.report_heat_2') : $r('app.color.line')))
        }, (segment: number): string => `${segment}`)
      }.width('100%')
      if (this.examDaysLeft() > 0) {
        Text(this.projectionText()).fontSize(13).lineHeight(20).fontColor($r('app.color.muted'))
      }
    }.width('100%').padding({ top: 28, bottom: 28, left: 30, right: 30 })
      .alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.card')).borderRadius(28)
      .accessibilityGroup(true).accessibilityText(this.examAccessibilityText())
  }

  @Builder
  wideWeek(): void {
    Column({ space: 16 }) {
      Row() {
        Text('这一周').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        Button('学习报告 ›').height(48).fontSize(13).fontColor($r('app.color.muted'))
          .backgroundColor($r('app.color.card')).onClick((): void => this.openRoute(Routes.REPORT))
      }.width('100%')
      if (this.weekFailed) {
        Text('暂时读不到学习记录').fontSize(13).fontColor($r('app.color.muted'))
      } else {
        Row({ space: 14 }) {
          ForEach(this.weekDays, (day: DayTotal, index: number): void => {
            Column({ space: 8 }) {
              Blank()
              Row().width(30).height(this.barHeight(day.minutes)).borderRadius(8)
                .backgroundColor(day.day === this.currentDay ? $r('app.color.ink') :
                  (day.minutes >= this.dailyGoalHours * 60 ? $r('app.color.report_heat_3') : $r('app.color.report_heat_1')))
              Text(['一', '二', '三', '四', '五', '六', '日'][index]).fontSize(12)
                .fontColor(day.day === this.currentDay ? $r('app.color.ink') : $r('app.color.muted'))
            }.layoutWeight(1).height(170).accessibilityGroup(true)
              .accessibilityText(`${day.day}，${formatHours(day.minutes / 60)}`)
          }, (day: DayTotal): string => day.day)
        }.width('100%')
      }
    }.width('100%').padding({ top: 20, bottom: 24, left: 30, right: 30 })
      .backgroundColor($r('app.color.card')).borderRadius(28)
  }

  @Builder
  wideBody(): void {
    Scroll() {
      Row({ space: 28 }) {
        Column({ space: 20 }) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            Column({ space: 10 }) {
              Text(this.dateText()).fontSize(15).letterSpacing(1).fontColor($r('app.color.muted'))
              Text(this.greeting()).fontSize(36).fontWeight(FontWeight.Bold).letterSpacing(2).fontColor($r('app.color.ink'))
            }.alignItems(HorizontalAlign.Start)
            Row({ space: 10 }) {
              this.companionCapsule()
              Button({ type: ButtonType.Capsule }) {
                Row({ space: 8 }) {
                  LineIcon({ d: 'M3 10 V14 M7 7 V17 M11 4 V20 M15 8 V16 M19 11 V13', iconSize: 18, color: $r('app.color.ink') })
                  Text(this.noiseName()).fontSize(14).fontColor($r('app.color.ink'))
                }
              }.height(44).padding({ left: 18, right: 18 }).borderRadius(22)
                .backgroundColor($r('app.color.paper')).border({ width: 1, color: $r('app.color.control_outline') })
                .accessibilityText(`白噪音，${this.noiseName()}，点击切换`).onClick((): void => this.cycleNoise())
            }.alignItems(VerticalAlign.Center)
          }.width('100%')
          Column({ space: 18 }) {
            Stack() {
              AningFox({ tails: this.tails(), foxSize: this.foxDiameter() - 28, breathing: true })
            }.width(this.foxDiameter()).height(this.foxDiameter()).borderRadius(this.foxDiameter() / 2).backgroundColor($r('app.color.paper'))
              .border({ width: 1, color: $r('app.color.circle_outline') })
              .scale({ x: this.foxScale, y: this.foxScale })
              .accessibilityText(`轻触${this.foxName}互动`)
              .onClick((): void => this.touchFox())
            Text(`${this.foxName} · ${tailName(this.tails())}　${this.nextText()}`)
              .fontSize(15).fontColor($r('app.color.muted'))
            if (this.foxNoteIndex >= 0) {
              Text(foxTouchLine(this.foxNoteIndex, this.foxName))
                .fontSize(14).fontColor($r('app.color.ink')).textAlign(TextAlign.Center)
            }
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          this.widePicker()
        }.layoutWeight(1).constraintSize({ minHeight: Math.max(800, this.wideContentHeight - 80) })
          .padding({ top: 40, left: this.panelPadding(), right: this.panelPadding(), bottom: 36 })
          .backgroundColor($r('app.color.card_soft')).borderRadius(32)
        Column({ space: 20 }) {
          this.wideToday()
          if (this.showExamCard()) {
            this.wideExam()
          } else {
            Column({ space: 14 }) {
              Text(this.goalExamName.length > 0 ? '考试已结束，接着修行吧' : '长期修行，慢慢来')
                .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Row({ space: 5 }) {
                ForEach(this.examSegments, (segment: number): void => {
                  Row().layoutWeight(1).height(6).borderRadius(3)
                    .backgroundColor(segment < this.tails() ? $r('app.color.ink') : $r('app.color.line'))
                }, (segment: number): string => `${segment}`)
              }.width('100%')
              Text(this.nextText()).fontSize(13).fontColor($r('app.color.muted'))
              if (this.goalExamName.length === 0) {
                Text('设定考试倒计时 ›').fontSize(13).fontColor($r('app.color.ink'))
                  .margin({ top: 4 }).onClick((): void => this.openGoalSetup())
              }
            }.width('100%').padding(30).borderRadius(28).backgroundColor($r('app.color.card'))
          }
          this.wideWeek()
        }.width(this.rightWidth())
      }.width('100%').alignItems(VerticalAlign.Top).padding({ top: 40, bottom: 40, left: 48, right: 48 })
    }.width('100%').height('100%').scrollBar(BarState.Off).backgroundColor($r('app.color.paper'))
      .onAreaChange((_oldArea: Area, area: Area): void => {
        this.wideContentWidth = Number(area.width);
        this.wideContentHeight = Number(area.height);
      })
      .onVisibleAreaChange([0], (visible: boolean): void => {
        if (visible) { this.routePending = false; this.refreshExamPlan(); }
      })
  }

  @Builder
  tallWeek(): void {
    Column({ space: 16 }) {
      Row() {
        Text('这一周').fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Blank()
        Button('学习报告 ›').height(44).fontSize(13).fontColor($r('app.color.muted'))
          .backgroundColor($r('app.color.card')).onClick((): void => this.openRoute(Routes.REPORT))
      }.width('100%')
      if (this.weekFailed) {
        Text('暂时读不到学习记录').fontSize(13).fontColor($r('app.color.muted'))
      } else {
        Row({ space: 14 }) {
          ForEach(this.weekDays, (day: DayTotal, index: number): void => {
            Column({ space: 8 }) {
              Blank()
              Row().width(this.tall ? 30 : 18).height(this.barHeight(day.minutes) / 140 * Math.max(this.tall ? 140 : 100, this.tallWeekHeight - 130)).borderRadius(this.tall ? 8 : 6)
                .backgroundColor(day.day === this.currentDay ? $r('app.color.ink') :
                  (day.minutes >= this.dailyGoalHours * 60 ? $r('app.color.report_heat_3') : $r('app.color.report_heat_1')))
              Text(['一', '二', '三', '四', '五', '六', '日'][index]).fontSize(12)
                .fontColor(day.day === this.currentDay ? $r('app.color.ink') : $r('app.color.muted'))
            }.layoutWeight(1).height(Math.max(170, this.tallWeekHeight - 100)).accessibilityGroup(true)
              .accessibilityText(`${day.day}，${formatHours(day.minutes / 60)}`)
          }, (day: DayTotal): string => day.day)
        }.width('100%')
      }
    }.width('100%').height('100%').padding(this.tall ? { top: 20, bottom: 24, left: 30, right: 30 } : { top: 16, bottom: 18, left: 16, right: 16 })
      .backgroundColor($r('app.color.card')).borderRadius(this.tall ? 28 : 22)
  }

  @Builder
  tallPicker(): void {
    Column({ space: 16 }) {
      Column({ space: 16 }) {
        Text('学什么').fontSize(14).fontColor($r('app.color.muted'))
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.subjects(), (name: string): void => {
            Button(name).height(44).borderRadius(22).margin({ right: 10, bottom: 8 })
              .fontSize(15).fontColor(this.subject === name ? $r('app.color.on_ink') : $r('app.color.ink'))
              .backgroundColor(this.subject === name ? $r('app.color.ink') : $r('app.color.card'))
              .border({ width: 1, color: $r('app.color.line') })
              .accessibilityText(`${name}${this.subject === name ? '，已选中' : ''}`)
              .onClick((): void => { this.subject = name; })
          }, (name: string): string => name)
          Button('+ 新科目').height(48).fontColor($r('app.color.muted'))
            .backgroundColor($r('app.color.paper')).border({ width: 1, color: $r('app.color.subject_outline'), style: BorderStyle.Dashed })
            .onClick((): void => { this.addingSubject = !this.addingSubject; })
        }.width('100%')
        if (this.addingSubject) {
          Row({ space: 8 }) {
            TextInput({ placeholder: '输入新科目', text: this.newSubject }).height(48).layoutWeight(1).maxLength(12)
              .fontColor($r('app.color.ink')).backgroundColor($r('app.color.card'))
              .onChange((value: string): void => { this.newSubject = value; }).onSubmit((): void => this.addSubject())
            Button('添加').height(48).fontColor($r('app.color.on_ink')).backgroundColor($r('app.color.ink'))
              .onClick((): void => this.addSubject())
          }
        }
        Text('学多久').fontSize(14).fontColor($r('app.color.muted'))
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.durations, (minutes: number): void => {
            Button(`${minutes} 分`).height(44).margin({ right: 10, bottom: 8 })
              .fontColor(this.pomodoroMinutes === minutes ? $r('app.color.on_ink') : $r('app.color.ink'))
              .backgroundColor(this.pomodoroMinutes === minutes ? $r('app.color.ink') : $r('app.color.card'))
              .accessibilityText(`${minutes} 分钟${this.pomodoroMinutes === minutes ? '，已选中' : ''}`)
              .onClick((): void => { this.pomodoroMinutes = minutes; this.customVisible = false; })
          }, (minutes: number): string => `${minutes}`)
          Button(`自定义 ${this.customMinutes}`).height(44).margin({ right: 10, bottom: 8 })
            .fontColor(this.pomodoroMinutes > 0 && this.durations.indexOf(this.pomodoroMinutes) < 0 ? $r('app.color.on_ink') : $r('app.color.ink'))
            .backgroundColor(this.pomodoroMinutes > 0 && this.durations.indexOf(this.pomodoroMinutes) < 0 ? $r('app.color.ink') : $r('app.color.card'))
            .accessibilityText(`自定义 ${this.customMinutes} 分钟${this.pomodoroMinutes > 0 && this.durations.indexOf(this.pomodoroMinutes) < 0 ? '，已选中' : ''}`)
            .onClick((): void => { this.pomodoroMinutes = this.customMinutes; this.customVisible = !this.customVisible; })
          Button('不限时').height(44)
            .fontColor(this.pomodoroMinutes === 0 ? $r('app.color.on_ink') : $r('app.color.ink'))
            .backgroundColor(this.pomodoroMinutes === 0 ? $r('app.color.ink') : $r('app.color.card'))
            .accessibilityText(this.pomodoroMinutes === 0 ? '不限时，已选中' : '不限时')
            .onClick((): void => { this.pomodoroMinutes = 0; this.customVisible = false; })
        }.width('100%')
        if (this.customVisible) {
          Slider({ value: this.customMinutes, min: 10, max: 120, step: 5 })
            .selectedColor($r('app.color.ink')).trackColor($r('app.color.line'))
            .accessibilityText(`自定义时长，${this.customMinutes} 分钟`)
            .onChange((value: number): void => {
              this.customMinutes = Math.max(10, Math.min(120, Math.round(value / 5) * 5));
              this.pomodoroMinutes = this.customMinutes;
            })
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
      Button(this.pomodoroMinutes === 0 ? '开始 · 不限时' : `开始 · ${this.pomodoroMinutes} 分钟`)
        .width('100%').height(this.tall ? 64 : 52).borderRadius(this.tall ? 32 : 26).fontSize(this.tall ? 22 : 18)
        .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
        .accessibilityText('开始专注').onClick((): void => this.openRoute(Routes.FOCUS))
    }.width('100%').padding(this.tall ? 24 : 16).borderRadius(this.tall ? 28 : 20).backgroundColor($r('app.color.paper'))
  }

  @Builder
  tallGoalCard(): void {
    if (this.showExamCard()) {
      this.wideExam()
    } else {
      Column({ space: 14 }) {
        Text(this.goalExamName.length > 0 ? '考试已结束，接着修行吧' : '长期修行，慢慢来')
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Row({ space: 5 }) {
          ForEach(this.examSegments, (segment: number): void => {
            Row().layoutWeight(1).height(6).borderRadius(3)
              .backgroundColor(segment < this.tails() ? $r('app.color.ink') : $r('app.color.line'))
          }, (segment: number): string => `${segment}`)
        }.width('100%')
        Text(this.nextText()).fontSize(13).fontColor($r('app.color.muted'))
        if (this.goalExamName.length === 0) {
          Text('设定考试倒计时 ›').fontSize(13).fontColor($r('app.color.ink'))
            .margin({ top: 4 }).onClick((): void => this.openGoalSetup())
        }
      }.width('100%').padding(this.tall ? 30 : 20).borderRadius(this.tall ? 28 : 22).backgroundColor($r('app.color.card'))
    }
  }

  @Builder
  tallBody(): void {
    Scroll() {
      Column({ space: this.tall ? 24 : 14 }) {
        Column({ space: this.tall ? 22 : 14 }) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            Column({ space: this.tall ? 10 : 6 }) {
              Text(this.dateText()).fontSize(this.tall ? 15 : 13).letterSpacing(1).fontColor($r('app.color.muted'))
              Text(this.greeting()).fontSize(this.tall ? 34 : 22).fontWeight(FontWeight.Bold).letterSpacing(this.tall ? 2 : 1).fontColor($r('app.color.ink'))
            }.alignItems(HorizontalAlign.Start)
            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              Row() {
                this.companionCapsule()
              }.margin({ right: 8 })
              Button({ type: ButtonType.Capsule }) {
                Row({ space: 8 }) {
                  LineIcon({ d: 'M3 10 V14 M7 7 V17 M11 4 V20 M15 8 V16 M19 11 V13', iconSize: 18, color: $r('app.color.ink') })
                  Text(this.noiseName()).fontSize(14).fontColor($r('app.color.ink'))
                }
              }.height(44).padding({ left: 18, right: 18 }).borderRadius(22)
                .backgroundColor($r('app.color.paper')).border({ width: 1, color: $r('app.color.control_outline') })
                .accessibilityText(`白噪音，${this.noiseName()}，点击切换`).onClick((): void => this.cycleNoise())
            }
          }.width('100%')
          Column({ space: this.tall ? 18 : 10 }) {
            Stack() {
              AningFox({ tails: this.tails(), foxSize: this.tall ? 272 : 128, breathing: true })
            }.width(this.tall ? 300 : 148).height(this.tall ? 300 : 148).borderRadius(this.tall ? 150 : 74).backgroundColor($r('app.color.paper'))
              .border({ width: 1, color: $r('app.color.circle_outline') })
              .scale({ x: this.foxScale, y: this.foxScale })
              .accessibilityText(`轻触${this.foxName}互动`)
              .onClick((): void => this.touchFox())
            Text(`${this.foxName} · ${tailName(this.tails())}　${this.nextText()}`)
              .fontSize(this.tall ? 15 : 13).fontColor($r('app.color.muted'))
            if (this.foxNoteIndex >= 0) {
              Text(foxTouchLine(this.foxNoteIndex, this.foxName))
                .fontSize(14).fontColor($r('app.color.ink')).textAlign(TextAlign.Center)
            }
          }.width('100%').justifyContent(FlexAlign.Center)
          this.tallPicker()
        }.width('100%').padding(this.tall ? { top: 36, left: 40, right: 40, bottom: 32 } : { top: 18, left: 16, right: 16, bottom: 18 })
          .backgroundColor($r('app.color.card_soft')).borderRadius(this.tall ? 32 : 24)
        if (this.tall) {
          Row({ space: 20 }) {
            Column() {
              this.wideToday()
            }.layoutWeight(1)
            Column() {
              this.tallGoalCard()
            }.layoutWeight(1)
          }.width('100%').alignItems(VerticalAlign.Top)
        } else {
          Column({ space: 12 }) {
            this.wideToday()
            this.tallGoalCard()
          }.width('100%')
        }
        Column() {
          this.tallWeek()
        }.width('100%').layoutWeight(1).constraintSize({ minHeight: this.tall ? 280 : 210 })
          .backgroundColor($r('app.color.card')).borderRadius(this.tall ? 28 : 22)
          .onAreaChange((_oldArea: Area, area: Area): void => { this.tallWeekHeight = Number(area.height); })
      }.width('100%').constraintSize({ minHeight: this.contentHeight })
        .padding(this.tall ? { top: 44, left: 48, right: 48, bottom: 48 } : { top: 16, left: 16, right: 16, bottom: 20 })
    }.width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onAreaChange((_oldArea: Area, area: Area): void => { this.contentHeight = Number(area.height); })
      .onVisibleAreaChange([0], (visible: boolean): void => {
        if (visible) { this.routePending = false; this.refreshExamPlan(); }
      })
  }

  build() {
    if (this.wide) {
      this.wideBody()
    } else if (this.tall || isTablet()) {
      this.tallBody()
    } else {
    Stack() {
      Scroll() {
        Row() {
          Column() {
            Row() {
              Text(this.dateText())
                .fontSize(14)
                .fontColor($r('app.color.muted'))
              Blank()
              this.companionCapsule()
            }.width('100%').alignItems(VerticalAlign.Center)

            Text('今天')
              .fontSize(15)
              .fontColor($r('app.color.muted'))
              .margin({ top: this.showExamCard() ? 12 : 28 })

            Text(formatHours(this.todayMinutes / 60))
              .fontSize(40)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.ink'))
              .fontFeature('"tnum" on')
              .margin({ top: 4 })

            Stack({ alignContent: Alignment.Start }) {
              Row()
                .width('100%')
                .height(4)
                .borderRadius(2)
                .backgroundColor($r('app.color.line'))
              Row()
                .width(`${Math.round(this.todayRatio() * 100)}%`)
                .height(4)
                .borderRadius(2)
                .backgroundColor($r('app.color.ink'))
            }
              .width('100%')
              .margin({ top: this.showExamCard() ? 10 : 14 })

            Row() {
              Text(`每日目标 ${formatHours(this.dailyGoalHours)}`)
                .fontSize(13)
                .fontColor($r('app.color.muted'))
              Blank()
              Text(`${Math.round(this.todayRatio() * 100)}%`)
                .fontSize(13)
                .fontColor($r('app.color.muted'))
                .fontFeature('"tnum" on')
            }
              .width('100%')
              .margin({ top: 8 })

            if (this.showExamCard()) {
              this.examCard()
            }

            Blank().layoutWeight(1)

            Column({ space: this.showExamCard() ? 8 : 14 }) {
              Button({ type: ButtonType.Circle }) {
                Column({ space: 6 }) {
                  Text('开始')
                    .fontSize(24)
                    .fontWeight(FontWeight.Medium)
                    .letterSpacing(4)
                    .fontColor($r('app.color.on_ink'))
                  Text(this.pomodoroMinutes === 0 ? '不限时' : `${this.pomodoroMinutes} 分钟`)
                    .fontSize(13)
                    .fontColor($r('app.color.on_ink'))
                    .opacity(0.7)
                }
              }
                .width(this.showExamCard() ? 148 : 176)
                .height(this.showExamCard() ? 148 : 176)
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .backgroundColor($r('app.color.ink'))
                .accessibilityText(this.pomodoroMinutes === 0 ? '开始专注，不限时' : `开始专注，${this.pomodoroMinutes} 分钟`)
                .onClick(() => {
                this.openRoute(Routes.FOCUS);
              })

              Row({ space: 6 }) {
                Text(this.subject)
                  .fontSize(15)
                  .fontColor($r('app.color.ink'))
                Text('⌄')
                  .fontSize(14)
                  .fontColor($r('app.color.muted'))
              }
                .height(44)
                .padding({ left: 12, right: 12 })
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .accessibilityText('选择科目和时长')
                .onClick(() => {
                animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
                  this.pickerVisible = true;
                });
              })
            }
              .width('100%')
              .alignItems(HorizontalAlign.Center)

            Blank().layoutWeight(1)

            Column({ space: 8 }) {
              if (this.foxNoteIndex >= 0) {
                Text(foxTouchLine(this.foxNoteIndex, this.foxName))
                  .fontSize(13)
                  .fontColor($r('app.color.muted'))
                  .width('100%')
                  .padding({ left: 4 })
              }
              Row({ space: 12 }) {
                Stack() {
                  AningFox({ tails: this.tails(), foxSize: 60, breathing: true })
                }
                  .scale({ x: this.foxScale, y: this.foxScale })
                  .accessibilityText(`轻触${this.foxName}互动`)
                  .onClick((): void => this.touchFox())
                Column({ space: 2 }) {
                  Text(`${this.foxName} · ${tailName(this.tails())}`)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.ink'))
                  Text(this.nextText())
                    .fontSize(13)
                    .fontColor($r('app.color.muted'))
                }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  .onClick(() => this.onOpenPractice())
                Text('›')
                  .fontSize(18)
                  .fontColor($r('app.color.muted'))
                  .onClick(() => this.onOpenPractice())
              }
                .width('100%')
                .padding({ top: 10, bottom: 10, left: 8, right: 16 })
                .borderRadius(20)
                .backgroundColor($r('app.color.card'))
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .accessibilityText('查看阿凝的修行进度')
            }.width('100%')
          }.width('100%')
            .constraintSize({ maxWidth: CONTENT_MAX_WIDTH, minHeight: this.contentHeight })
            .padding({ top: this.showExamCard() ? 28 : 64, left: 24, right: 24, bottom: 16 })
            .alignItems(HorizontalAlign.Start)
            .backgroundColor($r('app.color.paper'))

        }.width('100%').justifyContent(FlexAlign.Center)
      }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .onAreaChange((_oldArea: Area, area: Area): void => {
        this.contentHeight = Number(area.height);
      })
        .onVisibleAreaChange([0], (visible: boolean): void => {
        if (visible) { this.routePending = false; this.refreshExamPlan(); }
      })
      PickerSheet({ visible: $pickerVisible })
    }
      .width('100%')
      .height('100%').backgroundColor($r('app.color.paper'))
    }
  }
}



