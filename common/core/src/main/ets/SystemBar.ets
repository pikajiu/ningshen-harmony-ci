import { window } from '@kit.ArkUI';

export async function applyStatusBar(context: Context, onDark: boolean): Promise<void> {
  try {
    const win: window.Window = await window.getLastWindow(context);
    await win.setWindowSystemBarProperties({
      statusBarContentColor: onDark ? '#FFFFFF' : '#2A2521'
    });
  } catch (e) {
    // 窗口切换期间设置失败时忽略，不影响页面显示
  }
}
