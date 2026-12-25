/**
 * 一次专注的计时与走神判定（不依赖摄像头，方便单独测试）
 *
 * 对应《项目计划书》交互设计规范 + 《凝神 设计纲要》：
 *   离开 0~10 秒   宽限：什么都不做，照常计时
 *   离开 10~30 秒  “你还在吗”：阿凝睁眼，计时暂停，轻振一次，不算走神
 *   离开超过 30 秒 走神提醒：弹出提醒卡，记 1 次走神；两次提醒至少隔 2 分钟
 *   相对滚动基准偏离超过 40°、持续 20 秒：同样进入“你还在吗”；持续 40 秒记 1 次走神
 *   切出 App：计时暂停，回来时记 1 次“切屏”
 */

import { YawBaseline } from './detection/PresenceQuality';

export type FocusPhase = 'focus' | 'warn' | 'alert';
export type DistractionType = 'away' | 'turned' | 'switch';

export interface Distraction {
  type: DistractionType;
  seconds: number;
}

export interface FocusConfig {
  plannedSeconds: number;
  graceSeconds: number;
  warnSeconds: number;
  /** 相对滚动基准的偏离角度（度） */
  turnYaw: number;
  turnWarnSeconds: number;
  turnAlertSeconds: number;
  alertIntervalSeconds: number;
}

export const DEFAULT_FOCUS_CONFIG: FocusConfig = {
  plannedSeconds: 25 * 60,
  graceSeconds: 10,
  warnSeconds: 30,
  turnYaw: 40,
  turnWarnSeconds: 20,
  turnAlertSeconds: 40,
  alertIntervalSeconds: 120
};

/** 每一秒 tick 的结果，告诉界面要做什么 */
export interface TickResult {
  phaseChanged: boolean;
  /** 刚刚进入“你还在吗”：界面要让阿凝睁眼、轻振一次 */
  startedWarn: boolean;
  /** 刚刚弹出走神提醒 */
  startedAlert: boolean;
  /** 刚刚回到座位：离开了多少秒（0 表示没有发生） */
  returnedAfter: number;
  /** 计划时长已学满 */
  finished: boolean;
}

export class FocusSession {
  config: FocusConfig;
  phase: FocusPhase = 'focus';
  /** 有效专注秒数（离开、转头、切屏的时间不算） */
  effectiveSeconds: number = 0;
  awaySeconds: number = 0;
  turnedSeconds: number = 0;
  distractions: Distraction[] = [];
  /** 摄像头不可用时只计时，不判定走神 */
  timerOnly: boolean = false;

  private elapsedSeconds: number = 0;
  private lastAlertAt: number = -100000;
  private countedThisAbsence: boolean = false;
  private baseline: YawBaseline = new YawBaseline();

  constructor(config: FocusConfig) {
    this.config = config;
  }

  /** 不限时只累计有效专注时间，不触发自动结束。 */
  get unlimited(): boolean {
    return this.config.plannedSeconds === 0;
  }

  get finished(): boolean {
    return !this.unlimited && this.remainingSeconds <= 0;
  }

  get clockSeconds(): number {
    return this.unlimited ? this.effectiveSeconds : this.remainingSeconds;
  }

  get remainingSeconds(): number {
    return Math.max(0, this.config.plannedSeconds - this.effectiveSeconds);
  }

  get distractionCount(): number {
    return this.distractions.filter((item: Distraction): boolean => item.type !== 'switch').length;
  }

  get switchCount(): number {
    return this.distractions.filter((item: Distraction): boolean => item.type === 'switch').length;
  }

  get distractionSeconds(): number {
    let sum: number = 0;
    for (let i = 0; i < this.distractions.length; i++) {
      if (this.distractions[i].type !== 'switch') {
        sum += this.distractions[i].seconds;
      }
    }
    return sum;
  }

  /**
   * 每秒调用一次。
   * @param present 最近一次检测是否看到人脸
   * @param yaw 人脸左右转动角度（度），看不到人脸时传 0
   * @param trusted 检测质量是否可信；不可信时照常计时，不更新基准
   */
  tick(present: boolean, yaw: number, trusted: boolean = true): TickResult {
    const result: TickResult = {
      phaseChanged: false, startedWarn: false, startedAlert: false, returnedAfter: 0, finished: false
    };
    this.elapsedSeconds++;
    const before: FocusPhase = this.phase;

    if (this.timerOnly) {
      // 仅计时模式清除未结算的检测状态。
      this.awaySeconds = 0;
      this.turnedSeconds = 0;
      this.countedThisAbsence = false;
      this.phase = 'focus';
      result.phaseChanged = before !== this.phase;
      this.effectiveSeconds++;
      result.finished = this.finished;
      return result;
    }

    // 只要检测到人脸在座，转头不强制停下计时；仅真正离座触发提醒。
    if (present && trusted) { this.baseline.push(yaw); }

    if (!trusted) {
      // 检测不可信时静默结算，不弹“欢迎回来”，也不让计时卡在暂停状态。
      const quiet: TickResult = {
        phaseChanged: false, startedWarn: false, startedAlert: false, returnedAfter: 0, finished: false
      };
      this.settleAway(quiet);
      this.settleTurn(quiet);
    } else if (!present) {
      this.settleTurn(result);
      this.awaySeconds++;
    } else {
      this.settleAway(result);
      this.settleTurn(result);
    }

    // 判断现在属于哪个阶段
    let next: FocusPhase = 'focus';
    if (this.awaySeconds > this.config.warnSeconds) {
      next = 'alert';
    } else if (this.awaySeconds > this.config.graceSeconds) {
      next = 'warn';
    } else if (this.turnedSeconds > this.config.turnAlertSeconds) {
      next = 'alert';
    } else if (this.turnedSeconds > this.config.turnWarnSeconds) {
      next = 'warn';
    }

    // 超过时限：记 1 次走神。同一次离开只记一次；
    // 两次提醒卡至少隔 2 分钟，间隔内只记次数、不再弹卡（画面保持“阿凝睁眼”）
    if (next === 'alert' && before !== 'alert') {
      if (!this.countedThisAbsence) {
        this.countedThisAbsence = true;
        const canAlert: boolean = this.elapsedSeconds - this.lastAlertAt >= this.config.alertIntervalSeconds;
        if (canAlert) {
          this.lastAlertAt = this.elapsedSeconds;
          result.startedAlert = true;
        } else {
          next = 'warn';
        }
      } else {
        next = 'warn';
      }
    }

    // 只有专注阶段（含 10 秒宽限）才计入有效时长
    if (next === 'focus') {
      this.effectiveSeconds++;
    }

    if (next === 'warn' && before === 'focus') {
      result.startedWarn = true;
    }
    this.phase = next;
    result.phaseChanged = before !== next;
    result.finished = this.finished;
    return result;
  }

  baselineYaw(): number {
    return this.baseline.value;
  }

  /** 回到座位时结算这一次离开 */
  private settleAway(result: TickResult): void {
    const away: number = this.awaySeconds;
    if (away === 0) {
      return;
    }
    if (!this.timerOnly && this.countedThisAbsence) {
      this.distractions.push({ type: 'away', seconds: away });
    }
    if (away > this.config.graceSeconds) {
      result.returnedAfter = away;
    }
    this.awaySeconds = 0;
    this.countedThisAbsence = false;
  }

  /** 转回头时结算这一次转头 */
  private settleTurn(result: TickResult): void {
    const turned: number = this.turnedSeconds;
    if (turned === 0) {
      return;
    }
    if (!this.timerOnly && this.countedThisAbsence) {
      this.distractions.push({ type: 'turned', seconds: turned });
    }
    if (turned > this.config.turnWarnSeconds) {
      result.returnedAfter = turned;
    }
    this.turnedSeconds = 0;
    this.countedThisAbsence = false;
  }

  /** 结束本次专注时调用：把还没结算的离开记上 */
  finalize(): void {
    const dummy: TickResult = {
      phaseChanged: false, startedWarn: false, startedAlert: false, returnedAfter: 0, finished: false
    };
    this.settleAway(dummy);
    this.settleTurn(dummy);
    this.phase = 'focus';
  }

  /** 用户点了“是误报”：把这段时间补回来，不计走神 */
  markFalseAlarm(): void {
    const seconds: number = Math.max(this.awaySeconds, this.turnedSeconds);
    this.effectiveSeconds += seconds;
    this.awaySeconds = 0;
    this.turnedSeconds = 0;
    this.countedThisAbsence = false;
    this.phase = 'focus';
  }

  /** 切出 App 后回来（严格模式） */
  recordSwitch(seconds: number): void {
    if (seconds > 0) {
      this.distractions.push({ type: 'switch', seconds: seconds });
    }
  }

  /**
   * 后台/熄屏继续计时模式：返回前台时按经过秒数补算有效时长，不计切屏。
   * 返回本次专注是否已达到计划时长。
   */
  advanceBackground(seconds: number): boolean {
    const delta: number = Math.max(0, Math.floor(seconds));
    this.awaySeconds = 0;
    this.turnedSeconds = 0;
    this.countedThisAbsence = false;
    this.phase = 'focus';
    if (delta > 0) {
      this.elapsedSeconds += delta;
      if (this.unlimited) {
        this.effectiveSeconds += delta;
      } else {
        this.effectiveSeconds = Math.min(this.config.plannedSeconds, this.effectiveSeconds + delta);
      }
    }
    return this.finished;
  }
}

export function formatClock(totalSeconds: number): string {
  const m: number = Math.floor(totalSeconds / 60);
  const s: number = totalSeconds % 60;
  return `${m < 10 ? '0' + m : m}:${s < 10 ? '0' + s : s}`;
}

export function formatAway(seconds: number): string {
  if (seconds < 60) {
    return `${seconds} 秒`;
  }
  const m: number = Math.floor(seconds / 60);
  const s: number = seconds % 60;
  return s === 0 ? `${m} 分钟` : `${m} 分 ${s} 秒`;
}
