// Use exact destinations, shared by the 158 navigation stack and private ArkWeb.
// A plain OpenHarmony UA gets legacy XHTML from Google and desktop HTML
// from Baidu. Do not include account, download, or unrelated subdomains.
export const PHONE_COMPAT_HOSTS: string[] = ['www.google.com', 'www.google.com.hk', 'www.baidu.com'];

export function phoneRelease(major: number, minor: number): string {
  return String(major) + '.' + String(minor);
}

export class PrivateUserAgents {
  mobile: string;
  compatible: string;
  desktop: string;
  version: string;
  release: string;

  constructor(original: string, release: string) {
    this.release = release;
    const chrome = original.match(/Chrome\/(\d+(?:\.\d+)*)/);
    const ark = original.match(/ArkWeb\/[\d.]+/);
    this.version = chrome ? chrome[1].split('.')[0] + '.0.0.0' : '';
    const product = ' AppleWebKit/537.36 (KHTML, like Gecko)' + (this.version ? ' Chrome/' + this.version : '');
    const platform = 'Mozilla/5.0 (Phone; OpenHarmony ' + release;
    // Keep the system's ArkWeb version when available. Some sites choose an
    // Android download when the UA only mentions OpenHarmony.
    const suffix = ')' + product + ' Mobile Safari/537.36 ' + (ark ? ark[0] : 'ArkWebCompat');
    this.mobile = platform + suffix;
    this.compatible = platform + '; Android 10' + suffix;
    this.desktop = 'Mozilla/5.0 (X11; Linux aarch64)' + product + ' Safari/537.36';
  }
}
