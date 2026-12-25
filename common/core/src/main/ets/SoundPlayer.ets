import { media } from '@kit.MediaKit';
import { audio } from '@kit.AudioKit';
import { avSession } from '@kit.AVSessionKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { common, wantAgent, WantAgent } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { resourceManager } from '@kit.LocalizationKit';

/** 每次播放独立持有描述符，释放播放器后再关闭文件。 */
class SoundTask {
  private context: Context;
  private onReleased: () => void;
  private path: string;
  private looping: boolean;
  private volume: number;
  private closed: boolean = false;
  private opened: boolean = false;
  private player: Promise<media.AVPlayer>;
  private loading: Promise<void> = Promise.resolve();
  private cleanup: Promise<void> | undefined = undefined;

  constructor(context: Context, path: string, looping: boolean, volume: number, onReleased: () => void) {
    this.onReleased = onReleased;
    this.context = context;
    this.path = path;
    this.looping = looping;
    this.volume = volume;
    this.player = media.createAVPlayer();
  }

  start(): void {
    this.loading = this.initialize();
  }

  private async initialize(): Promise<void> {
    try {
      const player: media.AVPlayer = await this.player;
      if (this.closed) {
        return;
      }
      player.on('error', (error: BusinessError) => {
        hilog.warn(0x0000, 'SoundPlayer', '播放错误：%{public}d', error.code);
        this.release();
      });
      player.on('audioInterrupt', (event: audio.InterruptEvent) => {
        if (event.eventType === audio.InterruptType.INTERRUPT_TYPE_BEGIN) {
          // 被打断后停止，避免在其他音频结束时意外恢复。
          this.release();
        }
      });
      player.on('stateChange', (state: string) => {
        this.changeState(player, state);
      });
      const descriptor: resourceManager.RawFileDescriptor = await this.context.resourceManager.getRawFd(this.path);
      this.opened = true;
      if (this.closed) {
        return;
      }
      player.fdSrc = { fd: descriptor.fd, offset: descriptor.offset, length: descriptor.length };
    } catch (e) {
      hilog.warn(0x0000, 'SoundPlayer', '音频不可用，跳过播放');
      this.release();
    }
  }

  private async changeState(player: media.AVPlayer, state: string): Promise<void> {
    if (this.closed) {
      return;
    }
    try {
      if (state === 'initialized') {
        player.audioRendererInfo = {
          usage: this.looping ? audio.StreamUsage.STREAM_USAGE_MUSIC :
            audio.StreamUsage.STREAM_USAGE_NOTIFICATION,
          rendererFlags: 0
        };
        // TODO：确认设备静音模式下的提示音表现，通知音量由系统管理。
        await player.prepare();
      } else if (state === 'prepared') {
        player.loop = this.looping;
        player.setVolume(this.volume);
        await player.play();
      } else if (state === 'completed') {
        this.release();
      }
    } catch (e) {
      hilog.warn(0x0000, 'SoundPlayer', '音频状态切换失败');
      this.release();
    }
  }

  release(): Promise<void> {
    if (this.cleanup !== undefined) {
      return this.cleanup;
    }
    this.closed = true;
    this.cleanup = this.dispose();
    return this.cleanup;
  }

  private async dispose(): Promise<void> {
    await this.loading;
    try {
      const player: media.AVPlayer = await this.player;
      await player.release();
    } catch (e) {
      hilog.warn(0x0000, 'SoundPlayer', '释放音频播放器失败');
    } finally {
      if (this.opened) {
        this.opened = false;
        try {
          await this.context.resourceManager.closeRawFd(this.path);
        } catch (e) {
          hilog.warn(0x0000, 'SoundPlayer', '关闭音频文件失败');
        }
      }
      this.onReleased();
    }
  }
}

export class SoundPlayer {
  private static readonly NOISE_KEYS: string[] = ['off', 'rain', 'wind', 'stream', 'ocean', 'fire', 'brown'];
  private static noise: SoundTask | undefined = undefined;
  private static tasks: SoundTask[] = [];
  private static noiseWork: Promise<void> = Promise.resolve();
  private static noiseVersion: number = 0;
  private static bgSession: avSession.AVSession | undefined = undefined;
  private static bgRunning: boolean = false;
  private static bgStopTimer: number = -1;
  private static bgContext: Context | undefined = undefined;
  private static bgQueue: Promise<void> = Promise.resolve();
  private static bgVersion: number = 0;

  static noiseLabel(kind: string, offLabel: string = '关'): string {
    if (kind === 'rain') { return '细雨'; }
    if (kind === 'wind') { return '风铃'; }
    if (kind === 'stream') { return '山间溪流'; }
    if (kind === 'ocean') { return '夜海潮汐'; }
    if (kind === 'fire') { return '围炉柴火'; }
    if (kind === 'brown') { return '温润棕噪'; }
    return offLabel;
  }

  static nextNoise(kind: string): string {
    const index: number = SoundPlayer.NOISE_KEYS.indexOf(kind);
    if (index < 0) {
      return 'rain';
    }
    return SoundPlayer.NOISE_KEYS[(index + 1) % SoundPlayer.NOISE_KEYS.length];
  }

  private static noisePath(kind: string): string | undefined {
    if (kind === 'rain' || kind === 'wind' || kind === 'stream' ||
      kind === 'ocean' || kind === 'fire' || kind === 'brown') {
      return `sounds/ambient_${kind}.wav`;
    }
    return undefined;
  }

  private static noiseVolume(kind: string): number {
    if (kind === 'rain' || kind === 'wind') {
      return 0.55;
    }
    return 0.42;
  }

  static playChime(context: Context): void {
    try {
      if (AppStorage.get<boolean>('chimeEnabled') === true) {
        SoundPlayer.launch(context, 'sounds/chime.mp3', false, 0.6);
      }
    } catch (e) {
      hilog.warn(0x0000, 'SoundPlayer', '提示音不可用');
    }
  }

  static startNoise(context: Context, kind: string): void {
    SoundPlayer.stopNoise();
    const path: string | undefined = SoundPlayer.noisePath(kind);
    if (path === undefined) {
      return;
    }
    const volume: number = SoundPlayer.noiseVolume(kind);
    const version: number = SoundPlayer.noiseVersion;
    SoundPlayer.noiseWork = SoundPlayer.noiseWork.then(() => {
      if (version === SoundPlayer.noiseVersion) {
        SoundPlayer.noise = SoundPlayer.launch(context, path, true, volume);
      }
    }).catch(() => {
      hilog.warn(0x0000, 'SoundPlayer', '白噪声不可用');
    });
  }

  static stopNoise(): void {
    SoundPlayer.clearBgStopTimer();
    SoundPlayer.noiseVersion++;
    const task: SoundTask | undefined = SoundPlayer.noise;
    SoundPlayer.noise = undefined;
    if (task !== undefined) {
      const released: Promise<void> = task.release();
      SoundPlayer.noiseWork = SoundPlayer.noiseWork.then(() => released);
    }
  }

  /** 熄屏白噪音保活：申请音频后台长时任务并激活媒体会话，支持到点自动停播释放。 */
  static startBackgroundAudio(context: Context, stopAfterSeconds: number = 0): Promise<void> {
    SoundPlayer.clearBgStopTimer();
    const version: number = ++SoundPlayer.bgVersion;
    SoundPlayer.bgContext = context;
    const operation: Promise<void> = SoundPlayer.bgQueue.then(async (): Promise<void> => {
      if (version !== SoundPlayer.bgVersion) {
        return;
      }
      await SoundPlayer.performStartBackgroundAudio(context, stopAfterSeconds, version);
    }).catch((e: Object): void => {
      hilog.warn(0x0000, 'SoundPlayer', '后台音频启动队列异常：%{public}s', String(e));
    });
    SoundPlayer.bgQueue = operation;
    return operation;
  }

  private static async performStartBackgroundAudio(
    context: Context,
    stopAfterSeconds: number,
    version: number
  ): Promise<void> {
    try {
      if (SoundPlayer.bgSession === undefined) {
        const session: avSession.AVSession = await avSession.createAVSession(context, 'ningshen_noise', 'audio');
        await session.setAVMetadata({
          assetId: 'ningshen_ambient',
          title: '凝神白噪音',
          artist: '凝神'
        });
        await session.activate();
        SoundPlayer.bgSession = session;
      }
      if (!SoundPlayer.bgRunning) {
        const uiContext: common.UIAbilityContext = context as common.UIAbilityContext;
        const info: wantAgent.WantAgentInfo = {
          wants: [{
            bundleName: uiContext.abilityInfo.bundleName,
            abilityName: uiContext.abilityInfo.name
          }],
          actionType: wantAgent.OperationType.START_ABILITY,
          requestCode: 0,
          actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
        };
        const agent: WantAgent = await wantAgent.getWantAgent(info);
        await backgroundTaskManager.startBackgroundRunning(
          uiContext,
          backgroundTaskManager.BackgroundMode.AUDIO_PLAYBACK,
          agent
        );
        SoundPlayer.bgRunning = true;
      }
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.warn(0x0000, 'SoundPlayer', '启动后台音频任务失败：%{public}d', err.code);
    }
    if (stopAfterSeconds > 0 && version === SoundPlayer.bgVersion) {
      const delayMs: number = Math.max(1000, Math.ceil(stopAfterSeconds * 1000));
      SoundPlayer.bgStopTimer = setTimeout((): void => {
        SoundPlayer.bgStopTimer = -1;
        SoundPlayer.stopNoise();
        const ctx: Context | undefined = SoundPlayer.bgContext;
        if (ctx !== undefined) {
          SoundPlayer.stopBackgroundAudio(ctx);
        }
      }, delayMs);
    }
  }

  /** 结束后台音频长时任务并释放媒体会话。 */
  static stopBackgroundAudio(context: Context): Promise<void> {
    SoundPlayer.clearBgStopTimer();
    SoundPlayer.bgVersion++;
    const operation: Promise<void> = SoundPlayer.bgQueue.then(async (): Promise<void> => {
      await SoundPlayer.performStopBackgroundAudio(context);
    }).catch((e: Object): void => {
      hilog.warn(0x0000, 'SoundPlayer', '后台音频停止队列异常：%{public}s', String(e));
    });
    SoundPlayer.bgQueue = operation;
    return operation;
  }

  private static async performStopBackgroundAudio(context: Context): Promise<void> {
    SoundPlayer.clearBgStopTimer();
    if (SoundPlayer.bgRunning) {
      SoundPlayer.bgRunning = false;
      try {
        await backgroundTaskManager.stopBackgroundRunning(context as common.UIAbilityContext);
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.warn(0x0000, 'SoundPlayer', '停止后台音频任务失败：%{public}d', err.code);
      }
    }
    const session: avSession.AVSession | undefined = SoundPlayer.bgSession;
    SoundPlayer.bgSession = undefined;
    if (session !== undefined) {
      try {
        await session.destroy();
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.warn(0x0000, 'SoundPlayer', '释放媒体会话失败：%{public}d', err.code);
      }
    }
  }

  private static clearBgStopTimer(): void {
    if (SoundPlayer.bgStopTimer !== -1) {
      clearTimeout(SoundPlayer.bgStopTimer);
      SoundPlayer.bgStopTimer = -1;
    }
  }

  static async releaseAll(): Promise<void> {
    SoundPlayer.stopNoise();
    const tasks: SoundTask[] = SoundPlayer.tasks.slice();
    for (const task of tasks) {
      await task.release();
    }
    await SoundPlayer.noiseWork;
  }

  private static launch(context: Context, path: string, looping: boolean, volume: number): SoundTask {
    const task: SoundTask = new SoundTask(context, path, looping, volume, () => {
      SoundPlayer.tasks = SoundPlayer.tasks.filter((item: SoundTask) => item !== task);
      if (SoundPlayer.noise === task) {
        SoundPlayer.noise = undefined;
      }
    });
    SoundPlayer.tasks.push(task);
    task.start();
    return task;
  }
}
