import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys } from '@ns/core';

export interface StoneGain {
  focus: number;
  goal: number;
  streak: number;
  total: number;
}

export class Stones {
  static grantWelcome(): void {
    if (AppStorage.get<boolean>(StateKeys.STONE_WELCOME) === true) {
      return;
    }
    AppStorage.setOrCreate<number>(StateKeys.STONES, Stones.balance() + 300);
    AppStorage.setOrCreate<boolean>(StateKeys.STONE_WELCOME, true);
  }

  static balance(): number {
    return AppStorage.get<number>(StateKeys.STONES) ?? 0;
  }

  // 仅在本次专注计入学习记录后调用，分钟数由调用方保证不少于 5。
  static earn(minutes: number, reachedGoalToday: boolean, streakDays: number, day: string): StoneGain {
    const gain: StoneGain = { focus: minutes, goal: 0, streak: 0, total: 0 };
    if (reachedGoalToday && AppStorage.get<string>(StateKeys.STONE_GOAL_DAY) !== day) {
      gain.goal = 10;
      AppStorage.setOrCreate<string>(StateKeys.STONE_GOAL_DAY, day);
    }
    if (streakDays >= 2 && AppStorage.get<string>(StateKeys.STONE_STREAK_DAY) !== day) {
      gain.streak = 5;
      AppStorage.setOrCreate<string>(StateKeys.STONE_STREAK_DAY, day);
    }
    gain.total = gain.focus + gain.goal + gain.streak;
    AppStorage.setOrCreate<number>(StateKeys.STONES, Stones.balance() + gain.total);
    return gain;
  }

  static isOwned(category: string, key: string): boolean {
    return Stones.ownedDecor().indexOf(`${category}:${key}`) >= 0;
  }

  static buy(category: string, key: string, cost: number): boolean {
    if (!Number.isInteger(cost) || cost < 0) {
      return false;
    }
    const owned: string[] = Stones.ownedDecor();
    const item: string = `${category}:${key}`;
    const balance: number = Stones.balance();
    if (owned.indexOf(item) >= 0 || balance < cost) {
      return false;
    }
    owned.push(item);
    AppStorage.setOrCreate<number>(StateKeys.STONES, balance - cost);
    AppStorage.setOrCreate<string>(StateKeys.OWNED_DECOR, JSON.stringify(owned));
    return true;
  }

  private static ownedDecor(): string[] {
    const owned: string[] = [];
    try {
      const parsed: Object | null = JSON.parse(AppStorage.get<string>(StateKeys.OWNED_DECOR) ?? '[]');
      if (Array.isArray(parsed)) {
        const values: Object[] = parsed as Object[];
        values.forEach((value: Object): void => {
          if (typeof value === 'string' && owned.indexOf(value) < 0) {
            owned.push(value);
          }
        });
      }
    } catch (e) {
      hilog.error(0x0000, 'Stones', '读取已拥有装扮失败：%{public}s', String(e));
    }
    return owned;
  }
}
