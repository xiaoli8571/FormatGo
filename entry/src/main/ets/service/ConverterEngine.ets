import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ConvertTask, TaskStatus } from '../model/TaskModel';
import { FormatMap } from '../util/FormatMap';
import { FileUtil } from '../util/FileUtil';
import { PdfWriter } from '../util/PdfWriter';
import { ImageConverter } from './ImageConverter';
import { MediaConverter } from './MediaConverter';
import { TextConverter } from './TextConverter';

/**
 * 转换调度引擎：顺序执行任务队列，逐个更新进度
 */
export class ConverterEngine {
  static async convertAll(tasks: ConvertTask[], context: common.Context,
    onProgress: (t: ConvertTask) => void): Promise<void> {
    for (let i = 0; i < tasks.length; i++) {
      const t = tasks[i];
      if (t.status === TaskStatus.DONE || t.status === TaskStatus.RUNNING) {
        continue;
      }
      await ConverterEngine.convertTask(t, context, onProgress);
    }
  }

  static async convertTask(task: ConvertTask, context: common.Context,
    onProgress: (t: ConvertTask) => void): Promise<void> {
    task.status = TaskStatus.RUNNING;
    task.progress = 0;
    task.message = '';
    onProgress(task);
    try {
      if (task.category === FormatMap.CATEGORY_IMAGE) {
        await ConverterEngine.convertImage(task);
      } else if (task.category === FormatMap.CATEGORY_TEXT) {
        await ConverterEngine.convertText(task);
      } else {
        await ConverterEngine.convertMedia(task, context, onProgress);
      }
      task.status = TaskStatus.DONE;
      task.resultName = FileUtil.baseName(task.name) + '.' + task.targetExt;
      task.progress = 100;
    } catch (e) {
      task.status = TaskStatus.FAILED;
      task.progress = 0;
      const err = e as BusinessError;
      task.message = err.message !== undefined ? err.message : String(e);
    }
    onProgress(task);
  }

  private static async convertImage(task: ConvertTask): Promise<void> {
    if (task.targetExt === 'pdf') {
      const info = await ImageConverter.convertToJpegInfo(task.uri);
      task.resultBytes = PdfWriter.imagesToPdf([{ jpeg: info.bytes, width: info.width, height: info.height }]);
    } else {
      task.resultBytes = await ImageConverter.convertToBytes(task.uri, task.targetExt);
    }
    task.isMediaResult = false;
  }

  private static async convertText(task: ConvertTask): Promise<void> {
    if (task.targetExt === 'pdf') {
      const text = TextConverter.readText(task.uri);
      task.resultBytes = await PdfWriter.textToPdf(text);
    } else {
      task.resultBytes = TextConverter.convertToBytes(task.uri, task.targetExt);
    }
    task.isMediaResult = false;
  }

  private static async convertMedia(task: ConvertTask, context: common.Context,
    onProgress: (t: ConvertTask) => void): Promise<void> {
    const outName = FileUtil.baseName(task.name) + '.' + task.targetExt;
    const tempPath = context.filesDir + '/' + outName;
    const audioOnly = task.category === FormatMap.CATEGORY_AUDIO || task.targetExt === 'm4a';
    await MediaConverter.transcode(task.uri, tempPath, audioOnly, (p: number) => {
      task.progress = p;
      onProgress(task);
    });
    task.resultTempPath = tempPath;
    task.resultName = outName;
    task.isMediaResult = true;
  }
}
