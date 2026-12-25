import { promptAction, router } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { StateKeys, applyStatusBar, tailThresholds, tailsAt } from '@ns/core';
import {
  CompanionApiError,
  CompanionClient,
  CompanionStoredState,
  CompanionStore,
  CompanionSync,
  CompanionWeeklySummary,
  mapCompanionError
} from '@ns/data';
import { AningFox, CONTENT_MAX_WIDTH, LineIcon } from '@ns/uikit';

@Entry({ routeName: 'CompanionWeekly' })
@Component
struct CompanionWeeklyPage {
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  @StorageProp(StateKeys.FOX_NAME) foxName: string = '阿凝';
  @StorageProp(StateKeys.PRACTICE_HOURS) practiceHours: number = 0;
  @StorageProp(StateKeys.GOAL_TOTAL_HOURS) goalTotalHours: number = 500;
  @StorageProp(StateKeys.PARTNER_NICKNAME) partnerNickname: string = '';
  @StorageProp(StateKeys.PARTNER_COAT) partnerCoat: string = 'snow';
  @StorageProp(StateKeys.PARTNER_TAILS) partnerTails: number = 1;

  @State summary: CompanionWeeklySummary | undefined = undefined;
  @State loading: boolean = false;
  @State errorTip: string = '';
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  private myTails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.loadSummary().catch((): void => {});
  }

  onPageHide(): void {
    this.pageVisible = false;
  }

  private async loadSummary(): Promise<void> {
    const state: CompanionStoredState = CompanionStore.load(getContext(this));
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) {
      this.errorTip = '请先开启案前同桌';
      return;
    }
    this.loading = true;
    this.errorTip = '';
    try {
      this.summary = await client.getWeeklySummary();
    } catch (e) {
      if (e instanceof CompanionApiError) {
        this.errorTip = mapCompanionError(e.code);
      } else {
        this.errorTip = '暂时无法读取周签，请稍后重试';
      }
    } finally {
      this.loading = false;
    }
  }

  private copyShareCard(): void {
    if (this.summary === undefined) { return; }
    const text: string = `${this.summary.shareCard.title}\n${this.summary.shareCard.summary}\n（凝神 · 案前同桌）`;
    const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    pasteboard.getSystemPasteboard().setData(data).then((): void => {
      promptAction.showToast({ message: '已复制周签文案（不含邀请码与单人明细）' });
    }).catch((): void => {
      promptAction.showToast({ message: '复制失败，请稍后重试' });
    });
  }

  build() {
    Scroll() {
      Row() {
        Column({ space: 20 }) {
          Row({ space: 12 }) {
            Button({ type: ButtonType.Normal }) {
              LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
            }
              .width(48).height(48).borderRadius(24)
              .backgroundColor($r('app.color.card_soft'))
              .accessibilityText('返回')
              .onClick((): void => { router.back(); })
            Text('双狐共修周签').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Blank()
          }.width('100%')

          if (this.loading) {
            Text('正在汇聚本周共修…').fontSize(14).fontColor($r('app.color.muted'))
          } else if (this.errorTip.length > 0) {
            Text(this.errorTip).fontSize(14).fontColor($r('app.color.cinnabar_text'))
          } else if (this.summary !== undefined) {
            Column({ space: 16 }) {
              Text(this.summary.shareCard.title)
                .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Row({ space: 16 }) {
                AningFox({ tails: this.myTails(), foxSize: 96, breathing: false })
                AningFox({
                  tails: this.partnerTails,
                  previewCoat: this.partnerCoat,
                  decorated: false,
                  foxSize: 96,
                  breathing: false
                })
              }.width('100%').justifyContent(FlexAlign.Center)
              Text(`${this.summary.totalMinutes} 分钟`)
                .fontSize(40).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              Text(`本周合力完成 ${this.summary.sharedRounds} 轮专注`)
                .fontSize(15).fontColor($r('app.color.muted'))
              Text('仅展示双人合计，不包含单人明细、科目或邀请码')
                .fontSize(12).fontColor($r('app.color.muted'))
            }
              .width('100%').padding(24).borderRadius(24)
              .backgroundColor($r('app.color.card'))
              .alignItems(HorizontalAlign.Center)

            Button('复制周签文案')
              .width('100%').height(48).borderRadius(24)
              .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
              .onClick((): void => { this.copyShareCard(); })
          }
        }
          .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
          .width('100%')
          .padding({ top: 16, left: 20, right: 20, bottom: 32 })
      }.width('100%').justifyContent(FlexAlign.Center)
    }
      .width('100%').height('100%')
      .backgroundColor($r('app.color.paper'))
      .scrollBar(BarState.Off)
  }
}
