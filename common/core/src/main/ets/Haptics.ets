import { vibrator } from '@kit.SensorServiceKit';

/** 震动不可用时不影响专注流程。 */
export class Haptics {
  static light(): void {
    Haptics.pulse();
  }

  static medium(): void {
    Haptics.pulse();
    setTimeout(() => Haptics.pulse(), 160);
  }

  private static pulse(): void {
    try {
      vibrator.startVibration({ type: 'time', duration: 40 }, { id: 0, usage: 'notification' })
        .catch(() => {});
    } catch (e) {
      // 无震动能力或权限时安静降级。
    }
  }
}
