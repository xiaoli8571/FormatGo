import { image } from '@kit.ImageKit';
import { drawing } from '@kit.ArkGraphics2D';

/**
 * 极简 PDF 1.4 生成器（纯字节拼装，无需任何原生 PDF 库）：
 * - 图片转 PDF：把 JPEG 直接嵌入页面（每页一张，页面大小按图像自适应）
 * - 文本转 PDF：用 drawing.Canvas 把文本逐页渲染成位图 → JPEG → 嵌入 PDF（完整支持中文）
 */
export interface PdfPageImage {
  jpeg: ArrayBuffer;
  width: number;
  height: number;
}

/** 可增长的字节缓冲区 */
class ByteBuilder {
  private chunks: Uint8Array[] = [];
  total: number = 0;

  push(bytes: Uint8Array): void {
    this.chunks.push(bytes);
    this.total += bytes.byteLength;
  }

  pushAscii(s: string): void {
    const b = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) {
      b[i] = s.charCodeAt(i) & 0xff;
    }
    this.push(b);
  }

  toArrayBuffer(): ArrayBuffer {
    const out = new Uint8Array(this.total);
    let off = 0;
    for (let i = 0; i < this.chunks.length; i++) {
      const c = this.chunks[i];
      out.set(c, off);
      off += c.byteLength;
    }
    return out.buffer;
  }
}

export class PdfWriter {
  private static readonly MAX_PAGE_PT: number = 1440;

  /** 由一张或多张 JPEG 组装 PDF */
  static imagesToPdf(pages: PdfPageImage[]): ArrayBuffer {
    const bb = new ByteBuilder();
    bb.pushAscii('%PDF-1.4\n');
    const count = pages.length;
    const objCount = 2 + count * 3;
    const offsets: number[] = new Array<number>(objCount + 1).fill(0);

    const beginObj = (num: number): void => {
      offsets[num] = bb.total;
      bb.pushAscii(num + ' 0 obj\n');
    };

    // 1: Catalog
    beginObj(1);
    bb.pushAscii('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    // 2: Pages
    let kids = '';
    for (let i = 0; i < count; i++) {
      kids += (3 + i * 3) + ' 0 R ';
    }
    beginObj(2);
    bb.pushAscii('<< /Type /Pages /Kids [' + kids + '] /Count ' + count + ' >>\nendobj\n');

    for (let i = 0; i < count; i++) {
      const page = pages[i];
      let scale = 1;
      const maxSide = Math.max(page.width, page.height);
      if (maxSide > PdfWriter.MAX_PAGE_PT) {
        scale = PdfWriter.MAX_PAGE_PT / maxSide;
      }
      const pw = Math.round(page.width * scale);
      const ph = Math.round(page.height * scale);
      const pageNum = 3 + i * 3;
      const imgNum = 4 + i * 3;
      const contentNum = 5 + i * 3;

      // Page 对象
      beginObj(pageNum);
      bb.pushAscii('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + pw + ' ' + ph + '] ' +
        '/Resources << /XObject << /Im0 ' + imgNum + ' 0 R >> >> /Contents ' + contentNum + ' 0 R >>\nendobj\n');

      // 图像 XObject（JPEG 原样嵌入）
      const jpegArr = new Uint8Array(page.jpeg);
      beginObj(imgNum);
      bb.pushAscii('<< /Type /XObject /Subtype /Image /Width ' + page.width + ' /Height ' + page.height +
        ' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ' + jpegArr.byteLength + ' >>\nstream\n');
      bb.push(jpegArr);
      bb.pushAscii('\nendstream\nendobj\n');

      // 内容流：绘制整幅图像
      const contentStr = 'q ' + pw + ' 0 0 ' + ph + ' 0 0 cm /Im0 Do Q';
      beginObj(contentNum);
      bb.pushAscii('<< /Length ' + contentStr.length + ' >>\nstream\n');
      bb.pushAscii(contentStr);
      bb.pushAscii('\nendstream\nendobj\n');
    }

    // xref
    const xrefOffset = bb.total;
    bb.pushAscii('xref\n0 ' + (objCount + 1) + '\n');
    bb.pushAscii('0000000000 65535 f \n');
    for (let i = 1; i <= objCount; i++) {
      bb.pushAscii(PdfWriter.pad10(offsets[i]) + ' 00000 n \n');
    }
    bb.pushAscii('trailer\n<< /Size ' + (objCount + 1) + ' /Root 1 0 R >>\nstartxref\n' + xrefOffset + '\n%%EOF');
    return bb.toArrayBuffer();
  }

  /** 文本转 PDF（逐页渲染为位图后嵌入，支持中文） */
  static async textToPdf(text: string): Promise<ArrayBuffer> {
    const width = 1240;
    const height = 1754;
    const margin = 72;
    const fontSize = 30;
    const lineHeight = 46;
    const maxWidth = width - margin * 2;
    const maxLines = Math.floor((height - margin * 2) / lineHeight);
    const measureFont = new drawing.Font();
    measureFont.setSize(fontSize);

    // 折行分页
    const logicalLines = text.split('\n');
    const pages: string[][] = [];
    let current: string[] = [];
    for (let i = 0; i < logicalLines.length; i++) {
      const wrapped = PdfWriter.wrapLine(logicalLines[i], measureFont, maxWidth);
      for (let j = 0; j < wrapped.length; j++) {
        current.push(wrapped[j]);
        if (current.length >= maxLines) {
          pages.push(current);
          current = [];
        }
      }
    }
    if (current.length > 0 || pages.length === 0) {
      pages.push(current.length > 0 ? current : [' ']);
    }

    const jpegs: PdfPageImage[] = [];
    for (let p = 0; p < pages.length; p++) {
      const jpeg = await PdfWriter.renderPageToJpeg(pages[p], width, height, margin, fontSize, lineHeight);
      jpegs.push({ jpeg: jpeg, width: width, height: height });
    }
    return PdfWriter.imagesToPdf(jpegs);
  }

  private static wrapLine(line: string, font: drawing.Font, maxWidth: number): string[] {
    const out: string[] = [];
    let chunk = '';
    for (let i = 0; i < line.length; i++) {
      const test = chunk + line.charAt(i);
      const w = font.measureText(test, drawing.TextEncoding.TEXT_ENCODING_UTF8);
      if (w > maxWidth && chunk.length > 0) {
        out.push(chunk);
        chunk = line.charAt(i);
      } else {
        chunk = test;
      }
    }
    if (chunk.length > 0) {
      out.push(chunk);
    }
    return out.length > 0 ? out : [''];
  }

  private static async renderPageToJpeg(lines: string[], width: number, height: number,
    margin: number, fontSize: number, lineHeight: number): Promise<ArrayBuffer> {
    const colors = new ArrayBuffer(width * height * 4);
    const pm = await image.createPixelMap(colors, {
      size: { width: width, height: height },
      pixelFormat: image.PixelMapFormat.RGBA_8888,
      alphaType: image.AlphaType.OPAQUE,
      editable: true
    });
    const canvas = new drawing.Canvas(pm);
    canvas.drawColor(0xFFFFFFFF);
    const font = new drawing.Font();
    font.setSize(fontSize);
    let y = margin;
    for (let i = 0; i < lines.length; i++) {
      const blob = drawing.TextBlob.makeFromString(lines[i], font, drawing.TextEncoding.TEXT_ENCODING_UTF8);
      canvas.drawTextBlob(blob, margin, y + fontSize);
      y += lineHeight;
    }
    const packer = image.createImagePacker();
    try {
      return await packer.packing(pm, { format: 'image/jpeg', quality: 88 });
    } finally {
      packer.release();
      await pm.release();
    }
  }

  private static pad10(n: number): string {
    let s = String(n);
    while (s.length < 10) {
      s = '0' + s;
    }
    return s;
  }
}
