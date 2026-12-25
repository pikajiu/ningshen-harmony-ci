import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { todayKey } from '@ns/core';

export interface WidgetSnapshot {
  todayMinutes: number;
  tails: number;
  foxName: string;
  day: string;
  partnerPaired: boolean;
  partnerNickname: string;
  partnerState: string;
  partnerCoat: string;
  partnerTails: number;
  partnerElapsed: number;
  partnerUpdatedAt: number;
  partnerStale: boolean;
  entitlementStatus: string;
}

/** 卡片进程只读快照，不依赖 UI 进程的 PersistentStorage。 */
export class WidgetStore {
  private static pending: Promise<void> = Promise.resolve();

  static open(context: common.Context): preferences.Preferences {
    // 丢弃本进程旧缓存，读取已落盘的数据。
    preferences.removePreferencesFromCacheSync(context, 'widget');
    const options: preferences.Options = { name: 'widget' };
    return preferences.getPreferencesSync(context, options);
  }

  static read(context: common.Context): WidgetSnapshot {
    const store: preferences.Preferences = WidgetStore.open(context);
    const day: string = todayKey(new Date());
    const savedDay: string = store.getSync('day', '') as string;
    const partnerUpdatedAt: number = store.getSync('partnerUpdatedAt', 0) as number;
    const partnerStale: boolean = partnerUpdatedAt <= 0 || Date.now() - partnerUpdatedAt > 120000;
    const rawState: string = store.getSync('partnerState', 'offline') as string;
    const effectiveState: string = rawState === 'dormant' ? 'dormant' : (partnerStale ? 'offline' : rawState);
    const snapshot: WidgetSnapshot = {
      todayMinutes: savedDay === day ? store.getSync('todayMinutes', 0) as number : 0,
      tails: store.getSync('tails', 1) as number,
      foxName: store.getSync('foxName', '阿凝') as string,
      day: day,
      partnerPaired: store.getSync('partnerPaired', false) as boolean,
      partnerNickname: store.getSync('partnerNickname', '') as string,
      partnerState: effectiveState,
      partnerCoat: store.getSync('partnerCoat', 'snow') as string,
      partnerTails: store.getSync('partnerTails', 1) as number,
      partnerElapsed: partnerStale ? 0 : store.getSync('partnerElapsed', 0) as number,
      partnerUpdatedAt: partnerUpdatedAt,
      partnerStale: partnerStale,
      entitlementStatus: store.getSync('entitlementStatus', 'none') as string
    };
    return snapshot;
  }

  static ids(store: preferences.Preferences): string[] {
    return store.getSync('formIds', []) as string[];
  }

  /** 同进程写入串行执行，失败后仍可继续同步。 */
  static enqueue(task: () => Promise<void>): Promise<void> {
    WidgetStore.pending = WidgetStore.pending.then(task).catch((e: Object): void => {
      hilog.error(0x0000, 'Widget', '卡片同步失败：%{public}s', String(e));
    });
    return WidgetStore.pending;
  }

  static saveId(context: common.Context, formId: string, remove: boolean): void {
    WidgetStore.enqueue(async (): Promise<void> => {
      const store: preferences.Preferences = WidgetStore.open(context);
      const ids: string[] = WidgetStore.ids(store);
      const index: number = ids.indexOf(formId);
      if (remove && index >= 0) { ids.splice(index, 1); }
      if (!remove && index < 0) { ids.push(formId); }
      store.putSync('formIds', ids);
      await store.flush();
    });
  }

  static async update(context: common.Context, formId: string): Promise<void> {
    const snapshot: WidgetSnapshot = WidgetStore.read(context);
    await formProvider.updateForm(formId, formBindingData.createFormBindingData(snapshot));
  }
}
