import { BREAKPOINT_KEY, BREAKPOINT_SM } from '@ns/core';
import { SHEET_MAX_WIDTH } from '@ns/uikit';
import { promptAction } from '@kit.ArkUI';
import { StateKeys } from '@ns/core';

@Component
export struct PickerSheet {
  @StorageProp(BREAKPOINT_KEY) breakpoint: string = BREAKPOINT_SM;
  @Link visible: boolean;
  @StorageLink('subject') subject: string = '行测';
  @StorageLink('pomodoroMinutes') pomodoroMinutes: number = 25;
  @StorageLink('customMinutes') customMinutes: number = 90;
  @State showCustomSlider: boolean = false;
  @StorageProp('breakMinutes') breakMinutes: number = 5;
  @StorageLink('subjects') @Watch('loadSubjects') savedSubjects: string = '["行测","申论","英语","数学"]';
  // 科目列表持久化保存，清除学习数据时恢复默认列表。
  @State subjects: string[] = ['行测', '申论', '英语', '数学'];
  @State addingSubject: boolean = false;
  @State newSubject: string = '';
  private durations: number[] = [25, 45, 60];

  aboutToAppear(): void {
    this.loadSubjects();
    if (this.subject.length > 0 && this.subjects.indexOf(this.subject) < 0) {
      this.subjects.push(this.subject);
      this.persistSubjects();
    }
  }

  private loadSubjects(): void {
    const names: string[] = [];
    try {
      const parsed: Object = JSON.parse(this.savedSubjects);
      if (Array.isArray(parsed)) {
        const values: Object[] = parsed as Object[];
        for (const value of values) {
          if (typeof value === 'string' && value.trim().length > 0 && names.indexOf(value) < 0) {
            names.push(value);
          }
        }
      }
    } catch (e) {
      // 数据损坏时使用默认科目。
    }
    this.subjects = names.length > 0 ? names : ['行测', '申论', '英语', '数学'];
  }

  private persistSubjects(): void {
    AppStorage.setOrCreate<string>(StateKeys.SUBJECTS, JSON.stringify(this.subjects));
  }

  private async confirmDelete(name: string): Promise<void> {
    if (this.subjects.length <= 1) {
      promptAction.showToast({ message: '至少保留一个科目' });
      return;
    }
    try {
      const result: promptAction.ShowDialogSuccessResponse = await promptAction.showDialog({
        title: '删除科目？', message: `删除“${name}”不会影响已有学习记录。`,
        buttons: [
          { text: '取消', color: $r('app.color.muted') },
          { text: '删除', color: $r('app.color.cinnabar_text') }
        ]
      });
      if (result.index !== 1 || this.subjects.indexOf(name) < 0) { return; }
      if (this.subjects.length <= 1) {
        promptAction.showToast({ message: '至少保留一个科目' });
        return;
      }
      this.subjects = this.subjects.filter((value: string): boolean => value !== name);
      if (this.subject === name) { this.subject = this.subjects[0]; }
      this.persistSubjects();
    } catch (e) {
      // 取消对话框时保留科目。
    }
  }

  private isCustom(): boolean {
    return this.pomodoroMinutes !== 0 && this.durations.indexOf(this.pomodoroMinutes) < 0;
  }

  private close(): void {
    animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.visible = false;
    });
  }

  private addSubject(): void {
    const name: string = this.newSubject.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入科目名称' });
      return;
    }
    if (this.subjects.indexOf(name) < 0) {
      this.subjects.push(name);
      this.persistSubjects();
    }
    this.subject = name;
    this.newSubject = '';
    this.addingSubject = false;
  }

  build() {
    if (this.visible) {
      Stack({ alignContent: Alignment.Bottom }) {
        // 遮罩固定用深色，深色模式下也不会发白
        Column().width('100%').height('100%').backgroundColor('rgba(6,4,3,0.45)')
          .accessibilityText('关闭科目和时长选择').onClick(() => this.close())
        Scroll() {
          Column({ space: 20 }) {
            Row().width(40).height(5).borderRadius(3).backgroundColor($r('app.color.line'))
              .alignSelf(ItemAlign.Center)
            Text('学什么').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.subjects, (name: string) => {
                Row({ space: 2 }) {
                  Button(name).height(44).padding({ left: 16, right: 12 })
                    .fontSize(15).fontColor(this.subject === name ? $r('app.color.on_ink') : $r('app.color.ink'))
                    .backgroundColor(this.subject === name ? $r('app.color.ink') : $r('app.color.card'))
                    .accessibilityText(`${name}${this.subject === name ? '，已选中' : ''}`)
                    .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => { this.subject = name; })
                  Button('×', { type: ButtonType.Circle }).width(40).height(40).fontSize(18)
                    .fontColor(this.subject === name ? $r('app.color.on_ink') : $r('app.color.muted'))
                    .backgroundColor(this.subject === name ? $r('app.color.ink') : $r('app.color.card'))
                    .accessibilityText(`删除科目：${name}`)
                    .onClick((): void => { this.confirmDelete(name); })
                }.height(44).padding({ left: 2, right: 2 }).margin({ right: 8, bottom: 8 })
              }, (name: string) => name)
              Button('+ 新科目').height(48).padding({ left: 16, right: 16 })
                .fontSize(15).fontColor($r('app.color.muted')).backgroundColor($r('app.color.card'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => { this.addingSubject = true; })
            }.width('100%')
            if (this.addingSubject) {
              Row({ space: 8 }) {
                TextInput({ placeholder: '输入新科目', text: this.newSubject }).layoutWeight(1).height(48)
                  .maxLength(12).fontColor($r('app.color.ink')).placeholderColor($r('app.color.muted'))
                  .backgroundColor($r('app.color.card')).onChange((value: string) => { this.newSubject = value; })
                  .onSubmit(() => this.addSubject())
                Button('添加').height(48).fontColor($r('app.color.on_ink')).backgroundColor($r('app.color.ink'))
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => this.addSubject())
              }.width('100%')
            }
            Text('学多久').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Row({ space: 10 }) {
              ForEach(this.durations, (minutes: number) => {
                Button({ type: ButtonType.Normal }) {
                  Column({ space: 4 }) {
                    Text(`${minutes}`).fontSize(20)
                      .fontColor(this.pomodoroMinutes === minutes ? $r('app.color.on_ink') : $r('app.color.ink'))
                    Text('分钟').fontSize(12)
                      .fontColor(this.pomodoroMinutes === minutes ? $r('app.color.on_ink') : $r('app.color.ink'))
                  }
                }.layoutWeight(1).height(64).borderRadius(18)
                  .backgroundColor(this.pomodoroMinutes === minutes ? $r('app.color.ink') : $r('app.color.card'))
                  .accessibilityText(`${minutes} 分钟${this.pomodoroMinutes === minutes ? '，已选中' : ''}`)
                  .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => { this.pomodoroMinutes = minutes; this.showCustomSlider = false; })
              }, (minutes: number) => minutes.toString())
            }.width('100%')
            Row({ space: 10 }) {
              Button({ type: ButtonType.Normal }) {
                Column({ space: 4 }) {
                  Text('自定义').fontSize(20)
                    .fontColor(this.isCustom() ? $r('app.color.on_ink') : $r('app.color.ink'))
                  Text(`${this.customMinutes} 分钟`).fontSize(12)
                    .fontColor(this.isCustom() ? $r('app.color.on_ink') : $r('app.color.ink'))
                }
              }.layoutWeight(1).height(64).borderRadius(18)
                .backgroundColor(this.isCustom() ? $r('app.color.ink') : $r('app.color.card'))
                .accessibilityText(`自定义，${this.customMinutes} 分钟${this.isCustom() ? '，已选中' : ''}`)
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => {
                this.showCustomSlider = true;
                this.pomodoroMinutes = this.customMinutes;
              })
              Button({ type: ButtonType.Normal }) {
                Column({ space: 4 }) {
                  Text('不限时').fontSize(20)
                    .fontColor(this.pomodoroMinutes === 0 ? $r('app.color.on_ink') : $r('app.color.ink'))
                  Text('正计时').fontSize(12)
                    .fontColor(this.pomodoroMinutes === 0 ? $r('app.color.on_ink') : $r('app.color.ink'))
                }
              }.layoutWeight(1).height(64).borderRadius(18)
                .backgroundColor(this.pomodoroMinutes === 0 ? $r('app.color.ink') : $r('app.color.card'))
                .accessibilityText(this.pomodoroMinutes === 0 ? '不限时，正计时，已选中' : '不限时，正计时')
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => {
                this.pomodoroMinutes = 0;
                this.showCustomSlider = false;
              })
            }.width('100%')
            if (this.showCustomSlider) {
              Slider({ value: this.customMinutes, min: 10, max: 120, step: 5 })
                .width('100%').selectedColor($r('app.color.ink')).trackColor($r('app.color.line'))
                .accessibilityText(`自定义时长，${this.customMinutes} 分钟，范围 10 到 120 分钟`)
                .onChange((value: number): void => {
                this.customMinutes = Math.max(10, Math.min(120, Math.round(value / 5) * 5));
                this.pomodoroMinutes = this.customMinutes;
              })
            }
            Text(this.breakMinutes > 0 ? `每次专注后可以休息 ${this.breakMinutes} 分钟，可在“我的”里修改` :
            '专注后不安排休息，可在“我的”里修改')
              .fontSize(13).fontColor($r('app.color.muted'))
            Button('好了').width('100%').height(56).fontSize(17).fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.on_ink')).backgroundColor($r('app.color.ink'))
              .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => this.close())
          }.width('100%').alignItems(HorizontalAlign.Start)
            .padding({ top: 12, left: 24, right: 24, bottom: 24 })
        }.width('100%').constraintSize({ maxWidth: this.breakpoint === BREAKPOINT_SM ? '100%' : SHEET_MAX_WIDTH, maxHeight: '90%' }).scrollBar(BarState.Off)
          .backgroundColor($r('app.color.paper')).borderRadius({ topLeft: 28, topRight: 28 })
          .transition(TransitionEffect.move(TransitionEdge.BOTTOM))
      }.width('100%').height('100%')
    }
  }
}

