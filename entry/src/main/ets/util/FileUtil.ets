import { picker, fileIo, fileUri } from '@kit.CoreFileKit';

/**
 * 文件选择 / 读取 / 保存封装（基于系统文件选择器，无需额外权限）
 */
export class FileUtil {
  /** 选择文件，返回 uri 列表 */
  static async pickFiles(suffixes: string[]): Promise<string[]> {
    const docPicker = new picker.DocumentViewPicker();
    const options: picker.DocumentSelectOptions = {
      maxSelectNumber: 50
    };
    if (suffixes.length > 0) {
      options.fileSuffixFilters = suffixes;
    }
    return await docPicker.select(options);
  }

  /** 把内存字节保存为用户指定位置，返回目标 uri */
  static async saveBytes(defaultName: string, bytes: ArrayBuffer): Promise<string> {
    const docPicker = new picker.DocumentViewPicker();
    const options: picker.DocumentSaveOptions = {
      newFileNames: [defaultName]
    };
    const uris = await docPicker.save(options);
    if (uris.length === 0) {
      throw new Error('已取消保存');
    }
    const uri = uris[0];
    const file: fileIo.File = await fileIo.open(uri,
      fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    try {
      await fileIo.write(file.fd, bytes);
    } finally {
      await fileIo.close(file);
    }
    return uri;
  }

  /** 把沙箱临时文件复制到用户指定位置（用于较大的音视频产物） */
  static async saveFromPath(defaultName: string, srcPath: string): Promise<string> {
    const docPicker = new picker.DocumentViewPicker();
    const options: picker.DocumentSaveOptions = {
      newFileNames: [defaultName]
    };
    const uris = await docPicker.save(options);
    if (uris.length === 0) {
      throw new Error('已取消保存');
    }
    const uri = uris[0];
    fileIo.copyFileSync(srcPath, uri);
    return uri;
  }

  /** 从 uri 取文件名 */
  static nameFromUri(uri: string): string {
    try {
      return new fileUri.FileUri(uri).name;
    } catch (e) {
      const idx = uri.lastIndexOf('/');
      return idx >= 0 ? uri.substring(idx + 1) : uri;
    }
  }

  /** 从文件名取扩展名（小写，不含点） */
  static extFromName(name: string): string {
    const idx = name.lastIndexOf('.');
    if (idx < 0) {
      return '';
    }
    return name.substring(idx + 1).toLowerCase();
  }

  /** 去扩展名的文件名 */
  static baseName(name: string): string {
    const idx = name.lastIndexOf('.');
    return idx > 0 ? name.substring(0, idx) : name;
  }

  /** 同步读取文件大小 */
  static fileSizeSync(uri: string): number {
    try {
      const stat = fileIo.statSync(uri);
      return stat.size;
    } catch (e) {
      return 0;
    }
  }

  /** 读取整个文件为字节 */
  static readAllBytes(uri: string): ArrayBuffer {
    const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const stat = fileIo.statSync(file.fd);
      const buf = new ArrayBuffer(stat.size);
      const arr = new Uint8Array(buf);
      let off = 0;
      while (off < stat.size) {
        const n = fileIo.readSync(file.fd, buf, { offset: off, length: stat.size - off });
        if (n <= 0) {
          break;
        }
        off += n;
      }
      if (off < stat.size) {
        return buf.slice(0, off);
      }
      return buf;
    } finally {
      fileIo.closeSync(file);
    }
  }
}
