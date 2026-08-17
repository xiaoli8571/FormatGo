import { media } from '@kit.MediaKit';
import { fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';

/**
 * 音视频转换：基于系统 AVTranscoder（输出 MP4/M4A 容器）
 * - 视频转码：H.264 → mp4
 * - 音频/视频提取音频：AAC → m4a
 */
export class MediaConverter {
  static transcode(srcUri: string, dstPath: string, audioOnly: boolean,
    onProgress: (p: number) => void): Promise<void> {
    const srcFile = fileIo.openSync(srcUri, fileIo.OpenMode.READ_ONLY);
    const stat = fileIo.statSync(srcFile.fd);
    const dstFile = fileIo.openSync(dstPath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);

    return media.createAVTranscoder().then((transcoder: media.AVTranscoder) => {
      return new Promise<void>((resolve, reject) => {
        let settled = false;

        const finish = (err?: BusinessError): void => {
          if (settled) {
            return;
          }
          settled = true;
          transcoder.release().then(() => {
            fileIo.closeSync(srcFile);
            fileIo.closeSync(dstFile);
            if (err !== undefined) {
              reject(err);
            } else {
              resolve();
            }
          }).catch(() => {
            fileIo.closeSync(srcFile);
            fileIo.closeSync(dstFile);
            if (err !== undefined) {
              reject(err);
            } else {
              resolve();
            }
          });
        };

        transcoder.on('progressUpdate', (p: number) => {
          onProgress(p);
        });
        transcoder.on('complete', () => {
          finish(undefined);
        });
        transcoder.on('error', (err: BusinessError) => {
          finish(err);
        });

        transcoder.fdSrc = { fd: srcFile.fd, offset: 0, length: stat.size };
        transcoder.fdDst = dstFile.fd;

        const config: media.AVTranscoderConfig = {
          fileFormat: media.ContainerFormatType.CFT_MPEG_4,
          audioCodec: media.CodecMimeType.AUDIO_AAC,
          audioBitrate: 128000
        };
        if (!audioOnly) {
          config.videoCodec = media.CodecMimeType.VIDEO_AVC;
        }

        transcoder.prepare(config).then(() => {
          return transcoder.start();
        }).catch((e: BusinessError) => {
          finish(e);
        });
      });
    }).catch((e: Error) => {
      fileIo.closeSync(srcFile);
      fileIo.closeSync(dstFile);
      throw e;
    });
  }
}
