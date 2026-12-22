import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import systemDateTime from '@ohos.systemDateTime';
import url from '@ohos.url';
import window from '@ohos.window';

export const CLIPBOARD_BLOCKED_EVENT = 'chromium.phone.clipboardBlocked';

function granted(context: common.Context, permission: Permissions): boolean {
  try {
    return abilityAccessCtrl.createAtManager().checkAccessTokenSync(context.applicationInfo.accessTokenId,
      permission) === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
  } catch (_) { return false; }
}

// A PasteButton can authorize the native paste operation without granting
// the persistent permission used for a website or an omnibox action.
export function canPaste(context: common.Context): boolean {
  return granted(context, 'ohos.permission.READ_PASTEBOARD') || granted(context, 'ohos.permission.SECURE_PASTE');
}

export async function requestClipboardRead(context: common.UIAbilityContext): Promise<boolean> {
  if (granted(context, 'ohos.permission.READ_PASTEBOARD')) { return true; }
  try {
    const result = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,
      ['ohos.permission.READ_PASTEBOARD']);
    if (result.authResults[0] !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) { return false; }
    // Grant delivery can precede dismissal of the system dialog. Blink checks
    // document focus again when the website permission callback is resolved.
    const main = await window.getLastWindow(context);
    let focused = false;
    for (let attempt = 0; attempt < 25; attempt++) {
      await new Promise<void>((resolve) => { setTimeout(resolve, 50); });
      const active = main.isFocused();
      if (active && focused) { return true; }
      focused = active;
    }
    return false;
  } catch (_) { return false; }
}

export interface ClipboardSuggestion {
  change: number;
  link: boolean;
  text: string;
}

// Keep only the change counter and a local monotonic deadline. Clipboard
// producers need not use the same time base as this process.
let observedChange = -1;
let observedAt = 0;
const CLIPBOARD_MAX_AGE_MS = 180000;

export function clipboardLifetime(change: number): number {
  const now = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
  if (observedChange !== change) {
    observedChange = change;
    observedAt = now;
  }
  return CLIPBOARD_MAX_AGE_MS - (now - observedAt);
}

// Query only metadata before an explicit reveal or click. Pattern matching
// can also find a URL inside a sentence, so reclassify the actual content.
export async function detectClipboard(board: pasteboard.SystemPasteboard): Promise<ClipboardSuggestion | undefined> {
  const change = board.getChangeCount();
  if (clipboardLifetime(change) <= 0) { return undefined; }
  const types = await board.getMimeTypes();
  const plain = types.includes(pasteboard.MIMETYPE_TEXT_PLAIN);
  if (!plain && !types.includes(pasteboard.MIMETYPE_TEXT_URI)) { return undefined; }
  const patterns = await board.detectPatterns([pasteboard.Pattern.URL]);
  const link = patterns.includes(pasteboard.Pattern.URL);
  if ((!link && !plain) || board.getChangeCount() !== change) { return undefined; }
  return { change, link, text: '' };
}

export function classifyClipboard(raw: string, change: number): ClipboardSuggestion | undefined {
  const text = raw.trim();
  if (!text || text.length > 8192 || /[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]/.test(text)) {
    return undefined;
  }
  if (/^https?:\/\//i.test(text) && !/\s/.test(text)) {
    try {
      const parsed = url.URL.parseURL(text);
      if (!parsed.hostname || parsed.username || parsed.password || text.includes('\\')) { return undefined; }
      return { change, link: true, text };
    } catch (_) { return undefined; }
  }
  if (/^(?:javascript|data|file|content|chrome|chrome-native|about|intent|blob|ftp|mailto|tel):/i.test(text) ||
    /^[a-z][a-z\d+.-]*:\/\//i.test(text) && !/\s/.test(text)) { return undefined; }
  return { change, link: false, text };
}

export async function readClipboard(board: pasteboard.SystemPasteboard, change: number): Promise<ClipboardSuggestion | undefined> {
  if (board.getChangeCount() !== change || clipboardLifetime(change) <= 0) { return undefined; }
  const data = await board.getData();
  if (board.getChangeCount() !== change || clipboardLifetime(change) <= 0) { return undefined; }
  const plain = data.getPrimaryText();
  if (plain) { return classifyClipboard(plain, change); }
  const uri = data.getPrimaryUri();
  return uri && /^https?:\/\//i.test(uri) ? classifyClipboard(uri, change) : undefined;
}
