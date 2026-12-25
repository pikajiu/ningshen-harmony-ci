import { common } from '@kit.AbilityKit';
import preferences from '@ohos.data.preferences';
import { formBindingData, formProvider } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys, todayKey } from '@ns/core';
import { tailsAt, tailThresholds } from '@ns/core';
import { WidgetSnapshot, WidgetStore } from './WidgetStore';

export class WidgetSync {
  static async push(context: common.Context): Promise<void> {
    const day: string = todayKey(new Date());
    const partnerUpdatedAt: number = AppStorage.get<number>(StateKeys.PARTNER_UPDATED_AT) ?? 0;
    const partnerStale: boolean = partnerUpdatedAt <= 0 || Date.now() - partnerUpdatedAt > 120000;
    const rawState: string = AppStorage.get<string>(StateKeys.PARTNER_STATE) ?? 'offline';
    const snapshot: WidgetSnapshot = {
      todayMinutes: AppStorage.get<string>(StateKeys.TODAY_DATE) === day ?
        AppStorage.get<number>(StateKeys.TODAY_MINUTES) ?? 0 : 0,
      tails: tailsAt(AppStorage.get<number>(StateKeys.PRACTICE_HOURS) ?? 0,
        tailThresholds(AppStorage.get<number>(StateKeys.GOAL_TOTAL_HOURS) ?? 500)),
      foxName: AppStorage.get<string>(StateKeys.FOX_NAME) ?? '阿凝',
      day: day,
      partnerPaired: AppStorage.get<boolean>(StateKeys.COMPANION_PAIRED) ?? false,
      partnerNickname: AppStorage.get<string>(StateKeys.PARTNER_NICKNAME) ?? '',
      partnerState: rawState === 'dormant' ? 'dormant' : (partnerStale ? 'offline' : rawState),
      partnerCoat: AppStorage.get<string>(StateKeys.PARTNER_COAT) ?? 'snow',
      partnerTails: AppStorage.get<number>(StateKeys.PARTNER_TAILS) ?? 1,
      partnerElapsed: partnerStale ? 0 : AppStorage.get<number>(StateKeys.PARTNER_ELAPSED) ?? 0,
      partnerUpdatedAt: partnerUpdatedAt,
      partnerStale: partnerStale,
      entitlementStatus: AppStorage.get<string>(StateKeys.COMPANION_ENTITLEMENT) ?? 'none'
    };
    await WidgetStore.enqueue(async (): Promise<void> => {
      const store: preferences.Preferences = WidgetStore.open(context);
      store.putSync('todayMinutes', snapshot.todayMinutes);
      store.putSync('tails', snapshot.tails);
      store.putSync('foxName', snapshot.foxName);
      store.putSync('day', snapshot.day);
      store.putSync('partnerPaired', snapshot.partnerPaired);
      store.putSync('partnerNickname', snapshot.partnerNickname);
      store.putSync('partnerState', snapshot.partnerState);
      store.putSync('partnerCoat', snapshot.partnerCoat);
      store.putSync('partnerTails', snapshot.partnerTails);
      store.putSync('partnerElapsed', snapshot.partnerElapsed);
      store.putSync('partnerUpdatedAt', snapshot.partnerUpdatedAt);
      store.putSync('entitlementStatus', snapshot.entitlementStatus);
      await store.flush();
      const ids: string[] = WidgetStore.ids(store);
      // 单张卡片失效时继续刷新其他卡片，保留其 ID。
      for (let i: number = 0; i < ids.length; i++) {
        try {
          await formProvider.updateForm(ids[i], formBindingData.createFormBindingData(snapshot));
        } catch (e) {
          hilog.error(0x0000, 'Widget', '卡片同步失败：%{public}s', String(e));
        }
      }
    });
  }
}
