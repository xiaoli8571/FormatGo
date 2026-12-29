import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';

/** JPEG + 尺寸信息（用于图片转 PDF） */
export interface JpegInfo {
  bytes: ArrayBuffer;
  width: number;
  height: number;
}

/**
 * 图片转换：ImageSource 解码 + ImagePacker 编码（png / jpg / webp）
 */
export class ImageConverter {
  static async convertToBytes(uri: string, targetExt: string): Promise<ArrayBuffer> {
    const file: fileIo.File = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const src: image.ImageSource = image.createImageSource(file.fd);
      try {
        const pm: image.PixelMap = await src.createPixelMap();
        try {
          const packer: image.ImagePacker = image.createImagePacker();
          try {
            const options: image.PackingOption = {
              format: ImageConverter.formatFor(targetExt),
              quality: targetExt === 'png' ? 100 : 92
            };
            return await packer.packing(pm, options);
          } finally {
            await packer.release();
          }
        } finally {
          await pm.release();
        }
      } finally {
        await src.release();
      }
    } finally {
      await fileIo.close(file);
    }
  }

  /** 解码后重编码为 JPEG，返回字节与尺寸（供 PDF 嵌入） */
  static convertToJpegInfo(uri: string): Promise<JpegInfo> {
    const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    const src = image.createImageSource(file.fd);
    return src.createPixelMap().then((pm: image.PixelMap) => {
      const info = pm.getImageInfoSync();
      const w = info.size.width;
      const h = info.size.height;
      const packer = image.createImagePacker();
      return packer.packing(pm, { format: 'image/jpeg', quality: 92 }).then((out: ArrayBuffer) => {
        packer.release();
        pm.release();
        fileIo.closeSync(file);
        const jpegInfo: JpegInfo = { bytes: out, width: w, height: h };
        return jpegInfo;
      }).catch((e: Error) => {
        packer.release();
        pm.release();
        fileIo.closeSync(file);
        throw e;
      });
    }).catch((e: Error) => {
      src.release();
      fileIo.closeSync(file);
      throw e;
    });
  }

  private static formatFor(targetExt: string): string {
    if (targetExt === 'png') {
      return 'image/png';
    }
    if (targetExt === 'webp') {
      return 'image/webp';
    }
    return 'image/jpeg';
  }
}
