import { fileIo, statfs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

// Extensions accepted by Chromium's file loader and the corresponding
// FileOpen filters. A MIME hint must never turn an unknown file into HTML.
const formats: string[][] = [
  ['html htm shtml shtm ehtml', 'general.html text/html'],
  ['xhtml xht xhtm', 'general.xhtml application/xhtml+xml'],
  ['mht mhtml', 'general.web-archive multipart/related application/x-mimearchive'],
  ['pdf', 'com.adobe.pdf application/pdf'],
  ['txt text', 'general.plain-text text/plain'],
  ['md markdown markdn mdown', 'general.markdown text/markdown'],
  ['vtt', 'text/vtt'],
  ['rss', 'general.rss application/rss+xml'],
  ['xml', 'general.xml application/xml text/xml'],
  ['json', 'general.json application/json'],
  ['css', 'general.css text/css'],
  ['js mjs', 'general.java-script text/javascript application/javascript'],
  ['jpg jpeg jpe jfif pjpeg pjp', 'general.jpeg image/jpeg image/jpg image/pjpeg'],
  ['png', 'general.png image/png image/x-png'],
  ['apng', 'image/apng'],
  ['jxl', 'image/jxl'],
  ['gif', 'general.gif image/gif'],
  ['svg svgz', 'general.svg-image image/svg+xml'],
  ['webp', 'com.google.webp image/webp'],
  ['avif', 'org.aomedia.avif-image image/avif'],
  ['ico', 'com.microsoft.ico image/x-icon image/vnd.microsoft.icon'],
  ['bmp', 'com.microsoft.bmp image/bmp'],
  ['xbm', 'general.xbitmap-image image/x-xbitmap'],
  ['mp3', 'general.mp3 audio/mpeg audio/mp3 audio/x-mp3'],
  ['wav', 'com.microsoft.waveform-audio audio/wav audio/x-wav'],
  ['flac', 'general.flac audio/flac'],
  ['ogg oga opus', 'general.ogg org.xiph.ogg org.xiph.opus-audio audio/ogg application/ogg audio/opus'],
  ['aac', 'general.aac audio/aac'],
  ['m4a m4b', 'general.mpeg-4-audio audio/x-m4a audio/mp4'],
  ['mka', 'org.matroska.mka audio/matroska audio/x-matroska'],
  ['webm weba', 'org.webmproject.webm video/webm audio/webm'],
  ['mkv', 'org.matroska.mkv video/matroska video/x-matroska'],
  ['ogv ogm', 'general.ogv video/ogg'],
  ['3gp 3gpp', 'general.3gpp video/3gpp'],
  ['mp4 mp4v mpeg4 m4v', 'general.mpeg-4 com.apple.m4v video/mp4 video/x-m4v video/m4v']
];

export function fileExtension(name: string, hint: string): string {
  const extension = name.toLowerCase().match(/\.([a-z0-9]+)$/)?.[1];
  if (!extension) { return ''; }
  const type = hint.split(';')[0].trim().toLowerCase();
  for (const row of formats) {
    if (!row[0].split(' ').includes(extension)) { continue; }
    if (!type || type === 'general.file' || type === 'application/octet-stream' ||
        row[1].split(' ').includes(type) || (type === 'message/rfc822' && row[0] === 'mht mhtml')) {
      return extension;
    }
  }
  return '';
}

// Temporary snapshots belong only to FileOpen. Forget old copies on the
// next launch, and never follow paths supplied by another application.
export async function expireFiles(tempDir: string, desktop: boolean = false): Promise<void> {
  if (!tempDir) { return; }
  const directory = tempDir + (desktop ? '/desktop-open' : '/phone-open');
  try {
    if (!await fileIo.access(directory)) { return; }
    for (const name of await fileIo.listFile(directory)) {
      if (!/^[0-9a-f-]{36}\.[a-z0-9]+$/i.test(name)) { continue; }
      const path = directory + '/' + name;
      const info = await fileIo.stat(path);
      if (Date.now() / 1000 - info.mtime > 86400) { await fileIo.unlink(path); }
    }
  } catch {}
}

// Return a decoded path only for document-manager files. Other providers
// grant access to a URI, never to an equivalent path in our own sandbox.
export async function openFile(uri: string, hint: string, bundle: string, tempDir: string,
  desktop: boolean = false): Promise<string> {
  const match = /^file:\/\/([a-zA-Z0-9_.-]+)(\/[^?#]+)$/.exec(uri);
  if (!match || match[1].toLowerCase() === bundle.toLowerCase() ||
      /%2f|%5c/i.test(match[2])) { return ''; }
  let path = '';
  try { path = decodeURIComponent(match[2]); } catch { return ''; }
  if (/[\\\x00-\x1f\x7f]/.test(path) || /\/(\.{1,2})?(\/|$)/.test(path)) { return ''; }
  const docs = match[1] === 'docs';
  if (docs ? !/^\/storage\/Users\/(currentUser|[0-9]+)\//.test(path) :
    match[1] !== 'media' && !/^[a-zA-Z0-9_-]+(\.[a-zA-Z0-9_-]+)+$/.test(match[1])) { return ''; }
  const extension = fileExtension(path, hint);
  if (!extension) { return ''; }
  const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
  try {
    const info = await fileIo.stat(file.fd);
    if (!info.isFile()) { return ''; }
    // Keep relative resources and large media in place. Chromium escapes
    // the decoded path once and can only load resources the OS grants.
    if (docs) { return path; }
    if (!tempDir || info.size > 512 * 1024 * 1024 ||
        info.size + 64 * 1024 * 1024 > await statfs.getFreeSize(tempDir)) { return ''; }
    const directory = tempDir + (desktop ? '/desktop-open' : '/phone-open');
    if (!await fileIo.access(directory)) { await fileIo.mkdir(directory, true); }
    const target = directory + '/' + util.generateRandomUUID(true) + '.' + extension;
    try {
      await fileIo.copyFile(file.fd, target);
      return target;
    } catch {
      try { await fileIo.unlink(target); } catch {}
      return '';
    }
  } finally {
    await fileIo.close(file);
  }
}
