import { fileIo, fileUri } from '@kit.CoreFileKit';

export interface SavedTabPreview {
  source: string;
  aspect: number;
}

// Each file belongs to one regular tab and one URL. Index filenames at startup;
// ArkUI decodes the JPEG only when a card is displayed.
export class PhoneTabPreviews {
  private directory: string;
  private changed: (key: string, preview?: SavedTabPreview) => void;
  private files: Map<string, string> = new Map();
  private live?: Set<string>;
  private queue: Promise<void>;
  private revision: number = 0;

  constructor(cacheDir: string, changed: (key: string, preview?: SavedTabPreview) => void) {
    this.directory = cacheDir + '/phone-tab-previews';
    this.changed = changed;
    this.queue = this.readIndex().catch(() => {});
  }

  private async remove(name: string): Promise<void> {
    try { await fileIo.unlink(this.directory + '/' + name); } catch {}
  }

  private publish(key: string, name: string, width: number, height: number): void {
    this.files.set(key, name);
    this.changed(key, { source: fileUri.getUriFromPath(this.directory + '/' + name), aspect: width / height });
  }

  private async readIndex(): Promise<void> {
    if (!await fileIo.access(this.directory)) { await fileIo.mkdir(this.directory, true); }
    const names = (await fileIo.listFile(this.directory)).sort().reverse();
    for (const name of names) {
      const match = /^([A-F0-9]{32}-[A-F0-9]{64})\.(\d+)-(\d+)\.(\d+)x(\d+)\.jpg$/.exec(name);
      if (!match || this.files.has(match[1]) || Number(match[4]) < 1 || Number(match[5]) < 1) {
        await this.remove(name);
        continue;
      }
      this.publish(match[1], name, Number(match[4]), Number(match[5]));
    }
  }

  // Startup can publish a temporary blank tab before the real session arrives.
  // The caller only supplies the restored model, including tabs pending undo.
  retain(keys: Set<string>): void {
    if (this.live && keys.size === this.live.size && Array.from(keys).every((key: string) => this.live!.has(key))) { return; }
    this.live = keys;
    this.queue = this.queue.then(async () => {
      for (const key of Array.from(this.files.keys())) {
        if (this.live!.has(key)) { continue; }
        const name = this.files.get(key)!;
        this.files.delete(key);
        this.changed(key);
        await this.remove(name);
      }
    }).catch(() => {});
  }

  discard(key: string, source?: string): void {
    this.queue = this.queue.then(async () => {
      const name = this.files.get(key);
      if (!name || (source && fileUri.getUriFromPath(this.directory + '/' + name) !== source)) { return; }
      this.files.delete(key);
      this.changed(key);
      await this.remove(name);
    }).catch(() => {});
  }

  save(key: string, width: number, height: number, jpeg: ArrayBuffer): void {
    if (!this.live?.has(key) || width < 1 || height < 1 || !jpeg.byteLength) { return; }
    const name = key + '.' + Date.now() + '-' + (++this.revision) + '.' + width + 'x' + height + '.jpg';
    this.queue = this.queue.then(async () => {
      if (!this.live?.has(key)) { return; }
      const path = this.directory + '/' + name;
      const temp = name + '.tmp';
      let published = false;
      try {
        const file = await fileIo.open(this.directory + '/' + temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
        try {
          if (await fileIo.write(file.fd, jpeg) !== jpeg.byteLength) { return; }
        } finally { await fileIo.close(file); }
        if (!this.live?.has(key)) { return; }
        await fileIo.rename(this.directory + '/' + temp, path);
        published = true;
        const older = this.files.get(key);
        this.publish(key, name, width, height);
        if (older) { await this.remove(older); }
      } finally { if (!published) { await this.remove(temp); } }
    }).catch(() => {});
  }
}
