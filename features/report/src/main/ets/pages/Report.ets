import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar } from '@ns/core';
import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AningFox } from '@ns/uikit';
import { todayKey } from '@ns/core';
import { formatHours } from '@ns/core';
import { DaySummary, DayTotal, StudyStore, SubjectTotal } from '@ns/data';

enum ReportMode {
  Day = 'day',
  Week = 'week',
  Month = 'month'
}

interface SegmentOptions {
  label: string;
  mode: ReportMode;
}

interface SubjectsOptions {
  items: SubjectTotal[];
}

interface CalendarCell {
  day: string;
  number: number;
  minutes: number;
}

@Entry({ routeName: 'Report' })
@Component
struct Report {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  @State mode: ReportMode = ReportMode.Day;
  @State monthOffset: number = 0;
  @State monthTitle: string = '';
  @State monthLoading: boolean = false;
  @State monthCells: CalendarCell[] = [];
  @State monthSubjects: SubjectTotal[] = [];
  @State monthMinutes: number = 0;
  @State monthStudyDays: number = 0;
  @State selectedDay: string = '';
  @State selectedMinutes: number = 0;
  @State selectedSubjects: SubjectTotal[] = [];
  @State selectedLoading: boolean = false;
  private monthRequest: number = 0;
  private dayRequest: number = 0;
  @State loading: boolean = true;
  @State loadError: boolean = false;
  @State monthError: boolean = false;
  @State selectedError: boolean = false;
  @State today: string = '';
  @State summary: DaySummary = { minutes: 0, sessions: 0, distractions: 0 };
  @State days: DayTotal[] = [];
  @State todaySubjects: SubjectTotal[] = [];
  @State weekSubjects: SubjectTotal[] = [];
  @State weekMinutes: number = 0;
  @State previousMinutes: number = 0;
  @State streak: number = 0;
  private labels: string[] = ['一', '二', '三', '四', '五', '六', '日'];

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    if (this.mode === ReportMode.Month) {
      this.refreshMonth();
    }
    this.refreshReport();
  }

  private refreshReport(): void {
    this.load().catch((e: Object): void => {
      hilog.error(0x0000, 'StudyStore', '报告加载失败：%{public}s', String(e));
      this.loadError = true;
      this.loading = false;
    });
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.loadError = false;
    const now: Date = new Date();
    this.today = todayKey(now);
    const monday: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    monday.setDate(monday.getDate() - (monday.getDay() + 6) % 7);
    const sunday: Date = new Date(monday.getTime());
    sunday.setDate(sunday.getDate() + 6);
    const previousMonday: Date = new Date(monday.getTime());
    previousMonday.setDate(previousMonday.getDate() - 7);
    const previousEnd: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    previousEnd.setDate(previousEnd.getDate() - 7);
    this.summary = await StudyStore.daySummary(this.today);
    this.days = await StudyStore.range(todayKey(monday), todayKey(sunday));
    this.weekMinutes = this.total(this.days.filter((day: DayTotal): boolean => day.day <= this.today));
    const previous: DayTotal[] = await StudyStore.range(todayKey(previousMonday), todayKey(previousEnd));
    this.previousMinutes = this.total(previous);
    this.todaySubjects = await StudyStore.subjectTotals(this.today, this.today);
    this.weekSubjects = await StudyStore.subjectTotals(todayKey(monday), todayKey(sunday));
    this.streak = await StudyStore.streakDays(this.today);
    this.loading = false;
  }

  private total(days: DayTotal[]): number {
    return days.reduce((sum: number, day: DayTotal): number => sum + day.minutes, 0);
  }

  private barHeight(minutes: number): number {
    const maximum: number = this.days.reduce((value: number, day: DayTotal): number =>
      Math.max(value, day.minutes), 1);
    return 140 * minutes / maximum;
  }

  private comparison(): string {
    if (this.previousMinutes === 0) {
      return '上周同期没有记录';
    }
    const difference: number = this.weekMinutes - this.previousMinutes;
    if (difference === 0) {
      return '和上周同期持平';
    }
    const minutes: number = Math.abs(difference);
    const duration: string = minutes >= 60 ? formatHours(minutes / 60) : `${minutes} 分钟`;
    return `比上周同期${difference > 0 ? '多' : '少'} ${duration}`;
  }

  private weekHours(): string {
    return `共 ${Number((this.weekMinutes / 60).toFixed(1))} 小时`;
  }

  private chartDescription(): string {
    let description: string = `本周学习时长，${this.weekHours()}。`;
    this.days.forEach((day: DayTotal, index: number): void => {
      description += `周${this.labels[index]}${day.day === this.today ? '，今天' : ''}，${day.minutes} 分钟。`;
    });
    return description;
  }

  private changeMode(mode: ReportMode): void {
    this.mode = mode;
    if (mode === ReportMode.Month) {
      this.refreshMonth();
    }
  }

  private changeMonth(step: number): void {
    const offset: number = this.monthOffset + step;
    if (offset < -12 || offset > 0) {
      return;
    }
    this.monthOffset = offset;
    this.refreshMonth();
  }

  private refreshMonth(): void {
    this.loadMonth().catch((e: Object): void => {
      hilog.error(0x0000, 'StudyStore', '月报告加载失败：%{public}s', String(e));
      this.monthError = true;
      this.monthLoading = false;
    });
  }

  private async loadMonth(): Promise<void> {
    const request: number = ++this.monthRequest;
    const offset: number = this.monthOffset;
    const now: Date = new Date();
    this.today = todayKey(now);
    const first: Date = new Date(now.getFullYear(), now.getMonth() + offset, 1);
    const last: Date = new Date(first.getFullYear(), first.getMonth() + 1, 0);
    this.monthTitle = `${first.getFullYear()} 年 ${first.getMonth() + 1} 月`;
    this.monthLoading = true;
    this.monthError = false;
    this.dayRequest++;
    this.selectedDay = '';
    this.selectedSubjects = [];
    this.selectedLoading = false;
    this.selectedError = false;
    this.monthCells = [];
    this.monthSubjects = [];
    this.monthMinutes = 0;
    this.monthStudyDays = 0;
    try {
      const days: DayTotal[] = await StudyStore.range(todayKey(first), todayKey(last));
      const subjects: SubjectTotal[] = await StudyStore.subjectTotals(todayKey(first), todayKey(last));
      // 请求编号防止旧结果覆盖新月份。
      if (request !== this.monthRequest || offset !== this.monthOffset) {
        return;
      }
      const cells: CalendarCell[] = [];
      const leading: number = (first.getDay() + 6) % 7;
      for (let i: number = 0; i < leading; i++) {
        cells.push({ day: '', number: 0, minutes: 0 });
      }
      for (let number: number = 1; number <= last.getDate(); number++) {
        const key: string = todayKey(new Date(first.getFullYear(), first.getMonth(), number));
        const total: DayTotal | undefined = days.find((day: DayTotal): boolean => day.day === key);
        cells.push({ day: key, number: number, minutes: total === undefined ? 0 : total.minutes });
      }
      this.monthCells = cells;
      this.monthSubjects = subjects;
      this.monthMinutes = this.total(days);
      this.monthStudyDays = days.filter((day: DayTotal): boolean => day.minutes > 0).length;
      if (this.today >= todayKey(first) && this.today <= todayKey(last)) {
        const todayCell: CalendarCell | undefined = cells.find((cell: CalendarCell): boolean => cell.day === this.today);
        if (todayCell !== undefined) {
          this.selectDay(todayCell);
        }
      }
    } catch (e) {
      hilog.error(0x0000, 'StudyStore', '月报告加载失败：%{public}s', String(e));
      if (request === this.monthRequest) { this.monthError = true; }
    } finally {
      if (request === this.monthRequest) {
        this.monthLoading = false;
      }
    }
  }

  private selectDay(cell: CalendarCell): void {
    this.selectedDay = cell.day;
    this.selectedMinutes = cell.minutes;
    this.selectedSubjects = [];
    this.selectedLoading = true;
    this.selectedError = false;
    const request: number = ++this.dayRequest;
    const monthRequest: number = this.monthRequest;
    this.loadSelectedDay(cell.day, request, monthRequest).catch((e: Object): void => {
      hilog.error(0x0000, 'StudyStore', '单日报告加载失败：%{public}s', String(e));
    });
  }

  private async loadSelectedDay(day: string, request: number, monthRequest: number): Promise<void> {
    try {
      const subjects: SubjectTotal[] = await StudyStore.subjectTotals(day, day);
      if (request === this.dayRequest && monthRequest === this.monthRequest && day === this.selectedDay) {
        this.selectedSubjects = subjects;
      }
    } catch (e) {
      hilog.error(0x0000, 'StudyStore', '单日报告加载失败：%{public}s', String(e));
      if (request === this.dayRequest && monthRequest === this.monthRequest) {
        this.selectedError = true;
      }
    } finally {
      if (request === this.dayRequest && monthRequest === this.monthRequest) {
        this.selectedLoading = false;
      }
    }
  }

  private heatColor(minutes: number): Resource {
    if (minutes <= 0) { return $r('app.color.line'); }
    if (minutes < 30) { return $r('app.color.report_heat_1'); }
    if (minutes < 60) { return $r('app.color.report_heat_2'); }
    if (minutes < 120) { return $r('app.color.report_heat_3'); }
    return $r('app.color.report_heat_4');
  }

  private dayDescription(cell: CalendarCell): string {
    return `${this.dayLabel(cell.day)}，学习${formatHours(cell.minutes / 60)}` +
      `${cell.day === this.today ? '，今天' : ''}${cell.day === this.selectedDay ? '，已选中' : ''}`;
  }

  /** 2026-10-21 → 10月21日 */
  private dayLabel(day: string): string {
    return `${Number(day.substring(5, 7))}月${Number(day.substring(8, 10))}日`;
  }

  // 深色两档上用反白文字，保证可读。
  private heatTextColor(minutes: number): Resource {
    return minutes >= 60 ? $r('app.color.on_ink') : $r('app.color.ink');
  }

  private retrySelectedDay(): void {
    const cell: CalendarCell | undefined = this.monthCells.find((value: CalendarCell): boolean =>
      value.day === this.selectedDay);
    if (cell !== undefined) { this.selectDay(cell); }
  }

  @Builder
  reportErrorState() {
    Column({ space: 12 }) {
      Text('学习记录暂时读取失败').fontSize(16).fontColor($r('app.color.muted'))
      Button('重试').height(48).padding({ left: 24, right: 24 })
        .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
        .onClick((): void => { this.refreshReport(); })
    }.width('100%').alignItems(HorizontalAlign.Center).padding(32)
  }

  @Builder
  monthErrorState() {
    Column({ space: 12 }) {
      Text('月度记录暂时读取失败').fontSize(15).fontColor($r('app.color.muted'))
      Button('重试').height(48).padding({ left: 24, right: 24 })
        .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
        .onClick((): void => { this.refreshMonth(); })
    }.width('100%').alignItems(HorizontalAlign.Center).padding(24)
  }

  @Builder
  selectedErrorState() {
    Column({ space: 8 }) {
      Text('当天科目记录读取失败').fontSize(14).fontColor($r('app.color.muted'))
      Button('重试').height(44).padding({ left: 20, right: 20 })
        .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
        .onClick((): void => { this.retrySelectedDay(); })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  segment(options: SegmentOptions) {
    Button(options.label, { type: ButtonType.Normal })
      .layoutWeight(1).height(44).borderRadius(12).fontSize(15)
      .backgroundColor(this.mode === options.mode ? $r('app.color.ink') : $r('app.color.card_soft'))
      .fontColor(this.mode === options.mode ? $r('app.color.on_ink') : $r('app.color.muted'))
      .accessibilityText(`${options.label}${this.mode === options.mode ? '，已选中' : ''}`)
      .onClick(() => { this.changeMode(options.mode); })
  }

  @Builder
  monthCalendar() {
    Column({ space: 16 }) {
      Row() {
        Button('‹', { type: ButtonType.Normal }).width(48).height(48).fontSize(26)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .enabled(this.monthOffset > -12).opacity(this.monthOffset > -12 ? 1 : 0.35)
          .accessibilityText('上个月').onClick(() => { this.changeMonth(-1); })
        Text(this.monthTitle).layoutWeight(1).textAlign(TextAlign.Center)
          .fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Button('›', { type: ButtonType.Normal }).width(48).height(48).fontSize(26)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .enabled(this.monthOffset < 0).opacity(this.monthOffset < 0 ? 1 : 0.35)
          .accessibilityText('下个月').onClick(() => { this.changeMonth(1); })
      }.width('100%')
      if (this.monthLoading) {
        Text('正在整理月度记录…').fontSize(14).fontColor($r('app.color.muted')).padding(24)
      } else if (this.monthError) {
        this.monthErrorState()
      } else {
        Text(formatHours(this.monthMinutes / 60)).fontSize(36).fontWeight(300).fontColor($r('app.color.ink'))
        Text(`学习 ${this.monthStudyDays} 天`).fontSize(14).fontColor($r('app.color.muted'))
        Scroll() {
          Column() {
            Row() {
              ForEach(this.labels, (label: string) => {
                Text(label).layoutWeight(1).textAlign(TextAlign.Center).fontSize(12).fontColor($r('app.color.muted'))
              }, (label: string): string => label)
            }.width('100%')
            Grid() {
              ForEach(this.monthCells, (cell: CalendarCell) => {
                GridItem() {
                  if (cell.number > 0) {
                    Button(`${cell.number}`, { type: ButtonType.Normal })
                      .width('100%').height(44).borderRadius(8).fontSize(13)
                      .backgroundColor(this.heatColor(cell.minutes))
                      .fontColor(this.heatTextColor(cell.minutes))
                      .border({ width: cell.day === this.today || cell.day === this.selectedDay ? 2 : 0,
                        color: cell.day === this.selectedDay ? $r('app.color.cinnabar') : $r('app.color.ink') })
                      .opacity(cell.day > this.today ? 0.35 : 1)
                      .accessibilityText(this.dayDescription(cell))
                      .onClick(() => { this.selectDay(cell); })
                  }
                }
              }, (cell: CalendarCell, index: number): string => cell.day.length > 0 ? cell.day : `blank-${index}`)
            }.columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr').columnsGap(0).rowsGap(6)
            .width('100%').height(Math.ceil(this.monthCells.length / 7) * 50 - 6)
          }.width('100%').constraintSize({ minWidth: 280 })
        }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
      }
    }.width('100%').padding({ top: 16, bottom: 16, left: 8, right: 8 }).alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.card')).borderRadius(24)
  }

  @Builder
  monthReport() {
    this.monthCalendar()
    if (!this.monthLoading && !this.monthError) {
      if (this.selectedDay.length > 0) {
        Column({ space: 10 }) {
          Text(this.dayLabel(this.selectedDay)).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
          Text(formatHours(this.selectedMinutes / 60)).fontSize(24).fontColor($r('app.color.ink'))
          if (this.selectedLoading) {
            Text('正在整理科目记录…').fontSize(14).fontColor($r('app.color.muted'))
          } else if (this.selectedError) {
            this.selectedErrorState()
          } else if (this.selectedSubjects.length === 0) {
            Text('当天暂无学习记录').fontSize(14).fontColor($r('app.color.muted'))
          }
        }.width('100%').padding(22).alignItems(HorizontalAlign.Start)
        .backgroundColor($r('app.color.card')).borderRadius(24)
        if (!this.selectedLoading && this.selectedSubjects.length > 0) {
          this.subjects({ items: this.selectedSubjects })
        }
      }
      this.subjects({ items: this.monthSubjects })
    }
  }

  @Builder
  subjects(options: SubjectsOptions) {
    Column({ space: 4 }) {
      Text('科目时长').fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).margin({ bottom: 8 })
      ForEach(options.items, (item: SubjectTotal) => {
        Row({ space: 12 }) {
          Text(item.subject.length > 0 ? item.subject : '未分类').fontSize(15)
            .fontColor($r('app.color.ink')).layoutWeight(1)
          Text(formatHours(item.minutes / 60)).fontSize(14).fontColor($r('app.color.muted'))
        }.width('100%').constraintSize({ minHeight: 48 })
        Divider().color($r('app.color.line'))
      }, (item: SubjectTotal): string => item.subject)
    }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
    .backgroundColor($r('app.color.card')).borderRadius(24)
  }

  @Builder
  weekChart() {
    Column({ space: 16 }) {
      Row() {
        Text('这一周').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        Text(this.weekHours()).fontSize(14).fontColor($r('app.color.muted'))
      }.width('100%')
      Row({ space: 10 }) {
        ForEach(this.days, (day: DayTotal, index: number) => {
          Column({ space: 8 }) {
            Column() {
              Column().width('100%').height(this.barHeight(day.minutes)).borderRadius(6)
                .backgroundColor(day.day === this.today ? $r('app.color.ink') : $r('app.color.line'))
            }.height(140).width('100%').justifyContent(FlexAlign.End)
            Text(this.labels[index]).fontSize(12)
              .fontColor(day.day === this.today ? $r('app.color.ink') : $r('app.color.muted'))
            Text(day.day === this.today ? '今天' : ' ').fontSize(12).fontColor($r('app.color.ink'))
          }.layoutWeight(1)
        }, (day: DayTotal): string => day.day)
      }.width('100%').accessibilityGroup(true).accessibilityText(this.chartDescription())
      Text(this.comparison()).fontSize(14).fontColor($r('app.color.muted'))
    }.width('100%').padding(22).alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.card')).borderRadius(24)
  }

  @Builder
  emptyState() {
    Column({ space: 12 }) {
      AningFox({ eyesOpen: false, tails: 1, foxSize: 140 })
      Text('这里还空空的').fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text('完成第一个番茄钟，就能看到你的专注报告')
        .fontSize(14).fontColor($r('app.color.muted')).textAlign(TextAlign.Center).lineHeight(24)
    }.width('100%').padding({ top: 64, bottom: 48 })
  }

  @Builder
  wideHeader() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回').onClick((): void => { router.back(); })
      Text('学习报告').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
      Blank()
      Row({ space: 4 }) {
        this.segment({ label: '今天', mode: ReportMode.Day })
        this.segment({ label: '本周', mode: ReportMode.Week })
        this.segment({ label: '本月', mode: ReportMode.Month })
      }.width(300).padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(28)
    }.width('100%')
  }
  @Builder
  wideBody() {
    Column({ space: 28 }) {
      this.wideHeader()
      Row({ space: 28 }) {
        Scroll() {
          Column({ space: 20 }) {
            Column({ space: 18 }) {
              Text(this.mode === ReportMode.Day ? '今天有效学习' : (this.mode === ReportMode.Week ? '本周有效学习' : '本月有效学习'))
                .fontSize(15).fontColor($r('app.color.on_ink_muted'))
              Text(formatHours((this.mode === ReportMode.Day ? this.summary.minutes :
                (this.mode === ReportMode.Week ? this.weekMinutes : this.monthMinutes)) / 60))
                .fontSize(48).fontWeight(FontWeight.Bold).fontColor($r('app.color.on_ink'))
              Text(this.mode === ReportMode.Day ? `专注 ${this.summary.sessions} 次 · 走神 ${this.summary.distractions} 次` :
                (this.mode === ReportMode.Week ? this.comparison() : `学习 ${this.monthStudyDays} 天`))
                .fontSize(15).fontColor($r('app.color.on_ink_muted'))
              Text(`连续打卡 ${this.streak} 天`).fontSize(15).fontColor($r('app.color.on_ink_muted'))
            }.width('100%').padding(32).alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.ink')).borderRadius(28)
            this.subjects({ items: this.mode === ReportMode.Day ? this.todaySubjects :
              (this.mode === ReportMode.Week ? this.weekSubjects : this.monthSubjects) })
          }.width('100%')
        }.width('34%').constraintSize({ maxWidth: 420 }).height('100%').scrollBar(BarState.Off).align(Alignment.Top)
        Scroll() {
          Column({ space: 20 }) {
            if (this.loading) {
              Text('正在整理学习记录…').fontSize(16).fontColor($r('app.color.muted'))
            } else if (this.loadError) {
              this.reportErrorState()
            } else if (this.mode === ReportMode.Month) {
              this.wideMonthReport()
            } else if (this.mode === ReportMode.Week) {
              this.wideWeekChart()
              if (this.weekMinutes === 0) { this.emptyState() }
            } else {
              if (this.summary.sessions === 0) { this.emptyState() }
              else {
                Text('今天的专注').fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
                this.subjects({ items: this.todaySubjects })
              }
            }
          }.width('100%')
        }.layoutWeight(1).height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      }.width('100%').layoutWeight(1).alignItems(VerticalAlign.Top)
    }.width('100%').height('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor($r('app.color.paper'))
  }
  @Builder
  wideWeekChart() {
    Column({ space: 16 }) {
      Row() {
        Text('这一周').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        Text(this.weekHours()).fontSize(14).fontColor($r('app.color.muted'))
      }.width('100%')
      Row({ space: 10 }) {
        ForEach(this.days, (day: DayTotal, index: number): void => {
          Column({ space: 8 }) {
            Column() {
              Column().width('100%').height(this.barHeight(day.minutes) * 2.5).borderRadius(6)
                .backgroundColor(day.day === this.today ? $r('app.color.ink') : $r('app.color.line'))
            }.height(350).width('100%').justifyContent(FlexAlign.End)
            Text(this.labels[index]).fontSize(12)
              .fontColor(day.day === this.today ? $r('app.color.ink') : $r('app.color.muted'))
            Text(day.day === this.today ? '今天' : ' ').fontSize(12).fontColor($r('app.color.ink'))
          }.layoutWeight(1)
        }, (day: DayTotal): string => day.day)
      }.width('100%').accessibilityGroup(true).accessibilityText(this.chartDescription())
      Text(this.comparison()).fontSize(14).fontColor($r('app.color.muted'))
    }.width('100%').padding(32).alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.card')).borderRadius(24)
  }


  @Builder
  wideMonthCalendar() {
    Column({ space: 16 }) {
      Row() {
        Button('‹', { type: ButtonType.Normal }).width(48).height(48).fontSize(26)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .enabled(this.monthOffset > -12).opacity(this.monthOffset > -12 ? 1 : 0.35)
          .accessibilityText('上个月').onClick((): void => { this.changeMonth(-1); })
        Text(this.monthTitle).layoutWeight(1).textAlign(TextAlign.Center)
          .fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Button('›', { type: ButtonType.Normal }).width(48).height(48).fontSize(26)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .enabled(this.monthOffset < 0).opacity(this.monthOffset < 0 ? 1 : 0.35)
          .accessibilityText('下个月').onClick((): void => { this.changeMonth(1); })
      }.width('100%')
      if (this.monthLoading) {
        Text('正在整理月度记录…').fontSize(14).fontColor($r('app.color.muted')).padding(24)
      } else if (this.monthError) {
        this.monthErrorState()
      } else {
        Text(formatHours(this.monthMinutes / 60)).fontSize(36).fontWeight(300).fontColor($r('app.color.ink'))
        Text(`学习 ${this.monthStudyDays} 天`).fontSize(14).fontColor($r('app.color.muted'))
        Row({ space: 6 }) {
          ForEach(this.labels, (label: string): void => {
            Text(label).layoutWeight(1).textAlign(TextAlign.Center).fontSize(12).fontColor($r('app.color.muted'))
          }, (label: string): string => label)
        }.width('100%')
        Grid() {
          ForEach(this.monthCells, (cell: CalendarCell): void => {
            GridItem() {
              if (cell.number > 0) {
                Button(`${cell.number}`, { type: ButtonType.Normal })
                  .width('100%').height(64).borderRadius(8).fontSize(13)
                  .backgroundColor(this.heatColor(cell.minutes))
                  .fontColor(this.heatTextColor(cell.minutes))
                  .border({ width: cell.day === this.today || cell.day === this.selectedDay ? 2 : 0,
                    color: cell.day === this.selectedDay ? $r('app.color.cinnabar') : $r('app.color.ink') })
                  .opacity(cell.day > this.today ? 0.35 : 1)
                  .accessibilityText(this.dayDescription(cell))
                  .onClick((): void => { this.selectDay(cell); })
              }
            }
          }, (cell: CalendarCell, index: number): string => cell.day.length > 0 ? cell.day : `blank-${index}`)
        }.columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr').columnsGap(6).rowsGap(6)
        .width('100%').height(Math.ceil(this.monthCells.length / 7) * 70 - 6)
      }
    }.width('100%').padding(32).alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.card')).borderRadius(24)
  }

  @Builder
  wideMonthReport() {
    this.wideMonthCalendar()
    if (!this.monthLoading && !this.monthError) {
      if (this.selectedDay.length > 0) {
        Column({ space: 10 }) {
          Text(this.dayLabel(this.selectedDay)).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
          Text(formatHours(this.selectedMinutes / 60)).fontSize(24).fontColor($r('app.color.ink'))
          if (this.selectedLoading) {
            Text('正在整理科目记录…').fontSize(14).fontColor($r('app.color.muted'))
          } else if (this.selectedError) {
            this.selectedErrorState()
          } else if (this.selectedSubjects.length === 0) {
            Text('当天暂无学习记录').fontSize(14).fontColor($r('app.color.muted'))
          }
        }.width('100%').padding(32).alignItems(HorizontalAlign.Start)
        .backgroundColor($r('app.color.card')).borderRadius(24)
        if (!this.selectedLoading && this.selectedSubjects.length > 0) {
          this.subjects({ items: this.selectedSubjects })
        }
      }
    }
  }

  @Builder
  tallDayChart() {
    Column({ space: 16 }) {
      Text('按科目统计').fontSize(14).fontColor($r('app.color.muted')).width('100%')
      Row({ space: 20 }) {
        ForEach(this.todaySubjects, (item: SubjectTotal): void => {
          Column({ space: 10 }) {
            Text(formatHours(item.minutes / 60)).fontSize(13).fontColor($r('app.color.muted'))
            Column() {
              Column().width('100%').height(300 * item.minutes / Math.max(1, this.summary.minutes))
                .backgroundColor($r('app.color.report_heat_3')).borderRadius(8)
            }.width('100%').height(300).justifyContent(FlexAlign.End)
            Text(item.subject.length > 0 ? item.subject : '未分类').fontSize(14).fontColor($r('app.color.ink')).maxLines(2)
          }.layoutWeight(1)
        }, (item: SubjectTotal): string => item.subject)
      }.width('100%').alignItems(VerticalAlign.Bottom)
    }.width('100%').padding(32)
  }

  @Builder
  tallHeader() {
    Column({ space: 20 }) {
      Row({ space: 12 }) {
        Button({ type: ButtonType.Normal }) {
          LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
        }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
          .accessibilityText('返回').onClick((): void => { router.back(); })
        Text('学习报告').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
        Blank()
      }.width('100%')
      Row({ space: 4 }) {
        this.segment({ label: '今天', mode: ReportMode.Day })
        this.segment({ label: '本周', mode: ReportMode.Week })
        this.segment({ label: '本月', mode: ReportMode.Month })
      }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(28)
    }.width('100%')
  }
  @Builder
  tallSubjects(options: SubjectsOptions) {
    Column({ space: 4 }) {
      Text('科目时长').fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).margin({ bottom: 8 })
      Grid() {
        ForEach(options.items, (item: SubjectTotal): void => {
          GridItem() {
            Column({ space: 8 }) {
              Row({ space: 12 }) {
                Text(item.subject.length > 0 ? item.subject : '未分类').fontSize(15)
                  .fontColor($r('app.color.ink')).layoutWeight(1)
                Text(formatHours(item.minutes / 60)).fontSize(14).fontColor($r('app.color.muted'))
              }.width('100%').constraintSize({ minHeight: 44 })
              Progress({ value: item.minutes, total: Math.max(1, options.items.reduce((sum: number, subject: SubjectTotal): number => sum + subject.minutes, 0)) })
                .width('100%').color($r('app.color.report_heat_3')).backgroundColor($r('app.color.paper'))
            }.width('100%')
          }
        }, (item: SubjectTotal): string => item.subject)
      }.columnsTemplate('1fr 1fr').columnsGap(32).rowsGap(12).width('100%')
        .height(Math.ceil(options.items.length / 2) * 76).enableScrollInteraction(false)
    }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
      .backgroundColor($r('app.color.card')).borderRadius(24)
  }

  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        this.tallHeader()
        Column({ space: 18 }) {
          Text(this.mode === ReportMode.Day ? '今天有效学习' : (this.mode === ReportMode.Week ? '本周有效学习' : '本月有效学习'))
            .fontSize(15).fontColor($r('app.color.on_ink_muted'))
          Text(formatHours((this.mode === ReportMode.Day ? this.summary.minutes :
          (this.mode === ReportMode.Week ? this.weekMinutes : this.monthMinutes)) / 60))
            .fontSize(48).fontWeight(FontWeight.Bold).fontColor($r('app.color.on_ink'))
          Text(this.mode === ReportMode.Day ? `专注 ${this.summary.sessions} 次 · 走神 ${this.summary.distractions} 次` :
          (this.mode === ReportMode.Week ? this.comparison() : `学习 ${this.monthStudyDays} 天`))
            .fontSize(15).fontColor($r('app.color.on_ink_muted'))
          Text(`连续打卡 ${this.streak} 天`).fontSize(15).fontColor($r('app.color.on_ink_muted'))
        }.width('100%').padding(32).alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.ink')).borderRadius(28)
        Column({ space: 20 }) {
          if (this.loading) {
            Text('正在整理学习记录…').fontSize(16).fontColor($r('app.color.muted'))
          } else if (this.loadError) {
            this.reportErrorState()
          } else if (this.mode === ReportMode.Month) {
            this.wideMonthCalendar()
            if (this.selectedDay.length > 0) {
              Text(this.dayLabel(this.selectedDay)).fontSize(18).fontColor($r('app.color.ink'))
              Text(formatHours(this.selectedMinutes / 60)).fontSize(24).fontColor($r('app.color.ink'))
              if (this.selectedLoading) {
                Text('正在整理科目记录…').fontSize(14).fontColor($r('app.color.muted'))
              } else if (this.selectedError) {
                this.selectedErrorState()
              } else { this.tallSubjects({ items: this.selectedSubjects }) }
            }
          } else if (this.mode === ReportMode.Week) {
            this.wideWeekChart()
            if (this.weekMinutes === 0) { this.emptyState() }
          } else {
            Text('今天的专注').fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
            if (this.summary.sessions === 0) { this.emptyState() }
            else { this.tallDayChart() }
          }
        }.width('100%').constraintSize({ minHeight: 460 }).padding(28).backgroundColor($r('app.color.card')).borderRadius(28)
        if (!this.loading && !this.loadError) {
          this.tallSubjects({ items: this.mode === ReportMode.Day ? this.todaySubjects :
            (this.mode === ReportMode.Week ? this.weekSubjects : this.monthSubjects) })
        }
      }.width('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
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
                .backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
                .accessibilityText('返回').onClick(() => { router.back(); })
              Text('学习报告').fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            }.width('100%')
            Row({ space: 4 }) {
              this.segment({ label: '今天', mode: ReportMode.Day })
              this.segment({ label: '本周', mode: ReportMode.Week })
              this.segment({ label: '本月', mode: ReportMode.Month })
            }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(16)
            if (this.loading) {
              Text('正在整理学习记录…').fontSize(14).fontColor($r('app.color.muted')).padding(32)
            } else if (this.loadError) {
              this.reportErrorState()
            } else {
              if (this.mode === ReportMode.Month) {
                this.monthReport()
              } else if (this.mode === ReportMode.Week) {
                if (this.weekMinutes > 0) {
                  this.weekChart()
                  this.subjects({ items: this.weekSubjects })
                } else {
                  this.emptyState()
                  this.weekChart()
                }
              } else {
                if (this.summary.sessions > 0) {
                  Column({ space: 10 }) {
                    Text('今天有效学习').fontSize(14).fontColor($r('app.color.muted'))
                    Text(formatHours(this.summary.minutes / 60)).fontSize(36).fontWeight(300)
                      .fontColor($r('app.color.ink'))
                    Text(`专注 ${this.summary.sessions} 次 · 走神 ${this.summary.distractions} 次`)
                      .fontSize(14).fontColor($r('app.color.muted'))
                  }.width('100%').padding(22).alignItems(HorizontalAlign.Start)
                    .backgroundColor($r('app.color.card')).borderRadius(24)
                  this.subjects({ items: this.todaySubjects })
                } else {
                  this.emptyState()
                }
              }
              Text(`连续打卡 ${this.streak} 天`).fontSize(15).fontColor($r('app.color.ink'))
                .width('100%').padding(20).backgroundColor($r('app.color.card')).borderRadius(20)
            }
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').alignItems(HorizontalAlign.Start)
            .padding({ top: 48, left: this.mode === ReportMode.Month ? 12 : 24,
              right: this.mode === ReportMode.Month ? 12 : 24, bottom: 36 })

        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
