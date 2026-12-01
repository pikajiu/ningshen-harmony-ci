import { watchBreakpoint, isTablet } from '@ns/core';
import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';

const TAG: string = 'NingShen';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate<boolean>('darkMode',
      this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    this.handleFocusWant(want);
    hilog.info(0x0000, TAG, 'onCreate');
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.handleFocusWant(want);
  }

  private handleFocusWant(want: Want): void {
    if (want.parameters?.['target'] === 'focus') {
      AppStorage.setOrCreate<boolean>('pendingFocus', true);
    }
  }

  onConfigurationUpdate(config: Configuration): void {
    AppStorage.setOrCreate<boolean>('darkMode',
      config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.getMainWindow().then((win: window.Window): void => {
      watchBreakpoint(win, this.context);
      const orientation: window.Orientation = isTablet() ?
        window.Orientation.AUTO_ROTATION_RESTRICTED : window.Orientation.PORTRAIT;
      win.setPreferredOrientation(orientation).catch((e: Object): void => {
        hilog.error(0x0000, TAG, '设置窗口旋转策略失败：%{public}s', String(e));
      });
    }).catch((e: Object): void => {
      hilog.error(0x0000, TAG, '获取主窗口失败：%{public}s', String(e));
    });
    windowStage.loadContent('pages/Index', (err: BusinessError): void => {
      if (err.code) {
        hilog.error(0x0000, TAG, 'loadContent failed: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(0x0000, TAG, 'loadContent ok');
    });
  }

  onForeground(): void {
    hilog.info(0x0000, TAG, 'onForeground');
  }

  onBackground(): void {
    // 专注中切到后台会在专注页里处理（记一次“切屏”）
    hilog.info(0x0000, TAG, 'onBackground');
  }
}
