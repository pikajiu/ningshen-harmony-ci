interface FocusParams {
  target: string;
}

interface FocusAction {
  action: string;
  abilityName: string;
  params: FocusParams;
}

@Entry
@Component
struct FocusCard {
  @LocalStorageProp('todayMinutes') todayMinutes: number = 0;
  @LocalStorageProp('tails') tails: number = 1;
  @LocalStorageProp('foxName') foxName: string = '阿凝';

  private studyTime(): string {
    const minutes: number = Math.max(0, Math.floor(this.todayMinutes));
    if (minutes === 0) { return '还没开始'; }
    const hours: number = Math.floor(minutes / 60);
    const rest: number = minutes % 60;
    if (hours === 0) { return `${rest}分`; }
    return rest === 0 ? `${hours}小时` : `${hours}小时${rest}分`;
  }

  build() {
    Column({ space: 6 }) {
      Row() {
        Text('今天').fontSize(14).fontColor($r('app.color.muted'))
        Blank()
        Image($r('app.media.icon_foreground')).width(40).height(40).objectFit(ImageFit.Contain)
      }.width('100%')
      Text(this.studyTime()).fontSize(23).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).maxLines(1).width('100%')
      Text(`${this.foxName} ${this.tails} 尾`).fontSize(13)
        .fontColor($r('app.color.ink')).maxLines(1).width('100%')
      Blank()
      Text('点我开始专注').fontSize(11).fontColor($r('app.color.muted')).width('100%')
    }
    .width('100%').height('100%').padding(16)
    .backgroundColor($r('app.color.paper'))
    .onClick((): void => {
      const params: FocusParams = { target: 'focus' };
      const action: FocusAction = { action: 'router', abilityName: 'EntryAbility', params: params };
      postCardAction(this, action);
    })
  }
}
