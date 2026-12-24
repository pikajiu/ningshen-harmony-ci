import { common } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

export const WIDE_LAYOUT_KEY: string = 'wideLayout';
/** 平板竖屏：宽度够放侧栏，但高大于宽，页面改为上下排列 */
export const TALL_LAYOUT_KEY: string = 'tallLayout';

export const BREAKPOINT_KEY: string = 'breakpoint';
export const BREAKPOINT_SM: string = 'sm';
export const BREAKPOINT_MD: string = 'md';
export const BREAKPOINT_LG: string = 'lg';

export function breakpointOf(widthVp: number): string {
  return widthVp < 600 ? BREAKPOINT_SM : (widthVp < 840 ? BREAKPOINT_MD : BREAKPOINT_LG);
}

export function isTablet(): boolean {
  return deviceInfo.deviceType === 'tablet';
}

export function watchBreakpoint(win: window.Window, ctx: common.UIAbilityContext): void {
  if (!AppStorage.has(BREAKPOINT_KEY)) {
    AppStorage.setOrCreate<string>(BREAKPOINT_KEY, BREAKPOINT_SM);
  }
  if (!AppStorage.has(WIDE_LAYOUT_KEY)) {
    AppStorage.setOrCreate<boolean>(WIDE_LAYOUT_KEY, false);
  }
  if (!AppStorage.has(TALL_LAYOUT_KEY)) {
    AppStorage.setOrCreate<boolean>(TALL_LAYOUT_KEY, false);
  }
  const update: (densityOverride?: number) => void = (densityOverride?: number): void => {
    try {
      // 窗口尺寸变化时读取当前密度；显示大小变化时使用系统回调提供的新密度。
      const density: number = densityOverride !== undefined && densityOverride > 0 ?
        densityOverride : display.getDefaultDisplaySync().densityPixels;
      if (density > 0) {
        const rect: window.Rect = win.getWindowProperties().windowRect;
        const widthVp: number = rect.width / density;
        const heightVp: number = rect.height / density;
        AppStorage.setOrCreate<string>(BREAKPOINT_KEY, breakpointOf(widthVp));
        AppStorage.setOrCreate<boolean>(WIDE_LAYOUT_KEY, widthVp >= 1000 && widthVp > heightVp);
        AppStorage.setOrCreate<boolean>(TALL_LAYOUT_KEY, widthVp >= 840 && heightVp >= widthVp);
      }
    } catch (e) {
      hilog.error(0x0000, 'Breakpoint', '更新窗口断点失败：%{public}s', String(e));
    }
  };
  update();
  try {
    // 不依赖回调尺寸的单位，统一读取 windowRect 的像素宽度。
    win.on('windowSizeChange', (_size: window.Size): void => {
      update();
    });
  } catch (e) {
    hilog.error(0x0000, 'Breakpoint', '监听窗口尺寸失败：%{public}s', String(e));
  }
  try {
    // 系统显示缩放会改变 px 到 vp 的换算，即使窗口 px 尺寸不变也可能跨越断点。
    win.on('systemDensityChange', (density: number): void => {
      update(density);
    });
  } catch (e) {
    hilog.error(0x0000, 'Breakpoint', '监听系统显示大小失败：%{public}s', String(e));
  }
}
