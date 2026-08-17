import { util } from '@kit.ArkTS';
import { FileUtil } from '../util/FileUtil';

/**
 * 文本类转换：txt / md / html / csv / json 互转
 */
export class TextConverter {
  static readText(uri: string): string {
    const bytes = FileUtil.readAllBytes(uri);
    const dec = new util.TextDecoder('utf-8', { ignoreBOM: true });
    return dec.decodeToString(new Uint8Array(bytes));
  }

  static convertToBytes(uri: string, targetExt: string): ArrayBuffer {
    const text = TextConverter.readText(uri);
    const out = TextConverter.convertText(text, targetExt);
    const u8 = new util.TextEncoder().encodeInto(out);
    const buf = new ArrayBuffer(u8.byteLength);
    new Uint8Array(buf).set(u8);
    return buf;
  }

  static convertText(text: string, targetExt: string): string {
    if (targetExt === 'txt') {
      return TextConverter.toTxt(text);
    }
    if (targetExt === 'md') {
      return TextConverter.toMd(text);
    }
    if (targetExt === 'html') {
      return TextConverter.toHtml(text);
    }
    if (targetExt === 'csv') {
      return TextConverter.toCsv(text);
    }
    if (targetExt === 'json') {
      return TextConverter.toJson(text);
    }
    throw new Error('不支持的文本目标格式: ' + targetExt);
  }

  // ---------- 目标：txt ----------
  static toTxt(text: string): string {
    // html → 纯文本（去标签）
    if (text.indexOf('<') >= 0 && (text.toLowerCase().indexOf('<html') >= 0 || text.toLowerCase().indexOf('<p') >= 0)) {
      return TextConverter.htmlToText(text);
    }
    // md → 去除常用标记
    if (text.indexOf('#') >= 0 && text.indexOf('*') >= 0) {
      return TextConverter.mdToPlain(text);
    }
    return text;
  }

  // ---------- 目标：md ----------
  static toMd(text: string): string {
    if (text.indexOf('<') >= 0 && (text.toLowerCase().indexOf('<html') >= 0 || text.toLowerCase().indexOf('<p') >= 0)) {
      return TextConverter.htmlToMd(text);
    }
    if (text.indexOf(',') >= 0 && text.indexOf('\n') >= 0) {
      return TextConverter.csvToMd(text);
    }
    return text;
  }

  // ---------- 目标：html ----------
  static toHtml(text: string): string {
    const esc = TextConverter.escapeHtml(text);
    // csv → 表格
    if (text.indexOf(',') >= 0 && text.indexOf('\n') >= 0) {
      return TextConverter.csvToHtml(text);
    }
    const paragraphs = text.split('\n');
    let body = '';
    for (let i = 0; i < paragraphs.length; i++) {
      const line = paragraphs[i].trim();
      if (line.length === 0) {
        continue;
      }
      if (line.startsWith('# ')) {
        body += '<h1>' + TextConverter.escapeHtml(line.substring(2)) + '</h1>\n';
      } else if (line.startsWith('## ')) {
        body += '<h2>' + TextConverter.escapeHtml(line.substring(3)) + '</h2>\n';
      } else {
        body += '<p>' + TextConverter.escapeHtml(line) + '</p>\n';
      }
    }
    return '<!DOCTYPE html>\n<html>\n<head>\n<meta charset="utf-8">\n<title>FormatGo</title>\n</head>\n<body>\n' + body + '</body>\n</html>\n';
  }

  // ---------- 目标：csv ----------
  static toCsv(text: string): string {
    // json 数组 → csv
    const trimmed = text.trim();
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      const csv = TextConverter.jsonToCsv(trimmed);
      if (csv.length > 0) {
        return csv;
      }
    }
    return text;
  }

  // ---------- 目标：json ----------
  static toJson(text: string): string {
    // csv → json 数组
    if (text.indexOf(',') >= 0 && text.indexOf('\n') >= 0) {
      const json = TextConverter.csvToJson(text);
      if (json.length > 0) {
        return json;
      }
    }
    // 其他 → 行数组
    const lines = text.split('\n');
    let out = '[\n';
    for (let i = 0; i < lines.length; i++) {
      if (lines[i].trim().length === 0) {
        continue;
      }
      out += '  ' + JSON.stringify(lines[i]) + (i < lines.length - 1 ? ',\n' : '\n');
    }
    out += ']\n';
    return out;
  }

  // ---------- 具体转换实现 ----------
  static htmlToText(html: string): string {
    let s = html;
    s = s.replace(/<br\s*\/?>/gi, '\n');
    s = s.replace(/<\/p>/gi, '\n');
    s = s.replace(/<\/h[1-6]>/gi, '\n');
    s = s.replace(/<\/li>/gi, '\n');
    s = s.replace(/<[^>]+>/g, '');
    s = TextConverter.decodeHtmlEntities(s);
    return s.replace(/\n{3,}/g, '\n\n').trim();
  }

  static mdToPlain(md: string): string {
    let s = md;
    s = s.replace(/^#{1,6}\s+/gm, '');
    s = s.replace(/\*\*([^*]+)\*\*/g, '$1');
    s = s.replace(/\*([^*]+)\*/g, '$1');
    s = s.replace(/`([^`]+)`/g, '$1');
    s = s.replace(/\[([^\]]+)\]\([^)]+\)/g, '$1');
    return s;
  }

  static htmlToMd(html: string): string {
    let s = html;
    s = s.replace(/<h1[^>]*>(.*?)<\/h1>/gi, '\n# $1\n\n');
    s = s.replace(/<h2[^>]*>(.*?)<\/h2>/gi, '\n## $1\n\n');
    s = s.replace(/<h3[^>]*>(.*?)<\/h3>/gi, '\n### $1\n\n');
    s = s.replace(/<li[^>]*>(.*?)<\/li>/gi, '- $1\n');
    s = s.replace(/<strong>(.*?)<\/strong>/gi, '**$1**');
    s = s.replace(/<b>(.*?)<\/b>/gi, '**$1**');
    s = s.replace(/<em>(.*?)<\/em>/gi, '*$1*');
    s = s.replace(/<code>(.*?)<\/code>/gi, '`$1`');
    s = s.replace(/<pre[^>]*>(.*?)<\/pre>/gis, '\n```\n$1\n```\n');
    s = s.replace(/<br\s*\/?>/gi, '\n');
    s = s.replace(/<\/p>/gi, '\n\n');
    s = s.replace(/<[^>]+>/g, '');
    s = TextConverter.decodeHtmlEntities(s);
    return s.replace(/\n{3,}/g, '\n\n').trim();
  }

  static csvToMd(csv: string): string {
    const rows = TextConverter.parseCsv(csv);
    if (rows.length === 0) {
      return csv;
    }
    let out = '| ' + rows[0].join(' | ') + ' |\n';
    out += '|' + rows[0].map((c: string) => '---').join('|') + '|\n';
    for (let i = 1; i < rows.length; i++) {
      out += '| ' + rows[i].join(' | ') + ' |\n';
    }
    return out;
  }

  static csvToHtml(csv: string): string {
    const rows = TextConverter.parseCsv(csv);
    let body = '<table border="1" cellpadding="6" cellspacing="0" style="border-collapse:collapse">\n';
    for (let i = 0; i < rows.length; i++) {
      body += '<tr>\n';
      for (let j = 0; j < rows[i].length; j++) {
        const tag = i === 0 ? 'th' : 'td';
        body += '  <' + tag + '>' + TextConverter.escapeHtml(rows[i][j]) + '</' + tag + '>\n';
      }
      body += '</tr>\n';
    }
    body += '</table>\n';
    return '<!DOCTYPE html>\n<html>\n<head>\n<meta charset="utf-8">\n<title>FormatGo</title>\n</head>\n<body>\n' + body + '</body>\n</html>\n';
  }

  static jsonToCsv(text: string): string {
    try {
      const parsed = JSON.parse(text) as Object[];
      if (!Array.isArray(parsed) || parsed.length === 0) {
        return '';
      }
      const first = parsed[0];
      if (typeof first !== 'object' || first === null) {
        return '';
      }
      const keys = Object.keys(first);
      let out = keys.join(',') + '\n';
      for (let i = 0; i < parsed.length; i++) {
        const row = parsed[i];
        if (typeof row !== 'object' || row === null) {
          continue;
        }
        const vals: string[] = [];
        for (let k = 0; k < keys.length; k++) {
          const v = (row as Record<string, Object>)[keys[k]];
          let sv = '';
          if (v !== null && v !== undefined) {
            sv = typeof v === 'string' ? v : JSON.stringify(v);
          }
          vals.push(TextConverter.csvEscape(sv));
        }
        out += vals.join(',') + '\n';
      }
      return out;
    } catch (e) {
      return '';
    }
  }

  static csvToJson(csv: string): string {
    const rows = TextConverter.parseCsv(csv);
    if (rows.length < 2) {
      return '';
    }
    const headers = rows[0];
    const arr: string[] = [];
    for (let i = 1; i < rows.length; i++) {
      const obj: Record<string, string> = {};
      for (let j = 0; j < headers.length; j++) {
        obj[headers[j]] = rows[i][j] !== undefined ? rows[i][j] : '';
      }
      arr.push(JSON.stringify(obj));
    }
    return '[\n  ' + arr.join(',\n  ') + '\n]\n';
  }

  /** CSV 解析（支持引号转义、字段内逗号与换行） */
  static parseCsv(text: string): string[][] {
    const rows: string[][] = [];
    let row: string[] = [];
    let field = '';
    let inQuotes = false;
    const t = text.replace(/\r\n/g, '\n');
    for (let i = 0; i < t.length; i++) {
      const c = t.charAt(i);
      if (inQuotes) {
        if (c === '"') {
          if (i + 1 < t.length && t.charAt(i + 1) === '"') {
            field += '"';
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field += c;
        }
      } else {
        if (c === '"') {
          inQuotes = true;
        } else if (c === ',') {
          row.push(field);
          field = '';
        } else if (c === '\n') {
          row.push(field);
          rows.push(row);
          row = [];
          field = '';
        } else {
          field += c;
        }
      }
    }
    if (field.length > 0 || row.length > 0) {
      row.push(field);
      rows.push(row);
    }
    return rows;
  }

  static escapeHtml(s: string): string {
    return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  static decodeHtmlEntities(s: string): string {
    return s.replace(/&nbsp;/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"').replace(/&amp;/g, '&').replace(/&#39;/g, "'");
  }

  static csvEscape(s: string): string {
    if (s.indexOf(',') >= 0 || s.indexOf('"') >= 0 || s.indexOf('\n') >= 0) {
      return '"' + s.replace(/"/g, '""') + '"';
    }
    return s;
  }
}
