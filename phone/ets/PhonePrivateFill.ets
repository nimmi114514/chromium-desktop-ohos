import { url } from '@kit.ArkTS';
import { webview } from '@kit.ArkWeb';
import { PhoneFieldBounds } from './PhoneSiteDialog';

// This script has no native proxy and no password literals. A native gesture
// creates a port for one document, addressed to its exact HTTPS origin. The
// only outbound messages from the document are geometry and status. Never
// serialize field values or form actions back to the browser.
export const PRIVATE_LOGIN_SCRIPT: string = `
(() => {
  if (window !== top || !isSecureContext || location.protocol !== 'https:') return;
  const setValue = Function.call.bind(Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set);
  const parse = JSON.parse;
  const stringify = JSON.stringify;
  const send = Function.call.bind(MessagePort.prototype.postMessage);
  const close = Function.call.bind(MessagePort.prototype.close);
  const listen = Function.call.bind(EventTarget.prototype.addEventListener);
  const dispatch = Function.call.bind(EventTarget.prototype.dispatchEvent);
  const makeEvent = Event;
  const url = URL;
  const editable = el => el instanceof HTMLInputElement && el.isConnected &&
    el.ownerDocument === document && !el.disabled && !el.readOnly &&
    el.getBoundingClientRect().width > 0 && el.getBoundingClientRect().height > 0 &&
    (el.checkVisibility ? el.checkVisibility({checkVisibilityCSS:true,checkOpacity:true}) :
      getComputedStyle(el).visibility === 'visible' && getComputedStyle(el).opacity !== '0');
  const box = el => {
    const r = el.getBoundingClientRect();
    return {left:r.left,top:r.top,width:r.width,height:r.height};
  };
  function login(field) {
    if (!editable(field) || !/^(text|email|tel|number|password)$/.test(field.type)) return;
    const form = field.form;
    const action = form ? form.action : location.href;
    try { if (typeof action !== 'string' || new url(action, location.href).protocol !== 'https:') return; }
    catch (_) { return; }
    let group = form || field.parentElement;
    while (!form && group && !group.querySelector('input[type="password" i]')) group = group.parentElement;
    if (!group) return;
    const inputs = Array.from(group.querySelectorAll('input')).filter(e => e.form === form && editable(e));
    const passwords = inputs.filter(e => e.type === 'password');
    if (passwords.length !== 1 || passwords[0].autocomplete.includes('new-password')) return;
    const pass = passwords[0];
    const candidates = inputs.slice(0, inputs.indexOf(pass)).filter(e =>
      /^(text|email|tel|number)$/.test(e.type) && !/one-time-code|cc-|new-password/.test(e.autocomplete));
    const user = candidates.find(e => e.autocomplete.includes('username')) ||
      (candidates.length === 1 ? candidates[0] : null);
    if (field !== pass && field !== user) return;
    return {form, action, pass, user};
  }
  let revoke;
  listen(window, 'message', e => {
    if (!e.isTrusted || e.data !== 'chromium.private.login.v1' || e.ports.length !== 1) return;
    if (e.source && (e.source !== window || e.origin !== location.origin)) return;
    e.stopImmediatePropagation();
    if (revoke) revoke();
    const port = e.ports[0], field = document.activeElement, href = location.href;
    const pair = login(field);
    if (!pair || document.visibilityState !== 'visible') {
      send(port, 'unavailable'); close(port); return;
    }
    const abort = new AbortController();
    const options = {capture:true, signal:abort.signal};
    let pending = true;
    const expiry = setTimeout(() => finish('expired'), 120000);
    function finish(status) {
      if (!pending) return;
      pending = false;
      clearTimeout(expiry);
      abort.abort();
      revoke = null;
      send(port, status);
      close(port);
    }
    revoke = () => finish('expired');
    listen(window, 'pagehide', revoke, options);
    listen(window, 'hashchange', revoke, options);
    listen(window, 'popstate', revoke, options);
    listen(document, 'focusin', ev => { if (ev.target !== field) finish('expired'); }, options);
    function valid() {
      if (!pending || href !== location.href || document.visibilityState !== 'visible') return false;
      const current = document.activeElement;
      if (current !== field && current !== document.body) return false;
      const now = login(field);
      return now && now.user === pair.user && now.pass === pair.pass &&
        now.form === pair.form && now.action === pair.action;
    }
    let armed = false;
    listen(port, 'message', message => {
      if (!valid() || message.data === 'cancel') return finish('expired');
      if (message.data === 'check' && !armed) {
        armed = true;
        send(port, 'ready');
        return;
      }
      if (!armed) return finish('expired');
      armed = false;
      try {
        const data = parse(message.data);
        if (data.origin !== location.origin || !data.password || !valid()) return finish('expired');
        if (pair.user && data.username) setValue(pair.user, data.username);
        setValue(pair.pass, data.password);
        finish('filled');
        for (const input of [data.username && pair.user, pair.pass]) {
          if (!input) continue;
          dispatch(input, new makeEvent('input', {bubbles:true}));
          dispatch(input, new makeEvent('change', {bubbles:true}));
        }
      } catch (_) { finish('expired'); }
    }, options);
    port.start();
    send(port, stringify({origin:location.origin, passwordFocused:field === pair.pass,
      usernameBounds:pair.user ? box(pair.user) : undefined, passwordBounds:box(pair.pass)}));
  }, true);
})();
`;

export interface PrivateForm {
  origin: string;
  passwordFocused: boolean;
  usernameBounds?: PhoneFieldBounds;
  passwordBounds: PhoneFieldBounds;
}

interface FillData {
  origin: string;
  username: string;
  password: string;
}

function usableBox(box: PhoneFieldBounds): boolean {
  return !!box && Number.isFinite(box.left) && Number.isFinite(box.top) &&
    Number.isFinite(box.width) && Number.isFinite(box.height) &&
    box.width > 0 && box.height > 0 && box.width < 32768 && box.height < 32768;
}

// No URL from a web message is trusted. The controller must still belong to
// the same foreground private tab, show the same URL and have a valid TLS chain.
export class PrivateFillChannel {
  readonly origin: string;
  readonly tab: number;
  readonly session: number;
  private readonly address: string;
  private readonly controller: webview.WebviewController;
  private port?: webview.WebMessagePort;
  private timer: number = -1;
  private waiting: boolean = false;
  private commit?: () => void;
  private complete?: (ok: boolean) => void;
  private readonly validTab: () => boolean;

  constructor(controller: webview.WebviewController, address: string, tab: number,
    session: number, validTab: () => boolean) {
    this.controller = controller;
    this.tab = tab;
    this.session = session;
    this.address = address;
    this.validTab = validTab;
    this.origin = new url.URL(address).origin;
  }

  valid(): boolean {
    try {
      return this.validTab() && this.origin.startsWith('https://') &&
        this.controller.getUrl() === this.address &&
        this.controller.getSecurityLevel() === webview.SecurityLevel.SECURE;
    } catch (_) { return false; }
  }

  open(found: (form: PrivateForm) => void, expired: () => void): void {
    if (!this.valid()) { expired(); return; }
    try {
      const ports = this.controller.createWebMessagePorts();
      this.port = ports[0];
      let probing = true;
      this.timer = setTimeout(expired, 1500);
      this.port.onMessageEvent((message: webview.WebMessage) => {
        if (!this.port) { return; }
        if (message === 'expired' || message === 'unavailable') { expired(); return; }
        if (!this.valid() || typeof message !== 'string' || message.length > 2048) { expired(); return; }
        if (probing) {
          probing = false;
          let form: PrivateForm;
          try { form = JSON.parse(message) as PrivateForm; } catch (_) { expired(); return; }
          if (!form || form.origin !== this.origin || !usableBox(form.passwordBounds) ||
              typeof form.passwordFocused !== 'boolean' ||
              ((!!form.usernameBounds || !form.passwordFocused) && !usableBox(form.usernameBounds!))) {
            expired(); return;
          }
          clearTimeout(this.timer);
          this.timer = setTimeout(expired, 120000);
          found(form);
          return;
        }
        if (message === 'ready' && this.commit) {
          const commit = this.commit;
          this.commit = undefined;
          commit();
        } else if (message === 'filled' && this.waiting) {
          this.complete?.(true);
        } else { expired(); }
      });
      this.controller.postMessage('chromium.private.login.v1', [ports[1]], this.origin);
    } catch (_) { expired(); }
  }

  fill(username: string, password: string, complete: (ok: boolean) => void): void {
    if (!this.port || !this.valid() || !password || this.complete) { complete(false); return; }
    this.complete = complete;
    clearTimeout(this.timer);
    this.timer = setTimeout(() => complete(false), 2000);
    this.commit = () => {
      if (!this.port || !this.valid()) { complete(false); return; }
      const value: FillData = {origin: this.origin, username, password};
      this.waiting = true;
      try { this.port.postMessageEvent(JSON.stringify(value)); } catch (_) { complete(false); }
    };
    try { this.port.postMessageEvent('check'); } catch (_) { complete(false); }
  }

  close(): void {
    clearTimeout(this.timer);
    this.commit = undefined;
    this.complete = undefined;
    const port = this.port;
    this.port = undefined;
    if (port) {
      try { port.postMessageEvent('cancel'); } catch (_) {}
      try { port.close(); } catch (_) {}
    }
  }
}
