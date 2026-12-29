import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { calendarManager } from '@kit.CalendarKit';
import { notificationManager } from '@kit.NotificationKit';
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys } from '@ns/core';

type Context = common.Context;

const CALENDAR_PERMISSIONS: Permissions[] = [
  'ohos.permission.READ_CALENDAR',
  'ohos.permission.WRITE_CALENDAR'
];
const FALLBACK_NOTIFICATION_ID: number = 10001;
const FALLBACK_CALENDAR_DURATION_MS: number = 5 * 60 * 1000;
const FOCUS_REMINDER_TEXT: string = '本次专注已完成，回来和阿凝结算吧';

/** 后台/熄屏继续计时模式下，预约与取消单次番茄到点提醒（不影响每日提醒）。 */
export class FocusReminder {
  private static pending: Promise<void> = Promise.resolve();
  private static fallbackTimerId: number = -1;

  static schedule(context: Context, afterSeconds: number): void {
    const seconds: number = Math.max(1, Math.ceil(afterSeconds));
    FocusReminder.clearFallbackTimer();
    FocusReminder.pending = FocusReminder.pending.then(async (): Promise<void> => {
      await FocusReminder.cancelInternal(context);
      try {
        let enabled: boolean = await notificationManager.isNotificationEnabled();
        if (!enabled) {
          try {
            await notificationManager.requestEnableNotification(context as common.UIAbilityContext);
          } catch (e) {
            const err: BusinessError = e as BusinessError;
            if (err.code !== 1600013) {
              hilog.warn(0x0000, 'FocusReminder', '请求通知权限失败：%{public}d', err.code);
            }
          }
          enabled = await notificationManager.isNotificationEnabled();
          if (!enabled) {
            return;
          }
        }
        const wantAgent: reminderAgentManager.WantAgent = {
          pkgName: context.applicationInfo.name,
          abilityName: 'EntryAbility'
        };
        const timer: reminderAgentManager.ReminderRequestTimer = {
          reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_TIMER,
          triggerTimeInSeconds: seconds,
          title: '凝神',
          content: FOCUS_REMINDER_TEXT,
          wantAgent: wantAgent
        };
        const id: number = await reminderAgentManager.publishReminder(timer);
        AppStorage.setOrCreate<number>(StateKeys.FOCUS_REMINDER_ID, id);
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.warn(0x0000, 'FocusReminder', '预约代理到点提醒失败，启用兜底提醒：%{public}d', err.code);
        await FocusReminder.scheduleFallback(context, seconds);
      }
    });
  }

  static cancel(context?: Context): void {
    FocusReminder.clearFallbackTimer();
    FocusReminder.pending = FocusReminder.pending.then(async (): Promise<void> => {
      await FocusReminder.cancelInternal(context);
    });
  }

  private static clearFallbackTimer(): void {
    if (FocusReminder.fallbackTimerId >= 0) {
      clearTimeout(FocusReminder.fallbackTimerId);
      FocusReminder.fallbackTimerId = -1;
    }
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

  private static async scheduleFallback(context: Context, seconds: number): Promise<void> {
    // 1. 进程内定时通知（后台播放白噪音保活时可直接触发，不申请新权限）
    FocusReminder.clearFallbackTimer();
    FocusReminder.fallbackTimerId = setTimeout((): void => {
      FocusReminder.fallbackTimerId = -1;
      const request: notificationManager.NotificationRequest = {
        id: FALLBACK_NOTIFICATION_ID,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: '凝神',
            text: FOCUS_REMINDER_TEXT
          }
        }
      };
      notificationManager.publish(request).catch((publishErr: BusinessError): void => {
        hilog.warn(0x0000, 'FocusReminder', '兜底本地通知发送失败：%{public}d', publishErr.code);
      });
    }, seconds * 1000);

    // 2. 静默日历单次提醒（仅在已授予日历权限时写入，不在切后台时弹窗）
    try {
      if (!await FocusReminder.hasCalendarPermissions(context)) {
        return;
      }
      const startTime: number = Date.now() + seconds * 1000;
      const endTime: number = startTime + FALLBACK_CALENDAR_DURATION_MS;
      const event: calendarManager.Event = {
        title: '凝神专注到点',
        description: FOCUS_REMINDER_TEXT,
        type: calendarManager.EventType.NORMAL,
        startTime: startTime,
        endTime: endTime,
        reminderTime: [0]
      };
      const mgr: calendarManager.CalendarManager = calendarManager.getCalendarManager(context);
      const calendar: calendarManager.Calendar = await mgr.getCalendar();
      const eventId: number = await calendar.addEvent(event);
      AppStorage.setOrCreate<number>(StateKeys.FOCUS_REMINDER_CALENDAR_EVENT_ID, eventId);
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.warn(0x0000, 'FocusReminder', '写入兜底日历到点提醒失败：%{public}d', err.code);
    }
  }

  private static async cancelInternal(context?: Context): Promise<void> {
    const id: number = AppStorage.get<number>(StateKeys.FOCUS_REMINDER_ID) ?? -1;
    AppStorage.setOrCreate<number>(StateKeys.FOCUS_REMINDER_ID, -1);
    if (id >= 0) {
      try {
        await reminderAgentManager.cancelReminder(id);
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.warn(0x0000, 'FocusReminder', '取消到点提醒失败：%{public}d', err.code);
      }
    }
    const calEventId: number = AppStorage.get<number>(StateKeys.FOCUS_REMINDER_CALENDAR_EVENT_ID) ?? -1;
    AppStorage.setOrCreate<number>(StateKeys.FOCUS_REMINDER_CALENDAR_EVENT_ID, -1);
    if (calEventId >= 0 && context !== undefined) {
      try {
        if (await FocusReminder.hasCalendarPermissions(context)) {
          const mgr: calendarManager.CalendarManager = calendarManager.getCalendarManager(context);
          const calendar: calendarManager.Calendar = await mgr.getCalendar();
          await calendar.deleteEvent(calEventId);
        }
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.warn(0x0000, 'FocusReminder', '取消兜底日历到点提醒失败：%{public}d', err.code);
      }
    }
  }
}
