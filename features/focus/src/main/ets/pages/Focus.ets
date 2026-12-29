import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { BREAKPOINT_KEY, BREAKPOINT_SM } from '@ns/core';
import { isTablet } from '@ns/core';
import { CONTENT_MAX_WIDTH, DIALOG_MAX_WIDTH } from '@ns/uikit';
import { WidgetSync, Stones, StoneGain, StudyStore, DayTotal, DaySummary, leaveDates, CompanionSync } from '@ns/data';
import { StateKeys, todayKey } from '@ns/core';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { power, systemDateTime } from '@kit.BasicServicesKit';
import { applyStatusBar, Routes } from '@ns/core';
import { abilityAccessCtrl, common, PermissionRequestResult } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { window } from '@kit.ArkUI';
import { AningFox } from '@ns/uikit';
import { FocusSession, FocusConfig, FocusPhase, TickResult, DEFAULT_FOCUS_CONFIG,
  formatClock, formatAway } from '../FocusSession';
import { FocusReminder } from '../FocusReminder';
import { tailsAt, tailThresholds, minutesToGain } from '@ns/core';
import { Haptics } from '@ns/core';
import { SoundPlayer } from '@ns/core';
import { FaceWatcher } from '../detection/FaceWatcher';
import { PresenceSample, PresenceSource, PresenceStartResult } from '../detection/PresenceTypes';
import { DetectionQuality, QualityState } from '../detection/PresenceQuality';

import { SessionResult, saveLastSession } from '@ns/core';

interface SessionSummary extends SessionResult {
  minutes: number;
  gain: number;
  distractions: number;
  distractionSeconds: number;
  reachedGoal: boolean;
}

interface PlacementNotice {
  state: QualityState;
  message: string;
  count: number;
  lastShown: number;
}

@Entry({ routeName: 'Focus' })
@Component
struct Focus {
  @StorageProp(BREAKPOINT_KEY) breakpoint: string = BREAKPOINT_SM;
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State viewportWidth: number = 1440;
  @State viewportHeight: number = 0;
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageLink('practiceHours') practiceHours: number = 0;
  @StorageLink('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('dailyGoalHours') dailyGoalHours: number = 4;
  @StorageLink('todayMinutes') todayMinutes: number = 0;
  @StorageLink('streakDays') streakDays: number = 0;
  @StorageLink('subject') subject: string = '行测';
  @StorageLink('pomodoroMinutes') pomodoroMinutes: number = 25;
  @StorageLink('whiteNoise') whiteNoise: string = 'off';
  @StorageLink('cameraEnabled') cameraEnabled: boolean = false;
  @StorageLink('allowBackgroundFocus') allowBackgroundFocus: boolean = false;
  @StorageLink('bgFocusHintShown') bgFocusHintShown: boolean = false;
  @State preparing: boolean = true;
  @State cameraGranted: boolean = false;
  @State countdown: number = 3;
  @State phase: FocusPhase = 'focus';
  @State remaining: number = 0;
  @State away: number = 0;
  /** 当前这次提醒是因为转头（人还在）还是离开座位 */
  @State awayTurned: boolean = false;
  @State timerOnly: boolean = false;
  @State showAway: boolean = false;
  @State showEnd: boolean = false;
  @State showBgFocusHint: boolean = false;
  @State bgFocusSwitchText: string = '';
  @State dimmed: boolean = false;
  @State holdProgress: number = 0;
  @State placementHint: string = '';

  private session: FocusSession = new FocusSession(DEFAULT_FOCUS_CONFIG);
  private quality: DetectionQuality = new DetectionQuality();
  private qualityState: QualityState = 'good';
  private qualityStreak: number = 0;
  private placementNotices: PlacementNotice[] = [
    { state: 'unseen', message: '阿凝还没看到你，把屏幕往正前方挪一点，让脸露出来', count: 0, lastShown: 0 },
    { state: 'flicker', message: '阿凝有点看不清你，屏幕正对脸会更准', count: 0, lastShown: 0 },
    { state: 'stalled', message: '阿凝暂时看不到画面，这段先照常计时', count: 0, lastShown: 0 }
  ];
  private watcher: PresenceSource = new FaceWatcher();
  private watcherWork: Promise<void> = Promise.resolve();
  private clockId: number = -1;
  private holdId: number = -1;
  private holdStarted: number = 0;
  private lastTouch: number = 0;
  private hiddenAt: number = 0;
  private hiddenInBackgroundMode: boolean = false;
  private alive: boolean = false;
  private visible: boolean = true;
  private ending: boolean = false;

  aboutToAppear(): void {
    const config: FocusConfig = {
      plannedSeconds: this.pomodoroMinutes * 60,
      graceSeconds: DEFAULT_FOCUS_CONFIG.graceSeconds,
      warnSeconds: DEFAULT_FOCUS_CONFIG.warnSeconds,
      turnYaw: DEFAULT_FOCUS_CONFIG.turnYaw,
      turnWarnSeconds: DEFAULT_FOCUS_CONFIG.turnWarnSeconds,
      turnAlertSeconds: DEFAULT_FOCUS_CONFIG.turnAlertSeconds,
      alertIntervalSeconds: DEFAULT_FOCUS_CONFIG.alertIntervalSeconds
    };
    this.session = new FocusSession(config);
    this.alive = true;
    this.visible = true;
    this.remaining = this.session.clockSeconds;
    this.lastTouch = Date.now();
    this.loadPomodoroOrdinal();
    this.syncWindow();
    this.prepareCamera();
  }

  private async prepareCamera(): Promise<void> {
    if (!this.cameraEnabled) {
      this.cameraGranted = false;
      if (!this.alive || this.ending) { return; }
      this.session.timerOnly = true;
      this.mirror();
      this.preparing = false;
      Haptics.light();
      this.clockId = setInterval((): void => this.step(), 1000);
      return;
    }
    try {
      const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const tokenId: number = getContext(this).applicationInfo.accessTokenId;
      this.cameraGranted = await manager.checkAccessToken(tokenId, 'ohos.permission.CAMERA') ===
        abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      if (!this.cameraGranted) {
        const result: PermissionRequestResult = await manager.requestPermissionsFromUser(
          getContext(this), ['ohos.permission.CAMERA']);
        this.cameraGranted = result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      }
    } catch (e) {
      // 权限异常时保留仅计时模式。
      this.cameraGranted = false;
    }
    if (!this.alive || this.ending) { return; }
    this.session.timerOnly = !this.cameraGranted;
    this.mirror();
    this.preparing = false;
    Haptics.light();
    this.clockId = setInterval((): void => this.step(), 1000);
  }

  private async toggleCameraCompanion(): Promise<void> {
    this.wake();
    if (this.cameraEnabled) {
      this.cameraEnabled = false;
      this.session.timerOnly = true;
      this.placementHint = '';
      this.stopWatcher();
      this.mirror();
      promptAction.showToast({ message: '已切回静坐纯计时' });
      return;
    }
    this.cameraEnabled = true;
    try {
      const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const tokenId: number = getContext(this).applicationInfo.accessTokenId;
      this.cameraGranted = await manager.checkAccessToken(tokenId, 'ohos.permission.CAMERA') ===
        abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      if (!this.cameraGranted) {
        const result: PermissionRequestResult = await manager.requestPermissionsFromUser(
          getContext(this), ['ohos.permission.CAMERA']);
        this.cameraGranted = result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      }
    } catch (e) {
      this.cameraGranted = false;
    }
    if (!this.alive || this.ending) { return; }
    this.session.timerOnly = !this.cameraGranted;
    this.mirror();
    if (this.cameraGranted && this.countdown === 0) {
      this.startWatcher();
      promptAction.showToast({ message: '已开启摄像头在座陪伴' });
    } else if (!this.cameraGranted) {
      promptAction.showToast({ message: '未开启相机权限，继续静坐计时' });
    }
  }

  aboutToDisappear(): void {
    FocusReminder.cancel(getContext(this));
    SoundPlayer.stopBackgroundAudio(getContext(this));
    SoundPlayer.stopNoise();
    this.alive = false;
    this.visible = false;
    clearInterval(this.clockId);
    this.cancelHold();
    this.stopWatcher();
    this.dimmed = false;
    this.syncWindow();
  }

  private currentUptimeMs(): number {
    try {
      return systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    } catch (e) {
      return Date.now();
    }
  }

  onPageHide(): void {
    applyStatusBar(getContext(this), this.darkMode);
    this.visible = false;
    // 权限、倒计时和结束确认期间不记切屏，也不预约后台提醒。
    const inActiveFocus: boolean = !this.preparing && this.countdown === 0 && !this.showEnd && !this.ending;
    this.hiddenAt = inActiveFocus ? this.currentUptimeMs() : 0;
    this.hiddenInBackgroundMode = inActiveFocus && this.allowBackgroundFocus;
    this.cancelHold();
    this.dimmed = false;
    this.syncWindow();
    this.stopWatcher();
    if (this.hiddenInBackgroundMode) {
      if (!this.session.unlimited && this.session.remainingSeconds > 0) {
        FocusReminder.schedule(getContext(this), this.session.remainingSeconds);
      }
      let screenOff: boolean = false;
      try {
        screenOff = !power.isActive();
      } catch (e) {
        screenOff = false;
      }
      if (screenOff && this.whiteNoise !== 'off') {
        SoundPlayer.startBackgroundAudio(getContext(this), this.session.unlimited ? 0 : this.session.remainingSeconds);
      } else {
        SoundPlayer.stopNoise();
      }
    } else {
      SoundPlayer.stopNoise();
    }
  }

  onPageShow(): void {
    applyStatusBar(getContext(this), true);
    this.visible = true;
    this.refreshCameraPermission();
    FocusReminder.cancel(getContext(this));
    SoundPlayer.stopBackgroundAudio(getContext(this));
    if (this.hiddenAt > 0) {
      const seconds: number = Math.max(0, Math.floor((this.currentUptimeMs() - this.hiddenAt) / 1000));
      const wasBackgroundMode: boolean = this.hiddenInBackgroundMode;
      this.hiddenAt = 0;
      this.hiddenInBackgroundMode = false;
      if (!this.preparing && this.countdown === 0 && !this.showEnd && !this.ending) {
        if (wasBackgroundMode) {
          const finished: boolean = this.session.advanceBackground(seconds);
          this.quality.reset();
          this.mirror();
          if (finished) {
            this.finish();
            return;
          }
          SoundPlayer.startNoise(getContext(this), this.whiteNoise);
          if (!this.session.timerOnly) { this.startWatcher(); }
        } else {
          this.session.recordSwitch(seconds);
          const message: string = `刚才切出去 ${formatAway(seconds)}，这段不计入`;
          if (!this.bgFocusHintShown && seconds > 0) {
            this.bgFocusHintShown = true;
            this.bgFocusSwitchText = message;
            this.showBgFocusHint = true;
          } else {
            promptAction.showToast({ message: message });
          }
          SoundPlayer.startNoise(getContext(this), this.whiteNoise);
          if (!this.session.timerOnly) { this.startWatcher(); }
        }
      }
      this.wake();
      this.syncWindow();
    } else if (this.alive && this.countdown === 0 && !this.ending) {
      SoundPlayer.startNoise(getContext(this), this.whiteNoise);
    }
  }

  private async openAppSettings(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await context.startAbility({
        bundleName: 'com.huawei.hmos.settings',
        abilityName: 'com.huawei.hmos.settings.MainAbility',
        uri: 'application_info_entry',
        parameters: { pushParams: context.abilityInfo.bundleName }
      });
    } catch (e) {
      promptAction.showToast({ message: '请到 设置 > 应用 > 凝神 打开相机权限' });
    }
  }

  private async refreshCameraPermission(): Promise<void> {
    if (!this.cameraEnabled) { return; }
    try {
      const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const tokenId: number = getContext(this).applicationInfo.accessTokenId;
      const granted: boolean = await manager.checkAccessToken(tokenId, 'ohos.permission.CAMERA') ===
        abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
      if (!this.alive || !this.visible || this.ending || this.preparing) { return; }
      this.cameraGranted = granted;
      if (granted && this.session.timerOnly) {
        // 从设置返回后恢复相机模式；倒计时未结束时由正常启动路径接管。
        this.session.timerOnly = false;
        this.mirror();
        if (this.countdown === 0) { this.startWatcher(); }
      }
    } catch (e) {
      // 检查失败时保留当前计时模式。
    }
  }

  onBackPress(): boolean {
    if (this.showEnd) {
      this.showEnd = false;
      this.wake();
      return true;
    }
    if (this.showAway) {
      this.showAway = false;
      this.wake();
      return true;
    }
    if (!this.ending) {
      this.wake();
      this.showEnd = true;
    }
    return true;
  }

  private syncWindow(): void {
    window.getLastWindow(getContext(this)).then((win: window.Window) => {
      win.setWindowKeepScreenOn(this.alive && this.visible).catch(() => {});
      win.setWindowBrightness(this.alive && this.visible && this.dimmed ? 0.05 : -1).catch(() => {});
    }).catch(() => {});
  }

  private startWatcher(): void {
    this.watcherWork = this.watcherWork.then(async () => {
      if (!this.alive || !this.visible || this.ending) {
        return;
      }
      if (!this.cameraEnabled || !this.cameraGranted) { return; }
      let result: PresenceStartResult = 'error';
      try {
        result = await this.watcher.start(getContext(this), (_sample: PresenceSample) => {});
      } catch (e) {
        // 启动失败时仍可完成普通计时。
      }
      if (!this.alive || !this.visible || this.ending) {
        await this.watcher.stop();
        return;
      }
      this.session.timerOnly = result !== 'ok';
      if (result === 'ok') {
        this.quality.reset();
      }
      this.qualityState = 'good';
      this.qualityStreak = 0;
      this.placementHint = '';
      this.mirror();
    }).catch(() => {});
  }

  private stopWatcher(): void {
    this.watcherWork = this.watcherWork.then(() => this.watcher.stop()).catch(() => {});
  }

  private mirror(): void {
    this.phase = this.session.phase;
    this.remaining = this.session.clockSeconds;
    this.away = Math.max(this.session.awaySeconds, this.session.turnedSeconds);
    this.awayTurned = this.session.turnedSeconds > this.session.awaySeconds;
    this.timerOnly = this.session.timerOnly;
    if (this.phase === 'focus') {
      this.showAway = false;
    } else if (this.dimmed) {
      this.wake();
    }
  }

  private step(): void {
    if (!this.alive || !this.visible || this.ending || this.showEnd) {
      return;
    }
    if (this.countdown > 0) {
      this.countdown--;
      if (this.countdown > 0) {
        Haptics.light();
      } else {
        this.lastTouch = Date.now();
        SoundPlayer.playChime(getContext(this));
        SoundPlayer.startNoise(getContext(this), this.whiteNoise);
        CompanionSync.onFocusStarted(getContext(this)).catch((): void => {});
        this.startWatcher();
      }
      return;
    }
    const latest: PresenceSample | undefined = this.watcher.latest();
    const fresh: boolean = latest !== undefined && Date.now() - latest.timestamp <= 3000;
    let present: boolean = true;
    let yaw: number = 0;
    if (fresh && latest !== undefined) {
      present = latest.present;
      yaw = latest.yaw;
    }
    let trusted: boolean = true;
    if (!this.session.timerOnly) {
      const q: QualityState = this.quality.update(fresh, present);
      // 没有新结果时沿用默认值，不能当作真实姿态写入基准；还没认出过脸时拍不到人不代表人走了。
      trusted = fresh && q === 'good' && this.quality.presentSeconds > 0;
      this.updatePlacementHint(q);
    } else {
      this.placementHint = '';
    }
    const wasTurned: boolean = this.session.turnedSeconds > this.session.awaySeconds;
    const result: TickResult = this.session.tick(present, yaw, trusted);
    this.mirror();
    if (this.phase === 'focus') {
      CompanionSync.onFocusHeartbeat(getContext(this), this.session.effectiveSeconds).catch((): void => {});
      if (this.session.effectiveSeconds > 0 && Math.floor(this.session.effectiveSeconds) % 30 === 0) {
        CompanionSync.pollLiveInteraction(getContext(this)).then((msg: string): void => {
          if (msg.length > 0 && this.alive && this.visible && !this.ending) {
            promptAction.showToast({ message: msg });
          }
        }).catch((): void => {});
      }
    }
    if (result.startedWarn) {
      Haptics.light();
    }
    if (result.startedAlert) {
      Haptics.medium();
      this.showAway = true;
      CompanionSync.onFocusPaused(getContext(this), this.session.effectiveSeconds).catch((): void => {});
    }
    if (result.returnedAfter > 0) {
      promptAction.showToast({ message: wasTurned ?
        `转回来了，刚才看向别处 ${formatAway(result.returnedAfter)}，这段不计入` :
        `欢迎回来，刚才离开 ${formatAway(result.returnedAfter)}，这段不计入` });
    }
    if (result.finished) {
      this.finish();
      return;
    }
    if (this.phase === 'focus' && !this.showEnd && !this.showBgFocusHint && !this.dimmed &&
      this.placementHint === '' && Date.now() - this.lastTouch >= 10000) {
      this.dimmed = true;
      this.syncWindow();
    }
  }

  private updatePlacementHint(state: QualityState): void {
    if (state === this.qualityState) {
      this.qualityStreak++;
    } else {
      this.qualityState = state;
      this.qualityStreak = 1;
    }
    if (this.qualityStreak < 5) { return; }
    if (state === 'good') {
      this.placementHint = '';
      return;
    }
    if (this.placementHint !== '') { return; }
    const now: number = Date.now();
    for (let i: number = 0; i < this.placementNotices.length; i++) {
      const notice: PlacementNotice = this.placementNotices[i];
      if (notice.state === state && notice.count < 2 &&
        (notice.count === 0 || now - notice.lastShown >= 180000)) {
        notice.count++;
        notice.lastShown = now;
        this.placementHint = notice.message;
        this.wake();
        Haptics.light();
        return;
      }
    }
  }

  private noiseLabel(): string {
    return SoundPlayer.noiseLabel(this.whiteNoise);
  }

  private cycleNoise(): void {
    this.whiteNoise = SoundPlayer.nextNoise(this.whiteNoise);
    if (this.alive && this.visible && this.countdown === 0 && !this.ending) {
      SoundPlayer.startNoise(getContext(this), this.whiteNoise);
    }
  }

  private wake(): void {
    this.lastTouch = Date.now();
    if (this.dimmed) {
      this.dimmed = false;
      this.syncWindow();
    }
  }

  private cancelHold(): void {
    if (this.holdId !== -1) {
      clearInterval(this.holdId);
      this.holdId = -1;
    }
    this.holdProgress = 0;
  }

  private hold(event: TouchEvent): void {
    if (event.type === TouchType.Down && this.holdId === -1 && this.holdStarted === 0) {
      this.holdStarted = Date.now();
      this.holdId = setInterval(() => {
        this.holdProgress = Math.min(100, (Date.now() - this.holdStarted) / 15);
        if (this.holdProgress >= 100) {
          this.cancelHold();
          this.requestEnd();
        }
      }, 30);
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      const shortPress: boolean = this.holdId !== -1 && Date.now() - this.holdStarted < 1500;
      this.cancelHold();
      this.holdStarted = 0;
      if (event.type === TouchType.Up && shortPress) {
        promptAction.showToast({ message: '按住 1.5 秒结束' });
      }
    }
  }

  private requestEnd(): void {
    if (this.ending) {
      return;
    }
    this.wake();
    this.showAway = false;
    // 不限时满五分钟后按住结束就是正常完成；不足五分钟和定时一样不计入。
    if (this.session.effectiveSeconds < 300) {
      this.showEnd = true;
    } else {
      this.finish();
    }
  }

  private discard(): void {
    if (this.ending) {
      return;
    }
    this.ending = true;
    FocusReminder.cancel(getContext(this));
    SoundPlayer.stopBackgroundAudio(getContext(this));
    SoundPlayer.stopNoise();
    this.stopWatcher();
    router.back();
  }

  private finish(): void {
    if (this.ending) {
      return;
    }
    this.ending = true;
    FocusReminder.cancel(getContext(this));
    SoundPlayer.stopBackgroundAudio(getContext(this));
    SoundPlayer.stopNoise();
    this.session.finalize();
    hilog.info(0x0000, 'Focus',
      'fresh=%{public}d present=%{public}d poor=%{public}d yaw=%{public}s distractions=%{public}d',
      this.quality.freshSeconds, this.quality.presentSeconds, this.quality.poorSeconds,
      this.session.baselineYaw().toFixed(1), this.session.distractionCount);
    this.stopWatcher();
    this.settleSession().catch((e: Object): void => {
      hilog.error(0x0000, 'Focus', '结算失败：%{public}s', String(e));
      promptAction.showToast({ message: '结算失败，请稍后重试' });
    });
  }

  private async settleSession(): Promise<void> {
    const minutes: number = Math.floor(this.session.effectiveSeconds / 60);
    const reachedGoal: boolean = this.todayMinutes + minutes >= this.dailyGoalHours * 60;
    const gain: number = minutesToGain(minutes, reachedGoal, this.streakDays);
    let streak: number = this.streakDays;
    let stones: StoneGain = { focus: 0, goal: 0, streak: 0, total: 0 };
    if (gain > 0) {
      const day: string = todayKey(new Date());
      try {
        const days: DayTotal[] = await StudyStore.range(day, day);
        // 尚未写入本轮记录：今天首次计入时补一天，后续轮次沿用已有天数。
        streak = await StudyStore.streakDays(day, leaveDates());
        if (days.length === 0 || days[0].minutes < 5) {
          streak++;
        }
        AppStorage.setOrCreate<number>(StateKeys.STREAK_DAYS, streak);
      } catch (e) {
        // 读不到记录时沿用已有的连续天数，结算照常进行
        hilog.error(0x0000, 'Focus', '读取连续打卡失败：%{public}s', String(e));
      }
      stones = Stones.earn(minutes, reachedGoal, streak, day);
    }
    const thresholds: number[] = tailThresholds(this.goalTotalHours);
    const tailsBefore: number = tailsAt(this.practiceHours, thresholds);
    const practiceHoursAfter: number = this.practiceHours + gain / 60;
    const firstCardClaimed: boolean = AppStorage.get<boolean>(StateKeys.FIRST_CARD_CLAIMED) ?? false;
    const isFirstSession: boolean = !firstCardClaimed && gain > 0 && this.practiceHours === 0;
    if (isFirstSession) {
      AppStorage.setOrCreate<boolean>(StateKeys.FIRST_CARD_CLAIMED, true);
    }
    const summary: SessionSummary = {
      minutes: minutes,
      gain: gain,
      stonesFocus: stones.focus,
      stonesGoal: stones.goal,
      stonesStreak: stones.streak,
      stonesTotal: stones.total,
      streakDays: streak,
      distractions: this.session.distractionCount,
      switches: this.session.switchCount,
      distractionSeconds: this.session.distractionSeconds,
      reachedGoal: reachedGoal,
      tailsBefore: tailsBefore,
      tailsAfter: tailsAt(practiceHoursAfter, thresholds),
      practiceHoursAfter: practiceHoursAfter,
      goalTotalHours: this.goalTotalHours,
      firstSession: isFirstSession
    };
    this.todayMinutes += minutes;
    this.practiceHours += gain / 60;
    WidgetSync.push(getContext(this));
    CompanionSync.onFocusFinished(getContext(this), minutes).catch((): void => {});
    saveLastSession(summary);
    this.stopWatcher();
    SoundPlayer.playChime(getContext(this));
    router.replaceNamedRoute({ name: Routes.DONE });
  }

  @Builder
  awaySheet() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('rgba(6,4,3,0.48)')
      Column({ space: 16 }) {
        Text(this.awayTurned ? `你看向别处 ${formatAway(this.away)}` : `你离开了 ${formatAway(this.away)}`)
          .fontSize(24).fontColor($r('app.color.ink'))
        Text(this.awayTurned ? '阿凝在等你。转回来就会自动继续。' : '阿凝在等你。回到座位就会自动继续。')
          .fontSize(15).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
        Button(this.awayTurned ? '我转回来了' : '我回来了', { type: ButtonType.Capsule })
          .width('100%').height(48).backgroundColor($r('app.color.ink'))
          .fontColor($r('app.color.paper')).clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => { this.showAway = false; })
        Button(this.awayTurned ? '我一直在看，是误报' : '我一直在，是误报', { type: ButtonType.Capsule })
          .height(48).backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
          .clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => {
            this.session.markFalseAlarm();
            this.showAway = false;
            this.mirror();
            if (this.session.finished) {
              this.finish();
            }
          })
      }
      .width('100%').constraintSize({ maxWidth: this.wide ? DIALOG_MAX_WIDTH : (this.breakpoint === BREAKPOINT_SM ? '100%' : DIALOG_MAX_WIDTH) }).padding({ top: 28, bottom: 32, left: 24, right: 24 })
      .backgroundColor($r('app.color.paper')).borderRadius({ topLeft: 28, topRight: 28 })
    }.width('100%').height('100%')
  }

  @Builder
  bgFocusHintSheet() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('rgba(6,4,3,0.48)')
        .onClick((): void => { this.showBgFocusHint = false; this.wake(); })
      Column({ space: 14 }) {
        Text(this.bgFocusSwitchText)
          .fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink')).textAlign(TextAlign.Center)
        Text('习惯按电源键熄屏或切出查资料时继续计时？开启后锁屏也能安心专注。')
          .fontSize(14).lineHeight(22).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
        Button('开启后台与熄屏继续计时', { type: ButtonType.Capsule })
          .width('100%').height(48).backgroundColor($r('app.color.ink'))
          .fontColor($r('app.color.paper')).clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick((): void => {
            this.allowBackgroundFocus = true;
            this.showBgFocusHint = false;
            this.wake();
            promptAction.showToast({ message: '已开启后台与熄屏继续计时' });
          })
        Button('保持严格防切屏', { type: ButtonType.Capsule })
          .height(44).backgroundColor(Color.Transparent).fontColor($r('app.color.muted'))
          .clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick((): void => {
            this.showBgFocusHint = false;
            this.wake();
          })
      }
      .width('100%').constraintSize({ maxWidth: this.wide ? DIALOG_MAX_WIDTH : (this.breakpoint === BREAKPOINT_SM ? '100%' : DIALOG_MAX_WIDTH) })
      .padding({ top: 24, bottom: 28, left: 24, right: 24 })
      .backgroundColor($r('app.color.paper')).borderRadius({ topLeft: 28, topRight: 28 })
    }.width('100%').height('100%')
  }

  @Builder
  endDialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('rgba(6,4,3,0.64)')
      Column({ space: 18 }) {
        Text(this.session.effectiveSeconds >= 300 ? '结束本次专注？' : '现在就结束吗？')
          .fontSize(24).fontColor($r('app.color.ink'))
        Text(this.session.effectiveSeconds >= 300 ? '这段专注会计入修为' : '不满 5 分钟的专注\n不会计入修为')
          .fontSize(16).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
        Button('再坚持一下', { type: ButtonType.Capsule })
          .width('100%').height(48).backgroundColor($r('app.color.ink'))
          .fontColor($r('app.color.paper')).clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => { this.showEnd = false; this.wake(); })
        Button(this.session.effectiveSeconds >= 300 ? '结束并结算' : '结束本次', { type: ButtonType.Capsule })
          .height(48).backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
          .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick(() => {
            if (this.session.effectiveSeconds >= 300) {
              this.finish();
            } else {
              this.discard();
            }
          })
      }.padding(24).width('86%').constraintSize({ maxWidth: this.wide ? DIALOG_MAX_WIDTH : (this.breakpoint === BREAKPOINT_SM ? '100%' : DIALOG_MAX_WIDTH) }).borderRadius(24).backgroundColor($r('app.color.paper'))
    }.width('100%').height('100%')
  }

  @State pomodoroOrdinal: number = 0;

  private loadPomodoroOrdinal(): void {
    StudyStore.daySummary(todayKey(new Date())).then((summary: DaySummary): void => {
      this.pomodoroOrdinal = summary.sessions + 1;
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'Focus', '读取今日专注轮次失败：%{public}s', String(e));
    });
  }

  @Builder
  wideBody(): void {
    Scroll() {
      Column() {
        Row({ space: 14 }) {
          Text(this.subject).fontSize(22).fontWeight(FontWeight.Bold).letterSpacing(2)
            .fontColor($r('app.color.night_text'))
          Text(this.pomodoroOrdinal > 0 ? `· 第 ${this.pomodoroOrdinal} 个番茄` : '· 本次番茄').fontSize(16).fontColor($r('app.color.night_muted'))
          Blank()
          Button({ type: ButtonType.Capsule }) {
            Text(this.cameraEnabled ? '摄像头：开' : '摄像头：关').fontSize(14).fontColor($r('app.color.night_text'))
          }.height(48).padding({ left: 16, right: 16 }).backgroundColor($r('app.color.night_card'))
            .border({ width: 1, color: $r('app.color.night_line') })
            .accessibilityText(`摄像头在座陪伴，当前${this.cameraEnabled ? '开启' : '关闭'}，点击切换`)
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.toggleCameraCompanion(); })
          Button({ type: ButtonType.Capsule }) {
            Row({ space: 8 }) {
              LineIcon({ d: 'M3 10V14 M7 7V17 M11 4V20 M15 8V16 M19 11V13', iconSize: 18,
                color: $r('app.color.night_text') })
              Text(this.noiseLabel()).fontSize(14).fontColor($r('app.color.night_text'))
            }
          }.height(48).padding({ left: 18, right: 18 }).backgroundColor($r('app.color.night_card'))
            .border({ width: 1, color: $r('app.color.night_line') })
            .accessibilityText(`白噪音：${this.noiseLabel()}，点击切换`)
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.cycleNoise(); })
        }.width('100%')
              if (this.cameraEnabled && this.timerOnly) {
                Row({ space: 8 }) {
                  // 有权限却进了仅计时，说明相机或检测没启动成功，此时去设置也没用。
                  Text(this.cameraGranted ? '阿凝暂时看不清，这次先只计时，不统计走神' : '摄像头没开，这次只计时，不统计走神')
                    .fontSize(13).fontColor($r('app.color.night_muted')).layoutWeight(1)
                  if (!this.cameraGranted) {
                    Button('去开启').height(48).backgroundColor(Color.Transparent)
                      .fontColor($r('app.color.night_text')).clickEffect({ level: ClickEffectLevel.LIGHT })
                      .onClick((): void => { this.openAppSettings(); })
                  }
                }.width('100%').constraintSize({ minHeight: 44 }).padding({ left: 12, right: 4 }).margin({ top: 12 })
                  .backgroundColor($r('app.color.night_card')).borderRadius(16)
              } else if (this.placementHint !== '') {
                Row({ space: 8 }) {
                  Text(this.placementHint)
                    .fontSize(13).fontColor($r('app.color.night_muted')).layoutWeight(1)
                  Button('知道了').height(48).backgroundColor($r('app.color.night_card'))
                    .fontColor($r('app.color.night_text')).clickEffect({ level: ClickEffectLevel.LIGHT })
                    .onClick((): void => { this.placementHint = ''; })
                }.width('100%').padding({ left: 12, right: 4 }).margin({ top: 12 })
                  .backgroundColor($r('app.color.night_card')).borderRadius(16)
              }

        Row({ space: 48 }) {
          Stack() {
            AningFox({ foxSize: Math.min(420, (this.viewportWidth - 128) * 0.42), night: true,
              tails: tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours)),
              breathing: this.phase === 'focus', eyesOpen: this.phase === 'warn' || this.phase === 'alert' })
          }.width('46%').aspectRatio(1).constraintSize({ maxWidth: 460, maxHeight: 460 })
            .backgroundColor($r('app.color.night_card')).borderRadius(230)
            .border({ width: 1, color: $r('app.color.night_line') })
          Column({ space: 28 }) {
            if (this.countdown > 0) {
              Text(this.preparing ? '' : `${this.countdown}`).fontSize(88).fontWeight(300)
                .fontColor($r('app.color.night_text')).fontFeature('"tnum" on')
              Text('坐好，马上开始').fontSize(16).fontColor($r('app.color.night_muted'))
            } else {
              Text(this.timerOnly ? (this.cameraEnabled ? '仅计时模式' : '阿凝陪你静坐中') : (this.phase === 'focus' ?
                `阿凝在陪你 · 走神 ${this.session.distractionCount} 次` : '计时已暂停 · 阿凝在等你'))
                .fontSize(16).fontColor($r('app.color.night_muted'))
              Text(formatClock(this.remaining)).fontSize(176).minFontSize(80).maxFontSize(176)
                .maxLines(1).fontWeight(300).fontFeature('"tnum" on').letterSpacing(4)
                .fontColor(this.phase === 'focus' ? $r('app.color.night_text') : $r('app.color.night_muted'))
              Column({ space: 12 }) {
                if (this.pomodoroMinutes > 0) {
                  Progress({ value: Math.max(0, this.pomodoroMinutes * 60 - this.remaining),
                    total: this.pomodoroMinutes * 60, type: ProgressType.Linear })
                    .width('100%').color($r('app.color.night_gold')).backgroundColor($r('app.color.night_line'))
                    .style({ strokeWidth: 4 })
                }
                Row() {
                  Text(`已专注 ${Math.floor(this.session.effectiveSeconds / 60)} 分钟`)
                    .fontSize(14).fontColor($r('app.color.night_muted'))
                  Blank()
                  Text(this.pomodoroMinutes > 0 ? `共 ${this.pomodoroMinutes} 分钟` : '不限时')
                    .fontSize(14).fontColor($r('app.color.night_muted'))
                }.width('100%')
              }.width('100%')
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).alignItems(VerticalAlign.Center)

              Column({ space: 12 }) {
                Stack() {
                  Progress({ value: this.holdProgress, total: 100, type: ProgressType.Ring })
                    .width(68).height(68).color($r('app.color.night_text'))
                    .backgroundColor($r('app.color.night_line')).style({ strokeWidth: 3 })
                    .hitTestBehavior(HitTestMode.None)
                  Button({ type: ButtonType.Circle }) {
                    LineIcon({ d: 'M5 5H19V19H5Z', iconSize: 22, color: $r('app.color.night_text'), filled: true })
                  }.width(60).height(60).backgroundColor($r('app.color.night_card'))
                    .accessibilityText('按住一点五秒结束专注').clickEffect({ level: ClickEffectLevel.LIGHT })
                    .onTouch((event: TouchEvent): void => { this.hold(event); })
                }.width(68).height(68)
                Text('按住结束').fontSize(13).fontColor($r('app.color.night_muted'))
              }.margin({ bottom: 24 })
      }.width('100%').height(Math.max(this.viewportHeight, 760))
        .padding({ top: 44, left: 64, right: 64, bottom: 24 })
    }.width('100%').height('100%').scrollBar(BarState.Off)
      .onAppear((): void => { this.loadPomodoroOrdinal(); })
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  @Builder
  tallBody(): void {
    Scroll() {
      Column() {
        Row({ space: 14 }) {
          Text(this.subject).fontSize(22).fontWeight(FontWeight.Bold).letterSpacing(2)
            .fontColor($r('app.color.night_text'))
          Text(this.pomodoroOrdinal > 0 ? `· 第 ${this.pomodoroOrdinal} 个番茄` : '· 本次番茄').fontSize(16).fontColor($r('app.color.night_muted'))
          Blank()
          Button({ type: ButtonType.Capsule }) {
            Text(this.cameraEnabled ? '摄像头：开' : '摄像头：关').fontSize(14).fontColor($r('app.color.night_text'))
          }.height(48).padding({ left: 16, right: 16 }).backgroundColor($r('app.color.night_card'))
            .border({ width: 1, color: $r('app.color.night_line') })
            .accessibilityText(`摄像头在座陪伴，当前${this.cameraEnabled ? '开启' : '关闭'}，点击切换`)
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.toggleCameraCompanion(); })
          Button({ type: ButtonType.Capsule }) {
            Row({ space: 8 }) {
              LineIcon({ d: 'M3 10V14 M7 7V17 M11 4V20 M15 8V16 M19 11V13', iconSize: 18,
                color: $r('app.color.night_text') })
              Text(this.noiseLabel()).fontSize(14).fontColor($r('app.color.night_text'))
            }
          }.height(48).padding({ left: 18, right: 18 }).backgroundColor($r('app.color.night_card'))
            .border({ width: 1, color: $r('app.color.night_line') })
            .accessibilityText(`白噪音：${this.noiseLabel()}，点击切换`)
            .clickEffect({ level: ClickEffectLevel.LIGHT }).onClick((): void => { this.cycleNoise(); })
        }.width('100%')
              if (this.cameraEnabled && this.timerOnly) {
                Row({ space: 8 }) {
                  // 有权限却进了仅计时，说明相机或检测没启动成功，此时去设置也没用。
                  Text(this.cameraGranted ? '阿凝暂时看不清，这次先只计时，不统计走神' : '摄像头没开，这次只计时，不统计走神')
                    .fontSize(13).fontColor($r('app.color.night_muted')).layoutWeight(1)
                  if (!this.cameraGranted) {
                    Button('去开启').height(48).backgroundColor($r('app.color.paper'))
                      .fontColor($r('app.color.night_text')).clickEffect({ level: ClickEffectLevel.LIGHT })
                      .onClick((): void => { this.openAppSettings(); })
                  }
                }.width('100%').constraintSize({ minHeight: 44 }).padding({ left: 12, right: 4 }).margin({ top: 12 })
                  .backgroundColor($r('app.color.night_card')).borderRadius(16)
              } else if (this.placementHint !== '') {
                Row({ space: 8 }) {
                  Text(this.placementHint)
                    .fontSize(13).fontColor($r('app.color.night_muted')).layoutWeight(1)
                  Button('知道了').height(48).backgroundColor($r('app.color.night_card'))
                    .fontColor($r('app.color.night_text')).clickEffect({ level: ClickEffectLevel.LIGHT })
                    .onClick((): void => { this.placementHint = ''; })
                }.width('100%').padding({ left: 12, right: 4 }).margin({ top: 12 })
                  .backgroundColor($r('app.color.night_card')).borderRadius(16)
              }

        Column({ space: 40 }) {
          Stack() {
            AningFox({ foxSize: 456, night: true,
              tails: tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours)),
              breathing: this.phase === 'focus', eyesOpen: this.phase === 'warn' || this.phase === 'alert' })
          }.width(500).height(500)
            .backgroundColor($r('app.color.night_card')).borderRadius(250)
            .border({ width: 1, color: $r('app.color.night_line') })
          Column({ space: 28 }) {
            if (this.countdown > 0) {
              Text(this.preparing ? '' : `${this.countdown}`).fontSize(88).fontWeight(300)
                .fontColor($r('app.color.night_text')).fontFeature('"tnum" on')
              Text('坐好，马上开始').fontSize(16).fontColor($r('app.color.night_muted'))
            } else {
              Text(this.timerOnly ? (this.cameraEnabled ? '仅计时模式' : '阿凝陪你静坐中') : (this.phase === 'focus' ?
                `阿凝在陪你 · 走神 ${this.session.distractionCount} 次` : '计时已暂停 · 阿凝在等你'))
                .fontSize(16).fontColor($r('app.color.night_muted'))
              Text(formatClock(this.remaining)).fontSize(176).minFontSize(80).maxFontSize(176)
                .maxLines(1).fontWeight(300).fontFeature('"tnum" on').letterSpacing(4)
                .fontColor(this.phase === 'focus' ? $r('app.color.night_text') : $r('app.color.night_muted'))
              Column({ space: 12 }) {
                if (this.pomodoroMinutes > 0) {
                  Progress({ value: Math.max(0, this.pomodoroMinutes * 60 - this.remaining),
                    total: this.pomodoroMinutes * 60, type: ProgressType.Linear })
                    .width('100%').color($r('app.color.night_gold')).backgroundColor($r('app.color.night_line'))
                    .style({ strokeWidth: 4 })
                }
                Row() {
                  Text(`已专注 ${Math.floor(this.session.effectiveSeconds / 60)} 分钟`)
                    .fontSize(14).fontColor($r('app.color.night_muted'))
                  Blank()
                  Text(this.pomodoroMinutes > 0 ? `共 ${this.pomodoroMinutes} 分钟` : '不限时')
                    .fontSize(14).fontColor($r('app.color.night_muted'))
                }.width('100%')
              }.width('100%')
            }
          }.width('100%').constraintSize({ maxWidth: 560 }).alignItems(HorizontalAlign.Center)
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)

              Column({ space: 12 }) {
                Stack() {
                  Progress({ value: this.holdProgress, total: 100, type: ProgressType.Ring })
                    .width(68).height(68).color($r('app.color.night_text'))
                    .backgroundColor($r('app.color.night_line')).style({ strokeWidth: 3 })
                    .hitTestBehavior(HitTestMode.None)
                  Button({ type: ButtonType.Circle }) {
                    LineIcon({ d: 'M5 5H19V19H5Z', iconSize: 22, color: $r('app.color.night_text'), filled: true })
                  }.width(60).height(60).backgroundColor($r('app.color.night_card'))
                    .accessibilityText('按住一点五秒结束专注').clickEffect({ level: ClickEffectLevel.LIGHT })
                    .onTouch((event: TouchEvent): void => { this.hold(event); })
                }.width(68).height(68)
                Text('按住结束').fontSize(13).fontColor($r('app.color.night_muted'))
              }.margin({ bottom: 24 })
      }.width('100%').height(Math.max(this.viewportHeight, 1200))
        .padding({ top: 64, left: 56, right: 56, bottom: 56 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      .onAppear((): void => { this.loadPomodoroOrdinal(); })
      .onAreaChange((_oldArea: Area, area: Area): void => { this.viewportHeight = Number(area.height); this.viewportWidth = Number(area.width); })
  }

  build() {
    Stack() {
      Stack() {
        if (this.wide) {
          this.wideBody()
        } else if (this.tall) {
          this.tallBody()
        } else {
        Scroll() {
          Row() {
            Column() {
              Row({ space: 8 }) {
                Text(this.pomodoroOrdinal > 0 ? `${this.subject} · 第 ${this.pomodoroOrdinal} 个番茄` : this.subject)
                  .fontSize(16).fontColor($r('app.color.night_text'))
                Blank()
                Button(this.cameraEnabled ? '陪学开' : '纯计时', { type: ButtonType.Capsule })
                  .height(44).padding({ left: 12, right: 12 }).fontSize(12)
                  .backgroundColor($r('app.color.night_card')).fontColor($r('app.color.night_muted'))
                  .accessibilityText(`摄像头陪伴，当前${this.cameraEnabled ? '开启' : '关闭'}，点击切换`)
                  .clickEffect({ level: ClickEffectLevel.LIGHT })
                  .onClick((): void => { this.toggleCameraCompanion(); })
                Button('≈', { type: ButtonType.Circle })
                  .width(48).height(48).fontSize(24).backgroundColor($r('app.color.night_card'))
                  .fontColor($r('app.color.night_text')).accessibilityText(`白噪音：${this.noiseLabel()}，点击切换`)
                  .clickEffect({ level: ClickEffectLevel.LIGHT })
                  .onClick(() => this.cycleNoise())
                Text(this.noiseLabel()).fontSize(12).fontColor($r('app.color.night_muted'))
              }.width('100%')
              if (this.cameraEnabled && this.timerOnly) {
                Row({ space: 8 }) {
                  // 有权限却进了仅计时，说明相机或检测没启动成功，此时去设置也没用。
                  Text(this.cameraGranted ? '阿凝暂时看不清，这次先只计时，不统计走神' : '摄像头没开，这次只计时，不统计走神')
                    .fontSize(13).fontColor($r('app.color.night_muted')).layoutWeight(1)
                  if (!this.cameraGranted) {
                    Button('去开启').height(48).backgroundColor(Color.Transparent)
                      .fontColor($r('app.color.night_text')).clickEffect({ level: ClickEffectLevel.LIGHT })
                      .onClick((): void => { this.openAppSettings(); })
                  }
                }.width('100%').constraintSize({ minHeight: 44 }).padding({ left: 12, right: 4 }).margin({ top: 12 })
                  .backgroundColor($r('app.color.night_card')).borderRadius(16)
              } else if (this.placementHint !== '') {
                Row({ space: 8 }) {
                  Text(this.placementHint)
                    .fontSize(13).fontColor($r('app.color.night_muted')).layoutWeight(1)
                  Button('知道了').height(48).backgroundColor($r('app.color.night_card'))
                    .fontColor($r('app.color.night_text')).clickEffect({ level: ClickEffectLevel.LIGHT })
                    .onClick((): void => { this.placementHint = ''; })
                }.width('100%').padding({ left: 12, right: 4 }).margin({ top: 12 })
                  .backgroundColor($r('app.color.night_card')).borderRadius(16)
              }
              Blank()
              if (this.countdown > 0) {
                Column({ space: 16 }) {
                  Text(this.preparing ? '' : `${this.countdown}`).fontSize(88).fontWeight(300)
                    .fontColor($r('app.color.night_text')).fontFeature('"tnum" on')
                  Text('坐好，马上开始').fontSize(16).fontColor($r('app.color.night_muted'))
                }.height(isTablet() && this.viewportHeight > 0 && this.viewportHeight <= 700 ? 240 : 360).justifyContent(FlexAlign.Center)
              } else {
                AningFox({ foxSize: isTablet() && this.viewportHeight > 0 && this.viewportHeight <= 700 ? 200 : 280, night: true,
                  tails: tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours)),
                  breathing: this.phase === 'focus', eyesOpen: this.phase === 'warn' || this.phase === 'alert' })
                Text(formatClock(this.remaining)).fontSize(52).fontWeight(300)
                  .fontFeature('"tnum" on')
                  .fontColor(this.phase === 'focus' ? $r('app.color.night_text') : $r('app.color.night_muted'))
                Text(this.timerOnly ? (this.cameraEnabled ? '仅计时模式' : '阿凝陪你静坐中') : (this.phase === 'focus' ? '阿凝陪你静坐中' : '计时已暂停 · 阿凝在等你'))
                  .fontSize(14).fontColor($r('app.color.night_muted')).margin({ top: 12 })
              }
              Blank()
              Column({ space: 12 }) {
                Stack() {
                  Progress({ value: this.holdProgress, total: 100, type: ProgressType.Ring })
                    .width(68).height(68).color($r('app.color.night_text'))
                    .backgroundColor($r('app.color.night_line')).style({ strokeWidth: 3 })
                    .hitTestBehavior(HitTestMode.None)
                  Button({ type: ButtonType.Circle }) {
                    Rect().width(14).height(14).radius(3).fill($r('app.color.night_text'))
                  }.width(60).height(60).backgroundColor($r('app.color.night_card'))
                    .accessibilityText('按住一点五秒结束专注').clickEffect({ level: ClickEffectLevel.LIGHT })
                    .onTouch((event: TouchEvent) => this.hold(event))
                }.width(68).height(68)
                Text('按住结束').fontSize(13).fontColor($r('app.color.night_muted'))
              }.margin({ bottom: 24 })
            }.width('100%').constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).height(isTablet() ? Math.max(this.viewportHeight, this.viewportHeight <= 700 ? 720 : 800) : this.viewportHeight).padding({ top: 48, left: 24, right: 24, bottom: 16 })
          }.width('100%').justifyContent(FlexAlign.Center)
        }.width('100%').height('100%').scrollBar(BarState.Off)
          .onAreaChange((_oldArea: Area, area: Area): void => {
          this.viewportHeight = Number(area.height);
        })
        }
        if (this.dimmed) {
          Column() {
            Blank()
            Text('已调暗省电 · 轻触屏幕唤醒').fontSize(13).fontColor($r('app.color.night_muted'))
              .margin({ bottom: 160 })
          }.width('100%').height('100%').backgroundColor('rgba(6,4,3,0.72)')
            .onTouch(() => this.wake())
        }
        if (this.showAway) {
          this.awaySheet()
        }
        if (this.showBgFocusHint && !this.showAway && !this.showEnd) {
          this.bgFocusHintSheet()
        }
        if (this.showEnd) {
          this.endDialog()
        }
      }.width('100%').height('100%')
        .onTouch(() => this.wake())
    }.width('100%').height('100%').backgroundColor($r('app.color.night'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
