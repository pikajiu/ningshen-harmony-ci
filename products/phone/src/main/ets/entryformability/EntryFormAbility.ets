import { FormExtensionAbility, formBindingData } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { WidgetSnapshot, WidgetStore } from '@ns/data';
import { todayKey } from '@ns/core';
import { hilog } from '@kit.PerformanceAnalysisKit';

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const formId: string = String(want.parameters?.['ohos.extra.param.key.form_identity'] ?? '');
    if (formId.length > 0) { WidgetStore.saveId(this.context, formId, false); }
    try {
      return formBindingData.createFormBindingData(WidgetStore.read(this.context));
    } catch (e) {
      hilog.error(0x0000, 'Widget', '卡片同步失败：%{public}s', String(e));
      const snapshot: WidgetSnapshot = {
        todayMinutes: 0,
        tails: 1,
        foxName: '阿凝',
        day: todayKey(new Date()),
        partnerPaired: false,
        partnerNickname: '',
        partnerState: 'offline',
        partnerCoat: 'snow',
        partnerTails: 1,
        partnerElapsed: 0,
        partnerUpdatedAt: 0,
        partnerStale: true,
        entitlementStatus: 'none'
      };
      return formBindingData.createFormBindingData(snapshot);
    }
  }

  onUpdateForm(formId: string): void {
    // 每日 00:01 回调时重新读取，跨日显示零分钟。
    WidgetStore.enqueue(async (): Promise<void> => {
      await WidgetStore.update(this.context, formId);
    });
  }

  onRemoveForm(formId: string): void {
    WidgetStore.saveId(this.context, formId, true);
  }
}
