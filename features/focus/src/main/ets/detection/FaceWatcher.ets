import { display } from '@kit.ArkUI';
import { abilityAccessCtrl } from '@kit.AbilityKit';
import { camera } from '@kit.CameraKit';
import { image } from '@kit.ImageKit';
import { faceDetector } from '@kit.CoreVisionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PresenceSource, PresenceListener, PresenceSample, PresenceStartResult } from './PresenceTypes';

/** 仅在内存中分析预览帧，不展示预览、不保存或上传图像。 */
export class FaceWatcher implements PresenceSource {
  private receiver: image.ImageReceiver | undefined = undefined;
  private session: camera.PhotoSession | undefined = undefined;
  private input: camera.CameraInput | undefined = undefined;
  private output: camera.PreviewOutput | undefined = undefined;
  private listener: PresenceListener | undefined = undefined;
  private sample: PresenceSample | undefined = undefined;
  private rgba: boolean = false;
  private profilesLogged: boolean = false;
  private width: number = 0;
  private height: number = 0;
  private orientation: number = 0;
  private active: boolean = false;
  private busy: boolean = false;
  private detectorTouched: boolean = false;
  private lastAnalysis: number = 0;
  private frameTasks: Promise<void>[] = [];
  private lifecycle: Promise<void> = Promise.resolve();

  // 串行处理启动与停止，避免权限弹窗或相机初始化期间发生资源竞争。
  start(context: Context, listener: PresenceListener): Promise<PresenceStartResult> {
    const result: Promise<PresenceStartResult> = this.lifecycle.then((): Promise<PresenceStartResult> => {
      return this.startInternal(context, listener);
    });
    this.lifecycle = result.then((): void => {});
    return result;
  }

  stop(): Promise<void> {
    const result: Promise<void> = this.lifecycle.then((): Promise<void> => this.cleanup());
    this.lifecycle = result;
    return result;
  }

  latest(): PresenceSample | undefined {
    return this.sample;
  }

  private async startInternal(context: Context, listener: PresenceListener): Promise<PresenceStartResult> {
    await this.cleanup();
    this.sample = undefined;
    this.lastAnalysis = 0;
    try {
      const status: abilityAccessCtrl.GrantStatus = await abilityAccessCtrl.createAtManager()
        .checkAccessToken(context.applicationInfo.accessTokenId, 'ohos.permission.CAMERA');
      if (status !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        return 'denied';
      }
      const manager: camera.CameraManager = camera.getCameraManager(context);
      const devices: camera.CameraDevice[] = manager.getSupportedCameras();
      if (devices.length === 0) {
        return 'no_camera';
      }
      let device: camera.CameraDevice = devices[0];
      for (let i: number = 0; i < devices.length; i++) {
        if (devices[i].cameraPosition === camera.CameraPosition.CAMERA_POSITION_FRONT) {
          device = devices[i];
          break;
        }
      }
      const capability: camera.CameraOutputCapability =
        manager.getSupportedOutputCapability(device, camera.SceneMode.NORMAL_PHOTO);
      if (!this.profilesLogged) {
        this.profilesLogged = true;
        for (let i: number = 0; i < capability.previewProfiles.length; i++) {
          const available: camera.Profile = capability.previewProfiles[i];
          hilog.info(0x0000, 'FaceWatcher', '预览配置：format=%{public}d %{public}dx%{public}d',
            available.format, available.size.width, available.size.height);
        }
      }
      const profile: camera.Profile | undefined = this.chooseProfile(capability.previewProfiles);
      if (profile === undefined) {
        hilog.error(0x0000, 'FaceWatcher', '没有可用的半平面预览配置');
        return 'error';
      }
      this.rgba = profile.format === camera.CameraFormat.CAMERA_FORMAT_RGBA_8888;
      this.width = profile.size.width;
      this.height = profile.size.height;
      this.orientation = device.cameraOrientation;
      this.detectorTouched = true;
      await faceDetector.init();
      // 接收器的尺寸和格式由预览生产端配置决定，此处按接口要求传入。
      const receiver: image.ImageReceiver = image.createImageReceiver(
        { width: this.width, height: this.height }, image.ImageFormat.JPEG, 8);
      this.receiver = receiver;
      const surfaceId: string = await receiver.getReceivingSurfaceId();
      this.output = manager.createPreviewOutput(profile, surfaceId);
      this.input = manager.createCameraInput(device);
      await this.input.open();
      this.session = manager.createSession(camera.SceneMode.NORMAL_PHOTO) as camera.PhotoSession;
      this.session.beginConfig();
      this.session.addInput(this.input);
      this.session.addOutput(this.output);
      await this.session.commitConfig();
      this.listener = listener;
      this.active = true;
      receiver.on('imageArrival', (): void => this.onArrival(receiver));
      await this.session.start();
      return 'ok';
    } catch (e) {
      this.logError('启动失败', e as BusinessError);
      await this.cleanup();
      return 'error';
    }
  }

  private chooseProfile(profiles: camera.Profile[]): camera.Profile | undefined {
    const yuv: camera.Profile | undefined = this.chooseFormat(profiles,
      camera.CameraFormat.CAMERA_FORMAT_YUV_420_SP);
    return yuv ?? this.chooseFormat(profiles, camera.CameraFormat.CAMERA_FORMAT_RGBA_8888);
  }

  private chooseFormat(profiles: camera.Profile[], format: camera.CameraFormat): camera.Profile | undefined {
    let smallest: camera.Profile | undefined = undefined;
    let preferred: camera.Profile | undefined = undefined;
    for (let i: number = 0; i < profiles.length; i++) {
      const candidate: camera.Profile = profiles[i];
      if (candidate.format !== format) {
        continue;
      }
      const area: number = candidate.size.width * candidate.size.height;
      if (smallest === undefined || area < smallest.size.width * smallest.size.height) {
        smallest = candidate;
      }
      if (candidate.size.width >= 640 &&
        (preferred === undefined || area < preferred.size.width * preferred.size.height)) {
        preferred = candidate;
      }
    }
    return preferred === undefined ? smallest : preferred;
  }

  private onArrival(receiver: image.ImageReceiver): void {
    if (!this.active) {
      return;
    }
    const now: number = Date.now();
    const analyse: boolean = this.active && !this.busy && now - this.lastAnalysis >= 800;
    if (analyse) {
      this.busy = true;
      this.lastAnalysis = now;
    }
    const task: Promise<void> = this.consume(receiver, analyse, now);
    this.frameTasks.push(task);
    task.then((): void => {
      const index: number = this.frameTasks.indexOf(task);
      if (index >= 0) {
        this.frameTasks.splice(index, 1);
      }
    });
  }

  private async consume(receiver: image.ImageReceiver, analyse: boolean, timestamp: number): Promise<void> {
    let img: image.Image | undefined = undefined;
    let pixelMap: image.PixelMap | undefined = undefined;
    try {
      img = await receiver.readNextImage();
      if (!analyse || !this.active) {
        return;
      }
      const component: image.Component = await img.getComponent(image.ComponentType.JPEG);
      const buffer: ArrayBuffer = this.rgba ? this.copyRGBA(component.byteBuffer, component.rowStride) :
        this.copyNV21(component.byteBuffer, component.rowStride);
      // 复制后立即归还相机缓冲区，后续转换和检测不占用缓冲队列。
      const captured: image.Image = img;
      img = undefined;
      await captured.release();
      if (!this.active) {
        return;
      }
      pixelMap = await image.createPixelMap(buffer, {
        size: { width: this.width, height: this.height },
        srcPixelFormat: this.rgba ? image.PixelMapFormat.RGBA_8888 : image.PixelMapFormat.NV21,
        pixelFormat: image.PixelMapFormat.RGBA_8888,
        editable: true
      });
      let rotation: number = this.orientation;
      try {
        // 前置摄像头补偿屏幕旋转，读取失败则保留原来的角度。
        const displayRotationDeg: number = display.getDefaultDisplaySync().rotation * 90;
        rotation = (this.orientation + displayRotationDeg) % 360;
      } catch (e) {
        hilog.error(0x0000, 'Focus', '读取显示旋转失败：%{public}s', String(e));
      }
      if (rotation !== 0) {
        await pixelMap.rotate(rotation);
      }
      const sample: PresenceSample = await this.detectSample(pixelMap, timestamp);
      if (this.active) {
        this.sample = sample;
        const listener: PresenceListener | undefined = this.listener;
        if (listener !== undefined) {
          listener(sample);
        }
      }
    } catch (e) {
      this.logError('分析预览帧失败', e as BusinessError);
    } finally {
      if (img !== undefined) {
        const remaining: image.Image = img;
        await this.safely('释放图像失败', async (): Promise<void> => { await remaining.release(); });
      }
      if (pixelMap !== undefined) {
        const remainingMap: image.PixelMap = pixelMap;
        await this.safely('释放像素图失败', async (): Promise<void> => { await remainingMap.release(); });
      }
      if (analyse) {
        this.busy = false;
      }
    }
  }

  private copyRGBA(buffer: ArrayBuffer, rowStride: number): ArrayBuffer {
    const rowBytes: number = this.width * 4;
    if (rowStride < rowBytes || buffer.byteLength < rowStride * (this.height - 1) + rowBytes) {
      throw new Error('RGBA 预览帧行跨度无效');
    }
    const source: Uint8Array = new Uint8Array(buffer);
    const packed: Uint8Array = new Uint8Array(rowBytes * this.height);
    // 去掉每行填充字节，保持 RGBA 像素顺序。
    for (let row: number = 0; row < this.height; row++) {
      packed.set(source.subarray(row * rowStride, row * rowStride + rowBytes), row * rowBytes);
    }
    return packed.buffer;
  }

  private copyNV21(buffer: ArrayBuffer, rowStride: number): ArrayBuffer {
    const rows: number = this.height + this.height / 2;
    // 最后一行后面不一定有填充字节，所以只要求“前 rows-1 行完整 + 最后一行的有效宽度”
    if (rowStride < this.width || this.width % 2 !== 0 || this.height % 2 !== 0 ||
      buffer.byteLength < rowStride * (rows - 1) + this.width) {
      throw new Error('预览帧尺寸或行跨度无效');
    }
    const source: Uint8Array = new Uint8Array(buffer);
    const packed: Uint8Array = new Uint8Array(this.width * rows);
    // 依次复制亮度平面及交错色度平面，每行仅保留有效宽度。
    for (let row: number = 0; row < rows; row++) {
      packed.set(source.subarray(row * rowStride, row * rowStride + this.width), row * this.width);
    }
    return packed.buffer;
  }

  private async detectSample(pixelMap: image.PixelMap, timestamp: number): Promise<PresenceSample> {
    // 人脸返回字段集中在此处；首次编译需核对官方接口中的数组及姿态字段。
    const faces = await faceDetector.detect({ pixelMap: pixelMap });
    return { present: faces.length > 0, yaw: faces.length > 0 ? faces[0].pose.yaw : 0,
      timestamp: timestamp };
  }

  private async cleanup(): Promise<void> {
    this.active = false;
    this.listener = undefined;
    const receiver: image.ImageReceiver | undefined = this.receiver;
    const session: camera.PhotoSession | undefined = this.session;
    const input: camera.CameraInput | undefined = this.input;
    const output: camera.PreviewOutput | undefined = this.output;
    this.receiver = undefined;
    this.session = undefined;
    this.input = undefined;
    this.output = undefined;
    // API 12 通过释放接收器清理监听；停机后忽略新帧。
    // 等待读取、检测和图像释放完成后，再销毁接收器与检测器。
    await Promise.all(this.frameTasks);
    this.frameTasks = [];
    if (session !== undefined) {
      await this.safely('停止会话失败', async (): Promise<void> => { await session.stop(); });
      await this.safely('释放会话失败', async (): Promise<void> => { await session.release(); });
    }
    if (input !== undefined) {
      await this.safely('关闭相机失败', async (): Promise<void> => { await input.close(); });
    }
    if (output !== undefined) {
      await this.safely('释放预览输出失败', async (): Promise<void> => { await output.release(); });
    }
    if (receiver !== undefined) {
      await this.safely('释放接收器失败', async (): Promise<void> => { await receiver.release(); });
    }
    if (this.detectorTouched) {
      this.detectorTouched = false;
      await this.safely('释放人脸检测器失败', async (): Promise<void> => { await faceDetector.release(); });
    }
    this.busy = false;
  }

  private async safely(message: string, operation: () => Promise<void>): Promise<void> {
    try {
      await operation();
    } catch (e) {
      this.logError(message, e as BusinessError);
    }
  }

  private logError(message: string, err: BusinessError): void {
    hilog.error(0x0000, 'FaceWatcher', '%{public}s：%{public}d %{public}s', message, err.code, err.message);
  }
}
