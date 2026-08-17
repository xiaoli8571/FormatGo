/**
 * 转换任务数据模型
 */
export enum TaskStatus {
  PENDING = 0,
  RUNNING = 1,
  DONE = 2,
  FAILED = 3
}

@Observed
export class ConvertTask {
  uri: string = '';
  name: string = '';
  ext: string = '';
  category: string = '';
  size: number = 0;
  targetExt: string = '';
  status: TaskStatus = TaskStatus.PENDING;
  progress: number = 0;
  message: string = '';
  resultName: string = '';
  resultUri: string = '';
  resultBytes: ArrayBuffer = new ArrayBuffer(0);
  resultTempPath: string = '';
  isMediaResult: boolean = false;

  get sizeText(): string {
    if (this.size < 1024) {
      return this.size + ' B';
    } else if (this.size < 1024 * 1024) {
      return (this.size / 1024).toFixed(1) + ' KB';
    } else {
      return (this.size / (1024 * 1024)).toFixed(1) + ' MB';
    }
  }

  get statusText(): string {
    switch (this.status) {
      case TaskStatus.PENDING:
        return '待转换';
      case TaskStatus.RUNNING:
        return '转换中 ' + Math.round(this.progress) + '%';
      case TaskStatus.DONE:
        return '已完成';
      case TaskStatus.FAILED:
        return '失败';
      default:
        return '';
    }
  }
}
