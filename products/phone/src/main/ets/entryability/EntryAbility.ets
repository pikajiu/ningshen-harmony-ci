import { watchBreakpoint, isTablet } from '@ns/core';
import { parseCompanionDeepLink } from '@ns/data';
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
    const validSounds: string[] = ['off', 'rain', 'wind', 'stream', 'ocean', 'fire', 'brown'];
    const uri: string = want.uri ?? '';

    // 联网共修（案前同桌）深链与卡片入口
    if (want.parameters?.['target'] === 'companion' ||
      uri.startsWith('ningshen://companion') ||
      uri.startsWith('https://ningshen.drcn.agconnect.link/companion')) {
      const inviteCode: string = parseCompanionDeepLink(uri);
      if (inviteCode.length === 6) {
        AppStorage.setOrCreate<string>('pendingCompanionCode', inviteCode);
      }
      AppStorage.setOrCreate<boolean>('pendingCompanion', true);
      return;
    }

    let shouldFocus: boolean = want.parameters?.['target'] === 'focus';

    // 支持 App Linking (https://ningshen.drcn.agconnect.link/...) 与自定义深链 (ningshen://focus?minutes=25&sound=rain)
    if (uri.startsWith('ningshen://focus') || uri.startsWith('https://ningshen.drcn.agconnect.link')) {
      shouldFocus = true;
      const queryIdx: number = uri.indexOf('?');
      if (queryIdx >= 0) {
        const pairs: string[] = uri.slice(queryIdx + 1).split('&');
        for (let i: number = 0; i < pairs.length; i++) {
          const kv: string[] = pairs[i].split('=');
          const key: string = kv[0] ?? '';
          const val: string = kv[1] ? decodeURIComponent(kv[1]) : '';
          if (key === 'minutes') {
            const mins: number = Math.round(Number(val));
            if (Number.isFinite(mins) && mins >= 5 && mins <= 120) {
              AppStorage.setOrCreate<number>('pomodoroMinutes', mins);
            }
          } else if (key === 'sound' && validSounds.indexOf(val) >= 0) {
            AppStorage.setOrCreate<string>('whiteNoise', val);
          }
        }
      }
    }

    // 支持意图框架 / 外部 Want 参数传入专注时长与白噪音
    const paramMinutes: Object | undefined = want.parameters?.['minutes'];
    if (typeof paramMinutes === 'number' && Number.isFinite(paramMinutes)) {
      const mins: number = Math.round(paramMinutes);
      if (mins >= 5 && mins <= 120) {
        AppStorage.setOrCreate<number>('pomodoroMinutes', mins);
        shouldFocus = true;
      }
    }
    const paramSound: Object | undefined = want.parameters?.['sound'];
    if (typeof paramSound === 'string' && validSounds.indexOf(paramSound) >= 0) {
      AppStorage.setOrCreate<string>('whiteNoise', paramSound);
      shouldFocus = true;
    }

    if (shouldFocus) {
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
