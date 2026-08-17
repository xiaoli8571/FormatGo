# FormatGo 格式转换（鸿蒙版）

一款完全本地、离线可用的 HarmonyOS 文件格式转换器。原创实现，灵感来自 Windows 开源项目
[飞鼠格式 FlyingMouse Format](https://github.com/LaoFeng-mouse/flyingmouse-format)（功能选型有参考，代码与素材全部为独立编写，遵循原作者非商用许可精神：仅限个人使用）。

- 包名：`com.xiaoli.formatgo`
- 版本：1.0.0（versionCode 1000000）
- 目标 SDK：6.0.1(21)，兼容 5.1.1(19)，HarmonyOS NEXT（Stage 模型，纯 ArkTS，无原生库）

## 功能

| 类别 | 输入 | 输出 | 实现方式 |
|---|---|---|---|
| 图片 | jpg / png / webp / bmp / gif / heic | png / jpg / webp / pdf | Image Kit（ImageSource 解码 + ImagePacker 编码）|
| 音频 | mp3 / m4a / aac / flac / ogg / wav / opus / wma | m4a (AAC) | AVTranscoder |
| 视频 | mp4 / mov / mkv / webm / avi / m4v / flv / wmv | mp4 (H.264) | AVTranscoder |
| 视频 → 音频 | 任意视频 | m4a (AAC) | AVTranscoder（提取音轨，实验性）|
| 文本 | txt / md / html / csv / json / log / xml / yaml | txt / md / html / csv / json / pdf | 纯 ArkTS 文本处理 + 自写 PDF 生成器 |

附加能力：

- **批量转换**：队列逐个处理，实时进度条，成功/失败逐项显示，失败可单独重试
- **操作记忆**：记住每种源格式上次选择的目标格式（Preferences 持久化）
- **图片/文本转 PDF**：自写极简 PDF 1.4 生成器（JPEG 直接嵌入；文本用 drawing.Canvas 渲染成位图再嵌入，完整支持中文）
- **文件选择/保存**：基于系统 DocumentViewPicker，无需任何权限
- 文件只在本地处理，不上传任何云端服务

## 已知限制（本机 SDK API 24 实测确认）

- **无低层 AVCodec**（本 SDK 未提供 AudioDecoder/AudioEncoder）：音频统一转为 AAC/m4a，无法输出 wav/flac 等目标；加密音频（NCM/KGM/mflac 等）不支持
- **无原生 PDF API**：PDF 只能生成（图片/文本→PDF），暂不支持 PDF→Word/Excel/图片/OCR
- **Office 文档**（docx/xlsx/pptx/wps）：无原生支持，v1 未包含
- AVTranscoder 只输出 MP4 容器（mp4/m4a），视频转码不支持 mkv/webm/avi 等目标容器
- 音视频转码能力依赖设备解码/编码器，个别设备可能提示「不支持该输入格式」

## 构建

```powershell
$env:DEVECO_SDK_HOME = "C:\Program Files\Huawei\DevEco Studio\sdk"
$env:OHOS_SDK_HOME   = $env:DEVECO_SDK_HOME
$env:DEVECO_HOME     = "C:\Program Files\Huawei\DevEco Studio"
node "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.js" assembleHap --no-daemon --mode module -p product=default
```

产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`

装真机需先签名（DevEco Studio → File → Project Structure → Signing Configs → Automatically generate signature，登录华为开发者账号），然后 `hdc install <signed.hap>`。

## 代码结构

```
entry/src/main/ets/
├── entryability/EntryAbility.ets    # 应用入口
├── pages/Index.ets                  # 主界面（分类/目标/队列/进度/保存）
├── model/TaskModel.ets              # 转换任务数据模型（@Observed）
├── util/FormatMap.ets               # 格式分类/映射/操作记忆
├── util/FileUtil.ets                # 文件选择/读取/保存
├── util/PdfWriter.ets               # 自写 PDF 生成器（图片嵌入 + 文本渲染）
└── service/
    ├── ConverterEngine.ets          # 队列调度
    ├── ImageConverter.ets           # 图片转换
    ├── MediaConverter.ets           # 音视频转码（AVTranscoder）
    └── TextConverter.ets            # 文本互转（txt/md/html/csv/json）
```
