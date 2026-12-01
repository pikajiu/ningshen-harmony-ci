import { media } from '@kit.MediaKit';
import { audio } from '@kit.AudioKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { resourceManager } from '@kit.LocalizationKit';

/** 每次播放独立持有描述符，释放播放器后再关闭文件。 */
class SoundTask {
  private context: Context;
  private onReleased: () => void;
  private path: string;
  private looping: boolean;
  private closed: boolean = false;
  private opened: boolean = false;
  private player: Promise<media.AVPlayer>;
  private loading: Promise<void> = Promise.resolve();
  private cleanup: Promise<void> | undefined = undefined;

  constructor(context: Context, name: string, looping: boolean, onReleased: () => void) {
    this.onReleased = onReleased;
    this.context = context;
    this.path = `sounds/${name}.mp3`;
    this.looping = looping;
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
        player.setVolume(this.looping ? 0.35 : 0.6);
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
  private static noise: SoundTask | undefined = undefined;
  private static tasks: SoundTask[] = [];
  private static noiseWork: Promise<void> = Promise.resolve();
  private static noiseVersion: number = 0;

  static playChime(context: Context): void {
    try {
      if (AppStorage.get<boolean>('chimeEnabled') === true) {
        SoundPlayer.launch(context, 'chime', false);
      }
    } catch (e) {
      hilog.warn(0x0000, 'SoundPlayer', '提示音不可用');
    }
  }

  static startNoise(context: Context, kind: string): void {
    SoundPlayer.stopNoise();
    if (kind !== 'rain' && kind !== 'pages' && kind !== 'wind') {
      return;
    }
    const version: number = SoundPlayer.noiseVersion;
    SoundPlayer.noiseWork = SoundPlayer.noiseWork.then(() => {
      if (version === SoundPlayer.noiseVersion) {
        SoundPlayer.noise = SoundPlayer.launch(context, kind, true);
      }
    }).catch(() => {
      hilog.warn(0x0000, 'SoundPlayer', '白噪声不可用');
    });
  }

  static stopNoise(): void {
    SoundPlayer.noiseVersion++;
    const task: SoundTask | undefined = SoundPlayer.noise;
    SoundPlayer.noise = undefined;
    if (task !== undefined) {
      const released: Promise<void> = task.release();
      SoundPlayer.noiseWork = SoundPlayer.noiseWork.then(() => released);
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

  private static launch(context: Context, name: string, looping: boolean): SoundTask {
    const task: SoundTask = new SoundTask(context, name, looping, () => {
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
