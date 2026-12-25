import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys } from '@ns/core';

type Context = common.Context;

/** 后台/熄屏继续计时模式下，预约与取消单次番茄到点提醒（不影响每日提醒）。 */
export class FocusReminder {
  private static pending: Promise<void> = Promise.resolve();

  static schedule(context: Context, afterSeconds: number): void {
    const seconds: number = Math.max(1, Math.ceil(afterSeconds));
    FocusReminder.pending = FocusReminder.pending.then(async (): Promise<void> => {
      await FocusReminder.cancelInternal();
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
          content: '本次专注已完成，回来和阿凝结算吧',
          wantAgent: wantAgent
        };
        const id: number = await reminderAgentManager.publishReminder(timer);
        AppStorage.setOrCreate<number>(StateKeys.FOCUS_REMINDER_ID, id);
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.warn(0x0000, 'FocusReminder', '预约到点提醒失败：%{public}d', err.code);
      }
    });
  }

  static cancel(): void {
    FocusReminder.pending = FocusReminder.pending.then(async (): Promise<void> => {
      await FocusReminder.cancelInternal();
    });
  }

  private static async cancelInternal(): Promise<void> {
    const id: number = AppStorage.get<number>(StateKeys.FOCUS_REMINDER_ID) ?? -1;
    AppStorage.setOrCreate<number>(StateKeys.FOCUS_REMINDER_ID, -1);
    if (id < 0) {
      return;
    }
    try {
      await reminderAgentManager.cancelReminder(id);
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.warn(0x0000, 'FocusReminder', '取消到点提醒失败：%{public}d', err.code);
    }
  }
}
