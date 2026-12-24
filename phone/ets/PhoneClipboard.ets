import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import systemDateTime from '@ohos.systemDateTime';
import url from '@ohos.url';
import window from '@ohos.window';
import { domainSuffixes } from './PhoneDomainSuffixes';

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
  destination?: string;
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
  const patterns = await board.detectPatterns([pasteboard.Pattern.URL, pasteboard.Pattern.HTTP_URL]);
  const link = patterns.includes(pasteboard.Pattern.URL) || patterns.includes(pasteboard.Pattern.HTTP_URL);
  if ((!link && !plain) || board.getChangeCount() !== change) { return undefined; }
  return { change, link, text: '' };
}

// Model ClipboardImpl.getUrl(): take just the first web address in reading
// order. A leading/trailing CJK word is not part of a Latin hostname.
// Do not split a URL at balanced path parentheses.
function trimLink(value: string): string {
  let end = value.length;
  let depth = 0;
  for (let i = 0; i < end; ++i) {
    if (value[i] === '(') { depth++; }
    if (value[i] === ')') {
      if (depth === 0) { end = i; break; }
      depth--;
    }
  }
  return value.slice(0, end).replace(/[.,;!]+$/, '');
}

function webSuggestion(text: string, change: number): ClipboardSuggestion | undefined {
  const explicit = /^https?:\/\//i.test(text);
  const destination = explicit ? text : 'https://' + text;
  if (text.includes('\\') || /\s/.test(text)) { return undefined; }
  try {
    const parsed = url.URL.parseURL(destination);
    const host = parsed.hostname;
    if (!host || parsed.username || parsed.password || !/^https?:$/i.test(parsed.protocol)) { return undefined; }
    if (/(?:^|\.)-|-(?:\.|$)/.test(host)) { return undefined; }
    if (!explicit && !domainSuffixes.includes(' ' + host.slice(host.lastIndexOf('.') + 1).toLowerCase() + ' ')) {
      return undefined;
    }
    return { change, link: true, text, destination };
  } catch (_) { return undefined; }
}

export function classifyClipboard(raw: string, change: number): ClipboardSuggestion | undefined {
  const text = raw.trim();
  if (!text || text.length > 8192 || /[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]/.test(text)) {
    return undefined;
  }
  // Never salvage a nested host from a command, credentials or a malformed
  // authority. Only plain HTTP(S) is eligible for navigation.
  if (/(?:^|\s)(?:javascript|data|file|content|chrome|chrome-native|about|intent|blob|ftp|mailto|tel):/i.test(text) ||
      /(?:^|[^a-z0-9+.-])(?!https?:)[a-z][a-z\d+.-]*:\/\//i.test(text) ||
      /https?:\/\/[^\s/?#]*[@\\]/i.test(text)) { return undefined; }
  const pattern = /(?:^|[\s\u3400-\u9fff，。！？；：“”‘’、（）【】《》(<,"'])((?:https?:\/\/)?(?:[a-z0-9-]{1,63}\.)+[a-z0-9-]{1,63}(?::\d{1,5})?(?:[/?#][^\s<>"'，。！？；：“”‘’、（）【】《》]*)?)/ig;
  let match = pattern.exec(text);
  while (match) {
    const candidate = trimLink(match[1]);
    // Don't accept part of a longer label, a malformed port or an email.
    const after = text.slice(pattern.lastIndex, pattern.lastIndex + 2);
    if (!/^[a-z0-9_@:\\-]|^\.[a-z0-9-]/i.test(after)) {
      const suggestion = webSuggestion(candidate, change);
      if (suggestion) { return suggestion; }
    }
    match = pattern.exec(text);
  }
  // Keep standalone localized domains, intranet hosts and IP literals working.
  if (/^https?:\/\//i.test(text) && !/\s/.test(text)) { return webSuggestion(text, change); }
  return { change, link: false, text };
}

export async function readClipboard(board: pasteboard.SystemPasteboard, change: number): Promise<ClipboardSuggestion | undefined> {
  if (board.getChangeCount() !== change || clipboardLifetime(change) <= 0) { return undefined; }
  const data = await board.getData();
  if (board.getChangeCount() !== change || clipboardLifetime(change) <= 0) { return undefined; }
  const plain = data.getPrimaryText();
  if (plain) { return classifyClipboard(plain, change); }
  const uri = data.getPrimaryUri();
  const suggestion = uri && /^https?:\/\//i.test(uri) ? classifyClipboard(uri, change) : undefined;
  return suggestion?.link ? suggestion : undefined;
}
