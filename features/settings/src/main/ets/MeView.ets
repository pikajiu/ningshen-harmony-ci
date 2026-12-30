import { LineIcon } from '@ns/uikit';
import { AningFox } from '@ns/uikit';
import { formatHours, tailsAt, tailThresholds, tailName, todayKey } from '@ns/core';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { WidgetSync } from '@ns/data';
import { StudyStore } from '@ns/data';
import { FoxArchive } from '@ns/data';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { resetAppState, StateKeys, Routes, SoundPlayer, openAppSettings } from '@ns/core';

import { DailyReminder, ReminderResult } from './DailyReminder';

interface PolicyParams {
  doc: string;
}

/** 跳转到引导页“设定目标”这一步时带的参数 */
interface GoalEditParams {
  step: string;
}

@CustomDialog
struct MeDialog {
  controller: CustomDialogController;
  @BuilderParam content: () => void;

  build() {
    Column() {
      this.content()
    }.width('100%')
  }
}

interface SettingRowParams {
  label: string;
  value: string;
  divided: boolean;
}

@Component
export struct MeView {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @StorageLink('foxName') foxName: string = '阿凝';
  @StorageLink('goalExamName') goalExamName: string = '';
  @StorageLink('goalExamDate') goalExamDate: string = '';
  @StorageLink('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('dailyGoalHours') dailyGoalHours: number = 4;
  @StorageLink('reminderTone') reminderTone: string = '温柔';
  @StorageLink('reminderEnabled') reminderEnabled: boolean = false;
  @StorageLink('reminderTime') reminderTime: string = '19:30';
  @StorageLink('chimeEnabled') chimeEnabled: boolean = true;
  @StorageLink('cameraEnabled') cameraEnabled: boolean = false;
  @StorageLink('allowBackgroundFocus') allowBackgroundFocus: boolean = false;
  @StorageLink('breakMinutes') breakMinutes: number = 5;
  @StorageLink('whiteNoise') whiteNoise: string = 'off';
  @State reminderDraft: boolean = false;
  @State timeDraft: string = '19:30';
  @State savingReminder: boolean = false;
  @State reminderPermissionHint: string = '';
  @State editor: string = '';
  @State clearing: boolean = false;
  @State nameDraft: string = '';
  @State dailyDraft: number = 4;

  private clearDialog: CustomDialogController = new CustomDialogController({
    builder: MeDialog({ content: (): void => { this.clearOverlay(); } }),
    customStyle: true,
    maskColor: 'rgba(24,22,20,0.45)',
    alignment: DialogAlignment.Center,
    autoCancel: true,
    onWillDismiss: (action: DismissDialogAction): void => {
      if (!this.clearing) { action.dismiss(); }
    }
  });
  private editDialog: CustomDialogController = new CustomDialogController({
    builder: MeDialog({ content: (): void => { this.editOverlay(); } }),
    customStyle: true,
    maskColor: 'rgba(24,22,20,0.45)',
    alignment: DialogAlignment.Center,
    autoCancel: true,
    onWillDismiss: (action: DismissDialogAction): void => {
      if (!this.savingReminder) {
        this.editor = '';
        this.reminderPermissionHint = '';
        action.dismiss();
      }
    }
  });

  aboutToDisappear(): void {
    this.clearDialog.close();
    this.editDialog.close();
  }

  private goalLabel(): string {
    if (this.goalExamName.length > 0 && this.goalExamDate.length > 0) {
      const date: string[] = this.goalExamDate.split('-');
      return `${this.goalExamName} · ${date[0]}.${Number(date[1])}.${Number(date[2])}`;
    }
    return `长期修行 · ${this.goalTotalHours} 小时`;
  }

  private activate(label: string): void {
    if (label === '修行目标') {
      const params: GoalEditParams = { step: 'goal' };
      router.pushNamedRoute({ name: Routes.ONBOARDING, params: params });
    } else if (label === '狐狸的名字') {
      this.nameDraft = this.foxName;
      this.editor = 'name';
      this.editDialog.open();
    } else if (label === '每日目标') {
      this.dailyDraft = this.dailyGoalHours;
      this.editor = 'daily';
      this.editDialog.open();
    } else if (label === '每日提醒') {
      this.reminderDraft = this.reminderEnabled;
      this.timeDraft = this.reminderTime;
      this.reminderPermissionHint = '';
      this.editor = 'reminder';
      this.editDialog.open();
    } else if (label === '专注后休息') {
      this.breakMinutes = this.breakMinutes === 5 ? 10 : (this.breakMinutes === 10 ? 0 : 5);
    } else if (label === '白噪音') {
      this.whiteNoise = SoundPlayer.nextNoise(this.whiteNoise);
    } else if (label === '走神提醒语气') {
      this.reminderTone = this.reminderTone === '温柔' ? '严格' : (this.reminderTone === '严格' ? '幽默' : '温柔');
    } else if (label === '隐私政策' || label === '用户协议') {
      const params: PolicyParams = { doc: label === '隐私政策' ? 'privacy' : 'terms' };
      router.pushNamedRoute({ name: Routes.POLICY, params: params });
    } else if (label === '清除全部学习数据') {
      this.clearDialog.open();
    } else {
      promptAction.showToast({ message: '开发中' });
    }
  }

  private async clearData(): Promise<void> {
    if (this.clearing) { return; }
    this.clearing = true;
    try {
      const studyCleared: boolean = await StudyStore.clearAll();
      const archiveCleared: boolean = await FoxArchive.clearAll();
      if (!studyCleared || !archiveCleared) {
        promptAction.showToast({ message: '清除未完成，请重试' });
        return;
      }
      await DailyReminder.disable(getContext(this));
      if (AppStorage.get<boolean>(StateKeys.REMINDER_ENABLED) === true ||
        (AppStorage.get<number>(StateKeys.REMINDER_ID) ?? -1) >= 0 ||
        (AppStorage.get<number>(StateKeys.REMINDER_CALENDAR_EVENT_ID) ?? -1) >= 0) {
        promptAction.showToast({ message: '暂时无法关闭提醒，请稍后再试' });
        return;
      }
      resetAppState();
      await WidgetSync.push(getContext(this));
      this.clearDialog.close();
      await router.replaceNamedRoute({ name: Routes.ONBOARDING });
      promptAction.showToast({ message: '已清除' });
    } catch (e) {
      promptAction.showToast({ message: '清除未完成，请重试' });
    } finally {
      this.clearing = false;
    }
  }

  @Builder
  clearOverlay() {
    Column({ space: 24 }) {
      Text('清除全部学习数据？').fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text('学习记录、修为、狐谱、请假和装扮都会被删除，且无法恢复。')
        .fontSize(15).lineHeight(26).fontColor($r('app.color.ink'))
      Row({ space: 12 }) {
        Button('取消').layoutWeight(1).height(56).enabled(!this.clearing)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .onClick((): void => { this.clearDialog.close(); })
        Button('清除').layoutWeight(1).height(56).enabled(!this.clearing)
          .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
          .onClick((): void => { this.clearData(); })
      }.width('100%')
    }.padding(24).width('88%').borderRadius(24).backgroundColor($r('app.color.card'))
  }

  private noiseLabel(): string {
    return SoundPlayer.noiseLabel(this.whiteNoise);
  }

  private pickReminderTime(): void {
    const parts: string[] = this.timeDraft.split(':');
    const selected: Date = new Date();
    selected.setHours(Number(parts[0]), Number(parts[1]), 0, 0);
    TimePickerDialog.show({
      selected: selected,
      useMilitaryTime: true,
      onAccept: (value: TimePickerResult): void => {
        const hour: number = value.hour ?? selected.getHours();
        const minute: number = value.minute ?? selected.getMinutes();
        this.timeDraft = `${hour < 10 ? '0' : ''}${hour}:${minute < 10 ? '0' : ''}${minute}`;
      }
    });
  }

  private async saveReminder(): Promise<void> {
    if (this.savingReminder) { return; }
    this.savingReminder = true;
    if (this.reminderDraft) {
      const result: ReminderResult = this.reminderEnabled ?
        await DailyReminder.reschedule(getContext(this), this.timeDraft) :
        await DailyReminder.enable(getContext(this), this.timeDraft);
      if (result !== ReminderResult.OK) {
        let message: string = `提醒设置失败，请稍后再试（错误码 ${DailyReminder.lastErrorCode}）`;
        if (result === ReminderResult.NOTIFY_OFF) {
          message = '需要在系统设置里允许凝神发送通知';
          this.reminderPermissionHint = message;
        } else if (result === ReminderResult.CALENDAR_OFF) {
          message = '需要在系统设置里允许凝神访问日历，才能设置每日提醒';
          this.reminderPermissionHint = message;
        } else {
          this.reminderPermissionHint = '';
        }
        promptAction.showToast({ message: message });
        this.savingReminder = false;
        return;
      }
      this.reminderPermissionHint = '';
    } else {
      await DailyReminder.disable(getContext(this));
      if (this.reminderEnabled) {
        promptAction.showToast({ message: '暂时无法关闭提醒，请稍后再试' });
        this.savingReminder = false;
        return;
      }
      this.reminderPermissionHint = '';
      AppStorage.setOrCreate<string>(StateKeys.REMINDER_TIME, this.timeDraft);
    }
    this.savingReminder = false;
    this.editDialog.close();
    this.editor = '';
  }

  @Builder
  cameraRow() {
    Column() {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('摄像头在座陪伴').fontSize(15).fontColor($r('app.color.ink'))
          Text('仅本地检测是否离座，不录像、不上传').fontSize(12).fontColor($r('app.color.muted'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text(this.cameraEnabled ? '开' : '关').fontSize(14).fontColor($r('app.color.muted'))
        Toggle({ type: ToggleType.Switch, isOn: this.cameraEnabled })
          .selectedColor($r('app.color.ink')).switchPointColor($r('app.color.card'))
          .constraintSize({ minWidth: 56, minHeight: 56 })
          .accessibilityText('摄像头在座陪伴')
          .onChange((value: boolean) => { this.cameraEnabled = value; })
      }.width('100%').constraintSize({ minHeight: 60 })
      Divider().color($r('app.color.line')).strokeWidth(1)
    }.width('100%')
  }

  @Builder
  backgroundFocusRow() {
    Column() {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('后台与熄屏继续计时').fontSize(15).fontColor($r('app.color.ink'))
          Text('开启后，锁屏或切出查资料时继续计时；无白噪音熄屏时建议开启通知或日历权限以保障到点提醒').fontSize(12).fontColor($r('app.color.muted'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text(this.allowBackgroundFocus ? '开' : '关').fontSize(14).fontColor($r('app.color.muted'))
        Toggle({ type: ToggleType.Switch, isOn: this.allowBackgroundFocus })
          .selectedColor($r('app.color.ink')).switchPointColor($r('app.color.card'))
          .constraintSize({ minWidth: 56, minHeight: 56 })
          .accessibilityText('后台与熄屏继续计时')
          .onChange((value: boolean) => { this.allowBackgroundFocus = value; })
      }.width('100%').constraintSize({ minHeight: 64 })
      Divider().color($r('app.color.line')).strokeWidth(1)
    }.width('100%')
  }

  @Builder
  chimeRow() {
    Column() {
      Row({ space: 8 }) {
        Text('开始和结束的磬声').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
        Text(this.chimeEnabled ? '开' : '关').fontSize(14).fontColor($r('app.color.muted'))
        Toggle({ type: ToggleType.Switch, isOn: this.chimeEnabled })
          .selectedColor($r('app.color.ink')).switchPointColor($r('app.color.card'))
          .constraintSize({ minWidth: 56, minHeight: 56 })
          .accessibilityText('开始和结束的磬声')
          .onChange((value: boolean) => { this.chimeEnabled = value; })
      }.width('100%').constraintSize({ minHeight: 56 })
      Divider().color($r('app.color.line')).strokeWidth(1)
    }.width('100%')
  }

  @Builder
  settingRow(p: SettingRowParams) {
    Column() {
      Row({ space: 8 }) {
        Text(p.label).fontSize(15)
          .fontColor(p.label === '清除全部学习数据' ? $r('app.color.cinnabar_text') : $r('app.color.ink')).layoutWeight(1)
        Text(p.value).fontSize(14).fontColor($r('app.color.muted')).textAlign(TextAlign.End)
        Text('›').fontSize(22).fontColor($r('app.color.muted'))
      }
      .width('100%').constraintSize({ minHeight: 56 })
      .onClick(() => this.activate(p.label))
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .accessibilityText(`${p.label}，${p.value}`)
      if (p.divided) {
        Divider().color($r('app.color.line')).strokeWidth(1)
      }
    }.width('100%')
  }

  @Builder
  caption(value: string) {
    Text(value).fontSize(13).fontColor($r('app.color.muted'))
      .margin({ left: 4, bottom: 8 }).width('100%')
  }

  @Builder
  editOverlay() {
    Column({ space: 20 }) {
      Text(this.editor === 'name' ? '狐狸的名字' : (this.editor === 'reminder' ? '每日提醒' : '每日目标'))
        .fontSize(20).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      if (this.editor === 'name') {
        TextInput({ text: this.nameDraft, placeholder: '阿凝' })
          .height(54).fontSize(18).fontColor($r('app.color.ink'))
          .backgroundColor($r('app.color.paper'))
          .onChange((value: string) => { this.nameDraft = value; })
      } else if (this.editor === 'reminder') {
        Row({ space: 8 }) {
          Text('每日提醒').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.reminderDraft })
            .selectedColor($r('app.color.ink')).switchPointColor($r('app.color.card'))
            .constraintSize({ minWidth: 56, minHeight: 56 })
            .accessibilityText('每日提醒开关')
            .onChange((value: boolean) => {
              this.reminderDraft = value;
              this.reminderPermissionHint = '';
            })
        }.width('100%').constraintSize({ minHeight: 56 }).enabled(!this.savingReminder)
        Row() {
          Text('提醒时间').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
          Text(this.timeDraft).fontSize(16).fontColor($r('app.color.muted'))
        }.width('100%').constraintSize({ minHeight: 56 })
          .accessibilityText(`提醒时间，${this.timeDraft}`)
          .enabled(!this.savingReminder)
          .onClick(() => { this.pickReminderTime(); })
        if (this.reminderPermissionHint.length > 0) {
          Column({ space: 4 }) {
            Text(this.reminderPermissionHint)
              .fontSize(12)
              .lineHeight(18)
              .fontColor($r('app.color.cinnabar_text'))
            Text('前往系统设置开启权限 ›')
              .fontSize(13)
              .fontColor($r('app.color.stone_text'))
              .constraintSize({ minHeight: 48 })
              .accessibilityText('前往系统设置开启通知或日历权限')
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick((): void => {
                openAppSettings(getContext(this)).then((opened: boolean): void => {
                  if (!opened) {
                    promptAction.showToast({ message: '请到 设置 > 应用 > 凝神 开启通知或日历权限' });
                  }
                }).catch((): void => {
                  promptAction.showToast({ message: '请到 设置 > 应用 > 凝神 开启通知或日历权限' });
                });
              })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
      } else {
        Row({ space: 16 }) {
          Button('−').width(48).height(48).fontColor($r('app.color.ink'))
            .backgroundColor($r('app.color.card_soft')).enabled(this.dailyDraft > 0.5)
            .accessibilityText('减少半小时').clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick(() => { this.dailyDraft = Math.max(0.5, this.dailyDraft - 0.5); })
          Text(`${this.dailyDraft} 小时`).fontColor($r('app.color.ink')).fontSize(18)
          Button('+').width(48).height(48).fontColor($r('app.color.ink'))
            .backgroundColor($r('app.color.card_soft')).enabled(this.dailyDraft < 12)
            .accessibilityText('增加半小时').clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick(() => { this.dailyDraft = Math.min(12, this.dailyDraft + 0.5); })
        }
      }
      Row({ space: 12 }) {
        Button('取消').layoutWeight(1).height(56).enabled(!this.savingReminder).backgroundColor($r('app.color.card_soft'))
          .fontColor($r('app.color.ink')).clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => {
            if (!this.savingReminder && !this.clearing) {
              this.editDialog.close();
              this.editor = '';
              this.reminderPermissionHint = '';
            }
          })
        Button('保存').layoutWeight(1).height(56).enabled(!this.savingReminder).backgroundColor($r('app.color.ink'))
          .fontColor($r('app.color.on_ink')).clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => {
            if (this.editor === 'reminder') {
              this.saveReminder();
              return;
            }
            if (this.editor === 'name') {
              const name: string = this.nameDraft.trim();
              AppStorage.setOrCreate<string>(StateKeys.FOX_NAME, name.length > 0 ? name : '阿凝');
            } else {
              AppStorage.setOrCreate<number>(StateKeys.DAILY_GOAL_HOURS, this.dailyDraft);
            }
            this.editDialog.close();
            this.editor = '';
          })
      }.width('100%')
    }
    .padding(24).width('88%').borderRadius(20).backgroundColor($r('app.color.card'))
  }

  @StorageProp('practiceHours') widePracticeHours: number = 0;
  @StorageProp('streakDays') wideStreak: number = 0;
  @StorageProp('stones') wideStones: number = 0;
  @State wideStudyDays: number = 0;

  private refreshWideStats(): void {
    StudyStore.studiedDays('0001-01-01', todayKey(new Date())).then((days: string[]): void => {
      this.wideStudyDays = days.length;
    }).catch((e: Object): void => { hilog.error(0x0000, 'MeView', '读取学习天数失败：%{public}s', String(e)); });
  }

  @Builder
  wideBody() {
    Row({ space: 28 }) {
      Column({ space: 18 }) {
        Text('我的').fontSize(40).letterSpacing(6).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
        Blank()
        AningFox({ foxSize: 236, tails: tailsAt(this.widePracticeHours, tailThresholds(this.goalTotalHours)), eyesOpen: false })
        Text(`${this.foxName} · ${tailName(tailsAt(this.widePracticeHours, tailThresholds(this.goalTotalHours)))}`)
          .fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Text(`陪你静坐了 ${formatHours(this.widePracticeHours)}`).fontSize(15).fontColor($r('app.color.muted'))
        Blank()
        Row() {
          Column({ space: 6 }) {
            Text(`${this.wideStreak}`).fontSize(26).fontColor($r('app.color.ink'))
            Text('连续打卡').fontSize(13).fontColor($r('app.color.muted'))
          }.layoutWeight(1)
          Column({ space: 6 }) {
            Text(`${this.wideStudyDays}`).fontSize(26).fontColor($r('app.color.ink'))
            Text('学习天数').fontSize(13).fontColor($r('app.color.muted'))
          }.layoutWeight(1)
          Column({ space: 6 }) {
            Text(`${this.wideStones}`).fontSize(26).fontColor($r('app.color.stone_text'))
            Text('灵石').fontSize(13).fontColor($r('app.color.muted'))
          }.layoutWeight(1)
        }.width('100%').padding({ top: 18, bottom: 18 }).backgroundColor($r('app.color.paper')).borderRadius(22)
      }.width('30%').constraintSize({ maxWidth: 380 }).height('100%').padding(28).backgroundColor($r('app.color.card_soft')).borderRadius(32)
      Scroll() {
        Column({ space: 20 }) {
            Column() {
              this.caption('修行')
              Column() {
                this.wideSettingRow({ label: '修行目标', value: this.goalLabel(), divided: true })
                this.wideSettingRow({ label: '每日目标', value: `${this.dailyGoalHours} 小时`, divided: true })
                this.wideSettingRow({ label: '狐狸的名字', value: this.foxName, divided: false })
              }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
            }
            Column() {
              this.caption('其他')
              Column() {
                Row({ space: 8 }) {
                  Text('深色模式').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                  Text('跟随系统').fontSize(14).fontColor($r('app.color.muted')).textAlign(TextAlign.End)
                }.width('100%').constraintSize({ minHeight: 56 }).accessibilityText('深色模式，跟随系统')
                Divider().color($r('app.color.line')).strokeWidth(1)
                this.wideSettingRow({ label: '隐私政策', value: '', divided: true })
                this.wideSettingRow({ label: '用户协议', value: '', divided: true })
                this.wideSettingRow({ label: '清除全部学习数据', value: '', divided: false })
              }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
            }
        }.width('100%').padding({ top: 72 })
      }.layoutWeight(1).height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      Scroll() {
        Column({ space: 20 }) {
            Column() {
              this.caption('提醒与声音')
              Column() {
                this.wideSettingRow({ label: '每日提醒', value: this.reminderEnabled ? this.reminderTime : '不提醒', divided: true })
                this.cameraRow()
                this.backgroundFocusRow()
                this.wideSettingRow({ label: '走神提醒语气', value: this.reminderTone, divided: true })
                this.wideSettingRow({ label: '专注后休息', value: this.breakMinutes > 0 ? `${this.breakMinutes} 分钟` : '不休息', divided: true })
                this.chimeRow()
                this.wideSettingRow({ label: '白噪音', value: this.noiseLabel(), divided: false })
              }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
            }
          Text('数据只保存在这台设备上').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Text('学习记录和修为都留在本机。清除数据前，请再想一想。').fontSize(15).lineHeight(26).fontColor($r('app.color.muted'))
        }.width('100%').padding({ top: 72 })
      }.layoutWeight(1).height('100%').scrollBar(BarState.Off).align(Alignment.Top)
    }.width('100%').height('100%').padding({ top: 40, bottom: 40, left: 48, right: 48 }).backgroundColor($r('app.color.paper'))
      .onVisibleAreaChange([0], (visible: boolean): void => { if (visible) { this.refreshWideStats(); } })
  }

  @Builder
  wideSettingRow(p: SettingRowParams) {
    Column() {
      Row({ space: 8 }) {
        Text(p.label).fontSize(15)
          .fontColor(p.label === '清除全部学习数据' ? $r('app.color.cinnabar_text') : $r('app.color.ink')).layoutWeight(1)
        Text(p.value).fontSize(14).fontColor($r('app.color.muted')).textAlign(TextAlign.End)
        LineIcon({ d: 'M9 5 L16 12 L9 19', iconSize: 18, color: $r('app.color.muted') })
      }
      .width('100%').constraintSize({ minHeight: 64 })
      .onClick((): void => this.activate(p.label))
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .accessibilityText(`${p.label}，${p.value}`)
      if (p.divided) {
        Divider().color($r('app.color.list_separator')).strokeWidth(1)
      }
    }.width('100%')
  }


  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        Text('我的').fontSize(40).letterSpacing(6).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
        Row({ space: 28 }) {
          AningFox({ foxSize: 220, tails: tailsAt(this.widePracticeHours, tailThresholds(this.goalTotalHours)), eyesOpen: false })
          Column({ space: 14 }) {
            Text(`${this.foxName} · ${tailName(tailsAt(this.widePracticeHours, tailThresholds(this.goalTotalHours)))}`)
              .fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Text(`陪你静坐了 ${formatHours(this.widePracticeHours)}`).fontSize(15).fontColor($r('app.color.muted'))
            Row() {
              Column({ space: 6 }) {
                Text(`${this.wideStreak}`).fontSize(26).fontColor($r('app.color.ink'))
                Text('连续打卡').fontSize(13).fontColor($r('app.color.muted'))
              }.layoutWeight(1)
              Column({ space: 6 }) {
                Text(`${this.wideStudyDays}`).fontSize(26).fontColor($r('app.color.ink'))
                Text('学习天数').fontSize(13).fontColor($r('app.color.muted'))
              }.layoutWeight(1)
              Column({ space: 6 }) {
                Text(`${this.wideStones}`).fontSize(26).fontColor($r('app.color.stone_text'))
                Text('灵石').fontSize(13).fontColor($r('app.color.muted'))
              }.layoutWeight(1)
            }.width('100%').padding({ top: 18, bottom: 18 }).backgroundColor($r('app.color.paper')).borderRadius(22)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').padding(28).backgroundColor($r('app.color.card_soft')).borderRadius(32)
        Row({ space: 24 }) {
          Column() {
            Column({ space: 20 }) {
              Column() {
                this.caption('修行')
                Column() {
                  this.wideSettingRow({ label: '修行目标', value: this.goalLabel(), divided: true })
                  this.wideSettingRow({ label: '每日目标', value: `${this.dailyGoalHours} 小时`, divided: true })
                  this.wideSettingRow({ label: '狐狸的名字', value: this.foxName, divided: false })
                }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
              }
              Column() {
                this.caption('其他')
                Column() {
                  Row({ space: 8 }) {
                    Text('深色模式').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                    Text('跟随系统').fontSize(14).fontColor($r('app.color.muted')).textAlign(TextAlign.End)
                  }.width('100%').constraintSize({ minHeight: 56 }).accessibilityText('深色模式，跟随系统')
                  Divider().color($r('app.color.line')).strokeWidth(1)
                  this.wideSettingRow({ label: '隐私政策', value: '', divided: true })
                  this.wideSettingRow({ label: '用户协议', value: '', divided: true })
                  this.wideSettingRow({ label: '清除全部学习数据', value: '', divided: false })
                }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
              }
            }.width('100%')
          }.layoutWeight(1)
          Column() {
            Column({ space: 20 }) {
              Column() {
                this.caption('提醒与声音')
                Column() {
                  this.wideSettingRow({ label: '每日提醒', value: this.reminderEnabled ? this.reminderTime : '不提醒', divided: true })
                  this.cameraRow()
                  this.backgroundFocusRow()
                  this.wideSettingRow({ label: '走神提醒语气', value: this.reminderTone, divided: true })
                  this.wideSettingRow({ label: '专注后休息', value: this.breakMinutes > 0 ? `${this.breakMinutes} 分钟` : '不休息', divided: true })
                  this.chimeRow()
                  this.wideSettingRow({ label: '白噪音', value: this.noiseLabel(), divided: false })
                }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
              }
              Text('数据只保存在这台设备上').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Text('学习记录和修为都留在本机。清除数据前，请再想一想。').fontSize(15).lineHeight(26).fontColor($r('app.color.muted'))
            }.width('100%')
          }.layoutWeight(1)
        }.width('100%').alignItems(VerticalAlign.Top)
      }.width('100%').padding({ top: 44, left: 48, right: 48, bottom: 48 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .onVisibleAreaChange([0], (visible: boolean): void => { if (visible) { this.refreshWideStats(); } })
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
            Text('我的').fontSize(26).fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.ink')).width('100%')
            Column() {
              this.caption('修行')
              Column() {
                this.settingRow({ label: '修行目标', value: this.goalLabel(), divided: true })
                this.settingRow({ label: '每日目标', value: `${this.dailyGoalHours} 小时`, divided: true })
                this.settingRow({ label: '狐狸的名字', value: this.foxName, divided: false })
              }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
            }
            Column() {
              this.caption('提醒与声音')
              Column() {
                this.settingRow({ label: '每日提醒', value: this.reminderEnabled ? this.reminderTime : '不提醒', divided: true })
                this.cameraRow()
                this.backgroundFocusRow()
                this.settingRow({ label: '走神提醒语气', value: this.reminderTone, divided: true })
                this.settingRow({ label: '专注后休息', value: this.breakMinutes > 0 ? `${this.breakMinutes} 分钟` : '不休息', divided: true })
                this.chimeRow()
                this.settingRow({ label: '白噪音', value: this.noiseLabel(), divided: false })
              }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
            }
            Column() {
              this.caption('其他')
              Column() {
                Row({ space: 8 }) {
                  Text('深色模式').fontSize(15).fontColor($r('app.color.ink')).layoutWeight(1)
                  Text('跟随系统').fontSize(14).fontColor($r('app.color.muted')).textAlign(TextAlign.End)
                }.width('100%').constraintSize({ minHeight: 56 }).accessibilityText('深色模式，跟随系统')
                Divider().color($r('app.color.line')).strokeWidth(1)
                this.settingRow({ label: '隐私政策', value: '', divided: true })
                this.settingRow({ label: '用户协议', value: '', divided: true })
                this.settingRow({ label: '清除全部学习数据', value: '', divided: false })
              }.padding({ left: 18, right: 18 }).borderRadius(18).backgroundColor($r('app.color.card'))
            }
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).padding({ top: 60, left: 24, right: 24, bottom: 24 }).width('100%')
        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
    }
  }
}
