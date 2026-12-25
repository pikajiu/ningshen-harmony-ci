import { InsightIntentExecutor, insightIntent } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'NingShenIntent';
const VALID_SOUNDS: string[] = ['off', 'rain', 'wind', 'stream', 'ocean', 'fire', 'brown'];

export default class InsightIntentExecutorImpl extends InsightIntentExecutor {
  onExecuteInUIAbilityForegroundMode(
    name: string,
    param: Record<string, Object>,
    pageLoader: window.WindowStage
  ): Promise<insightIntent.ExecuteResult> {
    if (name === 'StartFocus') {
      const minutesVal: Object | undefined = param['minutes'];
      if (typeof minutesVal === 'number' && Number.isFinite(minutesVal)) {
        const mins: number = Math.round(minutesVal);
        if (mins >= 5 && mins <= 120) {
          AppStorage.setOrCreate<number>('pomodoroMinutes', mins);
        }
      }
      const soundVal: Object | undefined = param['sound'];
      if (typeof soundVal === 'string' && VALID_SOUNDS.indexOf(soundVal) >= 0) {
        AppStorage.setOrCreate<string>('whiteNoise', soundVal);
      }
      AppStorage.setOrCreate<boolean>('pendingFocus', true);
      hilog.info(0x0000, TAG, 'StartFocus intent executed');
      return new Promise<insightIntent.ExecuteResult>((resolve) => {
        pageLoader.loadContent('pages/Index', () => {
          const payload: Record<string, Object> = {};
          payload['status'] = 'started';
          const okResult: insightIntent.ExecuteResult = { code: 0, result: payload };
          resolve(okResult);
        });
      });
    }
    const errPayload: Record<string, Object> = {};
    errPayload['message'] = 'Unsupported intent';
    const errResult: insightIntent.ExecuteResult = { code: 404, result: errPayload };
    return Promise.resolve<insightIntent.ExecuteResult>(errResult);
  }
}
