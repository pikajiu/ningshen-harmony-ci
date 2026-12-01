import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys, todayKey } from '@ns/core';
import { HOURS_PER_LEAVE_DAY, MAX_LEAVE_DAYS, DIM_AFTER_IDLE_DAYS,
  LOSE_TAIL_AFTER_IDLE_DAYS, tailsAt, tailThresholds } from '@ns/core';
import { StudyStore } from './StudyStore';

const parseDay = (day: string): Date | undefined => {
  if (!new RegExp('^[0-9]{4}-[0-9]{2}-[0-9]{2}$').test(day)) {
    return undefined;
  }
  const parts: string[] = day.split('-');
  const date: Date = new Date(0);
  date.setFullYear(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
  date.setHours(0, 0, 0, 0);
  return Number.isFinite(date.getTime()) && todayKey(date) === day ? date : undefined;
};

const log = (e: Object): void => {
  hilog.error(0x0000, 'LeaveBook', '假期处理失败：%{public}s', String(e));
};

export const leaveDates = (): string[] => {
  const days: string[] = [];
  try {
    const parsed: Object = JSON.parse(AppStorage.get<string>(StateKeys.LEAVE_DATES) ?? '[]');
    if (Array.isArray(parsed)) {
      const values: Object[] = parsed as Object[];
      values.forEach((value: Object): void => {
        if (typeof value === 'string' && parseDay(value) !== undefined && days.indexOf(value) < 0) {
          days.push(value);
        }
      });
    }
  } catch (e) {
    log(e);
  }
  return days.sort();
};

export const saveLeaveDates = (days: string[]): void => {
  const valid: string[] = [];
  days.forEach((day: string): void => {
    if (parseDay(day) !== undefined && valid.indexOf(day) < 0) {
      valid.push(day);
    }
  });
  AppStorage.setOrCreate<string>(StateKeys.LEAVE_DATES, JSON.stringify(valid.sort()));
};

// 10-01 学习、10-05 检查：3 天；其中 10-03 请假：2 天；10-02 检查：0 天。
// 请假只跳过当日，不截断前后的闲置；今天始终不计。
export const idleDaysBetween = (lastStudied: string, today: string, leave: string[]): number => {
  const date: Date | undefined = parseDay(lastStudied);
  if (date === undefined || parseDay(today) === undefined || lastStudied >= today) {
    return 0;
  }
  let count: number = 0;
  date.setDate(date.getDate() + 1);
  while (todayKey(date) < today) {
    if (leave.indexOf(todayKey(date)) < 0) {
      count++;
    }
    date.setDate(date.getDate() + 1);
  }
  return count;
};

export class LeaveBook {
  // 串行化异步写入，避免连点和首页检查同时消费或退还同一天。
  private static pending: Promise<void> = Promise.resolve();

  static async available(): Promise<number> {
    const minutes: number = await StudyStore.totalMinutes();
    const earned: number = Math.floor(minutes / 60 / HOURS_PER_LEAVE_DAY);
    return Math.max(0, Math.min(MAX_LEAVE_DAYS,
      earned - (AppStorage.get<number>(StateKeys.LEAVE_USED_DAYS) ?? 0)));
  }

  static requestLeave(startDay: string, days: number): Promise<boolean> {
    const result: Promise<boolean> = LeaveBook.pending.then(async (): Promise<boolean> => {
      try {
        const today: Date = new Date();
        const tomorrow: Date = new Date(today.getTime());
        tomorrow.setDate(tomorrow.getDate() + 1);
        const date: Date | undefined = parseDay(startDay);
        if (date === undefined || (startDay !== todayKey(today) && startDay !== todayKey(tomorrow)) ||
          !Number.isInteger(days) || days < 1 || days > await LeaveBook.available()) {
          return false;
        }
        const leave: string[] = leaveDates();
        let added: number = 0;
        while (added < days) {
          const day: string = todayKey(date);
          if (leave.indexOf(day) < 0) {
            leave.push(day);
            added++;
          }
          date.setDate(date.getDate() + 1);
        }
        saveLeaveDates(leave);
        AppStorage.setOrCreate<number>(StateKeys.LEAVE_USED_DAYS,
          (AppStorage.get<number>(StateKeys.LEAVE_USED_DAYS) ?? 0) + added);
        return true;
      } catch (e) {
        log(e);
        return false;
      }
    });
    LeaveBook.pending = result.then((): void => {});
    return result;
  }

  static cancelLeave(day: string): void {
    try {
      const leave: string[] = leaveDates();
      if (day <= todayKey(new Date()) || leave.indexOf(day) < 0) {
        return;
      }
      saveLeaveDates(leave.filter((value: string): boolean => value !== day));
      AppStorage.setOrCreate<number>(StateKeys.LEAVE_USED_DAYS,
        Math.max(0, (AppStorage.get<number>(StateKeys.LEAVE_USED_DAYS) ?? 0) - 1));
    } catch (e) {
      log(e);
    }
  }

  static refundStudiedLeave(): Promise<void> {
    const result: Promise<void> = LeaveBook.pending.then(async (): Promise<void> => {
      try {
        const today: string = todayKey(new Date());
        const before: string[] = leaveDates().filter((day: string): boolean => day <= today);
        if (before.length === 0) {
          return;
        }
        const studied: string[] = await StudyStore.studiedDays(before[0], today);
        // 查询期间可能取消未来假期，写入前重读。
        const leave: string[] = leaveDates();
        const remaining: string[] = leave.filter((day: string): boolean => studied.indexOf(day) < 0);
        const refunded: number = leave.length - remaining.length;
        if (refunded > 0) {
          saveLeaveDates(remaining);
          AppStorage.setOrCreate<number>(StateKeys.LEAVE_USED_DAYS,
            Math.max(0, (AppStorage.get<number>(StateKeys.LEAVE_USED_DAYS) ?? 0) - refunded));
        }
      } catch (e) {
        log(e);
      }
    });
    LeaveBook.pending = result;
    return result;
  }

  static async checkIdleDecay(today: string): Promise<void> {
    try {
      if (parseDay(today) === undefined) {
        return;
      }
      const lastStudied: string = await StudyStore.lastStudiedDay(today);
      if (lastStudied.length === 0) {
        AppStorage.setOrCreate<boolean>(StateKeys.FOX_DIM, false);
        return;
      }
      const idleDays: number = idleDaysBetween(lastStudied, today, leaveDates());
      AppStorage.setOrCreate<boolean>(StateKeys.FOX_DIM, idleDays >= DIM_AFTER_IDLE_DAYS);
      if (AppStorage.get<string>(StateKeys.DECAY_RUN_START) !== lastStudied) {
        AppStorage.setOrCreate<string>(StateKeys.DECAY_RUN_START, lastStudied);
        AppStorage.setOrCreate<number>(StateKeys.DECAY_LOST, 0);
      }
      const shouldLose: number = Math.floor(idleDays / LOSE_TAIL_AFTER_IDLE_DAYS);
      let lost: number = AppStorage.get<number>(StateKeys.DECAY_LOST) ?? 0;
      const thresholds: number[] = tailThresholds(AppStorage.get<number>(StateKeys.GOAL_TOTAL_HOURS) ?? 500);
      while (lost < shouldLose) {
        const hours: number = AppStorage.get<number>(StateKeys.PRACTICE_HOURS) ?? 0;
        const tails: number = tailsAt(hours, thresholds);
        if (tails > 1) {
          AppStorage.setOrCreate<number>(StateKeys.PRACTICE_HOURS, thresholds[tails - 2]);
        }
        lost++;
        AppStorage.setOrCreate<number>(StateKeys.DECAY_LOST, lost);
      }
    } catch (e) {
      log(e);
    }
  }
}
