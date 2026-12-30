/**
 * 修行规则（1.4.0 调整版）
 *
 * - 第一条尾巴开局就有；第二尾提前至最多 1.5 小时（前 1–2 天即可长出），后七条按前快后慢分配剩余修为。
 * - 有效专注 1 分钟 = 1 点修为；完成每日目标当天 +10%；连续打卡 7 天起 +5%，14 天起 +10%。
 * - 连续 3 天没学：尾巴变暗（学一轮立刻重新点亮）；不再退尾。
 * - 每学满 10 小时换 1 天假，最多存 7 天。
 */

const REMAINING_TAIL_WEIGHTS: number[] = [3, 3, 4, 4, 5, 5, 6];

export const MAX_TAILS: number = 9;
export const DEFAULT_LONG_TERM_HOURS: number = 500;
export const EARLY_SECOND_TAIL_HOURS: number = 1.5;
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

/** 返回 9 个值：第 n 条尾巴需要的累计小时数（下标 0 = 一尾 = 0 小时，下标 1 = 二尾最多 1.5 小时） */
export function tailThresholds(totalHours: number): number[] {
  const safeTotal: number = Math.max(1, totalHours);
  const second: number = Math.round(Math.min(EARLY_SECOND_TAIL_HOURS, safeTotal * 2 / 32) * 10) / 10;
  const remaining: number = Math.max(0, safeTotal - second);
  const weightSum: number = REMAINING_TAIL_WEIGHTS.reduce((a: number, b: number) => a + b, 0);
  const unit: number = remaining / weightSum;
  const result: number[] = [0, second];
  let acc: number = second;
  for (let i = 0; i < REMAINING_TAIL_WEIGHTS.length; i++) {
    acc += REMAINING_TAIL_WEIGHTS[i] * unit;
    const isLast: boolean = i === REMAINING_TAIL_WEIGHTS.length - 1;
    result.push(isLast ? Math.round(safeTotal * 10) / 10 : Math.round(acc * 10) / 10);
  }
  return result;
}

/** 按累计修为（小时）算出现在有几条尾巴 */
export function tailsAt(hours: number, thresholds: number[]): number {
  const safeHours: number = Number.isFinite(hours) ? Math.max(0, hours) : 0;
  let tails: number = 1;
  for (let i = 1; i < thresholds.length; i++) {
    if (safeHours + 1e-9 >= thresholds[i]) {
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

const FOX_TOUCH_LINES: string[] = [
  '案头茶已温好，随时可以开始',
  '不用着急，先安静坐下二十五分钟',
  '你翻书的时候，我会乖乖守在旁边',
  '今日也一起攒一点修为吧',
  '累了就歇一会儿，回来我还在蒲团上',
  '静心片刻，杂念自己就会散开'
];

/** 点击首页白狐时的伴读轻语 */
export function foxTouchLine(index: number, foxName: string): string {
  const safeIndex: number = Math.abs(Math.floor(index)) % FOX_TOUCH_LINES.length;
  const name: string = foxName.trim().length > 0 ? foxName.trim() : '阿凝';
  return `${name}：「${FOX_TOUCH_LINES[safeIndex]}」`;
}

/** 专注结算页的专属伴读反馈 */
export function sessionCompanionNote(
  minutes: number,
  reachedGoal: boolean,
  firstSession: boolean,
  foxName: string
): string {
  const name: string = foxName.trim().length > 0 ? foxName.trim() : '阿凝';
  if (firstSession) {
    return `${name}记下了你们一起静坐的第一轮，收好这张初见纪念卡吧。`;
  }
  if (reachedGoal) {
    return `今天的修行功课已经圆满了，${name}替你收好印记，好好歇一歇。`;
  }
  if (minutes >= 45) {
    return `一口气静坐了 ${minutes} 分钟，心定下来的时候，时间走得真稳。`;
  }
  return `又稳稳陪你走过 ${minutes} 分钟，喝口水，准备好了我们再继续。`;
}

export class CoatRequirement {
  key: string;
  name: string;
  cost: number;
  unlockTails: number;

  constructor(key: string, name: string, cost: number, unlockTails: number) {
    this.key = key;
    this.name = name;
    this.cost = cost;
    this.unlockTails = unlockTails;
  }
}

export interface NextTailProgress {
  currentTails: number;
  isMaxTail: boolean;
  nextTailName: string;
  remainingMinutes: number;
  summaryText: string;
}

export interface NextCoatProgress {
  isMaxCoat: boolean;
  coatKey: string;
  coatName: string;
  isStoneCoat: boolean;
  stonesNeeded: number;
  minutesNeeded: number;
  summaryText: string;
}

/** 距离下一条灵尾还差多少分钟（含九尾满档边界处理） */
export function nextTailProgress(practiceHours: number, goalTotalHours: number): NextTailProgress {
  const safeHours: number = Number.isFinite(practiceHours) ? Math.max(0, practiceHours) : 0;
  const thresholds: number[] = tailThresholds(goalTotalHours);
  const currentTails: number = tailsAt(safeHours, thresholds);
  if (currentTails >= MAX_TAILS) {
    return {
      currentTails: MAX_TAILS,
      isMaxTail: true,
      nextTailName: '',
      remainingMinutes: 0,
      summaryText: '已修满九尾'
    };
  }
  const nextTail: number = currentTails + 1;
  const nextName: string = tailName(nextTail);
  const targetHours: number = thresholds[currentTails];
  const remainingHours: number = Math.max(0, targetHours - safeHours);
  const remainingMinutes: number = remainingHours * 60 > 1e-6 ? Math.max(1, Math.ceil(remainingHours * 60 - 1e-6)) : 0;
  return {
    currentTails: currentTails,
    isMaxTail: false,
    nextTailName: nextName,
    remainingMinutes: remainingMinutes,
    summaryText: `距${nextName}还差 ${formatHours(remainingMinutes / 60)}`
  };
}

/** 距离下一款未解锁毛色还差多少灵石或分钟（与双端统一规则对齐） */
export function nextCoatProgress(
  coats: CoatRequirement[],
  ownedCoatKeys: string[],
  unlockedTailCount: number,
  stoneBalance: number,
  practiceHours: number,
  goalTotalHours: number
): NextCoatProgress {
  const safeStones: number = Number.isFinite(stoneBalance) ? Math.max(0, Math.floor(stoneBalance)) : 0;
  const safeHours: number = Number.isFinite(practiceHours) ? Math.max(0, practiceHours) : 0;
  const safeUnlockedTails: number = clampTails(unlockedTailCount);
  const thresholds: number[] = tailThresholds(goalTotalHours);

  let bestStone: CoatRequirement | undefined = undefined;
  let bestTail: CoatRequirement | undefined = undefined;

  for (let i: number = 0; i < coats.length; i++) {
    const item: CoatRequirement = coats[i];
    if (item.cost > 0) {
      if (ownedCoatKeys.indexOf(item.key) < 0 && (bestStone === undefined || item.cost < bestStone.cost)) {
        bestStone = item;
      }
    } else if (item.unlockTails > safeUnlockedTails) {
      if (bestTail === undefined || item.unlockTails < bestTail.unlockTails) {
        bestTail = item;
      }
    }
  }

  if (bestStone === undefined && bestTail === undefined) {
    return {
      isMaxCoat: true,
      coatKey: '',
      coatName: '',
      isStoneCoat: false,
      stonesNeeded: 0,
      minutesNeeded: 0,
      summaryText: '8 款毛色已全部解锁'
    };
  }

  const stonesNeeded: number = bestStone !== undefined ? Math.max(0, bestStone.cost - safeStones) : 0;
  let tailCoatMinutesNeeded: number = 0;
  if (bestTail !== undefined) {
    const targetHours: number = thresholds[clampTails(bestTail.unlockTails) - 1];
    const remainingHours: number = Math.max(0, targetHours - safeHours);
    tailCoatMinutesNeeded = remainingHours * 60 > 1e-6 ? Math.max(1, Math.ceil(remainingHours * 60 - 1e-6)) : 0;
  }

  if (bestStone !== undefined && stonesNeeded === 0) {
    return {
      isMaxCoat: false,
      coatKey: bestStone.key,
      coatName: bestStone.name,
      isStoneCoat: true,
      stonesNeeded: 0,
      minutesNeeded: 0,
      summaryText: `已够兑换「${bestStone.name}」毛色（${bestStone.cost} 颗灵石）`
    };
  }

  if (bestStone !== undefined && (bestTail === undefined || stonesNeeded <= tailCoatMinutesNeeded)) {
    return {
      isMaxCoat: false,
      coatKey: bestStone.key,
      coatName: bestStone.name,
      isStoneCoat: true,
      stonesNeeded: stonesNeeded,
      minutesNeeded: stonesNeeded,
      summaryText: `距「${bestStone.name}」毛色还差 ${stonesNeeded} 颗灵石（约 ${stonesNeeded} 分钟）`
    };
  }

  const chosenTail: CoatRequirement = bestTail as CoatRequirement;
  return {
    isMaxCoat: false,
    coatKey: chosenTail.key,
    coatName: chosenTail.name,
    isStoneCoat: false,
    stonesNeeded: 0,
    minutesNeeded: tailCoatMinutesNeeded,
    summaryText: `距「${chosenTail.name}」毛色还差 ${formatHours(tailCoatMinutesNeeded / 60)}（修到${tailName(chosenTail.unlockTails)}）`
  };
}

export const MIN_SESSIONS_FOR_REVIEW_PROMPT: number = 3;

export enum DonePromptKind {
  NONE = 0,
  REVIEW = 1,
  COMPANION = 2
}

/** 结算页次级轻引导裁决：首次或不足 5 分钟不打扰；达标优先邀评，否则未配对时轻推案前同桌 */
export function resolveDonePrompt(
  completedSessions: number,
  completedMinutes: number,
  tailsAfter: number,
  tailsBefore: number,
  firstSession: boolean,
  reviewDismissed: boolean,
  companionPaired: boolean,
  companionDismissed: boolean
): DonePromptKind {
  if (firstSession || completedMinutes < MIN_COUNTED_MINUTES) {
    return DonePromptKind.NONE;
  }
  if (!reviewDismissed && (tailsAfter > tailsBefore || completedSessions >= MIN_SESSIONS_FOR_REVIEW_PROMPT)) {
    return DonePromptKind.REVIEW;
  }
  if (!companionPaired && !companionDismissed) {
    return DonePromptKind.COMPANION;
  }
  return DonePromptKind.NONE;
}
