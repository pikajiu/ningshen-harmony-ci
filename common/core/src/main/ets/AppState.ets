import { BREAKPOINT_KEY, BREAKPOINT_SM, WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from './Breakpoint';
/**
 * 全局状态：用 PersistentStorage 保存在手机本地，卸载即清除，不上传。
 * 第一版先用这种简单方式；学习记录明细后面改成本地数据库。
 */

export class StateKeys {
  static readonly STONES: string = 'stones';
  static readonly OWNED_DECOR: string = 'ownedDecor';
  static readonly STONE_WELCOME: string = 'stoneWelcome';
  static readonly STONE_GOAL_DAY: string = 'stoneGoalDay';
  static readonly STONE_STREAK_DAY: string = 'stoneStreakDay';
  static readonly FOX_NAME: string = 'foxName';
  /** 累计修为（小时，已含加成） */
  static readonly PRACTICE_HOURS: string = 'practiceHours';
  /** 本次修行的总目标（小时） */
  static readonly GOAL_TOTAL_HOURS: string = 'goalTotalHours';
  static readonly GOAL_EXAM_NAME: string = 'goalExamName';
  /** 考试日期，形如 2027-02-16；长期修行时为空 */
  static readonly GOAL_EXAM_DATE: string = 'goalExamDate';
  static readonly DAILY_GOAL_HOURS: string = 'dailyGoalHours';
  static readonly TODAY_DATE: string = 'todayDate';
  static readonly TODAY_MINUTES: string = 'todayMinutes';
  static readonly STREAK_DAYS: string = 'streakDays';
  static readonly SUBJECT: string = 'subject';
  /** 科目列表以 JSON 字符串保存。 */
  static readonly SUBJECTS: string = 'subjects';
  /** 专注后休息分钟数：0、5、10。 */
  static readonly BREAK_MINUTES: string = 'breakMinutes';
  /** 专注分钟数：0 为不限时，其余为 10～120 分钟。 */
  static readonly POMODORO_MINUTES: string = 'pomodoroMinutes';
  static readonly CUSTOM_MINUTES: string = 'customMinutes';
  static readonly ONBOARDED: string = 'onboarded';
  /** 开始、结束专注和长出新尾时的磬声 */
  static readonly CHIME_ENABLED: string = 'chimeEnabled';
  /** 白噪音：off | rain（细雨）| wind（风铃）| stream（山间溪流）| ocean（夜海潮汐）| fire（围炉柴火）| brown（温润棕噪） */
  static readonly WHITE_NOISE: string = 'whiteNoise';
  /** 每日提醒开关与时间（形如 19:30） */
  static readonly REMINDER_ENABLED: string = 'reminderEnabled';
  static readonly REMINDER_TIME: string = 'reminderTime';
  /** 已发布的每日提醒 id；-1 表示没有 */
  static readonly REMINDER_ID: string = 'reminderId';
  /** 日历兜底每日提醒事件 id；-1 表示没有 */
  static readonly REMINDER_CALENDAR_EVENT_ID: string = 'reminderCalendarEventId';
  /** 当前每日提醒后端：agent | calendar | '' */
  static readonly REMINDER_BACKEND: string = 'reminderBackend';
  /** 走神提醒语气：温柔 | 严格 | 幽默 */
  static readonly REMINDER_TONE: string = 'reminderTone';
  /** 这一轮修行开始的日期（形如 2026-10-19），收入狐谱时用 */
  static readonly GOAL_START_DATE: string = 'goalStartDate';
  /** 已请的假：JSON 字符串数组，例如 ["2026-10-20","2026-10-21"] */
  static readonly LEAVE_DATES: string = 'leaveDates';
  /** 累计用掉的假期天数（只增不减，学习抵消的假会退回） */
  static readonly LEAVE_USED_DAYS: string = 'leaveUsedDays';
  /** 连续 3 天没学（不算请假）时为 true，阿凝尾巴变暗 */
  static readonly FOX_DIM: string = 'foxDim';
  /** 当前这段“没学”开始前最后一次学习的日期，用来防止重复退尾 */
  static readonly DECAY_RUN_START: string = 'decayRunStart';
  /** 当前这段“没学”里已经退掉的尾巴数 */
  static readonly DECAY_LOST: string = 'decayLost';
  /** 书斋装扮：毛色 snow | wisteria | moon | autumn | apricot | dai | maple | jade */
  static readonly FOX_COAT: string = 'foxCoat';
  /** 书斋装扮：蒲团 plain | reed | cinnabar */
  static readonly CUSHION: string = 'cushion';
  /** 书斋装扮：摆件 none | censer | scroll | lamp */
  static readonly ORNAMENT: string = 'ornament';
  /** 摄像头陪伴开关（默认关闭，按需开启） */
  static readonly CAMERA_ENABLED: string = 'cameraEnabled';
  /** 后台与熄屏继续计时（默认关闭，保持严格防切屏） */
  static readonly ALLOW_BACKGROUND_FOCUS: string = 'allowBackgroundFocus';
  /** 首次切屏提示中「一键开启后台计时」引导是否已展示 */
  static readonly BG_FOCUS_HINT_SHOWN: string = 'bgFocusHintShown';
  /** 当前预约的番茄到点代理提醒 id；-1 表示没有 */
  static readonly FOCUS_REMINDER_ID: string = 'focusReminderId';
  /** 番茄到点日历兜底提醒事件 id；-1 表示没有 */
  static readonly FOCUS_REMINDER_CALENDAR_EVENT_ID: string = 'focusReminderCalendarEventId';
  /** 首日完成第一轮专注的「初见纪念卡」是否已收下 */
  static readonly FIRST_CARD_CLAIMED: string = 'firstCardClaimed';
  /** 结算页「明日再聚」引导卡是否已手动收起 */
  static readonly RETENTION_HOOK_DISMISSED: string = 'retentionHookDismissed';
  /** 结算页轻量评价引导是否已处理或忽略 */
  static readonly REVIEW_PROMPT_DISMISSED: string = 'reviewPromptDismissed';
  /** 结算页轻量「案前同桌」邀请引导是否已处理或忽略 */
  static readonly COMPANION_DONE_DISMISSED: string = 'companionDoneDismissed';
  /** 联网共修（案前同桌）展示态镜像，默认离线不发请求 */
  static readonly COMPANION_CONSENTED: string = 'companionConsented';
  static readonly COMPANION_PAIRED: string = 'companionPaired';
  static readonly COMPANION_ORIGIN: string = 'companionOrigin';
  static readonly PARTNER_NICKNAME: string = 'partnerNickname';
  static readonly PARTNER_STATE: string = 'partnerState';
  static readonly PARTNER_COAT: string = 'partnerCoat';
  static readonly PARTNER_TAILS: string = 'partnerTails';
  static readonly PARTNER_ELAPSED: string = 'partnerElapsed';
  static readonly PARTNER_UPDATED_AT: string = 'partnerUpdatedAt';
  static readonly PARTNER_STALE: string = 'partnerStale';
  static readonly COMPANION_ENTITLEMENT: string = 'companionEntitlement';
}

// 初始化和清除共用默认值，避免新增状态遗漏重置。
function defaultValue<T>(key: string, value: T, reset: boolean): void {
  if (reset) {
    AppStorage.setOrCreate<T>(key, value);
  } else {
    PersistentStorage.persistProp<T>(key, value);
  }
}

function applyDefaults(reset: boolean): void {
  defaultValue<number>(StateKeys.STONES, 0, reset);
  defaultValue<string>(StateKeys.OWNED_DECOR, '[]', reset);
  defaultValue<boolean>(StateKeys.STONE_WELCOME, false, reset);
  defaultValue<string>(StateKeys.STONE_GOAL_DAY, '', reset);
  defaultValue<string>(StateKeys.STONE_STREAK_DAY, '', reset);
  defaultValue<string>(StateKeys.FOX_NAME, '阿凝', reset);
  defaultValue<number>(StateKeys.PRACTICE_HOURS, 0, reset);
  defaultValue<number>(StateKeys.GOAL_TOTAL_HOURS, 500, reset);
  defaultValue<string>(StateKeys.GOAL_EXAM_NAME, '', reset);
  defaultValue<string>(StateKeys.GOAL_EXAM_DATE, '', reset);
  defaultValue<number>(StateKeys.DAILY_GOAL_HOURS, 2, reset);
  defaultValue<string>(StateKeys.TODAY_DATE, '', reset);
  defaultValue<number>(StateKeys.TODAY_MINUTES, 0, reset);
  defaultValue<number>(StateKeys.STREAK_DAYS, 0, reset);
  defaultValue<string>(StateKeys.SUBJECT, '行测', reset);
  defaultValue<number>(StateKeys.POMODORO_MINUTES, 25, reset);
  defaultValue<number>(StateKeys.CUSTOM_MINUTES, 90, reset);
  defaultValue<number>(StateKeys.BREAK_MINUTES, 5, reset);
  defaultValue<string>(StateKeys.SUBJECTS, '["行测","申论","英语","数学"]', reset);
  defaultValue<boolean>(StateKeys.ONBOARDED, false, reset);
  defaultValue<boolean>(StateKeys.CHIME_ENABLED, true, reset);
  defaultValue<string>(StateKeys.WHITE_NOISE, 'off', reset);
  defaultValue<boolean>(StateKeys.REMINDER_ENABLED, false, reset);
  defaultValue<string>(StateKeys.REMINDER_TIME, '19:30', reset);
  defaultValue<number>(StateKeys.REMINDER_ID, -1, reset);
  defaultValue<number>(StateKeys.REMINDER_CALENDAR_EVENT_ID, -1, reset);
  defaultValue<string>(StateKeys.REMINDER_BACKEND, '', reset);
  defaultValue<string>(StateKeys.REMINDER_TONE, '温柔', reset);
  defaultValue<string>(StateKeys.GOAL_START_DATE, '', reset);
  defaultValue<string>(StateKeys.LEAVE_DATES, '[]', reset);
  defaultValue<number>(StateKeys.LEAVE_USED_DAYS, 0, reset);
  defaultValue<boolean>(StateKeys.FOX_DIM, false, reset);
  defaultValue<string>(StateKeys.DECAY_RUN_START, '', reset);
  defaultValue<number>(StateKeys.DECAY_LOST, 0, reset);
  defaultValue<string>(StateKeys.FOX_COAT, 'snow', reset);
  defaultValue<string>(StateKeys.CUSHION, 'plain', reset);
  defaultValue<string>(StateKeys.ORNAMENT, 'none', reset);
  defaultValue<boolean>(StateKeys.CAMERA_ENABLED, false, reset);
  defaultValue<boolean>(StateKeys.ALLOW_BACKGROUND_FOCUS, false, reset);
  defaultValue<boolean>(StateKeys.BG_FOCUS_HINT_SHOWN, false, reset);
  defaultValue<number>(StateKeys.FOCUS_REMINDER_ID, -1, reset);
  defaultValue<number>(StateKeys.FOCUS_REMINDER_CALENDAR_EVENT_ID, -1, reset);
  defaultValue<boolean>(StateKeys.FIRST_CARD_CLAIMED, false, reset);
  defaultValue<boolean>(StateKeys.RETENTION_HOOK_DISMISSED, false, reset);
  defaultValue<boolean>(StateKeys.REVIEW_PROMPT_DISMISSED, false, reset);
  defaultValue<boolean>(StateKeys.COMPANION_DONE_DISMISSED, false, reset);
  defaultValue<boolean>(StateKeys.COMPANION_CONSENTED, false, reset);
  defaultValue<boolean>(StateKeys.COMPANION_PAIRED, false, reset);
  defaultValue<string>(StateKeys.COMPANION_ORIGIN, '', reset);
  defaultValue<string>(StateKeys.PARTNER_NICKNAME, '', reset);
  defaultValue<string>(StateKeys.PARTNER_STATE, 'offline', reset);
  defaultValue<string>(StateKeys.PARTNER_COAT, 'snow', reset);
  defaultValue<number>(StateKeys.PARTNER_TAILS, 1, reset);
  defaultValue<number>(StateKeys.PARTNER_ELAPSED, 0, reset);
  defaultValue<number>(StateKeys.PARTNER_UPDATED_AT, 0, reset);
  defaultValue<boolean>(StateKeys.PARTNER_STALE, true, reset);
  defaultValue<string>(StateKeys.COMPANION_ENTITLEMENT, 'none', reset);
}

export function initAppState(): void {
  if (!AppStorage.has(BREAKPOINT_KEY)) {
    AppStorage.setOrCreate<string>(BREAKPOINT_KEY, BREAKPOINT_SM);
  }
  if (!AppStorage.has(WIDE_LAYOUT_KEY)) {
    AppStorage.setOrCreate<boolean>(WIDE_LAYOUT_KEY, false);
  }
  if (!AppStorage.has(TALL_LAYOUT_KEY)) {
    AppStorage.setOrCreate<boolean>(TALL_LAYOUT_KEY, false);
  }
  applyDefaults(false);
}

export function resetAppState(): void {
  applyDefaults(true);
}

export function todayKey(d: Date): string {
  const m: number = d.getMonth() + 1;
  const day: number = d.getDate();
  return `${d.getFullYear()}-${m < 10 ? '0' + m : m}-${day < 10 ? '0' + day : day}`;
}

/** 跨天时把“今天已学”清零 */
export function resetTodayIfNewDay(): void {
  const key: string = todayKey(new Date());
  const saved: string | undefined = AppStorage.get<string>(StateKeys.TODAY_DATE);
  if (saved !== key) {
    AppStorage.setOrCreate<string>(StateKeys.TODAY_DATE, key);
    AppStorage.setOrCreate<number>(StateKeys.TODAY_MINUTES, 0);
  }
}
