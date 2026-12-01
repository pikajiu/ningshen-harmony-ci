/**
 * 修行规则（对应《凝神 设计纲要》第三节）
 *
 * - 第一条尾巴开局就有；后八条按 2、3、3、4、4、5、5、6 的比例分配总修为，前快后慢。
 * - 有效专注 1 分钟 = 1 点修为；完成每日目标当天 +10%；连续打卡 7 天起 +5%，14 天起 +10%。
 * - 连续 3 天没学：尾巴变暗；连续 7 天没学：退一条尾巴（一尾不再退）。
 * - 每学满 10 小时换 1 天假，最多存 7 天。
 */

const TAIL_WEIGHTS: number[] = [2, 3, 3, 4, 4, 5, 5, 6];

export const MAX_TAILS: number = 9;
export const DEFAULT_LONG_TERM_HOURS: number = 500;
export const MIN_COUNTED_MINUTES: number = 5;
export const HOURS_PER_LEAVE_DAY: number = 10;
export const MAX_LEAVE_DAYS: number = 7;
export const DIM_AFTER_IDLE_DAYS: number = 3;
export const LOSE_TAIL_AFTER_IDLE_DAYS: number = 7;

const TAIL_NAMES: string[] = ['', '一尾', '二尾', '三尾', '四尾', '五尾', '六尾', '七尾', '八尾', '九尾'];

export function tailName(tails: number): string {
  return TAIL_NAMES[clampTails(tails)];
}

export function clampTails(tails: number): number {
  return Math.max(1, Math.min(MAX_TAILS, Math.floor(tails)));
}

/** 有考试时的总修为（小时）= 剩余天数 × 每天时长 */
export function totalHoursForExam(today: Date, examDate: Date, dailyHours: number): number {
  const msPerDay: number = 24 * 60 * 60 * 1000;
  const start: number = new Date(today.getFullYear(), today.getMonth(), today.getDate()).getTime();
  const end: number = new Date(examDate.getFullYear(), examDate.getMonth(), examDate.getDate()).getTime();
  const days: number = Math.max(1, Math.round((end - start) / msPerDay));
  return days * dailyHours;
}

/** 返回 9 个值：第 n 条尾巴需要的累计小时数（下标 0 = 一尾 = 0 小时） */
export function tailThresholds(totalHours: number): number[] {
  const weightSum: number = TAIL_WEIGHTS.reduce((a: number, b: number) => a + b, 0);
  const unit: number = totalHours / weightSum;
  const result: number[] = [0];
  let acc: number = 0;
  for (let i = 0; i < TAIL_WEIGHTS.length; i++) {
    acc += TAIL_WEIGHTS[i] * unit;
    result.push(Math.round(acc * 10) / 10);
  }
  return result;
}

/** 按累计修为（小时）算出现在有几条尾巴 */
export function tailsAt(hours: number, thresholds: number[]): number {
  let tails: number = 1;
  for (let i = 1; i < thresholds.length; i++) {
    if (hours >= thresholds[i]) {
      tails = i + 1;
    }
  }
  return clampTails(tails);
}

/** 离下一条尾巴还差多少小时；已经九尾时返回 0 */
export function hoursToNextTail(hours: number, thresholds: number[]): number {
  const tails: number = tailsAt(hours, thresholds);
  if (tails >= MAX_TAILS) {
    return 0;
  }
  return Math.max(0, thresholds[tails] - hours);
}

/** 当前这一段（从上一尾到下一尾）的完成比例，0~1 */
export function segmentProgress(hours: number, thresholds: number[]): number {
  const tails: number = tailsAt(hours, thresholds);
  if (tails >= MAX_TAILS) {
    return 1;
  }
  const from: number = thresholds[tails - 1];
  const to: number = thresholds[tails];
  return Math.max(0, Math.min(1, (hours - from) / (to - from)));
}

/** 一次专注换算成的修为（分钟），已含加成 */
export function minutesToGain(focusMinutes: number, reachedDailyGoal: boolean, streakDays: number): number {
  if (focusMinutes < MIN_COUNTED_MINUTES) {
    return 0;
  }
  let bonus: number = 0;
  if (reachedDailyGoal) {
    bonus += 0.1;
  }
  if (streakDays >= 14) {
    bonus += 0.1;
  } else if (streakDays >= 7) {
    bonus += 0.05;
  }
  return Math.round(focusMinutes * (1 + bonus));
}

/** 学习累计时长换来的假期天数 */
export function leaveDaysEarned(totalHours: number, usedDays: number): number {
  const earned: number = Math.floor(totalHours / HOURS_PER_LEAVE_DAY);
  return Math.max(0, Math.min(MAX_LEAVE_DAYS, earned - usedDays));
}

/** 把小时数写成“2 小时 15 分”这样的中文 */
export function formatHours(hours: number): string {
  const totalMinutes: number = Math.round(hours * 60);
  const h: number = Math.floor(totalMinutes / 60);
  const m: number = totalMinutes % 60;
  if (h === 0) {
    return `${m} 分钟`;
  }
  if (m === 0) {
    return `${h} 小时`;
  }
  return `${h} 小时 ${m} 分`;
}
