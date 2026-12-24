import { LineIcon } from '@ns/uikit';
import { tailName } from '@ns/core';
import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar } from '@ns/core';
import { promptAction, router } from '@kit.ArkUI';
import { StateKeys, todayKey } from '@ns/core';
import { DEFAULT_LONG_TERM_HOURS, totalHoursForExam, tailThresholds } from '@ns/core';
import { AningFox } from '@ns/uikit';

interface OnboardingParams {
  step?: string;
}

@Entry({ routeName: 'Onboarding' })
@Component
struct Onboarding {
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

  @State step: string = 'name';
  @State foxName: string = '阿凝';
  @State hasExam: boolean = true;
  @State examName: string = '考公';
  @State examDate: Date = new Date();
  @State dailyHours: number = 2;
  @State longTermHours: number = DEFAULT_LONG_TERM_HOURS;
  private editing: boolean = false;
  private newCycle: boolean = false;
  private initialGoalSignature: string = '';
  private discardPromptOpen: boolean = false;
  private examChoices: string[] = ['考公', '考研', '考证', '其他'];

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
  }

  aboutToAppear(): void {
    const params: OnboardingParams | undefined = router.getParams() as OnboardingParams | undefined;
    this.newCycle = params !== undefined && params.step === 'newCycle';
    this.editing = params !== undefined && params.step === 'goal';
    const defaultDate: Date = new Date();
    defaultDate.setDate(defaultDate.getDate() + 120);
    this.examDate = defaultDate;
    this.foxName = AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝';
    if (this.newCycle) {
      this.step = 'goal';
      this.hasExam = true;
      this.examName = '考公';
      this.dailyHours = Math.max(0.5, Math.min(12, AppStorage.get<number>(StateKeys.DAILY_GOAL_HOURS) ?? 4));
    }
    if (this.editing) {
      this.step = 'goal';
      const savedName: string = AppStorage.get<string>(StateKeys.GOAL_EXAM_NAME) ?? '';
      this.hasExam = savedName.length > 0;
      this.examName = this.examChoices.indexOf(savedName) >= 0 ? savedName : '其他';
      const savedDaily: number | undefined = AppStorage.get<number>(StateKeys.DAILY_GOAL_HOURS);
      this.dailyHours = Math.max(0.5, Math.min(12, savedDaily === undefined ? 4 : savedDaily));
      const savedTotal: number | undefined = AppStorage.get<number>(StateKeys.GOAL_TOTAL_HOURS);
      if (!this.hasExam && savedTotal !== undefined) {
        this.longTermHours = Math.max(50, Math.min(2000, savedTotal));
      }
      const savedDate: string = AppStorage.get<string>(StateKeys.GOAL_EXAM_DATE) ?? '';
      if (new RegExp('^\\d{4}-\\d{2}-\\d{2}$').test(savedDate)) {
        const parts: string[] = savedDate.split('-');
        const date: Date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
        const today: Date = new Date();
        today.setHours(0, 0, 0, 0);
        if (!isNaN(date.getTime()) && date.getTime() >= today.getTime()) {
          this.examDate = date;
        }
      }
    }
    this.initialGoalSignature = this.goalSignature();
  }

  private goalSignature(): string {
    return `${this.foxName}|${this.hasExam}|${this.examName}|${this.examDate.getTime()}|` +
      `${this.dailyHours}|${this.longTermHours}`;
  }

  private confirmDiscardGoal(): void {
    if (this.discardPromptOpen) { return; }
    this.discardPromptOpen = true;
    promptAction.showDialog({
      title: '放弃目标修改？',
      message: '尚未保存的目标设置会丢失。',
      buttons: [
        { text: '继续编辑', color: $r('app.color.muted') },
        { text: '放弃修改', color: $r('app.color.cinnabar_text') }
      ]
    }).then((result: promptAction.ShowDialogSuccessResponse): void => {
      if (result.index === 1) { router.back(); }
      this.discardPromptOpen = false;
    }).catch((): void => {
      this.discardPromptOpen = false;
    });
  }

  onBackPress(): boolean {
    if (!this.editing || this.goalSignature() === this.initialGoalSignature) { return false; }
    this.confirmDiscardGoal();
    return true;
  }

  private totalHours(): number {
    return this.hasExam ? totalHoursForExam(new Date(), this.examDate, this.dailyHours) : this.longTermHours;
  }

  private summary(): string {
    const total: number = this.totalHours();
    const days: number = Math.ceil(total / this.dailyHours);
    const secondTailDay: number = Math.ceil(tailThresholds(total)[1] / this.dailyHours);
    return `还有 ${days} 天。第二尾大约在第 ${secondTailDay} 天长出，越往后越难，${this.hasExam ? '最后一尾在考前。' : '最后一尾在修满目标时长时长出。'}`;
  }

  private chooseDate(): void {
    DatePickerDialog.show({
      start: new Date(),
      end: new Date(2100, 11, 31),
      selected: this.examDate,
      lunar: false,
      onAccept: (value: DatePickerResult) => {
        if (value.year !== undefined && value.month !== undefined && value.day !== undefined) {
          this.examDate = new Date(value.year, value.month, value.day);
        }
      }
    });
  }

  private quickStart(): void {
    const name: string = this.foxName.trim();
    AppStorage.setOrCreate<string>(StateKeys.FOX_NAME, name.length > 0 ? name : '阿凝');
    AppStorage.setOrCreate<string>(StateKeys.GOAL_EXAM_NAME, '');
    AppStorage.setOrCreate<string>(StateKeys.GOAL_EXAM_DATE, '');
    AppStorage.setOrCreate<number>(StateKeys.GOAL_TOTAL_HOURS, DEFAULT_LONG_TERM_HOURS);
    AppStorage.setOrCreate<number>(StateKeys.DAILY_GOAL_HOURS, 2);
    AppStorage.setOrCreate<boolean>(StateKeys.ONBOARDED, true);
    AppStorage.setOrCreate<string>(StateKeys.GOAL_START_DATE, todayKey(new Date()));
    router.replaceUrl({ url: 'pages/Index' });
  }

  private finish(): void {
    const name: string = this.foxName.trim();
    AppStorage.setOrCreate<string>(StateKeys.FOX_NAME, name.length > 0 ? name : '阿凝');
    AppStorage.setOrCreate<string>(StateKeys.GOAL_EXAM_NAME, this.hasExam ? this.examName : '');
    AppStorage.setOrCreate<string>(StateKeys.GOAL_EXAM_DATE, this.hasExam ? todayKey(this.examDate) : '');
    AppStorage.setOrCreate<number>(StateKeys.GOAL_TOTAL_HOURS, this.totalHours());
    AppStorage.setOrCreate<number>(StateKeys.DAILY_GOAL_HOURS, this.dailyHours);
    AppStorage.setOrCreate<boolean>(StateKeys.ONBOARDED, true);
    if (!this.editing || (AppStorage.get<string>(StateKeys.GOAL_START_DATE) ?? '') === '') {
      AppStorage.setOrCreate<string>(StateKeys.GOAL_START_DATE, todayKey(new Date()));
    }
    if (this.editing || this.newCycle) {
      router.back();
    } else {
      router.replaceUrl({ url: 'pages/Index' });
    }
  }

  @Builder
  primaryButton(label: string, action: () => void) {
    Button(label).width('100%').height(56).fontSize(16).fontWeight(FontWeight.Medium)
      .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
      .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(action)
  }

  @Builder
  nameStep() {
    Column() {
      Text('第一次见面').fontSize(13).letterSpacing(3).fontColor($r('app.color.muted'))
      Blank().height(36)
      AningFox({ foxSize: 260, tails: 1, eyesOpen: false, intro: true })
      Text('一只白狐，来陪你修行').fontSize(22).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).margin({ top: 24 })
      Text('你学一分钟，它就多一分修为。\n考试之前，一起修满九尾。')
        .fontSize(14).lineHeight(25).textAlign(TextAlign.Center)
        .fontColor($r('app.color.muted')).margin({ top: 10, bottom: 48 })
      Text('给它起个名字').width('100%').fontSize(13).fontColor($r('app.color.muted'))
      TextInput({ text: this.foxName, placeholder: '阿凝' }).height(54).fontSize(18)
        .fontColor($r('app.color.ink')).backgroundColor($r('app.color.card'))
        .border({ width: 1.5, color: $r('app.color.line'), radius: 14 })
        .margin({ top: 8, bottom: 16 }).onChange((value: string) => { this.foxName = value; })
      this.primaryButton('开始静坐修行', () => { this.quickStart(); })
      Button('我有考试，先设定倒计时 ›', { type: ButtonType.Capsule })
        .width('100%').height(48).fontSize(14).margin({ top: 8 })
        .backgroundColor(Color.Transparent).fontColor($r('app.color.muted'))
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => { this.step = 'goal'; })
    }.width('100%').padding({ top: 72, left: 28, right: 28, bottom: 36 })
  }

  @Builder
  stepper(label: string, total: boolean) {
    Row({ space: 4 }) {
      Text(label).fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
      Button('−').width(48).height(48).fontSize(18)
        .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
        .border({ width: 1, color: $r('app.color.line') })
        .enabled(total ? this.longTermHours > 50 : this.dailyHours > 0.5)
        .accessibilityText(total ? '减少五十小时' : '减少半小时')
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          if (total) { this.longTermHours = Math.max(50, this.longTermHours - 50); }
          else { this.dailyHours = Math.max(0.5, this.dailyHours - 0.5); }
        })
      Text(`${total ? this.longTermHours : this.dailyHours} 小时`)
        .fontSize(15).fontColor($r('app.color.ink')).width(total ? 82 : 64).textAlign(TextAlign.Center)
      Button('+').width(48).height(48).fontSize(18)
        .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
        .border({ width: 1, color: $r('app.color.line') })
        .enabled(total ? this.longTermHours < 2000 : this.dailyHours < 12)
        .accessibilityText(total ? '增加五十小时' : '增加半小时')
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          if (total) { this.longTermHours = Math.min(2000, this.longTermHours + 50); }
          else { this.dailyHours = Math.min(12, this.dailyHours + 0.5); }
        })
    }.width('100%').constraintSize({ minHeight: 64 })
  }

  @Builder
  goalStep() {
    Column({ space: 22 }) {
      Column({ space: 6 }) {
        Text('定一个修行目标').fontSize(26).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink')).width('100%')
        Text('九条尾巴会按你的目标分配，最后一条在考前长出')
          .fontSize(14).lineHeight(22).fontColor($r('app.color.muted')).width('100%')
      }.width('100%')
      Row({ space: 3 }) {
        Button('有考试').layoutWeight(1).height(44).borderRadius(10)
          .backgroundColor(this.hasExam ? $r('app.color.card') : $r('app.color.card_soft'))
          .fontColor(this.hasExam ? $r('app.color.ink') : $r('app.color.muted'))
          .accessibilityText(this.hasExam ? '有考试，已选中' : '有考试')
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => { this.hasExam = true; })
        Button('长期修行').layoutWeight(1).height(44).borderRadius(10)
          .backgroundColor(this.hasExam ? $r('app.color.card_soft') : $r('app.color.card'))
          .fontColor(this.hasExam ? $r('app.color.muted') : $r('app.color.ink'))
          .accessibilityText(this.hasExam ? '长期修行' : '长期修行，已选中')
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => { this.hasExam = false; })
      }.padding(3).borderRadius(12).backgroundColor($r('app.color.card_soft'))
      if (this.hasExam) {
        Column({ space: 10 }) {
          Text('考什么').width('100%').fontSize(13).fontColor($r('app.color.muted'))
          Row({ space: 8 }) {
            ForEach(this.examChoices, (choice: string) => {
              Button(choice).layoutWeight(1).height(44).fontSize(15)
                .backgroundColor(this.examName === choice ? $r('app.color.ink') : $r('app.color.card'))
                .fontColor(this.examName === choice ? $r('app.color.on_ink') : $r('app.color.ink'))
                .accessibilityText(`${choice}${this.examName === choice ? '，已选中' : ''}`)
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => { this.examName = choice; })
            }, (choice: string) => choice)
          }.width('100%')
        }
      }
      Column() {
        if (this.hasExam) {
          Row({ space: 8 }) {
            Text('考试日期').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
            Text(`${this.examDate.getFullYear()} 年 ${this.examDate.getMonth() + 1} 月 ${this.examDate.getDate()} 日`)
              .fontSize(15).fontColor($r('app.color.ink'))
            Text('›').fontSize(22).fontColor($r('app.color.muted'))
          }.width('100%').constraintSize({ minHeight: 58 }).onClick(() => this.chooseDate())
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .accessibilityText(`考试日期，${this.examDate.getFullYear()}年${this.examDate.getMonth() + 1}月${this.examDate.getDate()}日，点击选择`)
          Divider().color($r('app.color.line'))
        } else {
          this.stepper('总修行时长', true)
          Divider().color($r('app.color.line'))
        }
        this.stepper('每天学多久', false)
      }.width('100%').padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
      Column({ space: 10 }) {
        Row({ space: 6 }) {
          Text(`${this.totalHours()}`).fontSize(34).fontWeight(300).fontColor($r('app.color.ink'))
          Text('小时修满九尾').fontSize(15).fontColor($r('app.color.ink'))
        }.width('100%')
        Text(this.summary()).fontSize(13).lineHeight(23).fontColor($r('app.color.muted')).width('100%')
      }.width('100%').padding(18).borderRadius(18).backgroundColor($r('app.color.card_soft'))
      Blank().height(24)
      this.primaryButton('开始修行', () => this.finish())
    }.width('100%').padding({ top: 60, left: 24, right: 24, bottom: 36 })
  }

  private wideTailWhen(index: number): string {
    const hours: number = tailThresholds(this.totalHours())[index];
    if (index === 0) { return '开始时'; }
    return this.hasExam ? `第 ${Math.max(1, Math.ceil(hours / this.dailyHours))} 天` : `${hours} 小时`;
  }

  @Builder
  wideBody() {
    Row({ space: 48 }) {
      Column({ space: 24 }) {
        if (this.step === 'name') {
          Blank()
          AningFox({ foxSize: this.wideFoxSize, tails: 1, eyesOpen: false, intro: true })
          Row({ space: 8 }) {
            Row().width(28).height(6).borderRadius(3).backgroundColor($r('app.color.ink'))
            Row().width(6).height(6).borderRadius(3).backgroundColor($r('app.color.circle_outline'))
          }
          Blank()
        } else {
          Text('九条尾巴的时间表').fontSize(18).fontColor($r('app.color.muted')).width('100%')
          Text(this.hasExam ? this.summary() : '不设考试，按总时长慢慢修').fontSize(22).fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.ink')).lineHeight(32).width('100%')
          Scroll() {
            Column() {
              ForEach(tailThresholds(this.totalHours()), (hours: number, index: number): void => {
                Row({ space: 16 }) {
                  Text(tailName(index + 1)).fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width(52)
                  Progress({ value: hours, total: Math.max(1, this.totalHours()) }).layoutWeight(1)
                    .color(index === 8 ? $r('app.color.cinnabar') : $r('app.color.report_heat_3')).backgroundColor($r('app.color.paper'))
                  Text(this.wideTailWhen(index)).fontSize(14).fontColor($r('app.color.muted')).width(100).textAlign(TextAlign.End)
                }.width('100%').height(58)
              }, (hours: number, index: number): string => `${index}`)
            }.width('100%')
          }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
          Text('越往后越难，最后一尾在修满目标时长时长出').fontSize(14).fontColor($r('app.color.muted'))
        }
      }.layoutWeight(1).height('100%').padding(40).backgroundColor($r('app.color.card_soft')).borderRadius(36)
          .onAreaChange((oldArea: Area, newArea: Area): void => {
            this.wideFoxSize = Math.max(120, Math.min(430, parseFloat(String(newArea.width)) - 64));
          })
      Scroll() {
        if (this.step === 'name') {
          Column({ space: 22 }) {
            Text('第一次见面').fontSize(15).letterSpacing(8).fontColor($r('app.color.muted'))
            Text('一只白狐，\n来陪你修行').fontSize(48).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Text('你学一分钟，它就多一分修为。\n考试之前，一起修满九尾。').fontSize(18).lineHeight(32).fontColor($r('app.color.muted'))
            Text('给它起个名字').fontSize(15).fontColor($r('app.color.muted'))
            TextInput({ text: this.foxName, placeholder: '阿凝' }).height(60).fontSize(20)
              .fontColor($r('app.color.ink')).backgroundColor($r('app.color.card'))
              .onChange((value: string): void => { this.foxName = value; })
            this.primaryButton('开始静坐修行', (): void => { this.quickStart(); })
            Button('我有考试，先设定倒计时 ›', { type: ButtonType.Capsule })
              .width('100%').height(48).fontSize(15)
              .backgroundColor(Color.Transparent).fontColor($r('app.color.muted'))
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => { this.step = 'goal'; })
          }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 120, bottom: 40 })
        } else { this.wideGoalStep() }
      }.width('46%').height('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').padding(48).backgroundColor($r('app.color.paper'))
  }
  @Builder
  wideGoalStep() {
    Column({ space: 22 }) {
      Column({ space: 6 }) {
        Text('定一个修行目标').fontSize(42).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink')).width('100%')
        Text('九条尾巴会按你的目标分配，最后一条在考前长出')
          .fontSize(14).lineHeight(22).fontColor($r('app.color.muted')).width('100%')
      }.width('100%')
      Row({ space: 3 }) {
        Button('有考试').layoutWeight(1).height(44).borderRadius(10)
          .backgroundColor(this.hasExam ? $r('app.color.card') : $r('app.color.card_soft'))
          .fontColor(this.hasExam ? $r('app.color.ink') : $r('app.color.muted'))
          .accessibilityText(this.hasExam ? '有考试，已选中' : '有考试')
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.hasExam = true; })
        Button('长期修行').layoutWeight(1).height(44).borderRadius(10)
          .backgroundColor(this.hasExam ? $r('app.color.card_soft') : $r('app.color.card'))
          .fontColor(this.hasExam ? $r('app.color.muted') : $r('app.color.ink'))
          .accessibilityText(this.hasExam ? '长期修行' : '长期修行，已选中')
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.hasExam = false; })
      }.padding(3).borderRadius(12).backgroundColor($r('app.color.card_soft'))
      if (this.hasExam) {
        Column({ space: 10 }) {
          Text('考什么').width('100%').fontSize(13).fontColor($r('app.color.muted'))
          Row({ space: 8 }) {
            ForEach(this.examChoices, (choice: string): void => {
              Button(choice).layoutWeight(1).height(44).fontSize(15)
                .backgroundColor(this.examName === choice ? $r('app.color.ink') : $r('app.color.card'))
                .fontColor(this.examName === choice ? $r('app.color.on_ink') : $r('app.color.ink'))
                .accessibilityText(`${choice}${this.examName === choice ? '，已选中' : ''}`)
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.examName = choice; })
            }, (choice: string): string => choice)
          }.width('100%')
        }
      }
      Column() {
        if (this.hasExam) {
          Row({ space: 8 }) {
            Text('考试日期').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
            Text(`${this.examDate.getFullYear()} 年 ${this.examDate.getMonth() + 1} 月 ${this.examDate.getDate()} 日`)
              .fontSize(15).fontColor($r('app.color.ink'))
            LineIcon({ d: 'M9 5 L16 12 L9 19', iconSize: 18, color: $r('app.color.muted') })
          }.width('100%').constraintSize({ minHeight: 58 }).onClick((): void => this.chooseDate())
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .accessibilityText(`考试日期，${this.examDate.getFullYear()}年${this.examDate.getMonth() + 1}月${this.examDate.getDate()}日，点击选择`)
          Divider().color($r('app.color.line'))
        } else {
          this.stepper('总修行时长', true)
          Divider().color($r('app.color.line'))
        }
        this.stepper('每天学多久', false)
      }.width('100%').padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
      Column({ space: 10 }) {
        Row({ space: 6 }) {
          Text(`${this.totalHours()}`).fontSize(34).fontWeight(300).fontColor($r('app.color.ink'))
          Text('小时修满九尾').fontSize(15).fontColor($r('app.color.ink'))
        }.width('100%')
        Text(this.summary()).fontSize(13).lineHeight(23).fontColor($r('app.color.muted')).width('100%')
      }.width('100%').padding(18).borderRadius(18).backgroundColor($r('app.color.card_soft'))
      Blank().height(24)
      this.primaryButton('开始修行', (): void => this.finish())
    }.width('100%').padding({ top: 12, left: 0, right: 24, bottom: 12 })
  }



  @Builder
  tallGoalStep() {
    Column({ space: 22 }) {
      Column({ space: 6 }) {
        Text('定一个修行目标').fontSize(42).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink')).width('100%')
        Text('九条尾巴会按你的目标分配，最后一条在考前长出')
          .fontSize(14).lineHeight(22).fontColor($r('app.color.muted')).width('100%')
      }.width('100%')
      Row({ space: 3 }) {
        Button('有考试').layoutWeight(1).height(44).borderRadius(10)
          .backgroundColor(this.hasExam ? $r('app.color.card') : $r('app.color.card_soft'))
          .fontColor(this.hasExam ? $r('app.color.ink') : $r('app.color.muted'))
          .accessibilityText(this.hasExam ? '有考试，已选中' : '有考试')
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.hasExam = true; })
        Button('长期修行').layoutWeight(1).height(44).borderRadius(10)
          .backgroundColor(this.hasExam ? $r('app.color.card_soft') : $r('app.color.card'))
          .fontColor(this.hasExam ? $r('app.color.muted') : $r('app.color.ink'))
          .accessibilityText(this.hasExam ? '长期修行' : '长期修行，已选中')
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.hasExam = false; })
      }.padding(3).borderRadius(12).backgroundColor($r('app.color.card_soft'))
      if (this.hasExam) {
        Column({ space: 10 }) {
          Text('考什么').width('100%').fontSize(13).fontColor($r('app.color.muted'))
          Row({ space: 8 }) {
            ForEach(this.examChoices, (choice: string): void => {
              Button(choice).layoutWeight(1).height(44).fontSize(15)
                .backgroundColor(this.examName === choice ? $r('app.color.ink') : $r('app.color.card'))
                .fontColor(this.examName === choice ? $r('app.color.on_ink') : $r('app.color.ink'))
                .accessibilityText(`${choice}${this.examName === choice ? '，已选中' : ''}`)
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.examName = choice; })
            }, (choice: string): string => choice)
          }.width('100%')
        }
      }
      Column() {
        if (this.hasExam) {
          Row({ space: 8 }) {
            Text('考试日期').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
            Text(`${this.examDate.getFullYear()} 年 ${this.examDate.getMonth() + 1} 月 ${this.examDate.getDate()} 日`)
              .fontSize(15).fontColor($r('app.color.ink'))
            LineIcon({ d: 'M9 5 L16 12 L9 19', iconSize: 18, color: $r('app.color.muted') })
          }.width('100%').constraintSize({ minHeight: 58 }).onClick((): void => this.chooseDate())
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .accessibilityText(`考试日期，${this.examDate.getFullYear()}年${this.examDate.getMonth() + 1}月${this.examDate.getDate()}日，点击选择`)
          Divider().color($r('app.color.line'))
        } else {
          this.stepper('总修行时长', true)
          Divider().color($r('app.color.line'))
        }
        this.stepper('每天学多久', false)
      }.width('100%').padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
      Column({ space: 10 }) {
        Row({ space: 6 }) {
          Text(`${this.totalHours()}`).fontSize(34).fontWeight(300).fontColor($r('app.color.ink'))
          Text('小时修满九尾').fontSize(15).fontColor($r('app.color.ink'))
        }.width('100%')
        Text(this.summary()).fontSize(13).lineHeight(23).fontColor($r('app.color.muted')).width('100%')
      }.width('100%').padding(18).borderRadius(18).backgroundColor($r('app.color.card_soft'))
    }.width('100%').padding({ top: 12, left: 0, right: 0, bottom: 12 })
  }

  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        Column() {
          AningFox({ foxSize: this.step === 'name' ? 360 : 160, tails: 1, eyesOpen: false, intro: true })
        }.width('100%').padding(24).backgroundColor($r('app.color.card_soft')).borderRadius(36)
        if (this.step === 'name') {
          Column({ space: 22 }) {
            Text('第一次见面').fontSize(15).letterSpacing(8).fontColor($r('app.color.muted'))
            Text('一只白狐，\n来陪你修行').fontSize(48).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Text('你学一分钟，它就多一分修为。\n考试之前，一起修满九尾。').fontSize(18).lineHeight(32).fontColor($r('app.color.muted'))
            Text('给它起个名字').fontSize(15).fontColor($r('app.color.muted'))
            TextInput({ text: this.foxName, placeholder: '阿凝' }).height(60).fontSize(20)
              .fontColor($r('app.color.ink')).backgroundColor($r('app.color.card'))
              .onChange((value: string): void => { this.foxName = value; })
            this.primaryButton('开始静坐修行', (): void => { this.quickStart(); })
            Button('我有考试，先设定倒计时 ›', { type: ButtonType.Capsule })
              .width('100%').height(48).fontSize(15)
              .backgroundColor(Color.Transparent).fontColor($r('app.color.muted'))
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => { this.step = 'goal'; })
          }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 12, bottom: 12 })
        } else { this.tallGoalStep() }
        if (this.step !== 'name') {
          Column({ space: 16 }) {
            Text('九条尾巴的时间表').fontSize(18).fontColor($r('app.color.muted')).width('100%')
            Text(this.hasExam ? this.summary() : '不设考试，按总时长慢慢修').fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.ink')).lineHeight(32).width('100%')
            Column() {
              Column() {
                ForEach(tailThresholds(this.totalHours()), (hours: number, index: number): void => {
                  Row({ space: 16 }) {
                    Text(tailName(index + 1)).fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width(52)
                    Progress({ value: hours, total: Math.max(1, this.totalHours()) }).layoutWeight(1)
                      .color(index === 8 ? $r('app.color.cinnabar') : $r('app.color.report_heat_3')).backgroundColor($r('app.color.paper'))
                    Text(this.wideTailWhen(index)).fontSize(14).fontColor($r('app.color.muted')).width(100).textAlign(TextAlign.End)
                  }.width('100%').height(58)
                }, (hours: number, index: number): string => `${index}`)
              }.width('100%')
            }.width('100%')
            Text('越往后越难，最后一尾在修满目标时长时长出').fontSize(14).fontColor($r('app.color.muted'))
          }.width('100%').padding(28).backgroundColor($r('app.color.card_soft')).borderRadius(32)
          this.primaryButton('开始修行', (): void => this.finish())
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
          Column() {
            if (this.step === 'name') {
              this.nameStep()
            } else {
              this.goalStep()
            }
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%')
        }.width('100%').justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
