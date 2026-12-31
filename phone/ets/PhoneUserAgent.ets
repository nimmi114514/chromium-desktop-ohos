export function phoneRelease(major: number, minor: number): string {
  return String(major) + '.' + String(minor);
}

export class PrivateUserAgents {
  mobile: string;
  desktop: string;
  version: string;
  release: string;

  constructor(original: string, release: string) {
    this.release = release;
    const chrome = original.match(/Chrome\/(\d+(?:\.\d+)*)/);
    const ark = original.match(/ArkWeb\/[\d.]+/);
    this.version = chrome ? chrome[1].split('.')[0] + '.0.0.0' : '';
    const product = ' AppleWebKit/537.36 (KHTML, like Gecko)' + (this.version ? ' Chrome/' + this.version : '');
    // Keep the actual ArkWeb version and report OpenHarmony in Client Hints.
    this.mobile = 'Mozilla/5.0 (Phone; OpenHarmony ' + release + '; Android 10)' + product +
      ' Mobile Safari/537.36 ' + (ark ? ark[0] : 'ArkWebCompat');
    this.desktop = 'Mozilla/5.0 (X11; Linux aarch64)' + product + ' Safari/537.36';
  }
}
