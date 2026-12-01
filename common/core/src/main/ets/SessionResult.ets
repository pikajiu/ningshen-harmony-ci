export interface SessionResult {
  minutes: number;
  gain: number;
  distractions: number;
  switches?: number;
  stonesFocus?: number;
  stonesGoal?: number;
  stonesStreak?: number;
  stonesTotal?: number;
  streakDays?: number;
  distractionSeconds: number;
  reachedGoal: boolean;
  tailsBefore: number;
  tailsAfter: number;
  practiceHoursAfter: number;
  goalTotalHours: number;
  /** 是否为首次完成有效专注（用于触发首日初见纪念卡） */
  firstSession?: boolean;
}

export function saveLastSession(result: SessionResult): void {
  AppStorage.setOrCreate<string>('lastSession', JSON.stringify(result));
}

export function loadLastSession(): SessionResult | undefined {
  const saved: string | undefined = AppStorage.get<string>('lastSession');
  if (saved === undefined || saved.length === 0) {
    return undefined;
  }
  try {
    const parsed: Object | null = JSON.parse(saved);
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return undefined;
    }
    // 类型断言只用于读取字段；全部字段校验通过后才返回。
    const result: SessionResult = parsed as SessionResult;
    if (typeof result.minutes !== 'number' || !Number.isFinite(result.minutes) ||
      result.minutes < 5 || !Number.isInteger(result.minutes) ||
      typeof result.gain !== 'number' || !Number.isFinite(result.gain) || result.gain < 0 ||
      typeof result.distractions !== 'number' || !Number.isInteger(result.distractions) || result.distractions < 0 ||
      (result.switches !== undefined && (!Number.isInteger(result.switches) || result.switches < 0)) ||
      (result.stonesFocus !== undefined && (!Number.isInteger(result.stonesFocus) || result.stonesFocus < 0)) ||
      (result.stonesGoal !== undefined && (!Number.isInteger(result.stonesGoal) || result.stonesGoal < 0)) ||
      (result.stonesStreak !== undefined && (!Number.isInteger(result.stonesStreak) || result.stonesStreak < 0)) ||
      (result.stonesTotal !== undefined && (!Number.isInteger(result.stonesTotal) || result.stonesTotal < 0)) ||
      (result.streakDays !== undefined && (!Number.isInteger(result.streakDays) || result.streakDays < 0)) ||
      typeof result.distractionSeconds !== 'number' || !Number.isFinite(result.distractionSeconds) ||
      result.distractionSeconds < 0 || typeof result.reachedGoal !== 'boolean' ||
      typeof result.tailsBefore !== 'number' || !Number.isInteger(result.tailsBefore) ||
      result.tailsBefore < 1 || result.tailsBefore > 9 ||
      typeof result.tailsAfter !== 'number' || !Number.isInteger(result.tailsAfter) ||
      result.tailsAfter < result.tailsBefore || result.tailsAfter > 9 ||
      typeof result.practiceHoursAfter !== 'number' || !Number.isFinite(result.practiceHoursAfter) ||
      result.practiceHoursAfter < 0 || typeof result.goalTotalHours !== 'number' ||
      !Number.isFinite(result.goalTotalHours) || result.goalTotalHours <= 0 ||
      (result.firstSession !== undefined && typeof result.firstSession !== 'boolean')) {
      return undefined;
    }
    return result;
  } catch (e) {
    return undefined;
  }
}
