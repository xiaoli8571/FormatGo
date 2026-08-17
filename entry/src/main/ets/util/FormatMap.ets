import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/**
 * 格式分类、扩展名映射、目标格式与"操作记忆"（记住每种源格式上次选择的目标格式）
 */
export class FormatMap {
  static readonly CATEGORY_IMAGE: string = 'image';
  static readonly CATEGORY_AUDIO: string = 'audio';
  static readonly CATEGORY_VIDEO: string = 'video';
  static readonly CATEGORY_TEXT: string = 'text';

  static readonly CATEGORIES: string[] = [
    FormatMap.CATEGORY_IMAGE,
    FormatMap.CATEGORY_AUDIO,
    FormatMap.CATEGORY_VIDEO,
    FormatMap.CATEGORY_TEXT
  ];

  static readonly CATEGORY_LABEL: Record<string, string> = {
    'image': '图片',
    'audio': '音频',
    'video': '视频',
    'text': '文本'
  };

  static readonly IMAGE_INPUTS: string[] = ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'gif', 'heic', 'heif'];
  static readonly AUDIO_INPUTS: string[] = ['mp3', 'm4a', 'aac', 'flac', 'ogg', 'wav', 'opus', 'wma'];
  static readonly VIDEO_INPUTS: string[] = ['mp4', 'mov', 'mkv', 'webm', 'avi', 'm4v', 'flv', 'wmv'];
  static readonly TEXT_INPUTS: string[] = ['txt', 'md', 'markdown', 'html', 'htm', 'csv', 'json', 'log', 'xml', 'yaml', 'yml'];

  static readonly IMAGE_TARGETS: string[] = ['png', 'jpg', 'webp', 'pdf'];
  static readonly AUDIO_TARGETS: string[] = ['m4a'];
  static readonly VIDEO_TARGETS: string[] = ['mp4', 'm4a'];
  static readonly TEXT_TARGETS: string[] = ['txt', 'md', 'html', 'csv', 'json', 'pdf'];

  static readonly TARGET_LABEL: Record<string, string> = {
    'png': 'PNG',
    'jpg': 'JPG',
    'webp': 'WEBP',
    'pdf': 'PDF',
    'm4a': 'M4A',
    'mp4': 'MP4',
    'txt': 'TXT',
    'md': 'MD',
    'html': 'HTML',
    'csv': 'CSV',
    'json': 'JSON'
  };

  static readonly SUPPORT_HINT: Record<string, string> = {
    'image': '支持 jpg / png / webp / bmp / gif / heic 输入，可转 PNG / JPG / WEBP，或合并为 PDF',
    'audio': '支持 mp3 / m4a / aac / flac / ogg / wav 等输入，统一转为 M4A (AAC)',
    'video': '支持 mp4 / mov / mkv / webm / avi 等输入，可转 MP4 (H.264) 或提取音频为 M4A',
    'text': '支持 txt / md / html / csv / json 等文本互转，或生成 PDF'
  };

  private static prefs: preferences.Preferences | null = null;

  static init(context: common.Context): void {
    if (FormatMap.prefs !== null) {
      return;
    }
    try {
      FormatMap.prefs = preferences.getPreferencesSync(context, { name: 'formatgo_store' });
    } catch (e) {
      FormatMap.prefs = null;
    }
  }

  static categoryOf(ext: string): string {
    if (FormatMap.IMAGE_INPUTS.indexOf(ext) >= 0) {
      return FormatMap.CATEGORY_IMAGE;
    }
    if (FormatMap.AUDIO_INPUTS.indexOf(ext) >= 0) {
      return FormatMap.CATEGORY_AUDIO;
    }
    if (FormatMap.VIDEO_INPUTS.indexOf(ext) >= 0) {
      return FormatMap.CATEGORY_VIDEO;
    }
    if (FormatMap.TEXT_INPUTS.indexOf(ext) >= 0) {
      return FormatMap.CATEGORY_TEXT;
    }
    return '';
  }

  static inputExtsFor(category: string): string[] {
    if (category === FormatMap.CATEGORY_IMAGE) {
      return FormatMap.IMAGE_INPUTS;
    }
    if (category === FormatMap.CATEGORY_AUDIO) {
      return FormatMap.AUDIO_INPUTS;
    }
    if (category === FormatMap.CATEGORY_VIDEO) {
      return FormatMap.VIDEO_INPUTS;
    }
    if (category === FormatMap.CATEGORY_TEXT) {
      return FormatMap.TEXT_INPUTS;
    }
    return [];
  }

  static targetsFor(category: string): string[] {
    if (category === FormatMap.CATEGORY_IMAGE) {
      return FormatMap.IMAGE_TARGETS;
    }
    if (category === FormatMap.CATEGORY_AUDIO) {
      return FormatMap.AUDIO_TARGETS;
    }
    if (category === FormatMap.CATEGORY_VIDEO) {
      return FormatMap.VIDEO_TARGETS;
    }
    if (category === FormatMap.CATEGORY_TEXT) {
      return FormatMap.TEXT_TARGETS;
    }
    return [];
  }

  static defaultTargetFor(category: string): string {
    if (category === FormatMap.CATEGORY_IMAGE) {
      return 'png';
    }
    if (category === FormatMap.CATEGORY_AUDIO) {
      return 'm4a';
    }
    if (category === FormatMap.CATEGORY_VIDEO) {
      return 'mp4';
    }
    if (category === FormatMap.CATEGORY_TEXT) {
      return 'md';
    }
    return '';
  }

  static isTargetAllowed(category: string, target: string): boolean {
    return FormatMap.targetsFor(category).indexOf(target) >= 0;
  }

  static targetLabel(target: string): string {
    const v = FormatMap.TARGET_LABEL[target];
    return v !== undefined ? v : target.toUpperCase();
  }

  static categoryLabel(category: string): string {
    const v = FormatMap.CATEGORY_LABEL[category];
    return v !== undefined ? v : category;
  }

  /** 操作记忆：读取某源扩展名上次选择的目标格式 */
  static lastTargetFor(ext: string): string {
    if (FormatMap.prefs === null) {
      return '';
    }
    try {
      return FormatMap.prefs.getSync('last_' + ext, '') as string;
    } catch (e) {
      return '';
    }
  }

  /** 操作记忆：记录某源扩展名选中的目标格式 */
  static setLastTarget(ext: string, target: string): void {
    if (FormatMap.prefs === null || ext === '') {
      return;
    }
    try {
      FormatMap.prefs.putSync('last_' + ext, target);
      FormatMap.prefs.flush();
    } catch (e) {
      // 忽略记忆失败，不影响转换
    }
  }
}
