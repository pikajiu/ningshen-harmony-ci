import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar, Routes, openAppSettings, openAppGalleryReview } from '@ns/core';
import { curves, promptAction, router } from '@kit.ArkUI';
import { AningFox, DecorItem, COATS, CUSHIONS, ORNAMENTS } from '@ns/uikit';
import { Haptics } from '@ns/core';
import { segmentProgress, tailThresholds, tailName, sessionCompanionNote } from '@ns/core';
import { CoatRequirement, NextTailProgress, NextCoatProgress, nextTailProgress, nextCoatProgress, DonePromptKind, resolveDonePrompt } from '@ns/core';
import { DailyReminder, ReminderResult } from '@ns/core';
import { SessionResult, loadLastSession } from '@ns/core';
import { LeaveBook, leaveDates, Stones, unlockedTails } from '@ns/data';
import { StateKeys, todayKey } from '@ns/core';
import { StudyRecord, StudyStore } from '@ns/data';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { formatHours } from '@ns/core';
import { shareText } from '../CardExport';

// 页面重入时共用写入队列，防止异步写入完成前重复保存。
let sessionRecording: Promise<void> = Promise.resolve();

@Entry({ routeName: 'Done' })
@Component
struct Done {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State viewportWidth: number = 1440;
  @State viewportHeight: number = 0;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  @StorageProp('breakMinutes') breakMinutes: number = 5;
  @StorageLink(StateKeys.RETENTION_HOOK_DISMISSED) retentionHookDismissed: boolean = false;
  @StorageLink(StateKeys.REVIEW_PROMPT_DISMISSED) reviewPromptDismissed: boolean = false;
  @StorageLink(StateKeys.COMPANION_DONE_DISMISSED) companionDoneDismissed: boolean = false;
  @StorageProp(StateKeys.COMPANION_PAIRED) companionPaired: boolean = false;
  @StorageProp(StateKeys.REMINDER_ENABLED) reminderEnabled: boolean = false;
  @StorageProp(StateKeys.REMINDER_TIME) reminderTime: string = '19:30';
  @StorageProp(StateKeys.FOX_NAME) foxName: string = '阿凝';
  @State result: SessionResult | undefined = undefined;
  @State completedSessions: number = 0;
  @State stoneBalance: number = 0;
  @State stoneHint: string = '';
  @State nextTailSummary: string = '';
  @State nextCoatSummary: string = '';
  @State defaultReminderTime: string = '19:30';
  @State enablingReminder: boolean = false;
  @State reminderActivatedHere: boolean = false;
  @State reminderError: string = '';
  @State reminderPermissionBlocked: boolean = false;
  @State widgetGuideExpanded: boolean = false;
  @State countedMinutes: number = 0;
  @State progress: number = 0;
  @State sealScale: number = 1.7;
  @State sealOpacity: number = 0;
  private countTimer: number = -1;
  private stampTimer: number = -1;
  private settleTimer: number = -1;
  private progressTimer: number = -1;
  private progressRefreshSeq: number = 0;
  private active: boolean = false;

  private static formatReminderTime(date: Date): string {
    const h: number = date.getHours();
    const m: number = date.getMinutes();
    if (!Number.isInteger(h) || !Number.isInteger(m) || h < 0 || h > 23 || m < 0 || m > 59) {
      return '19:30';
    }
    const hh: string = h < 10 ? `0${h}` : `${h}`;
    const mm: string = m < 10 ? `0${m}` : `${m}`;
    return `${hh}:${mm}`;
  }

  private shareToday(): void {
    const minutes: number = AppStorage.get<number>(StateKeys.TODAY_MINUTES) ?? 0;
    const streak: number = AppStorage.get<number>(StateKeys.STREAK_DAYS) ?? 0;
    const foxName: string = AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝';
    const streakText: string = streak >= 2 ? `，已连续打卡 ${streak} 天` : '';
    const text: string = `今天和白狐${foxName}一起在凝神专注了 ${formatHours(minutes / 60)}${streakText}。`;
    shareText(getContext(this) as common.UIAbilityContext, text).catch((): void => {
      promptAction.showToast({ message: '分享失败，请重试' });
    });
  }

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.refreshStones();
  }

  aboutToAppear(): void {
    this.active = true;
    const result: SessionResult | undefined = loadLastSession();
    this.result = result;
    this.defaultReminderTime = Done.formatReminderTime(new Date());
    this.refreshStones();
    if (result === undefined) {
      return;
    }
    const saved: string = AppStorage.get<string>('lastSession') ?? '';
    const endedAt: number = Date.now();
    const record: StudyRecord = {
      ended_at: endedAt, day: todayKey(new Date(endedAt)),
      subject: AppStorage.get<string>('subject') ?? '未分类',
      minutes: result.minutes, distractions: result.distractions,
      distraction_seconds: result.distractionSeconds, gain: result.gain
    };
    sessionRecording = sessionRecording.then(async (): Promise<void> => {
      if (saved.length === 0 || AppStorage.get<string>('lastSessionRecorded') === saved) {
        return;
      }
      await StudyStore.add(record);
      if (await StudyStore.contains(record)) {
        AppStorage.setOrCreate<string>('lastSessionRecorded', saved);
        await LeaveBook.refundStudiedLeave();
        AppStorage.setOrCreate<boolean>(StateKeys.FOX_DIM, false);
        const streak: number = await StudyStore.streakDays(todayKey(new Date()), leaveDates());
        AppStorage.setOrCreate<number>('streakDays', streak);
      }
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'StudyStore', '结算记录失败：%{public}s', String(e));
    });
    sessionRecording.then((): Promise<number> => StudyStore.sessionCount()).then((count: number): void => {
      if (this.active) {
        this.completedSessions = count;
      }
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'StudyStore', '读取专注轮数失败：%{public}s', String(e));
    });
    const started: number = Date.now();
    this.countTimer = setInterval(() => {
      const fraction: number = Math.min(1, (Date.now() - started) / 800);
      this.countedMinutes = Math.round(result.minutes * fraction);
      if (fraction >= 1) {
        clearInterval(this.countTimer);
      }
    }, 40);
    this.progressTimer = setTimeout(() => {
      animateTo({ duration: 1200, curve: Curve.EaseOut }, () => {
        this.progress = segmentProgress(result.practiceHoursAfter, tailThresholds(result.goalTotalHours));
      });
    }, 350);
    if (result.reachedGoal) {
      this.stampTimer = setTimeout(() => {
        animateTo({ duration: 294, curve: Curve.EaseOut }, () => {
          this.sealOpacity = 1;
          this.sealScale = 0.94;
        });
        this.settleTimer = setTimeout(() => {
          if (!this.active) {
            return;
          }
          Haptics.medium();
          animateTo({ duration: 126, curve: curves.springMotion() }, () => {
            this.sealScale = 1;
          });
        }, 294);
      }, 350);
    }
  }

  aboutToDisappear(): void {
    this.active = false;
    clearInterval(this.countTimer);
    clearTimeout(this.stampTimer);
    clearTimeout(this.settleTimer);
    clearTimeout(this.progressTimer);
  }

  private refreshStones(): void {
    this.stoneBalance = Stones.balance();
    let cheapest: DecorItem | undefined = undefined;
    const groups: DecorItem[][] = [COATS, CUSHIONS, ORNAMENTS];
    const categories: string[] = ['coat', 'cushion', 'ornament'];
    for (let i: number = 0; i < groups.length; i++) {
      for (let j: number = 0; j < groups[i].length; j++) {
        const item: DecorItem = groups[i][j];
        if (item.cost > 0 && !Stones.isOwned(categories[i], item.key) &&
          (cheapest === undefined || item.cost < cheapest.cost)) {
          cheapest = item;
        }
      }
    }
    this.stoneHint = cheapest === undefined ? '' : this.stoneBalance >= cheapest.cost ?
      `· 够兑换“${cheapest.name}”了` : `· 再学 ${cheapest.cost - this.stoneBalance} 分钟可换“${cheapest.name}”`;
    this.refreshProgress();
  }

  private refreshProgress(): void {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) {
      this.nextTailSummary = '';
      this.nextCoatSummary = '';
      return;
    }
    const tailProgress: NextTailProgress = nextTailProgress(result.practiceHoursAfter, result.goalTotalHours);
    this.nextTailSummary = tailProgress.summaryText;

    const coats: CoatRequirement[] = [];
    const ownedCoatKeys: string[] = [];
    for (let i: number = 0; i < COATS.length; i++) {
      const item: DecorItem = COATS[i];
      coats.push(new CoatRequirement(item.key, item.name, item.cost, item.unlockTails));
      if (Stones.isOwned('coat', item.key)) {
        ownedCoatKeys.push(item.key);
      }
    }

    const immediateCoat: NextCoatProgress = nextCoatProgress(
      coats,
      ownedCoatKeys,
      tailProgress.currentTails,
      this.stoneBalance,
      result.practiceHoursAfter,
      result.goalTotalHours
    );
    this.nextCoatSummary = immediateCoat.summaryText;

    const seq: number = ++this.progressRefreshSeq;
    unlockedTails(tailProgress.currentTails).then((maxTails: number): void => {
      if (!this.active || seq !== this.progressRefreshSeq) {
        return;
      }
      const resolvedTails: number = Math.max(tailProgress.currentTails, maxTails);
      if (resolvedTails === tailProgress.currentTails) {
        return;
      }
      const updatedCoat: NextCoatProgress = nextCoatProgress(
        coats,
        ownedCoatKeys,
        resolvedTails,
        this.stoneBalance,
        result.practiceHoursAfter,
        result.goalTotalHours
      );
      this.nextCoatSummary = updatedCoat.summaryText;
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'Focus', '读取已解锁尾数失败：%{public}s', String(e));
    });
  }

  private displayFoxName(): string {
    const trimmed: string = this.foxName.trim();
    return trimmed.length > 0 ? trimmed : '阿凝';
  }

  private savedReminderTime(): string {
    const trimmed: string = this.reminderTime.trim();
    return trimmed.length > 0 ? trimmed : this.defaultReminderTime;
  }

  private shouldShowRetentionHook(): boolean {
    const result: SessionResult | undefined = this.result;
    if (result === undefined || this.retentionHookDismissed) {
      return false;
    }
    return this.reminderActivatedHere || result.firstSession === true || !this.reminderEnabled;
  }

  private dismissRetentionHook(): void {
    this.retentionHookDismissed = true;
  }

  private toggleWidgetGuide(): void {
    this.widgetGuideExpanded = !this.widgetGuideExpanded;
  }

  private enableTomorrowReminder(): void {
    if (this.enablingReminder) {
      return;
    }
    this.enablingReminder = true;
    this.reminderError = '';
    this.reminderPermissionBlocked = false;
    DailyReminder.enable(getContext(this), this.defaultReminderTime).then((res: ReminderResult): void => {
      if (!this.active) {
        return;
      }
      this.enablingReminder = false;
      if (res === ReminderResult.OK) {
        this.reminderActivatedHere = true;
        this.reminderError = '';
        this.reminderPermissionBlocked = false;
      } else if (res === ReminderResult.NOTIFY_OFF) {
        this.reminderError = '需要在系统设置里允许凝神发送通知';
        this.reminderPermissionBlocked = true;
      } else if (res === ReminderResult.CALENDAR_OFF) {
        this.reminderError = '需要在系统设置里允许凝神访问日历，才能开启每日提醒';
        this.reminderPermissionBlocked = true;
      } else {
        this.reminderError = '暂时无法开启提醒，可在「我的」里再试';
        this.reminderPermissionBlocked = false;
      }
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'Focus', '开启每日提醒失败：%{public}s', String(e));
      if (!this.active) {
        return;
      }
      this.enablingReminder = false;
      this.reminderError = '暂时无法开启提醒，可在「我的」里再试';
      this.reminderPermissionBlocked = false;
    });
  }

  private secondaryPromptKind(): DonePromptKind {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) {
      return DonePromptKind.NONE;
    }
    return resolveDonePrompt(
      this.completedSessions,
      result.minutes,
      result.tailsAfter,
      result.tailsBefore,
      result.firstSession === true,
      this.reviewPromptDismissed,
      this.companionPaired,
      this.companionDoneDismissed
    );
  }

  private openReminderSettings(): void {
    openAppSettings(getContext(this)).then((opened: boolean): void => {
      if (!opened) {
        promptAction.showToast({ message: '请到 设置 > 应用 > 凝神 开启通知或日历权限' });
      }
    }).catch((): void => {
      promptAction.showToast({ message: '请到 设置 > 应用 > 凝神 开启通知或日历权限' });
    });
  }

  @Builder
  secondaryPromptCard(): void {
    if (this.secondaryPromptKind() === DonePromptKind.REVIEW) {
      Column({ space: 10 }) {
        Text('觉得阿凝陪得还稳吗？')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
        Text('若这几轮静坐帮到了你，欢迎去华为应用市场留一句真实评价，让更多安静备考的伙伴找到这里。')
          .fontSize(13)
          .lineHeight(20)
          .fontColor($r('app.color.muted'))
        Row({ space: 10 }) {
          Button('以后再说', { type: ButtonType.Capsule })
            .layoutWeight(1)
            .constraintSize({ minHeight: 48 })
            .backgroundColor($r('app.color.paper'))
            .fontColor($r('app.color.muted'))
            .fontSize(14)
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => {
              this.reviewPromptDismissed = true;
            })
          Button('去留一句评价', { type: ButtonType.Capsule })
            .layoutWeight(1)
            .constraintSize({ minHeight: 48 })
            .backgroundColor($r('app.color.ink'))
            .fontColor($r('app.color.on_ink'))
            .fontSize(14)
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => {
              this.reviewPromptDismissed = true;
              openAppGalleryReview(getContext(this)).then((opened: boolean): void => {
                if (!opened) {
                  promptAction.showToast({ message: '可在华为应用市场搜索「凝神」留下评价' });
                }
              }).catch((): void => {
                promptAction.showToast({ message: '可在华为应用市场搜索「凝神」留下评价' });
              });
            })
        }.width('100%')
      }
      .width('100%')
      .padding({ top: 14, bottom: 16, left: 20, right: 20 })
      .backgroundColor($r('app.color.card'))
      .border({ width: 1, color: $r('app.color.line') })
      .borderRadius(this.wide || this.tall ? 24 : 20)
      .margin({ top: 10 })
      .alignItems(HorizontalAlign.Start)
    } else if (this.secondaryPromptKind() === DonePromptKind.COMPANION) {
      Column({ space: 10 }) {
        Text('案前同桌 · 邀熟人并坐')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
        Text('和同考或同行的朋友安静共修，彼此只见专注状态，不聊天不打扰。')
          .fontSize(13)
          .lineHeight(20)
          .fontColor($r('app.color.muted'))
        Row({ space: 10 }) {
          Button('暂不需要', { type: ButtonType.Capsule })
            .layoutWeight(1)
            .constraintSize({ minHeight: 48 })
            .backgroundColor($r('app.color.paper'))
            .fontColor($r('app.color.muted'))
            .fontSize(14)
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => {
              this.companionDoneDismissed = true;
            })
          Button('去看看', { type: ButtonType.Capsule })
            .layoutWeight(1)
            .constraintSize({ minHeight: 48 })
            .backgroundColor($r('app.color.card_soft'))
            .fontColor($r('app.color.ink'))
            .fontSize(14)
            .border({ width: 1, color: $r('app.color.control_outline') })
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => {
              this.companionDoneDismissed = true;
              router.pushNamedRoute({ name: Routes.COMPANION }).catch((e: Object): void => {
                hilog.error(0x0000, 'Focus', '打开案前同桌失败：%{public}s', String(e));
              });
            })
        }.width('100%')
      }
      .width('100%')
      .padding({ top: 14, bottom: 16, left: 20, right: 20 })
      .backgroundColor($r('app.color.card'))
      .border({ width: 1, color: $r('app.color.line') })
      .borderRadius(this.wide || this.tall ? 24 : 20)
      .margin({ top: 10 })
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  nextProgressLines(): void {
    if (this.nextTailSummary.length > 0 || this.nextCoatSummary.length > 0) {
      Column({ space: 4 }) {
        if (this.nextTailSummary.length > 0) {
          Text(this.nextTailSummary)
            .fontSize(this.wide || this.tall ? 13 : 12)
            .lineHeight(18)
            .fontColor($r('app.color.ink'))
        }
        if (this.nextCoatSummary.length > 0) {
          Text(this.nextCoatSummary)
            .fontSize(this.wide || this.tall ? 13 : 12)
            .lineHeight(18)
            .fontColor($r('app.color.muted'))
        }
      }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 4 })
    }
  }

  @Builder
  retentionHookCard(): void {
    Column({ space: 10 }) {
      Row() {
        Text('明日再聚').fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        Text('收起')
          .fontSize(13)
          .fontColor($r('app.color.muted'))
          .padding({ left: 12, right: 2 })
          .constraintSize({ minHeight: 44 })
          .accessibilityText('收起明日再聚引导')
          .clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick((): void => {
            this.dismissRetentionHook();
          })
      }.width('100%').alignItems(VerticalAlign.Center)

      if (this.reminderEnabled) {
        Column({ space: 4 }) {
          Text(`已约好每天 ${this.savedReminderTime()} · 明天见`)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.stone_text'))
          Text(`每天 ${this.savedReminderTime()} 轻声唤你，${this.displayFoxName()}在蒲团上等你`)
            .fontSize(13)
            .lineHeight(20)
            .fontColor($r('app.color.muted'))
        }.width('100%').alignItems(HorizontalAlign.Start)
      } else {
        Column({ space: 8 }) {
          Text('明天这时一起？')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
          Text(`每天 ${this.defaultReminderTime} 轻声唤你，${this.displayFoxName()}在蒲团上等你`)
            .fontSize(13)
            .lineHeight(20)
            .fontColor($r('app.color.muted'))
          Button(this.enablingReminder ? '正在开启…' : `开启明日提醒（${this.defaultReminderTime}）`, { type: ButtonType.Capsule })
            .width('100%')
            .constraintSize({ minHeight: 44 })
            .backgroundColor($r('app.color.paper'))
            .fontColor($r('app.color.ink'))
            .fontSize(14)
            .border({ width: 1, color: $r('app.color.control_outline') })
            .enabled(!this.enablingReminder)
            .accessibilityText(`开启明日提醒，每天 ${this.defaultReminderTime}`)
            .clickEffect({ level: ClickEffectLevel.LIGHT })
            .onClick((): void => {
              this.enableTomorrowReminder();
            })
          if (this.reminderError.length > 0) {
            Text(this.reminderError)
              .fontSize(12)
              .lineHeight(18)
              .fontColor($r('app.color.cinnabar_text'))
            if (this.reminderPermissionBlocked) {
              Text('前往系统设置开启 ›')
                .fontSize(13)
                .fontColor($r('app.color.stone_text'))
                .constraintSize({ minHeight: 48 })
                .accessibilityText('前往系统设置开启通知或日历权限')
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick((): void => {
                  this.openReminderSettings();
                })
            }
          }
        }.width('100%').alignItems(HorizontalAlign.Start)
      }

      Divider().strokeWidth(1).color($r('app.color.line'))

      Row({ space: 8 }) {
        Text(`把${this.displayFoxName()}放到桌面，明天点一下就能开场`)
          .fontSize(13)
          .lineHeight(19)
          .fontColor($r('app.color.muted'))
          .layoutWeight(1)
        Text(this.widgetGuideExpanded ? '收起步骤' : '看看怎么加')
          .fontSize(13)
          .fontColor($r('app.color.stone_text'))
          .padding({ left: 8 })
          .constraintSize({ minHeight: 44 })
          .accessibilityText(this.widgetGuideExpanded ? '收起桌面卡片添加步骤' : '看看怎么加桌面服务卡片')
          .clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick((): void => {
            this.toggleWidgetGuide();
          })
      }.width('100%').alignItems(VerticalAlign.Center)

      if (this.widgetGuideExpanded) {
        Text('在桌面空白处双指捏合（或长按凝神图标）→ 选择「服务卡片」→ 添加「凝神」2×2 卡片到桌面')
          .fontSize(12)
          .lineHeight(19)
          .fontColor($r('app.color.body_secondary'))
          .width('100%')
          .padding(12)
          .backgroundColor($r('app.color.paper'))
          .borderRadius(12)
      }
    }
    .width('100%')
    .padding({ top: 14, bottom: 16, left: 20, right: 20 })
    .backgroundColor($r('app.color.card'))
    .border({ width: 1, color: $r('app.color.line') })
    .borderRadius(this.wide || this.tall ? 24 : 20)
    .margin({ top: 10 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  stonesCard() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Path().commands('M 8 3 L 15 11 L 8 19 L 1 11 Z').width(16).height(22)
          .stroke($r('app.color.gold')).strokeWidth(1).fill(Color.Transparent)
        Text('获得灵石').fontSize(15).height(22).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        Text(`+${this.result?.stonesTotal ?? 0}`).fontSize(24).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.gold'))
      }.width('100%').alignItems(VerticalAlign.Center)
      if ((this.result?.stonesFocus ?? 0) > 0) {
        Row() {
          Text(`专注 ${this.result?.stonesFocus ?? 0} 分钟`).fontSize(13).fontColor($r('app.color.muted'))
          Text(`+${this.result?.stonesFocus ?? 0}`).fontSize(13).fontColor($r('app.color.muted'))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      if ((this.result?.stonesGoal ?? 0) > 0) {
        Row() {
          Text('达成每日目标').fontSize(13).fontColor($r('app.color.muted'))
          Text('+10').fontSize(13).fontColor($r('app.color.muted'))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      if ((this.result?.stonesStreak ?? 0) > 0) {
        Row() {
          Text(`连续打卡 ${this.result?.streakDays ?? 0} 天`).fontSize(13).fontColor($r('app.color.muted'))
          Text('+5').fontSize(13).fontColor($r('app.color.muted'))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      Divider().strokeWidth(1).color($r('app.color.line'))
      Row({ space: 8 }) {
        Column({ space: 4 }) {
          Text(`现有 ${this.stoneBalance} 颗`).fontSize(13).fontColor($r('app.color.muted'))
          if (this.stoneHint.length > 0) {
            Text(this.stoneHint).fontSize(13).fontColor($r('app.color.muted'))
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text('去兑换 ›').fontSize(13).fontColor($r('app.color.gold')).constraintSize({ minHeight: 48 })
          .accessibilityText('去书斋商店兑换')
          .onClick(() => {
            router.pushNamedRoute({ name: Routes.SHOP }).catch((e: Object): void => {
              hilog.error(0x0000, 'Focus', '打开书斋商店失败：%{public}s', String(e));
            });
          })
      }.width('100%')
    }.width('100%').padding({ top: 16, bottom: 16, left: 20, right: 20 })
    .backgroundColor($r('app.color.card')).borderRadius(24).margin({ top: 10 })
  }

  private companionNote(): string {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) { return ''; }
    const foxName: string = AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝';
    return sessionCompanionNote(result.minutes, result.reachedGoal, result.firstSession === true, foxName);
  }

  private distractionSummary(includeSwitches: boolean): string {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) { return ''; }
    const switches: number = result.switches ?? 0;
    if (result.distractions === 0 && result.distractionSeconds === 0) {
      return includeSwitches && switches > 0 ? `全程静心陪伴 · 切屏 ${switches} 次` : '全程静心陪伴，无打扰';
    }
    return includeSwitches ?
      `走神 ${result.distractions} 次，离开的时间不计入 · 切屏 ${switches} 次` :
      `走神 ${result.distractions} 次，离开的时间不计入`;
  }

  private primaryActionLabel(): string {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) { return '完成'; }
    if (result.tailsAfter > result.tailsBefore) { return '收下新尾'; }
    if (result.firstSession === true) { return '收下初见纪念卡'; }
    return '完成';
  }

  private handlePrimaryAction(): void {
    const result: SessionResult | undefined = this.result;
    if (result !== undefined && result.tailsAfter > result.tailsBefore) {
      router.replaceNamedRoute({ name: Routes.NEW_TAIL }).catch((e: Object): void => {
        hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
      });
    } else if (result !== undefined && result.firstSession === true) {
      router.replaceNamedRoute({ name: Routes.MEMORY_CARD }).catch((e: Object): void => {
        hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
      });
    } else {
      router.back();
    }
  }

  private tailLabel(): string {
    const result: SessionResult | undefined = this.result;
    if (result === undefined) {
      return '';
    }
    const thresholds: number[] = tailThresholds(result.goalTotalHours);
    const target: number = thresholds[Math.min(result.tailsAfter, 8)];
    return `${tailName(Math.min(result.tailsAfter + 1, 9))}  ${Math.floor(result.practiceHoursAfter * 10) / 10}/${target} 小时`;
  }

  @Builder
  sealCharacter(value: string) {
    Text(value).fontSize(24).fontWeight(900)
      .fontColor($r('app.color.cinnabar')).width(32).height(32).textAlign(TextAlign.Center)
  }

  @Builder
  wideStonesCard(): void {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        LineIcon({ d: 'M12 3L20 12L12 21L4 12Z', iconSize: 22, color: $r('app.color.stone_text') })
        Text('获得灵石').fontSize(15).height(22).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Blank()
        Text(`+${this.result?.stonesTotal ?? 0}`).fontSize(34).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.stone_text'))
      }.width('100%').alignItems(VerticalAlign.Center)
      if ((this.result?.stonesFocus ?? 0) > 0) {
        Row() {
          Text(`专注 ${this.result?.stonesFocus ?? 0} 分钟`).fontSize(13).fontColor($r('app.color.muted'))
          Text(`+${this.result?.stonesFocus ?? 0}`).fontSize(13).fontColor($r('app.color.muted'))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      if ((this.result?.stonesGoal ?? 0) > 0) {
        Row() {
          Text('达成每日目标').fontSize(13).fontColor($r('app.color.muted'))
          Text(`+${this.result?.stonesGoal ?? 0}`).fontSize(13).fontColor($r('app.color.muted'))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      if ((this.result?.stonesStreak ?? 0) > 0) {
        Row() {
          Text(`连续打卡 ${this.result?.streakDays ?? 0} 天`).fontSize(13).fontColor($r('app.color.muted'))
          Text(`+${this.result?.stonesStreak ?? 0}`).fontSize(13).fontColor($r('app.color.muted'))
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      }
      Divider().strokeWidth(1).color($r('app.color.list_separator'))
      Row({ space: 8 }) {
        Column({ space: 4 }) {
          Text(`现有 ${this.stoneBalance} 颗`).fontSize(13).fontColor($r('app.color.muted'))
          if (this.stoneHint.length > 0) {
            Text(this.stoneHint).fontSize(13).fontColor($r('app.color.muted'))
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text('去兑换 ›').fontSize(13).fontColor($r('app.color.stone_text')).constraintSize({ minHeight: 48 })
          .accessibilityText('去书斋商店兑换')
          .onClick(() => {
            router.pushNamedRoute({ name: Routes.SHOP }).catch((e: Object): void => {
              hilog.error(0x0000, 'Focus', '打开书斋商店失败：%{public}s', String(e));
            });
          })
      }.width('100%')
    }.width('100%').padding({ top: 28, bottom: 28, left: 30, right: 30 })
    .backgroundColor($r('app.color.card')).borderRadius(28).margin({ top: 10 })
  }

  @Builder
  wideBody(): void {
    Scroll() {
      Row({ space: 28 }) {
        Column({ space: 28 }) {
          Row({ space: 22 }) {
            Column() {
              Row() {
                this.sealCharacter('已')
                this.sealCharacter('功')
              }
              Row() {
                this.sealCharacter('毕')
                this.sealCharacter('课')
              }
            }.width(96).height(96).padding(6).justifyContent(FlexAlign.Center)
              .border({ width: 3, color: $r('app.color.cinnabar') }).borderRadius(10)
              .rotate({ angle: -6 }).accessibilityText('功课已毕')
              .scale({ x: this.result?.reachedGoal ? this.sealScale : 1,
                y: this.result?.reachedGoal ? this.sealScale : 1 })
              .opacity(this.result?.reachedGoal ? this.sealOpacity : 1)
            Column({ space: 8 }) {
              Text('功课已毕').fontSize(40).fontWeight(FontWeight.Bold).letterSpacing(6)
                .fontColor($r('app.color.ink'))
              if (this.result?.reachedGoal) {
                Text('今天的目标完成了').fontSize(16).fontColor($r('app.color.cinnabar_text'))
              }
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }.width('100%')
          if (this.result !== undefined) {
            Row({ space: 24 }) {
              Column({ space: 16 }) {
                Text('这一轮').fontSize(15).fontColor($r('app.color.muted'))
                Row({ space: 10 }) {
                  Text(`${this.countedMinutes}`).fontSize(140).minFontSize(72).maxFontSize(140)
                    .maxLines(1).fontWeight(FontWeight.Bold).fontFeature('"tnum" on').fontColor($r('app.color.ink'))
                  Text('分钟').fontSize(26).fontColor($r('app.color.ink')).margin({ bottom: 20 })
                }.alignItems(VerticalAlign.Bottom)
                Text(this.distractionSummary(true))
                  .fontSize(15).fontColor($r('app.color.muted'))
                Text(this.companionNote())
                  .fontSize(15).lineHeight(24).fontColor($r('app.color.ink'))
                Text(`修为 +${this.result.gain}`).fontSize(22).fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.ink')).margin({ top: 18 })
                Text(this.tailLabel()).fontSize(13).fontColor($r('app.color.muted'))
                Progress({ value: this.progress, total: 1, type: ProgressType.Linear })
                  .width('100%').color($r('app.color.ink')).backgroundColor($r('app.color.paper'))
                  .style({ strokeWidth: 8 }).accessibilityText('当前尾段修为进度')
                Text('当前尾段修为进度').fontSize(12).fontColor($r('app.color.muted'))
                this.nextProgressLines()
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Stack() {
                AningFox({ tails: this.result.tailsAfter, eyesOpen: false, foxSize: Math.min(276, ((this.viewportWidth - 112) * 0.67 - 108) * 0.34) })
              }.width('38%').constraintSize({ maxWidth: 300 }).aspectRatio(1)
                .backgroundColor($r('app.color.paper')).borderRadius(150)
                .border({ width: 1, color: $r('app.color.circle_outline') })
            }.width('100%')
          } else {
            Text('暂无本次结算记录').fontColor($r('app.color.muted'))
          }
        }.layoutWeight(1).padding({ top: 48, bottom: 48, left: 40, right: 40 })
          .backgroundColor($r('app.color.card_soft')).borderRadius(32).alignItems(HorizontalAlign.Start)
        Column({ space: 12 }) {
          if (this.result !== undefined) {
            this.wideStonesCard()
            if (this.shouldShowRetentionHook()) {
              this.retentionHookCard()
            }
            if (this.secondaryPromptKind() !== DonePromptKind.NONE) {
              this.secondaryPromptCard()
            }
              if (this.breakMinutes > 0) {
                Button(`休息 ${this.breakMinutes} 分钟`).width('100%').height(60).margin({ top: 16 })
                  .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                  .clickEffect({ level: ClickEffectLevel.LIGHT })
                  .onClick((): void => { router.pushNamedRoute({ name: Routes.REST }).catch((e: Object): void => {
                  hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
                }); })
              }
              Button('分享今日打卡').width('100%').height(56).margin({ top: this.breakMinutes > 0 ? 6 : 16 })
                .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
                  .border({ width: 1, color: $r('app.color.line') })
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick((): void => { this.shareToday(); })
              Button(this.primaryActionLabel(), { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor(Color.Transparent).fontColor($r('app.color.muted'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => {
                this.handlePrimaryAction();
              })

          } else {
            Button('完成').height(56).width('100%').backgroundColor($r('app.color.ink'))
              .fontColor($r('app.color.on_ink')).onClick((): void => { router.back(); })
          }
        }.width('33%').constraintSize({ maxWidth: 440 })
      }.width('100%').constraintSize({ minHeight: Math.max(this.viewportHeight, 760) })
        .alignItems(VerticalAlign.Top)
        .padding({ top: 48, bottom: 48, left: 56, right: 56 })
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  @Builder
  tallBody(): void {
    Scroll() {
      Column({ space: 24 }) {
        Column({ space: 28 }) {
          Row({ space: 22 }) {
            Column() {
              Row() {
                this.sealCharacter('已')
                this.sealCharacter('功')
              }
              Row() {
                this.sealCharacter('毕')
                this.sealCharacter('课')
              }
            }.width(96).height(96).padding(6).justifyContent(FlexAlign.Center)
              .border({ width: 3, color: $r('app.color.cinnabar') }).borderRadius(10)
              .rotate({ angle: -6 }).accessibilityText('功课已毕')
              .scale({ x: this.result?.reachedGoal ? this.sealScale : 1,
                y: this.result?.reachedGoal ? this.sealScale : 1 })
              .opacity(this.result?.reachedGoal ? this.sealOpacity : 1)
            Column({ space: 8 }) {
              Text('功课已毕').fontSize(40).fontWeight(FontWeight.Bold).letterSpacing(6)
                .fontColor($r('app.color.ink'))
              if (this.result?.reachedGoal) {
                Text('今天的目标完成了').fontSize(16).fontColor($r('app.color.cinnabar_text'))
              }
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }.width('100%')
          if (this.result !== undefined) {
            Row({ space: 24 }) {
              Column({ space: 16 }) {
                Text('这一轮').fontSize(15).fontColor($r('app.color.muted'))
                Row({ space: 10 }) {
                  Text(`${this.countedMinutes}`).fontSize(140).minFontSize(72).maxFontSize(140)
                    .maxLines(1).fontWeight(FontWeight.Bold).fontFeature('"tnum" on').fontColor($r('app.color.ink'))
                  Text('分钟').fontSize(26).fontColor($r('app.color.ink')).margin({ bottom: 20 })
                }.alignItems(VerticalAlign.Bottom)
                Text(this.distractionSummary(true))
                  .fontSize(15).fontColor($r('app.color.muted'))
                Text(this.companionNote())
                  .fontSize(15).lineHeight(24).fontColor($r('app.color.ink'))
                Text(`修为 +${this.result.gain}`).fontSize(22).fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.ink')).margin({ top: 18 })
                Text(this.tailLabel()).fontSize(13).fontColor($r('app.color.muted'))
                Progress({ value: this.progress, total: 1, type: ProgressType.Linear })
                  .width('100%').color($r('app.color.ink')).backgroundColor($r('app.color.paper'))
                  .style({ strokeWidth: 8 }).accessibilityText('当前尾段修为进度')
                Text('当前尾段修为进度').fontSize(12).fontColor($r('app.color.muted'))
                this.nextProgressLines()
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Stack() {
                AningFox({ tails: this.result.tailsAfter, eyesOpen: false, foxSize: 240 })
              }.width(260).height(260)
                .backgroundColor($r('app.color.paper')).borderRadius(150)
                .border({ width: 1, color: $r('app.color.circle_outline') })
            }.width('100%')
          } else {
            Text('暂无本次结算记录').fontColor($r('app.color.muted'))
          }
        }.width('100%').padding({ top: 48, bottom: 48, left: 40, right: 40 })
          .backgroundColor($r('app.color.card_soft')).borderRadius(32).alignItems(HorizontalAlign.Start)
        Column({ space: 12 }) {
          if (this.result !== undefined) {
            this.wideStonesCard()
            if (this.shouldShowRetentionHook()) {
              this.retentionHookCard()
            }
            if (this.secondaryPromptKind() !== DonePromptKind.NONE) {
              this.secondaryPromptCard()
            }
              Row({ space: 14 }) {
              if (this.breakMinutes > 0) {
                Button(`休息 ${this.breakMinutes} 分钟`).layoutWeight(1).height(60).margin({ top: 6 })
                  .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                  .clickEffect({ level: ClickEffectLevel.LIGHT })
                  .onClick((): void => { router.pushNamedRoute({ name: Routes.REST }).catch((e: Object): void => {
                  hilog.error(0x0000, 'Focus', '页面跳转失败：%{public}s', String(e));
                }); })
              }
              Button('分享今日打卡').layoutWeight(1).height(56).margin({ top: 6 })
                .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
                  .border({ width: 1, color: $r('app.color.line') })
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick((): void => { this.shareToday(); })
              }.width('100%').margin({ top: 16 })
              Button(this.primaryActionLabel(), { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor($r('app.color.paper')).fontColor($r('app.color.muted'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => {
                this.handlePrimaryAction();
              })

          } else {
            Button('完成').height(56).width('100%').backgroundColor($r('app.color.ink'))
              .fontColor($r('app.color.on_ink')).onClick((): void => { router.back(); })
          }
        }.width('100%')
      }.width('100%').constraintSize({ minHeight: Math.max(this.viewportHeight, 1150) })
        .padding({ top: 64, bottom: 56, left: 56, right: 56 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  build() {
    Stack() {
      if (this.wide) {
        this.wideBody()
      } else if (this.tall) {
        this.tallBody()
      } else {
      Scroll() {
        Row() {
          Column() {
            if (this.result !== undefined) {
              if (this.result.reachedGoal) {
                Column() {
                  Row() {
                    this.sealCharacter('已')
                    this.sealCharacter('功')
                  }
                  Row() {
                    this.sealCharacter('毕')
                    this.sealCharacter('课')
                  }
                }.width(80).height(80).padding(6).justifyContent(FlexAlign.Center)
                  .border({ width: 3, color: $r('app.color.cinnabar') }).borderRadius(10)
                  .rotate({ angle: -4 }).scale({ x: this.sealScale, y: this.sealScale })
                  .opacity(this.sealOpacity).alignSelf(ItemAlign.Center).accessibilityText('功课已毕')
                Text('今天的目标完成了').fontSize(13).fontColor($r('app.color.muted'))
                  .margin({ top: 8 }).alignSelf(ItemAlign.Center)
              } else {
                AningFox({ tails: this.result.tailsAfter, eyesOpen: false, foxSize: 80 })
                  .alignSelf(ItemAlign.Center)
              }
              Text('这一轮').fontSize(15).fontColor($r('app.color.muted')).margin({ top: 12 })
              Row({ space: 6 }) {
                Text(`${this.countedMinutes}`).fontSize(64).fontWeight(300)
                  .fontFeature('"tnum" on').fontColor($r('app.color.ink'))
                Text('分钟').fontSize(18).fontColor($r('app.color.ink')).margin({ bottom: 10 })
              }.alignItems(VerticalAlign.Bottom)
              Text(this.distractionSummary(false))
                .fontSize(14).fontColor($r('app.color.muted')).margin({ top: 4 })
              Text(this.companionNote())
                .fontSize(14).lineHeight(22).fontColor($r('app.color.ink')).margin({ top: 8 })
              if ((this.result.switches ?? 0) > 0) {
                Text(`切屏 ${this.result.switches ?? 0} 次`).fontSize(14)
                  .fontColor($r('app.color.muted')).margin({ top: 4 })
              }
              Column({ space: 8 }) {
                Text(`修为 +${this.result.gain}`).fontSize(15).fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.ink'))
                Progress({ value: this.progress, total: 1, type: ProgressType.Linear })
                  .width('100%').color($r('app.color.ink')).backgroundColor($r('app.color.line'))
                  .style({ strokeWidth: 4 }).accessibilityText('当前尾段修为进度')
                Text(this.tailLabel()).fontSize(13).fontColor($r('app.color.muted'))
                this.nextProgressLines()
              }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 16, bottom: 16, left: 20, right: 20 })
                .backgroundColor($r('app.color.card')).borderRadius(20).margin({ top: 12 })
              if ((this.result.stonesTotal ?? 0) > 0) {
                this.stonesCard()
              }
              if (this.shouldShowRetentionHook()) {
                this.retentionHookCard()
              }
              if (this.secondaryPromptKind() !== DonePromptKind.NONE) {
                this.secondaryPromptCard()
              }
              Blank().height(12).layoutWeight(1)
              Button(this.primaryActionLabel(), { type: ButtonType.Capsule })
                .width('100%').height(56).backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => {
                this.handlePrimaryAction();
              })
              if (this.breakMinutes > 0) {
                Button(`休息 ${this.breakMinutes} 分钟`).width('100%').height(48).margin({ top: 6 })
                  .backgroundColor($r('app.color.card')).fontColor($r('app.color.ink'))
                  .clickEffect({ level: ClickEffectLevel.LIGHT })
                  .onClick(() => router.pushNamedRoute({ name: Routes.REST }))
              }
              Button('分享今日打卡').width('100%').height(48).margin({ top: 6 })
                .backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick(() => this.shareToday())
            } else {
              Blank()
              Text('暂无本次结算记录').fontColor($r('app.color.muted'))
              Blank()
              Button('完成').height(48).width('100%').backgroundColor($r('app.color.ink'))
                .fontColor($r('app.color.on_ink')).clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick(() => router.back())
            }
          }.width('100%').constraintSize({ maxWidth: CONTENT_MAX_WIDTH, minHeight: this.viewportHeight }).alignItems(HorizontalAlign.Start)
            .padding({ top: 40, left: 24, right: 24, bottom: 24 })

        }.width('100%').justifyContent(FlexAlign.Center)
      }.width('100%').height('100%')
        .onAreaChange((_oldArea: Area, area: Area): void => {
        this.viewportHeight = Number(area.height);
      })
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
