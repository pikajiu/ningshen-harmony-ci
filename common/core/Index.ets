// 公共基础层：状态键与持久化、修行规则、系统栏、振动、声音、路由名
export { StateKeys, initAppState, resetAppState, todayKey, resetTodayIfNewDay } from './src/main/ets/AppState';
export { Haptics } from './src/main/ets/Haptics';
export { MAX_TAILS, DEFAULT_LONG_TERM_HOURS, EARLY_SECOND_TAIL_HOURS, MIN_COUNTED_MINUTES, MIN_SESSIONS_FOR_REVIEW_PROMPT, HOURS_PER_LEAVE_DAY, MAX_LEAVE_DAYS, DIM_AFTER_IDLE_DAYS, LOSE_TAIL_AFTER_IDLE_DAYS, DonePromptKind, resolveDonePrompt, tailName, clampTails, totalHoursForExam, tailThresholds, tailsAt, hoursToNextTail, segmentProgress, minutesToGain, leaveDaysEarned, formatHours, foxTouchLine, sessionCompanionNote, CoatRequirement, NextTailProgress, NextCoatProgress, nextTailProgress, nextCoatProgress } from './src/main/ets/Practice';
export { DailyReminder, ReminderResult } from './src/main/ets/DailyReminder';
export { Routes } from './src/main/ets/Routes';
export { SessionResult, saveLastSession, loadLastSession } from './src/main/ets/SessionResult';
export { SoundPlayer } from './src/main/ets/SoundPlayer';
export { applyStatusBar } from './src/main/ets/SystemBar';
export { openAppSettings, openAppGalleryReview } from './src/main/ets/SystemSettings';

export { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY, BREAKPOINT_KEY, BREAKPOINT_SM, BREAKPOINT_MD, BREAKPOINT_LG, breakpointOf, watchBreakpoint, isTablet } from './src/main/ets/Breakpoint';
