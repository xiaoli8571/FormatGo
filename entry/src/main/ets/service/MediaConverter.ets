import { media } from '@kit.MediaKit';
import { fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';

/**
 * 音视频转换：基于系统 AVTranscoder（输出 MP4/M4A 容器）
 * - 视频转码：H.264 → mp4
 * - 音频/视频提取音频：AAC → m4a
 */
export class MediaConverter {
  static async transcode(srcUri: string, dstPath: string, audioOnly: boolean,
    onProgress: (p: number) => void): Promise<void> {
    const srcFile: fileIo.File = await fileIo.open(srcUri, fileIo.OpenMode.READ_ONLY);
    try {
      const stat: fileIo.Stat = await fileIo.stat(srcFile.fd);
      const dstFile: fileIo.File = await fileIo.open(dstPath,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      try {
        const transcoder: media.AVTranscoder = await media.createAVTranscoder();
        try {
          await MediaConverter.runTranscoder(transcoder, srcFile.fd, stat.size, dstFile.fd, audioOnly, onProgress);
        } finally {
          // 保留转码结果，避免释放失败覆盖原始错误。
          await transcoder.release().catch(() => {});
        }
      } finally {
        await fileIo.close(dstFile);
      }
    } finally {
      await fileIo.close(srcFile);
    }
  }

  private static runTranscoder(transcoder: media.AVTranscoder, srcFd: number, size: number, dstFd: number,
    audioOnly: boolean, onProgress: (p: number) => void): Promise<void> {
    return new Promise<void>((resolve, reject) => {
      transcoder.on('progressUpdate', (p: number) => {
        onProgress(p);
      });
      transcoder.on('complete', () => {
        resolve();
      });
      transcoder.on('error', (err: BusinessError) => {
        reject(err);
      });

      transcoder.fdSrc = { fd: srcFd, offset: 0, length: size };
      transcoder.fdDst = dstFd;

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
        reject(e);
      });
    });
  }
}
