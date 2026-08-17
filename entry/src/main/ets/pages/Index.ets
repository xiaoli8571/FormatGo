import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { ConvertTask, TaskStatus } from '../model/TaskModel';
import { FormatMap } from '../util/FormatMap';
import { FileUtil } from '../util/FileUtil';
import { ConverterEngine } from '../service/ConverterEngine';

@Entry
@Component
struct Index {
  @State currentCategory: string = FormatMap.CATEGORY_IMAGE;
  @State targetExt: string = 'png';
  @State tasks: ConvertTask[] = [];
  @State converting: boolean = false;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    FormatMap.init(this.context);
  }

  get doneCount(): number {
    let n = 0;
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].status === TaskStatus.DONE) {
        n++;
      }
    }
    return n;
  }

  onCategoryChange(category: string): void {
    if (this.converting) {
      return;
    }
    this.currentCategory = category;
    this.targetExt = FormatMap.defaultTargetFor(category);
    this.tasks = [];
  }

  onTargetChange(target: string): void {
    if (this.converting) {
      return;
    }
    this.targetExt = target;
  }

  async pickFiles(): Promise<void> {
    if (this.converting) {
      return;
    }
    const suffixes = FormatMap.inputExtsFor(this.currentCategory);
    try {
      const uris = await FileUtil.pickFiles(suffixes);
      if (uris.length === 0) {
        return;
      }
      for (let i = 0; i < uris.length; i++) {
        const name = FileUtil.nameFromUri(uris[i]);
        const ext = FileUtil.extFromName(name);
        const category = FormatMap.categoryOf(ext);
        if (category !== this.currentCategory) {
          promptAction.showToast({ message: '已跳过不支持的文件：' + name });
          continue;
        }
        const task = new ConvertTask();
        task.uri = uris[i];
        task.name = name;
        task.ext = ext;
        task.category = category;
        task.size = FileUtil.fileSizeSync(uris[i]);
        task.status = TaskStatus.PENDING;
        const remembered = FormatMap.lastTargetFor(ext);
        if (remembered !== '' && FormatMap.isTargetAllowed(category, remembered)) {
          task.targetExt = remembered;
        } else {
          task.targetExt = this.targetExt;
        }
        this.tasks.push(task);
      }
    } catch (e) {
      promptAction.showToast({ message: '选择文件失败' });
    }
  }

  async startConvert(): Promise<void> {
    if (this.converting) {
      return;
    }
    let pending = 0;
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].status === TaskStatus.PENDING || this.tasks[i].status === TaskStatus.FAILED) {
        pending++;
        this.tasks[i].targetExt = this.targetExt;
        FormatMap.setLastTarget(this.tasks[i].ext, this.targetExt);
      }
    }
    if (pending === 0) {
      promptAction.showToast({ message: '没有待转换的文件' });
      return;
    }
    this.converting = true;
    await ConverterEngine.convertAll(this.tasks, this.context, (t: ConvertTask) => {
      // @State 数组内对象属性变化需要主动触发刷新：用对象替换自己
      const idx = this.tasks.indexOf(t);
      if (idx >= 0) {
        this.tasks.splice(idx, 1, t);
      }
    });
    this.converting = false;
    const ok = this.doneCount;
    const failed = this.tasks.length - ok;
    promptAction.showToast({ message: '转换完成：成功 ' + ok + ' 个' + (failed > 0 ? '，失败 ' + failed + ' 个' : '') });
  }

  async saveTask(task: ConvertTask): Promise<void> {
    if (task.status !== TaskStatus.DONE) {
      return;
    }
    try {
      if (task.isMediaResult) {
        task.resultUri = await FileUtil.saveFromPath(task.resultName, task.resultTempPath);
      } else {
        task.resultUri = await FileUtil.saveBytes(task.resultName, task.resultBytes);
      }
      promptAction.showToast({ message: '已保存：' + task.resultName });
    } catch (e) {
      promptAction.showToast({ message: '保存失败' });
    }
  }

  async saveAll(): Promise<void> {
    if (this.converting) {
      return;
    }
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].status === TaskStatus.DONE) {
        await this.saveTask(this.tasks[i]);
      }
    }
  }

  clearList(): void {
    if (this.converting) {
      return;
    }
    this.tasks = [];
  }

  removeTask(task: ConvertTask): void {
    if (this.converting) {
      return;
    }
    const idx = this.tasks.indexOf(task);
    if (idx >= 0) {
      this.tasks.splice(idx, 1);
    }
  }

  build() {
    Column({ space: 12 }) {
      // 头部
      Row({ space: 10 }) {
        Text('🐭')
          .fontSize(30)
        Column({ space: 2 }) {
          Text('FormatGo 格式转换')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#3A2E1F')
          Text('本地离线转换 · 文件不出设备')
            .fontSize(12)
            .fontColor('#8A7B66')
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
      }
      .width('100%')
      .padding({ top: 6, bottom: 6 })

      // 分类选择
      Row({ space: 8 }) {
        ForEach(FormatMap.CATEGORIES, (category: string) => {
          Text(FormatMap.categoryLabel(category))
            .fontSize(14)
            .fontColor(this.currentCategory === category ? '#FFFFFF' : '#3A2E1F')
            .backgroundColor(this.currentCategory === category ? '#FFB84D' : '#FFFFFF')
            .padding({ left: 18, right: 18, top: 8, bottom: 8 })
            .borderRadius(20)
            .onClick(() => {
              this.onCategoryChange(category);
            })
        }, (category: string) => category)
      }
      .width('100%')

      // 目标格式
      Row({ space: 8 }) {
        Text('转换为')
          .fontSize(13)
          .fontColor('#8A7B66')
        Scroll() {
          Row({ space: 8 }) {
            ForEach(FormatMap.targetsFor(this.currentCategory), (target: string) => {
              Text(FormatMap.targetLabel(target))
                .fontSize(13)
                .fontColor(this.targetExt === target ? '#FFFFFF' : '#3A2E1F')
                .backgroundColor(this.targetExt === target ? '#FF9D2E' : '#FFF0D4')
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(16)
                .onClick(() => {
                  this.onTargetChange(target);
                })
            }, (target: string) => target)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .layoutWeight(1)
      }
      .width('100%')

      // 支持说明
      Text(FormatMap.SUPPORT_HINT[this.currentCategory])
        .fontSize(12)
        .fontColor('#8A7B66')
        .width('100%')
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      // 操作按钮
      Row({ space: 12 }) {
        Button('＋ 添加文件')
          .fontSize(14)
          .fontColor('#3A2E1F')
          .backgroundColor('#FFFFFF')
          .borderWidth(1)
          .borderColor('#F0DFC2')
          .height(44)
          .layoutWeight(1)
          .onClick(() => {
            this.pickFiles();
          })
        Button('开始转换')
          .fontSize(14)
          .fontColor('#FFFFFF')
          .backgroundColor(this.converting ? '#E8C99A' : '#FF9D2E')
          .height(44)
          .layoutWeight(1)
          .enabled(!this.converting)
          .onClick(() => {
            this.startConvert();
          })
      }
      .width('100%')

      // 任务列表
      if (this.tasks.length > 0) {
        List({ space: 8 }) {
          ForEach(this.tasks, (task: ConvertTask) => {
            ListItem() {
              TaskRow({
                task: task,
                converting: this.converting,
                onSave: (t: ConvertTask) => {
                  this.saveTask(t);
                },
                onRemove: (t: ConvertTask) => {
                  this.removeTask(t);
                }
              })
            }
          }, (task: ConvertTask) => task.uri)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Auto)
        .width('100%')
      } else {
        // 空状态
        Column({ space: 10 }) {
          Text('🐭')
            .fontSize(64)
          Text('还没有文件')
            .fontSize(16)
            .fontColor('#3A2E1F')
            .fontWeight(FontWeight.Medium)
          Text('点击上方「添加文件」选择要转换的内容')
            .fontSize(13)
            .fontColor('#8A7B66')
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }

      // 底部操作条
      if (this.doneCount > 0 && !this.converting) {
        Row({ space: 12 }) {
          Button('全部保存 (' + this.doneCount + ')')
            .fontSize(14)
            .fontColor('#FFFFFF')
            .backgroundColor('#3BA55D')
            .height(44)
            .layoutWeight(1)
            .onClick(() => {
              this.saveAll();
            })
          Button('清空列表')
            .fontSize(14)
            .fontColor('#8A7B66')
            .backgroundColor('#FFFFFF')
            .borderWidth(1)
            .borderColor('#F0DFC2')
            .height(44)
            .layoutWeight(1)
            .onClick(() => {
              this.clearList();
            })
        }
        .width('100%')
      }
    }
    .padding({ left: 16, right: 16, top: 12, bottom: 16 })
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF6E5')
  }
}

@Component
struct TaskRow {
  @ObjectLink task: ConvertTask;
  converting: boolean = false;
  onSave: (task: ConvertTask) => void = (task: ConvertTask) => {
  };
  onRemove: (task: ConvertTask) => void = (task: ConvertTask) => {
  };

  build() {
    Row({ space: 10 }) {
      // 图标与名称
      Column({ space: 4 }) {
        Row({ space: 6 }) {
          Text(this.task.name)
            .fontSize(14)
            .fontColor('#3A2E1F')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text('.' + this.task.ext)
            .fontSize(11)
            .fontColor('#B0894B')
            .backgroundColor('#FFF0D4')
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(6)
        }
        .width('100%')
        Row({ space: 8 }) {
          Text(this.task.sizeText)
            .fontSize(11)
            .fontColor('#8A7B66')
          Text('→ ' + FormatMap.targetLabel(this.task.targetExt))
            .fontSize(11)
            .fontColor('#FF9D2E')
          Text(this.task.statusText)
            .fontSize(11)
            .fontColor(this.statusColor())
        }
        .width('100%')
        if (this.task.status === TaskStatus.RUNNING) {
          Progress({ value: this.task.progress, total: 100, type: ProgressType.Linear })
            .color('#FF9D2E')
            .width('100%')
            .height(6)
        }
        if (this.task.status === TaskStatus.FAILED && this.task.message !== '') {
          Text(this.task.message)
            .fontSize(11)
            .fontColor('#E05B5B')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      // 操作
      if (this.task.status === TaskStatus.DONE) {
        Button('保存')
          .fontSize(12)
          .fontColor('#FFFFFF')
          .backgroundColor('#3BA55D')
          .height(30)
          .onClick(() => {
            this.onSave(this.task);
          })
      } else if (this.task.status === TaskStatus.FAILED) {
        Button('重试')
          .fontSize(12)
          .fontColor('#FFFFFF')
          .backgroundColor('#FF9D2E')
          .height(30)
          .enabled(!this.converting)
          .onClick(() => {
            this.task.status = TaskStatus.PENDING;
            this.task.message = '';
          })
      }
      if (!this.converting && this.task.status !== TaskStatus.RUNNING) {
        Button('✕')
          .fontSize(12)
          .fontColor('#8A7B66')
          .backgroundColor('#F5EDDD')
          .width(30)
          .height(30)
          .borderRadius(15)
          .onClick(() => {
            this.onRemove(this.task);
          })
      }
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#FFFFFF')
    .borderRadius(14)
  }

  statusColor(): string {
    if (this.task.status === TaskStatus.DONE) {
      return '#3BA55D';
    }
    if (this.task.status === TaskStatus.FAILED) {
      return '#E05B5B';
    }
    if (this.task.status === TaskStatus.RUNNING) {
      return '#FF9D2E';
    }
    return '#8A7B66';
  }
}
