import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DEFAULT_BUNDLE_NAME: string = 'com.ningshen.app';
const TAG: string = 'SystemSettings';

/** 跳转至系统设置中的本应用详情/权限页 */
export async function openAppSettings(context: common.Context): Promise<boolean> {
  try {
    const uiContext: common.UIAbilityContext = context as common.UIAbilityContext;
    const bundleName: string = uiContext.abilityInfo?.bundleName ?? DEFAULT_BUNDLE_NAME;
    const want: Want = {
      bundleName: 'com.huawei.hmos.settings',
      abilityName: 'com.huawei.hmos.settings.MainAbility',
      uri: 'application_info_entry',
      parameters: { pushParams: bundleName }
    };
    await uiContext.startAbility(want);
    return true;
  } catch (e) {
    hilog.warn(0x0000, TAG, '打开应用设置失败：%{public}s', String(e));
    return false;
  }
}

/** 优先拉起华为应用市场撰写评价页，失败时回退到应用详情网页链接 */
export async function openAppGalleryReview(context: common.Context): Promise<boolean> {
  const uiContext: common.UIAbilityContext = context as common.UIAbilityContext;
  const bundleName: string = uiContext.abilityInfo?.bundleName ?? DEFAULT_BUNDLE_NAME;
  try {
    const want: Want = {
      action: 'ohos.want.action.appdetail',
      uri: `store://appgallery.huawei.com/app/detail?id=${bundleName}&action=write-review`
    };
    await uiContext.startAbility(want);
    return true;
  } catch (e) {
    hilog.warn(0x0000, TAG, '打开应用市场评价页失败，尝试网页回退：%{public}s', String(e));
  }
  try {
    await uiContext.openLink(`https://appgallery.huawei.com/app/detail?id=${bundleName}`, { appLinkingOnly: false });
    return true;
  } catch (e) {
    hilog.warn(0x0000, TAG, '打开应用市场网页回退失败：%{public}s', String(e));
    return false;
  }
}
