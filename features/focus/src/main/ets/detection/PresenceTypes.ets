/**
 * 摄像头检测模块与专注页之间的接口约定。
 * 检测模块（FaceWatcher.ets）实现 PresenceSource；专注页（pages/Focus.ets）只通过这里的类型使用它。
 */

/** 一次检测的结果 */
export interface PresenceSample {
  /** 画面里是否有人脸 */
  present: boolean;
  /** 人脸左右转动角度（度），看不到人脸时为 0 */
  yaw: number;
  /** 采样时间（毫秒时间戳） */
  timestamp: number;
}

/**
 * start() 的结果：
 * - ok：摄像头和检测都已启动
 * - denied：用户拒绝了摄像头权限
 * - no_camera：设备没有可用摄像头
 * - error：其他错误（此时专注页切到“仅计时”模式）
 */
export type PresenceStartResult = 'ok' | 'denied' | 'no_camera' | 'error';

export type PresenceListener = (sample: PresenceSample) => void;

export interface PresenceSource {
  /** 申请摄像头权限、打开前置摄像头、开始约每 0.8 秒检测一次 */
  start(context: Context, listener: PresenceListener): Promise<PresenceStartResult>;
  /** 暂停检测（切到后台时调用），摄像头资源要释放 */
  stop(): Promise<void>;
  /** 最近一次检测结果；还没有结果时返回 undefined */
  latest(): PresenceSample | undefined;
}
