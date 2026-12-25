import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys } from './AppState';

type Context = common.Context;

export enum ReminderResult {
  OK,
  NOTIFY_OFF,
  FAILED
}

/** 仅保留一个每日提醒，不添加稍后提醒按钮。 */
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

  static async disable(): Promise<void> {
    const operation: Promise<void> = DailyReminder.pending.then(async (): Promise<void> => {
      try {
        await DailyReminder.cancelPrevious();
      } catch (e) {
        DailyReminder.logError(e as BusinessError);
      }
    });
    DailyReminder.pending = operation;
    await operation;
  }

  private static async cancelPrevious(): Promise<void> {
    const id: number = AppStorage.get<number>(StateKeys.REMINDER_ID) ?? -1;
    if (id >= 0) {
      try {
        await reminderAgentManager.cancelReminder(id);
      } catch (e) {
        // 旧提醒可能已被系统清掉（重装、清除数据），取消失败不影响重新设置
        DailyReminder.logError(e as BusinessError);
      }
    }
    AppStorage.setOrCreate<number>(StateKeys.REMINDER_ID, -1);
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
      await DailyReminder.cancelPrevious();
      const parts: string[] = time.split(':');
      const foxName: string = AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝';
      // 凝神只保留一个提醒：先清掉本应用名下的旧提醒，避免占满系统配额
      try {
        await reminderAgentManager.cancelAllReminders();
      } catch (e) {
        DailyReminder.logError(e as BusinessError);
      }
      const content: string = `${foxName}已经在蒲团上坐好了`;
      const wantAgent: reminderAgentManager.WantAgent = { pkgName: context.applicationInfo.name, abilityName: 'EntryAbility' };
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
      AppStorage.setOrCreate<string>(StateKeys.REMINDER_TIME, time);
      AppStorage.setOrCreate<boolean>(StateKeys.REMINDER_ENABLED, true);
      return ReminderResult.OK;
    } catch (e) {
      DailyReminder.logError(e as BusinessError);
      return ReminderResult.FAILED;
    }
  }

  /** 下一次到点的日历提醒，每周七天重复 */
  private static calendarRequest(parts: string[], content: string,
    wantAgent: reminderAgentManager.WantAgent): reminderAgentManager.ReminderRequestCalendar {
    const now: Date = new Date();
    const next: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Number(parts[0]), Number(parts[1]));
    if (next.getTime() <= now.getTime()) {
      next.setDate(next.getDate() + 1);
    }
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
