import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { calendarManager } from '@kit.CalendarKit';
import { notificationManager } from '@kit.NotificationKit';
import { abilityAccessCtrl, common, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys } from './AppState';

type Context = common.Context;

const CALENDAR_PERMISSIONS: Permissions[] = [
  'ohos.permission.READ_CALENDAR',
  'ohos.permission.WRITE_CALENDAR'
];
const CALENDAR_EVENT_DURATION_MS: number = 15 * 60 * 1000;

export enum ReminderResult {
  OK,
  NOTIFY_OFF,
  CALENDAR_OFF,
  FAILED
}

/** 仅保留一个每日提醒，不添加稍后提醒按钮；代理提醒受限时自动回退到系统日历提醒。 */
export class DailyReminder {
  private static pending: Promise<void> = Promise.resolve();
  /** 最近一次失败的系统错误码，失败提示里带上，方便定位 */
  static lastErrorCode: number = 0;

  static async enable(context: Context, time: string): Promise<ReminderResult> {
    const previous: Promise<void> = DailyReminder.pending;
    const operation: Promise<ReminderResult> = previous.then((): Promise<ReminderResult> => {
      return DailyReminder.publish(context, time);
    });
    DailyReminder.pending = operation.then((): void => {});
    return operation;
  }

  static async reschedule(context: Context, time: string): Promise<ReminderResult> {
    return DailyReminder.enable(context, time);
  }

  static async disable(context?: Context): Promise<void> {
    const operation: Promise<void> = DailyReminder.pending.then(async (): Promise<void> => {
      try {
        await DailyReminder.cancelPrevious(context);
      } catch (e) {
        DailyReminder.logError(e as BusinessError);
      }
    });
    DailyReminder.pending = operation;
    await operation;
  }

  private static async hasCalendarPermissions(context: Context): Promise<boolean> {
    const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const tokenId: number = context.applicationInfo.accessTokenId;
    for (let i: number = 0; i < CALENDAR_PERMISSIONS.length; i++) {
      const status: abilityAccessCtrl.GrantStatus = await manager.checkAccessToken(tokenId, CALENDAR_PERMISSIONS[i]);
      if (status !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        return false;
      }
    }
    return true;
  }

  private static async ensureCalendarPermissions(context: Context): Promise<boolean> {
    if (await DailyReminder.hasCalendarPermissions(context)) {
      return true;
    }
    const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const result: PermissionRequestResult = await manager.requestPermissionsFromUser(
      context as common.UIAbilityContext, CALENDAR_PERMISSIONS);
    if (result.authResults.length < CALENDAR_PERMISSIONS.length) {
      return false;
    }
    for (let i: number = 0; i < result.authResults.length; i++) {
      if (result.authResults[i] !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        return false;
      }
    }
    return true;
  }

  private static async cancelPrevious(context?: Context): Promise<void> {
    const id: number = AppStorage.get<number>(StateKeys.REMINDER_ID) ?? -1;
    if (id >= 0) {
      try {
        await reminderAgentManager.cancelReminder(id);
      } catch (e) {
        // 旧提醒可能已被系统清掉（重装、清除数据），取消失败不影响重新设置
        DailyReminder.logError(e as BusinessError);
      }
    }
    const calEventId: number = AppStorage.get<number>(StateKeys.REMINDER_CALENDAR_EVENT_ID) ?? -1;
    if (calEventId >= 0 && context !== undefined) {
      try {
        if (await DailyReminder.hasCalendarPermissions(context)) {
          const mgr: calendarManager.CalendarManager = calendarManager.getCalendarManager(context);
          const calendar: calendarManager.Calendar = await mgr.getCalendar();
          await calendar.deleteEvent(calEventId);
        }
      } catch (e) {
        // 旧日程可能已被用户手动删除或系统清理，不影响关闭或重设
        DailyReminder.logError(e as BusinessError);
      }
    }
    AppStorage.setOrCreate<number>(StateKeys.REMINDER_ID, -1);
    AppStorage.setOrCreate<number>(StateKeys.REMINDER_CALENDAR_EVENT_ID, -1);
    AppStorage.setOrCreate<string>(StateKeys.REMINDER_BACKEND, '');
    AppStorage.setOrCreate<boolean>(StateKeys.REMINDER_ENABLED, false);
  }

  private static async publish(context: Context, time: string): Promise<ReminderResult> {
    try {
      if (!new RegExp('^([01][0-9]|2[0-3]):[0-5][0-9]$').test(time)) {
        hilog.error(0x0000, 'DailyReminder', '提醒时间格式无效');
        return ReminderResult.FAILED;
      }
      const enabled: boolean = await notificationManager.isNotificationEnabled();
      if (!enabled) {
        try {
          await notificationManager.requestEnableNotification(context as common.UIAbilityContext);
        } catch (e) {
          const error: BusinessError = e as BusinessError;
          // 授权弹窗已显示时，继续读取系统通知开关。
          if (error.code !== 1600013) {
            DailyReminder.logError(error);
          }
        }
        if (!await notificationManager.isNotificationEnabled()) {
          return ReminderResult.NOTIFY_OFF;
        }
      }
      await DailyReminder.cancelPrevious(context);
      const parts: string[] = time.split(':');
      const foxName: string = AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝';
      const content: string = `${foxName}已经在蒲团上坐好了`;
      // 优先使用后台代理提醒；若因未开通配额（1700002）等原因失败，回退至系统日历每日提醒
      try {
        // 凝神只保留一个提醒：先清掉本应用名下的旧提醒，避免占满系统配额
        try {
          await reminderAgentManager.cancelAllReminders();
        } catch (e) {
          DailyReminder.logError(e as BusinessError);
        }
        const wantAgent: reminderAgentManager.WantAgent = {
          pkgName: context.applicationInfo.name,
          abilityName: 'EntryAbility'
        };
        let id: number = -1;
        try {
          // 不设响铃时长、延迟次数和通道类型，全部用系统默认值：新系统对这些参数校验更严
          const alarm: reminderAgentManager.ReminderRequestAlarm = {
            reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_ALARM,
            hour: Number(parts[0]),
            minute: Number(parts[1]),
            daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
            title: '凝神',
            content: content,
            wantAgent: wantAgent
          };
          id = await reminderAgentManager.publishReminder(alarm);
        } catch (e) {
          // 部分新系统（如 HarmonyOS 7）拒绝三方应用的闹钟类提醒，改用每天重复的日历类提醒
          DailyReminder.logError(e as BusinessError);
          id = await reminderAgentManager.publishReminder(DailyReminder.calendarRequest(parts, content, wantAgent));
        }
        DailyReminder.lastErrorCode = 0;
        AppStorage.setOrCreate<number>(StateKeys.REMINDER_ID, id);
        AppStorage.setOrCreate<number>(StateKeys.REMINDER_CALENDAR_EVENT_ID, -1);
        AppStorage.setOrCreate<string>(StateKeys.REMINDER_BACKEND, 'agent');
        AppStorage.setOrCreate<string>(StateKeys.REMINDER_TIME, time);
        AppStorage.setOrCreate<boolean>(StateKeys.REMINDER_ENABLED, true);
        return ReminderResult.OK;
      } catch (e) {
        DailyReminder.logError(e as BusinessError);
        return await DailyReminder.publishViaCalendar(context, time, parts, content);
      }
    } catch (e) {
      DailyReminder.logError(e as BusinessError);
      return ReminderResult.FAILED;
    }
  }

  /** 通过系统日历创建每日重复提醒，兼容未开通代理提醒配额（1700002）的正式包 */
  private static async publishViaCalendar(context: Context, time: string, parts: string[],
    content: string): Promise<ReminderResult> {
    try {
      const granted: boolean = await DailyReminder.ensureCalendarPermissions(context);
      if (!granted) {
        DailyReminder.lastErrorCode = 0;
        return ReminderResult.CALENDAR_OFF;
      }
      const next: Date = DailyReminder.nextTriggerDate(parts);
      const startTime: number = next.getTime();
      const endTime: number = startTime + CALENDAR_EVENT_DURATION_MS;
      const recurrenceRule: calendarManager.RecurrenceRule = {
        recurrenceFrequency: calendarManager.RecurrenceFrequency.DAILY,
        interval: 1
      };
      const event: calendarManager.Event = {
        title: '凝神每日修行',
        description: content,
        type: calendarManager.EventType.NORMAL,
        startTime: startTime,
        endTime: endTime,
        reminderTime: [0],
        recurrenceRule: recurrenceRule
      };
      const mgr: calendarManager.CalendarManager = calendarManager.getCalendarManager(context);
      const calendar: calendarManager.Calendar = await mgr.getCalendar();
      const eventId: number = await calendar.addEvent(event);
      DailyReminder.lastErrorCode = 0;
      AppStorage.setOrCreate<number>(StateKeys.REMINDER_ID, -1);
      AppStorage.setOrCreate<number>(StateKeys.REMINDER_CALENDAR_EVENT_ID, eventId);
      AppStorage.setOrCreate<string>(StateKeys.REMINDER_BACKEND, 'calendar');
      AppStorage.setOrCreate<string>(StateKeys.REMINDER_TIME, time);
      AppStorage.setOrCreate<boolean>(StateKeys.REMINDER_ENABLED, true);
      return ReminderResult.OK;
    } catch (e) {
      DailyReminder.logError(e as BusinessError);
      return ReminderResult.FAILED;
    }
  }

  private static nextTriggerDate(parts: string[]): Date {
    const now: Date = new Date();
    const next: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Number(parts[0]), Number(parts[1]), 0, 0);
    if (next.getTime() <= now.getTime()) {
      next.setDate(next.getDate() + 1);
    }
    return next;
  }

  /** 下一次到点的日历提醒，每周七天重复 */
  private static calendarRequest(parts: string[], content: string,
    wantAgent: reminderAgentManager.WantAgent): reminderAgentManager.ReminderRequestCalendar {
    const next: Date = DailyReminder.nextTriggerDate(parts);
    const dateTime: reminderAgentManager.LocalDateTime = {
      year: next.getFullYear(),
      month: next.getMonth() + 1,
      day: next.getDate(),
      hour: next.getHours(),
      minute: next.getMinutes()
    };
    const request: reminderAgentManager.ReminderRequestCalendar = {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
      dateTime: dateTime,
      daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
      title: '凝神',
      content: content,
      wantAgent: wantAgent
    };
    return request;
  }

  private static logError(error: BusinessError): void {
    DailyReminder.lastErrorCode = error.code ?? -1;
    hilog.error(0x0000, 'DailyReminder', '提醒设置失败：%{public}d %{public}s', error.code, error.message);
  }
}
