import { common } from '@kit.AbilityKit';
import { componentSnapshot } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';

const closeFile = (file: fileIo.File | undefined): void => {
  if (file === undefined) {
    return;
  }
  try {
    fileIo.closeSync(file.fd);
  } catch (e) {
    hilog.error(0x0000, 'CardExport', 'Close file failed: %{public}s', String(e));
  }
};

const clearOldSnapshots = (cacheDir: string): void => {
  try {
    const names: string[] = fileIo.listFileSync(cacheDir);
    names.forEach((name: string): void => {
      if (name.startsWith('memory_card_') && name.endsWith('.png')) {
        try {
          fileIo.unlinkSync(`${cacheDir}/${name}`);
        } catch (e) {
          hilog.warn(0x0000, 'CardExport', 'Remove cached image failed: %{public}s', String(e));
        }
      }
    });
  } catch (e) {
    hilog.warn(0x0000, 'CardExport', 'List cached images failed: %{public}s', String(e));
  }
};

export const snapshotToFile = async (context: common.UIAbilityContext,
  componentId: string): Promise<string> => {
  let pixelMap: image.PixelMap | undefined = undefined;
  let packer: image.ImagePacker | undefined = undefined;
  let file: fileIo.File | undefined = undefined;
  try {
    pixelMap = await componentSnapshot.get(componentId, { scale: 2 });
    packer = image.createImagePacker();
    const buffer: ArrayBuffer = await packer.packing(pixelMap, { format: 'image/png', quality: 100 });
    clearOldSnapshots(context.cacheDir);
    const path: string = `${context.cacheDir}/memory_card_${Date.now()}.png`;
    file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    let written: number = 0;
    while (written < buffer.byteLength) {
      const count: number = fileIo.writeSync(file.fd, buffer.slice(written));
      if (count <= 0) {
        throw new Error('Unable to write memory card image');
      }
      written += count;
    }
    return path;
  } finally {
    closeFile(file);
    if (packer !== undefined) {
      try {
        await packer.release();
      } catch (e) {
        hilog.warn(0x0000, 'CardExport', 'Release packer failed: %{public}s', String(e));
      }
    }
    if (pixelMap !== undefined) {
      try {
        await pixelMap.release();
      } catch (e) {
        hilog.warn(0x0000, 'CardExport', 'Release PixelMap failed: %{public}s', String(e));
      }
    }
  }
};

// 只能在 SaveButton 回调结果为 SUCCESS 后调用，系统临时授权约 10 秒内有效。
export const saveToAlbum = async (context: common.UIAbilityContext, path: string): Promise<boolean> => {
  let helper: photoAccessHelper.PhotoAccessHelper | undefined = undefined;
  try {
    helper = photoAccessHelper.getPhotoAccessHelper(context);
    if (helper === undefined) {
      hilog.error(0x0000, 'CardExport', 'PhotoAccessHelper is undefined; check UIAbilityContext');
      return false;
    }
    const request: photoAccessHelper.MediaAssetChangeRequest =
      photoAccessHelper.MediaAssetChangeRequest.createImageAssetRequest(context, fileUri.getUriFromPath(path));
    await helper.applyChanges(request);
    return true;
  } catch (e) {
    hilog.error(0x0000, 'CardExport', 'Save to album failed: %{public}s', String(e));
    return false;
  } finally {
    if (helper !== undefined) {
      try {
        await helper.release();
      } catch (e) {
        hilog.warn(0x0000, 'CardExport', 'Release photo helper failed: %{public}s', String(e));
      }
    }
  }
};

export const share = async (context: common.UIAbilityContext, path: string): Promise<void> => {
  try {
    const data: systemShare.SharedData = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PNG,
      uri: fileUri.getUriFromPath(path),
      title: '凝神纪念卡'
    });
    const controller: systemShare.ShareController = new systemShare.ShareController(data);
    await controller.show(context, {
      previewMode: systemShare.SharePreviewMode.DETAIL,
      selectionMode: systemShare.SelectionMode.SINGLE
    });
  } catch (e) {
    hilog.error(0x0000, 'CardExport', 'Share failed: %{public}s', String(e));
  }
};

/** 分享今日打卡：纯文字，不需要生成图片 */
export const shareText = async (context: common.UIAbilityContext, text: string): Promise<void> => {
  try {
    const data: systemShare.SharedData = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,
      content: text,
      title: '凝神 · 今日打卡'
    });
    const controller: systemShare.ShareController = new systemShare.ShareController(data);
    await controller.show(context, {
      previewMode: systemShare.SharePreviewMode.DEFAULT,
      selectionMode: systemShare.SelectionMode.SINGLE
    });
  } catch (e) {
    hilog.error(0x0000, 'CardExport', 'Share text failed: %{public}s', String(e));
    throw e as Error;
  }
};
