// The Android Content scheme supplies both tones for a single wallpaper.
// Store the pair together so appearance changes never trigger another sample.
export interface ThemeTints {
  toolbar: string;
  field: string;
  ink: string;
  subtle: string;
  accent: string;
  onAccent: string;
  surface: string;
  surfaceContainer: string;
  surfaceLow: string;
  surfaceHighest: string;
  outline: string;
  container: string;
  onContainer: string;
  disabled: string;
  outlineVariant: string;
  surfaceHigh: string;
}

export interface WallpaperColors {
  light: ThemeTints;
  dark: ThemeTints;
}

export interface WallpaperPalette {
  sampled?: boolean;
  source: string;
  colors: WallpaperColors;
}

function validTints(tints: ThemeTints): boolean {
  return !!tints && [tints.toolbar, tints.field, tints.ink, tints.subtle, tints.accent, tints.onAccent,
    tints.container, tints.onContainer, tints.outline, tints.outlineVariant, tints.surface, tints.surfaceLow,
    tints.surfaceContainer, tints.surfaceHigh, tints.surfaceHighest, tints.disabled]
    .every((value: string) => typeof value === 'string' && /^#[\dA-Fa-f]{6}$/.test(value));
}

export function validWallpaperColors(colors?: WallpaperColors): boolean {
  return !!colors && validTints(colors.light) && validTints(colors.dark);
}

interface WallpaperSize {
  width: number;
  height: number;
}

export function wallpaperSampleSize(width: number, height: number): WallpaperSize {
  if (width <= 0 || height <= 0) { throw new Error('Invalid wallpaper size'); }
  const ratio = Math.min(1, 96 / Math.max(width, height));
  return { width: Math.max(1, Math.round(width * ratio)), height: Math.max(1, Math.round(height * ratio)) };
}

export function wallpaperThumbnail(source: string): string {
  // Keep the original image and its aspect ratio. The gallery previews use a
  // different crop. Leave unknown and signed URLs to the on-screen fallback.
  const match = /^(https:\/\/(?:[a-z0-9-]+\.)*googleusercontent\.com\/[^?#=\s]+)(?:=(?:s\d+|w\d+-h\d+)(?:-[a-z0-9]+)*)?$/i.exec(source);
  return match ? match[1] + '=s96-k-no-nd' : '';
}

export function restorePalette(saved: string, source: string): WallpaperPalette | undefined {
  if (!source || !saved) { return undefined; }
  try {
    const palette = JSON.parse(saved) as WallpaperPalette;
    if (palette.source === source && validWallpaperColors(palette.colors)) {
      return palette;
    }
  } catch {}
  return undefined;
}

export function themeSource(wallpaper: string, preset: string): string {
  return wallpaper || (preset ? 'preset:' + preset : '');
}

export function privateTheme(privateMode: boolean, hub: boolean, hubPrivate: boolean, settings: boolean): boolean {
  return !settings && (hub ? hubPrivate : privateMode);
}

export function themeTints(palette: WallpaperPalette | undefined, source: string,
    dark: boolean, incognito: boolean, whileReplacing?: WallpaperColors): ThemeTints | undefined {
  if (incognito || !source) { return undefined; }
  const colors = palette?.source === source ? palette.colors : whileReplacing;
  return dark ? colors?.dark : colors?.light;
}

function withAlpha(hex: string, alpha: string): string {
  return '#' + alpha + hex.slice(1).toUpperCase();
}

// System Menu/bindMenu/bindContextMenu blur + Chrome theme tint and highlight.
// No immersive material: the standard blur material is kept, only its color
// overlay and the MenuItem interactive tokens follow the chosen Chrome palette.
export function menuBlurOptions(colors: PhoneColors): ContextMenuOptions {
  return {
    backgroundBlurStyle: BlurStyle.COMPONENT_ULTRA_THICK,
    backgroundEffect: {
      radius: 60,
      saturation: 1,
      brightness: 1,
      color: colors.menuTint
    },
    colorMode: AnchoredColorMode.FOLLOW_TARGET
  };
}

// A late decode or native reply for a replaced wallpaper must not repaint the
// current theme. A new image can start immediately, without waiting on the old one.
export class WallpaperRequest {
  private sequence: number = 0;
  private source: string = '';

  start(source: string): number {
    if (!source || this.source === source) { return 0; }
    this.source = source;
    return ++this.sequence;
  }

  matches(id: number, source: string): boolean {
    return id === this.sequence && !!source && this.source === source;
  }

  finish(id: number): void {
    if (id === this.sequence) { this.source = ''; }
  }

  clear(): void { this.source = ''; }
}

// Some devices return BGRA or row-aligned pixels. The native bridge receives
// only packed RGBA for the image node, never a screenshot of the page.
export function packedWallpaper(bytes: Uint8Array, width: number, height: number,
    stride: number, bgra: boolean): Uint8Array {
  if (width <= 0 || height <= 0 || width > 100 || height > 100 ||
      stride < width * 4 || bytes.length < (height - 1) * stride + width * 4) {
    throw new Error('Invalid wallpaper sample dimensions');
  }
  const rgba = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; ++y) {
    for (let x = 0; x < width; ++x) {
      const src = y * stride + x * 4;
      const dst = (y * width + x) * 4;
      rgba[dst] = bytes[src + (bgra ? 2 : 0)];
      rgba[dst + 1] = bytes[src + 1];
      rgba[dst + 2] = bytes[src + (bgra ? 0 : 2)];
      rgba[dst + 3] = bytes[src + 3];
    }
  }
  return rgba;
}

// Keep the default resource bindings when a custom theme is not active. Both
// window layouts and their dialogs use these same semantic Material roles.
export class PhoneColors {
  toolbar: ResourceColor;
  tabStrip: ResourceColor;
  page: ResourceColor;
  field: ResourceColor;
  ink: ResourceColor;
  subtle: ResourceColor;
  selected: ResourceColor;
  accent: ResourceColor;
  onSelected: ResourceColor;
  ntp: ResourceColor;
  module: ResourceColor;
  tile: ResourceColor;
  search: ResourceColor;
  hubSwitch: ResourceColor;
  card: ResourceColor;
  outline: ResourceColor;
  menu: ResourceColor;
  bookmarkSurface: ResourceColor;
  folderTile: ResourceColor;
  folderInk: ResourceColor;
  menuTool: ResourceColor;
  menuToolDisabled: ResourceColor;
  menuIcon: ResourceColor;
  menuIconDisabled: ResourceColor;
  menuRule: ResourceColor;
  snackbarSurface: ResourceColor;
  menuTint: ResourceColor;

  arkTheme?: CustomTheme;

  constructor(tints?: ThemeTints, dark: boolean = false) {
    this.menuTint = '#00000000';
    if (tints) {
      const highlight = withAlpha(tints.accent, dark ? '3D' : '26');
      const hover = withAlpha(tints.accent, dark ? '29' : '14');
      const backdrop = dark ? tints.surfaceHighest : tints.surface;
      this.menuTint = withAlpha(backdrop, dark ? 'E6' : 'F2');
      // ArkUI controls that use system tokens (e.g. text carets and
      // checkboxes) must follow the same palette as the browser's Views.
      this.arkTheme = { colors: {
        brand: tints.accent, fontPrimary: tints.ink, fontSecondary: tints.subtle,
        fontEmphasize: tints.accent, fontOnPrimary: tints.onAccent,
        iconPrimary: tints.ink, iconSecondary: tints.subtle, iconEmphasize: tints.accent,
        backgroundPrimary: tints.surface, backgroundSecondary: tints.surfaceLow,
        compBackgroundPrimary: tints.toolbar, compBackgroundSecondary: tints.field,
        compBackgroundEmphasize: tints.accent, compDivider: tints.outlineVariant,
        interactiveHover: hover, interactiveClick: highlight, interactivePressed: highlight
      } };
    }
    this.toolbar = tints?.toolbar ?? $r('app.color.phone_toolbar');
    this.page = tints?.toolbar ?? $r('app.color.phone_page');
    // Android TabUiThemeUtil uses SurfaceContainerHighest behind the tabs.
    // The omnibox uses SurfaceContainerHigh by day and Highest at night.
    this.field = tints?.field ?? $r('app.color.phone_field');
    this.tabStrip = tints?.surfaceHighest ?? this.field;
    this.ink = tints?.ink ?? $r('app.color.phone_ink');
    this.subtle = tints?.subtle ?? $r('app.color.phone_subtle');
    this.selected = tints?.accent ?? $r('app.color.phone_selected');
    this.accent = tints?.accent ?? $r('app.color.phone_accent');
    this.onSelected = tints?.onAccent ?? $r('app.color.phone_on_selected');
    this.ntp = (dark ? tints?.surface : tints?.surfaceContainer) ?? $r('app.color.phone_ntp');
    this.module = tints?.toolbar ?? $r('app.color.phone_module');
    this.tile = (dark ? tints?.surfaceHigh : tints?.surfaceContainer) ?? $r('app.color.phone_tile');
    this.search = tints?.surfaceLow ?? $r('app.color.phone_search');
    this.hubSwitch = tints?.surfaceContainer ?? $r('app.color.phone_hub_switch');
    this.card = tints?.surfaceHighest ?? $r('app.color.phone_card');
    this.outline = tints?.outline ?? $r('app.color.phone_outline');
    this.menu = (dark ? tints?.surfaceHighest : tints?.surface) ?? $r('app.color.phone_menu');
    this.bookmarkSurface = tints?.surface ?? $r('app.color.phone_bookmark_surface');
    this.folderTile = tints?.container ?? $r('app.color.phone_folder_tile');
    this.folderInk = tints?.onContainer ?? $r('app.color.phone_folder_ink');
    this.menuTool = (dark ? tints?.surfaceLow : tints?.surfaceContainer) ?? $r('app.color.phone_menu_tool');
    this.menuToolDisabled = (dark ? tints?.surfaceContainer : tints?.surfaceHighest) ?? $r('app.color.phone_menu_tool_disabled');
    this.menuIcon = tints?.subtle ?? $r('app.color.phone_menu_icon');
    this.menuIconDisabled = tints?.disabled ?? $r('app.color.phone_menu_icon_disabled');
    this.menuRule = tints?.outlineVariant ?? $r('app.color.phone_menu_rule');
    this.snackbarSurface = tints?.surfaceHigh ?? $r('app.color.phone_snackbar_surface');
  }
}
