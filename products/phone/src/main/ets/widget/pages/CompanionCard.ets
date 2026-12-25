interface CompanionParams {
  target: string;
}

interface CompanionAction {
  action: string;
  abilityName: string;
  params: CompanionParams;
}

@Entry
@Component
struct CompanionCard {
  @LocalStorageProp('todayMinutes') todayMinutes: number = 0;
  @LocalStorageProp('tails') tails: number = 1;
  @LocalStorageProp('foxName') foxName: string = '阿凝';
  @LocalStorageProp('partnerPaired') partnerPaired: boolean = false;
  @LocalStorageProp('partnerNickname') partnerNickname: string = '';
  @LocalStorageProp('partnerState') partnerState: string = 'offline';
  @LocalStorageProp('partnerTails') partnerTails: number = 1;
  @LocalStorageProp('partnerElapsed') partnerElapsed: number = 0;
  @LocalStorageProp('partnerUpdatedAt') partnerUpdatedAt: number = 0;
  @LocalStorageProp('partnerStale') partnerStale: boolean = true;
  @LocalStorageProp('entitlementStatus') entitlementStatus: string = 'none';

  private myStudyText(): string {
    const minutes: number = Math.max(0, Math.floor(this.todayMinutes));
    if (minutes === 0) { return '今天还没开始'; }
    const hours: number = Math.floor(minutes / 60);
    const rest: number = minutes % 60;
    if (hours === 0) { return `今天 ${rest} 分`; }
    return rest === 0 ? `今天 ${hours} 小时` : `今天 ${hours} 小时 ${rest} 分`;
  }

  private partnerStatusText(): string {
    if (!this.partnerPaired) {
      return '邀一位熟人并坐';
    }
    if (this.entitlementStatus === 'dormant' || this.partnerState === 'dormant') {
      return '共修权益已休眠';
    }
    if (this.partnerStale || this.partnerState === 'offline') {
      return '当前离线';
    }
    if (this.partnerState === 'focusing') {
      const mins: number = Math.max(0, Math.floor(this.partnerElapsed / 60));
      return mins > 0 ? `正在专注 · ${mins} 分` : '正在专注';
    }
    if (this.partnerState === 'paused') {
      return '暂离案前';
    }
    if (this.partnerState === 'finished') {
      return '本轮已完成';
    }
    return '在案前准备中';
  }

  build() {
    Row({ space: 12 }) {
      Column({ space: 4 }) {
        Row({ space: 6 }) {
          Image($r('app.media.icon_foreground')).width(28).height(28).objectFit(ImageFit.Contain)
          Text(`${this.foxName} · ${this.tails} 尾`)
            .fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink')).maxLines(1)
        }
        Text(this.myStudyText())
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink')).maxLines(1)
        Blank()
        Text('点我开启共修')
          .fontSize(11).fontColor($r('app.color.muted')).maxLines(1)
      }
        .layoutWeight(1)
        .height('100%')
        .alignItems(HorizontalAlign.Start)

      Row().width(1).height('75%').backgroundColor($r('app.color.line'))

      Column({ space: 4 }) {
        Text('案前同桌')
          .fontSize(12).fontColor($r('app.color.muted')).maxLines(1)
        Text(this.partnerPaired ? (this.partnerNickname || '同桌') : '未配对')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink')).maxLines(1)
        Text(this.partnerPaired ? `${this.partnerTails} 尾` : '鸿蒙 · iOS 互通')
          .fontSize(12).fontColor($r('app.color.muted')).maxLines(1)
        Blank()
        Text(this.partnerStatusText())
          .fontSize(11).fontColor($r('app.color.muted')).maxLines(1)
      }
        .layoutWeight(1)
        .height('100%')
        .alignItems(HorizontalAlign.Start)
    }
      .width('100%').height('100%').padding(14)
      .backgroundColor($r('app.color.paper'))
      .onClick((): void => {
        const params: CompanionParams = { target: 'companion' };
        const action: CompanionAction = { action: 'router', abilityName: 'EntryAbility', params: params };
        postCardAction(this, action);
      })
  }
}
