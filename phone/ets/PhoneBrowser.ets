import { PhoneBrowserControls } from './PhoneBrowserControls';
import { previewMemory } from './PhonePreviewMemory';
import { continuationPage, setContinuationUrl } from '../entryability/ContinuationAbility';
import { phoneHaptic } from './PhoneHaptics';
import { menuBlurOptions, PhoneColors, privateTheme, restorePalette, themeSource, themeTints, ThemeTints, validWallpaperColors,
  WallpaperColors, WallpaperPalette, WallpaperRequest } from './PhoneThemeColors';
import { sampleBackdrop, samplePhoto, wallpaperPixels } from './PhoneWallpaper';
import { DeviceUserAuthAdapter } from 'web_engine/src/main/ets/adapter/DeviceUserAuthAdapter';
import lazy { PhoneRuleList, PhoneSiteCategory, PhoneZoomSites } from './PhoneSiteSettings';
import lazy { PhoneSites, PhonePrivacy, PhoneSafety } from './PhonePrivacy';
import { biometricAvailable, GoogleVerification, PhoneGpmVerification } from './PhoneGpmVerification';
import { cableAvailable } from './PhoneCable';
import { restartForVault, validVaultRequest } from './PhoneVault';
import { SyncIssue, passkeySyncSummary, syncIssue, syncMessageDue } from './PhoneSync';
import { accessGroupKey, biometricDetail, SiteAccessGroup, SiteData, SiteZoom, desktopForHost, PrivacyState, SafetyState, SiteRule, SiteSetting, privacyPages, regularSiteData, siteLabels, siteSummary } from './PhoneSecurityModel';
import { picker } from '@kit.CoreFileKit';
import { VERSION_NAME } from 'BuildProfile';
import { AboutLink, PhoneAppVersion, projectUrl } from './PhoneAbout';
import { pickPhoneUpload, uploadMediaTypes } from 'web_engine/src/main/ets/utils/PhoneUpload';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { util, url } from '@kit.ArkTS';
import accessibility from '@ohos.accessibility';
import deviceInfo from '@ohos.deviceInfo';
import inputMethod from '@ohos.inputMethod';
import { canOfferExternalLink } from 'web_engine/src/main/ets/utils/PhoneExternalLinks';
import notificationManager from '@ohos.notificationManager';
import { SETTINGS_HEADER_WIDTH, STRIP_HEIGHT, WIDE_CONTENT_WIDTH, homeHeaderAlpha, homeSearchWidth, homeSideInset,
  HomeTileLayout, homeTileLayout, internalAddressLabel, nativeAddress, nativePageInset, nativeTabScene, omniboxPage, settingsAddressPage,
  SELECTION_MENU_GAP, SelectionMenuPlacement, selectionMenuPlacement, showStrip, splitSettings, sameTabBounds,
  TabBounds, tabColumns, tabletDisplay, TabPageBounds, tabPageBounds, tabTargetVisible,
  TabletToolbar, tabletToolbar, tabletLocation, twoColumnFeed } from './PhoneLayout';
import { CLIPBOARD_BLOCKED_EVENT, requestClipboardRead, ClipboardSuggestion } from 'web_engine/src/main/ets/utils/PhoneClipboard';
import lazy { PhoneOmnibox, SearchSuggestion, FrequentSite, PhoneOpenTab } from './PhoneOmnibox';
import { PhoneGridThumbnail, PhoneInactiveSettings, PhoneInactiveTabs } from './PhoneInactiveTabs';
import { PhoneGroupBar, PHONE_GROUP_BAR_HEIGHT } from './PhoneGroupBar';
import { defaultInactiveSettings, expiredInactive, inactiveCandidates, shouldSkipStartupArchive } from './PhoneInactivePolicy';
import { PhoneHubSelection, PhoneHubSelectionMark } from './PhoneHubSelection';
import { PhoneGroupListRow } from './PhoneGroupListRow';
import { PhoneGroupDialogs, COLOR_NAMES, groupColorHex, suggestedGroupColor } from './PhoneGroupDialogs';
import { PhoneTileMenu, PhoneGroupPicker } from './PhoneTileMenu';
import { PhoneTab, PhoneTabStrip } from './PhoneTabStrip';
import { display, ExpandedMenuOptions, SelectionMenu, window } from '@kit.ArkUI';
import { PhoneForegroundTab, PhonePageScroll, PhoneHomeCard, PhoneEdgeStretch, PhoneMotionFrame, PhoneMessageBanner, PhonePaneMotion, PhoneSheetPages, PhoneSwipeDismiss, barTransition, fadeSurface, menuTransition, popupTransition, resistedDrag, settingsPageSpring, settingsSearchTransition, toolbarSpring } from './PhoneMotion';
import { image } from '@kit.ImageKit';
import { systemShare } from '@kit.ShareKit';
import defaultAppMgr from '@ohos.bundle.defaultAppManager';
import { autoFillManager, common } from '@kit.AbilityKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { BusinessError, pasteboard } from '@kit.BasicServicesKit';
import { i18n, resourceManager } from '@kit.LocalizationKit';
import { webview } from '@kit.ArkWeb';
import { PhoneSnackbar, PhoneSnackbarItem, SnackbarSource } from './PhoneSnackbar';
import { PHONE_NOTICE_EVENT } from 'web_engine/src/main/ets/utils/PhoneNotice';
import { PhoneTabPreviews, SavedTabPreview } from './PhoneTabPreviews';
import { PhoneDownloadTask } from './PhoneDownloadTask';
import lazy { PhoneNativeSelection, selectionAnchorLineHeight, selectionAnchorHeight } from './PhoneNativeSelection';
import lazy { PhonePdf } from './PhonePdf';
import lazy { PhoneDownloadFeedback, PhoneDownloads } from './PhoneDownloads';
import lazy { PrivateFillChannel, PrivateForm, PRIVATE_LOGIN_SCRIPT } from './PhonePrivateFill';
import { allocatePrivateWidget, PhonePrivateSurface } from './PhonePrivateSurface';
import lazy { PhonePrivateTab, PRIVATE_START, privateDestination, privateSearchDestination } from './PhonePrivateTab';
import { HomeTheme, Palette, PALETTES, PhoneCustomization, ThemePane, ThemeTile, themeParent } from './PhoneCustomization';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { DoodleReply, LogoProgress, PhoneDoodle } from './PhoneDoodle';
import lazy { HomeProvider, HomeSearchRequest, ImageSourceKind, PhoneVoiceSearch, allowVoiceSearch,
  pickSearchImage, prepareSearchImage } from './PhoneHomeSearch';
import lazy { ClearPreview, PhoneDeletion } from './PhoneDeletion';
import lazy { PhoneRecentTabs } from './PhoneRecentTabs';
import { DiscoverCard, PhoneDiscover } from './PhoneDiscover';
import { PhoneSiteSearch, SiteSearchEngine as SearchEngine } from './PhoneSiteSearch';
import { advancedSettings, basicSettings, DARK_WEB_SITES_LABEL, DEVELOPER_OPTIONS, SITE_SEARCH_TOGGLE, MULTIPROCESS_TOGGLE,
  toolbarActions, searchSettings, rememberSetting, SettingsGroup } from './PhoneSettingsSearch';
import { AboutPreference, KernelVersion, PreferenceCheckbox, PreferenceGroup, PreferenceHeading, PhoneSettingsResults, AddressBarPreview, PhoneActionButton, PreferenceRadio, PreferenceSwitch, PreferenceRow, PreferenceValue } from './PhonePreference';
import lazy { PhoneHelp } from './PhoneHelp';
import lazy { PhoneSiteDialog, SiteDialogModel, SiteDialogAnswer, PhoneMenuAction, PhoneFieldBounds, PhoneAutofillRow, PhoneDeviceList, SheetViewport } from './PhoneSiteDialog';
import lazy { PhoneImagePreview, PhoneImagePreviewInfo, phoneImageContext, PHONE_IMAGE_PREVIEW_COMMAND } from './PhoneImagePreview';
import lazy { PhoneNotificationDialog, PhoneSigninAccount, PhoneSigninPage, PhoneSigninSheet } from './PhoneSignin';
import { PhoneHistoryPage, HistoryNotice } from './PhoneHistory';
import { PhoneLibrary, LibraryReply, LibraryRow, nextLibraryRequest } from './PhoneLibrary';
import { WebWindow, WebNodeHandleWindow } from 'web_engine';
import { BrowserStartupState } from 'web_engine/src/main/ets/utils/BrowserStartupRequest';
import { BrowserStartupNotice } from 'web_engine/src/main/ets/components/BrowserStartupNotice';
import { scrollWebToTop, StatusBarBackToTop } from 'web_engine/src/main/ets/components/StatusBarBackToTop';
import { CommandType, ConfigData, ContextType } from 'web_engine/src/main/ets/common/Constants';
import JsBindingUtils from 'web_engine/src/main/ets/utils/JsBindingUtils';
import { NativeContext, WindowBound } from 'web_engine/src/main/ets/interface/CommonInterface';
import CustomChildProcess from '../process/CustomChildProcess';

CustomChildProcess.toString();

interface TabPreview extends SavedTabPreview {
  key?: string;
  url: string;
}

interface PhoneTabKey { id: number; key: string; group?: string; device?: string }
interface TileDevice { id: string; name: string; active: string }
interface MemberBookmark {
  tile?: number;
  key?: string;
  privateUrl?: string;
  title?: string;
}
interface PhoneBookmarkCommand {
  selected?: MemberBookmark[];
  tab: number;
  tile?: number;
  privateUrl?: string;
  title?: string;
}
interface GroupUpdate {
  title?: string;
  group: string;
  updated: number;
}

interface SavedPhoneGroup {
  closing?: boolean;
  shared?: boolean;
  revision: string;
  urls: string[];
  guid: string;
  title: string;
  count: number;
  color: number;
  updated: number;
}

interface GroupListEntry extends SavedPhoneGroup {
  local?: PhoneTab;
  first?: boolean;
  last?: boolean;
}

interface GroupParams {
  selectionGroups?: string[];
  fromGroupDialog?: boolean;
  sourceGroup?: string;
  sourceCount?: number;
  group?: string;
  title?: string;
  color?: number;
  ids?: number[];
  target?: number;
}
interface GroupPrompt {
  saved?: SavedPhoneGroup;
  action: string;
  group: string;
  ids: number[];
  name: string;
  color: number;
  priv: boolean;
  hint: boolean;
  move?: GroupParams;
}
interface ToolbarPopup {
  kind: string;
  id: number;
  priv: boolean;
  group?: string;
  x: number;
  edge: number;
  width: number;
  bottom: boolean;
  pivot: string;
}
interface GroupSelection {
  selectionGroups?: string[];
  fromGroupDialog?: boolean;
  toolbar?: boolean;
  sourceGroup?: string;
  ids: number[];
  priv: boolean;
}
interface TabMove { from: number; target: number; inside: boolean }
interface HubIntent {
  command: string;
  wholeGroup?: boolean;
  ids?: number[];
  group?: string;
  title?: string;
}
interface PhoneLanguage {
  id: string;
  title: string;
  nativeName: string;
  editable: boolean;
}
const privacyModeTimeoutMs = 2500;
const selectionButtonHeight = 28;
const selectionMenuPadding = 6;

interface SettingsTarget { title: string }

interface SyncResolution {
  biometricUpgrade?: boolean;
  passkeys?: boolean;
  revision: number;
  error: number;
}
interface SyncTypeRow {
  key: string;
  on: boolean;
  editable: boolean;
}
interface PhoneSigninRequest { firstRun: boolean; key: string }
interface PhraseInput { revision: number; create: boolean; phrase: string }
interface PhoneAccount {
  passkeySync?: string;
  tabGroupSyncActive?: boolean;
  passkeyReady?: boolean;
  accounts?: PhoneSigninAccount[];
  syncError?: number;
  vaultRestartRequired?: boolean;
  historyOffer?: string;
  canDecrypt?: boolean;
  canEncrypt?: boolean;
  encryptionKnown?: boolean;
  name?: string;
  portrait?: string;
  canSignout?: boolean;
  allowNext?: boolean;
  allowRestart?: boolean;
  allowEditable?: boolean;
  suggest?: boolean;
  suggestEditable?: boolean;
  improve?: boolean;
  improveEditable?: boolean;
  passphrase?: boolean;
  revision: number;
  email: string;
  allowed: boolean;
  status: string;
  full: boolean;
  all: boolean;
  offerSync: boolean;
  types: SyncTypeRow[];
}
interface SyncSelection {
  revision: number;
  type: string;
  enabled: boolean;
}
const syncNames = new Map<string, string>([
  ['bookmarks', '书签'], ['preferences', '设置'], ['passwords', '密码和通行密钥'], ['autofill', '地址及更多信息'],
  ['typedUrls', '历史记录'], ['tabs', '打开的标签页'], ['savedTabGroups', '标签页组'],
  ['readingList', '阅读清单'], ['payments', '付款方式'], ['themes', '主题'],
  ['extensions', '扩展程序'], ['apps', '应用'], ['productComparison', '商品比较'], ['cookies', 'Cookie']
]);
const syncStatus = new Map<string, string>([
  ['active', '已连接到 Google 同步服务'], ['reauth', '同步已暂停，请重新登录'],
  ['starting', '正在连接同步服务…'], ['disabled', '同步服务不可用'],
  ['attention', '同步需要处理'], ['passphrase', '需要同步密码短语']
]);
let nextDoodleRequest = 0;
let nextDiscoverRequest = 0;
interface PhoneSiteDetails {
  pageInfoOrigin?: string;
  secureConnection?: boolean;
  thirdPartyCookies?: boolean;
  canEditCookies?: boolean;
  allowedSites?: number;
  blockedSites?: number;
}
interface HomeTabPreview { id: number; image: image.PixelMap; aspect: number }
interface FixedThemeRequest { id: number; url: string }
interface DailyThemeRequest { id: number; collection: string; token: string }
interface ClosedHubTab {
  id: number;
  title: string;
  start: boolean;
  group?: string;
  groupTitle?: string;
  saved?: boolean;
}

interface SystemFillValues {
  username: string;
  password: string;
}

let privateFillSerial: number = 0;

interface PrivatePasswordRequest {
  action: string;
  session: number;
  origin?: string;
  step?: number;
  choice?: string;
}

interface PrivatePasswordReply {
  session: number;
  step: number;
  kind: string;
  accounts?: string[];
  rows?: PhoneAutofillRow[];
  title?: string;
  body?: string;
  positive?: string;
  negative?: string;
  denyPrimary?: boolean;
  username?: string;
  password?: string;
}

interface SiteQuery {
  rulesFor?: string;
  siteRequest?: number;
  clearHost?: string;
  category?: string;
  remove?: string;
  secondary?: string;
  ruleValue?: number;
  precise?: boolean;
  resetHost?: string;
  resetZoom?: string;
}

interface PaintTile {
  row: number;
  top: number;
  height: number;
  source: string;
}

// Retain only the visible tiles and neighbours. Distances use fractions of
// the unzoomed image width, independent of screen density and bitmap downsampling.
interface StartupPaint {
  key: string;
  tab: number;
  columns: number;
  rows: number;
  anchor: number;
  extent: number;
  width: number;
  height: number;
  offset: number;
  viewport: number;
}

interface PaintPoint {
  key: string;
  x: number;
  y: number;
  scale: number;
}

interface BrowserState extends PhoneSiteDetails {
  processMode?: string;
  scrollTab?: number;
  scrollPhase?: string;
  scrollRatio?: number;
  phoneCreatedGroup?: string;
  phoneReopenedGroup?: string;
  phoneSavedGroups?: SavedPhoneGroup[];
  phoneGroupUpdates?: GroupUpdate[];
  phoneSavedGroupsChanged?: boolean;
  paintKey?: string;
  paintJpeg?: string;
  paintRow?: number;
  paintRows?: number;
  paintColumns?: number;
  paintHeight?: number;
  paintAnchor?: number;
  paintViewport?: number;
  privatePasswords?: PrivatePasswordReply;
  pendingClosedTabs?: ClosedHubTab[];
  phoneResolvedClosures?: number[];
  phoneCanSaveGroups?: boolean;
  tileCanSend?: boolean;
  emptyOverview?: boolean;
  privateLink?: string;
  backgroundTabFrom?: number;
  signinWebTab?: number;
  navigationTab?: number;
  pdfPreview?: string;
  fullscreenTab?: number;
  pageFullscreen?: boolean;
  fullscreenOrigin?: string;
  showStartPage?: boolean;
  startupContentReady?: boolean;
  paintPending?: boolean;
  paintUnavailable?: string;
  restorePreviewKey?: string;
  previewReady?: boolean;
  webDocument?: boolean;
  continuableDocument?: boolean;
  loadProgress?: number;
  leavePhoneWindow?: boolean;
  hapticTab?: number;
  hapticTick?: boolean;
  pullTab?: number;
  pullDistance?: number;
  pullReload?: boolean;
  downloadOperationError?: string;
  downloadCount?: number;
  downloadReceived?: number;
  downloadTotal?: number;
  downloadComplete?: boolean;
  pageSave?: string;
  bookmarkRequest?: number;
  pageBookmarkId?: string;
  bookmarkResult?: string;
  bookmarkItem?: LibraryRow;
  bookmarkedTabs?: number;
  accountFolders?: boolean;
  localBookmark?: boolean;
  downloadId?: string;
  downloadHost?: string;
  downloadBytes?: number;
  desktopSite?: boolean;
  loading?: boolean;
  privateProfile?: boolean;
  privateClosed?: number;
  privateCloseCancelled?: number;
  privateFailed?: number;
  closePrivateModel?: boolean;
  readerUnavailable?: boolean;
  addressUnavailable?: boolean;
  desktopPageUnavailable?: boolean;
  phonePage?: string;
  phonePageTab?: number;
  translationTab?: number;
  translationDocument?: string;
  translationPhase?: string;
  translationFrom?: string;
  translationTo?: string;
  translationLanguages?: SearchEngine[];
  inactiveTabs?: PhoneTab[];
  scanRegular?: PhoneTab[];
  scanInactive?: PhoneTab[];
  scanActive?: number;
  tileOptionsId?: number;
  tileMuted?: boolean;
  tileBookmarked?: boolean;
  tileDeviceId?: number;
  tileDevices?: TileDevice[];
  tileSent?: boolean;
  regularModelReady?: boolean;
  passkeyUnlock?: number;
  passkeyNotice?: string;
  passkeyTab?: number;
  vaultRestart?: string;
  phoneBiometricResult?: boolean;
  vaultState?: string;
  doodle?: DoodleReply;
  siteDialog?: SiteDialogModel;
  siteDialogClosed?: number;
  siteDialogUpdate?: number;
  imagePreviewData?: string;
  devices?: PhoneDeviceList;
  httpAuthUser?: string;
  shareUrl?: string;
  netLogFormat?: string;
  shareTitle?: string;
  shareTab?: number;
  themeCollections?: ThemeTile[];
  themeImages?: ThemeTile[];
  themeCollectionId?: string;
  phoneTheme?: HomeTheme;
  paletteRequest?: number;
  wallpaperColors?: WallpaperColors;
  themeRefreshFailed?: boolean;
  themeRequestId?: number;
  browserColorScheme?: string;
  siteOrigin?: string;
  colorTab?: number;
  pageColor?: number;
  phraseAccepted?: boolean;
  account?: PhoneAccount;
  siteSettings?: SiteSetting[];
  iconFor?: string;
  png?: string;
  suggestFor?: string;
  suggestTab?: number;
  suggestions?: SearchSuggestion[];
  engine?: string;
  searchTemplate?: string;
  engines?: SearchEngine[];
  changed?: string;
  historyInfoRequest?: number;
  historyOtherForms?: boolean;
  historyClearSucceeded?: boolean;
  clearPreview?: number;
  clearSites?: number;
  clearHistoryAllowed?: boolean;
  clearTabs?: number;
  clearDomain?: string;
  phonePreferences?: SiteSetting[];
  privacy?: PrivacyState;
  safety?: SafetyState;
  rulesFor?: string;
  siteRules?: SiteRule[];
  siteZooms?: SiteZoom[];
  siteRequest?: number;
  siteData?: SiteData[];
  siteAdded?: boolean;
  googleVerification?: GoogleVerification;
  googleUvState?: string;
  passkeyProvider?: string;
  passkeyPlatform?: string;
  passkeyGoogle?: boolean;
  passkeyCustom?: boolean;
  passwordAuthEnabled?: boolean;
  passwordAuthAvailable?: boolean;
  passwordAuthEditable?: boolean;
  defaultZoom?: number;
  zoomTab?: number;
  zoomOrigin?: string;
  zoomPercent?: number;
  selectedEngineId?: string;
  siteSearchEnabled?: boolean;
  siteSearchConfigured?: boolean;
  siteSearchWritable?: boolean;
  engineError?: string;
  homeProvider?: HomeProvider;
  discoverRequest?: number;
  discoverStatus?: string;
  discoverCards?: DiscoverCard[];
  imageSearchFailed?: boolean;
  protectionLevel?: number;
  protectionEditable?: boolean;
  translateChoices?: PhoneLanguage[];
  translateAlways?: PhoneLanguage[];
  translateNever?: PhoneLanguage[];
  translateTarget?: string;
  preferredLanguages?: PhoneLanguage[];
  availableLanguages?: PhoneLanguage[];
  languageEditable?: boolean;
  downloadsFolder?: string;
  request?: number;
  rows?: LibraryRow[];
  next?: string;
  sites?: FrequentSite[];
  active: number;
  back: boolean;
  forward: boolean;
  tabs: PhoneTab[];
  previewId?: number;
  previewKey?: string;
  previewWidth?: number;
  previewHeight?: number;
  pendingPreviews?: string[];
  jpeg?: string;
}

// A custom animatable property runs on the UI thread. Ordinary height
// animations only report the destination layout to onSizeChange. Measure
// the private tab spring once to drive both ArkWeb and the ArkUI layers.
@AnimatableExtend(Column)
function phoneBarExtent(height: number) {
  .height(height)
}

const listeners = new Map<number, (state: BrowserState) => void>();
let bound = false;

function receiveState(widget: number, json: string): void {
  listeners.get(widget)?.(JSON.parse(json) as BrowserState);
}

PersistentStorage.persistProp('phoneInactiveDays', 21);
// Mirror Android's IPH_PDF_PAGE_DOWNLOAD windows. Store only UTC day
// numbers, never a document ID, URL, title or private browsing event.
function pdfHintDays(history: string, downloaded: number, today: number): number[] {
  if (downloaded > 0 && today - downloaded < 360) { return []; }
  const days = history.split(',').map((value: string) => Number(value))
    .filter((day: number) => Number.isInteger(day) && day > 0 && today - day < 360);
  if (days.length >= 3 || days.some((day: number) => today - day < 14)) { return []; }
  return days.concat(today);
}

PersistentStorage.persistProp('phonePdfHintDays', '');
PersistentStorage.persistProp('phonePdfDownloadedDay', 0);
PersistentStorage.persistProp('phoneGroupHintCount', 0);
PersistentStorage.persistProp('phoneInactiveDuplicates', -1);
PersistentStorage.persistProp('phoneInactiveAutoClose', false);
PersistentStorage.persistProp('phoneInactiveNotice', true);
PersistentStorage.persistProp('phoneRegularLaunchSurface', 'home');
PersistentStorage.persistProp('phoneLastSearchEngine', '');
PersistentStorage.persistProp('phoneLastHomeProvider', '');
PersistentStorage.persistProp('phoneBackdrop', '');
PersistentStorage.persistProp('phoneWallpaperPalette', '');
PersistentStorage.persistProp('phoneCompletedSigninWelcome', false);
PersistentStorage.persistProp('phoneSyncMessageTime', 0);
PersistentStorage.persistProp('phoneFirstRunSigninStarted', false);
PersistentStorage.persistProp('phoneNotificationPromptHandled', false);
PersistentStorage.persistProp('phoneShowHome', true);
PersistentStorage.persistProp('phonePrivateLock', false);
PersistentStorage.persistProp('phoneGoogleBiometrics', true);
PersistentStorage.persistProp('phoneShowZoom', false);
PersistentStorage.persistProp('phoneRecentSettings', '[]');
PersistentStorage.persistProp('phoneDeveloperEnabled', false);
PersistentStorage.persistProp('phoneMultiprocess', false);
PersistentStorage.persistProp('phoneCustomHome', '');
PersistentStorage.persistProp('phoneToolbarShortcutEnabled', false);
PersistentStorage.persistProp('phoneToolbarShortcutAction', '分享此页');
PersistentStorage.persistProp('phoneUseCustomHome', false);
PersistentStorage.persistProp('phoneToolbarBottom', false);
PersistentStorage.persistProp('phoneDarkWebWanted', false);
// Read the previous ArkUI-only preference once when upgrading the phone profile.
PersistentStorage.persistProp('phoneUiTheme', '');
PersistentStorage.persistProp('phoneVisibleShortcuts', true);
PersistentStorage.persistProp('phoneNtpBackground', '');
PersistentStorage.persistProp('phoneDismissedDefaultTiles', '[]');
PersistentStorage.persistProp('phoneResumeCard', true);
PersistentStorage.persistProp('phoneNtpCards', true);
PersistentStorage.persistProp('phoneNtpDiscover', false);
PersistentStorage.persistProp('phoneNtpColor', '');
PersistentStorage.persistProp('phoneNtpNextColor', 0);
PersistentStorage.persistProp('phoneShortcuts', '[]');

let storage = LocalStorage.getShared();

@Entry(storage)
@Component
struct PhoneBrowser {
  @Provide('phoneColors') colors: PhoneColors = new PhoneColors();
  @LocalStorageLink('xcomponentId') windowId: string = '';
  @LocalStorageLink('startUri') launchUri: string = '';
  @StorageLink('phoneRegularLaunchSurface') lastRegularSurface: string = 'home';
  @State private restoringWebPage: boolean = false;
  @State private restorePreviewKey: string = '';
  private restoreTimer: number = -1;
  @State private paint: StartupPaint | undefined = undefined;
  @State private paintTiles: PaintTile[] = [];
  private requestedPaintRow?: number;
  private paintViewportHeight: number = 0;
  private failedPaintRows: number[] = [];
  @State private paintVisible: boolean = false;
  @State private paintPending: boolean = false;
  @State private paintFading: boolean = false;
  @State private paintOpacity: number = 1;
  @State private paintZoom: number = 1;
  private pendingStartupPaint?: BrowserState;
  @State private completedPaintTab: number = -1;
  private completedPaintUrl: string = '';
  private completedPaintProgress: number = -1;
  private paintScroller: Scroller = new Scroller();
  private paintPinch?: PaintPoint;
  private settledPaintPoint?: PaintPoint;
  private paintTouch: boolean = false;
  private paintScrolling: boolean = false;
  private paintReady: boolean = false;
  private paintRun: number = 0;
  private paintBackgrounded: boolean = false;
  private paintStage?: window.WindowStage;
  private pausedPaintKey: string = '';
  @StorageLink('phoneLastSearchEngine') lastSearchEngine: string = '';
  @StorageLink('phoneLastHomeProvider') lastHomeProvider: string = '';
  @StorageLink('phoneBackdrop') savedBackdrop: string = '';
  @StorageLink('phoneWallpaperPalette') savedPalette: string = '';
  @State @Watch('syncBarColors') wallpaperPalette: WallpaperPalette | undefined = undefined;
  private lastTints?: ThemeTints;
  private paletteRequest: WallpaperRequest = new WallpaperRequest();
  private previousWallpaperColors?: WallpaperColors;
  private paletteTimer: number = -1;
  private paletteRetries: number = 0;
  @State private mountingEngine: boolean = false;
  @State private launchVisible: boolean = true;
  @State private awaitingRestore: boolean = true;
  private earlyNavigation: string = '';
  private earlyCommand: string = '';
  private pendingHomeAction?: () => void;
  private pendingFilePath: string = '';
  private fileSourceTab: number = -1;
  private externalFileTab: number = -1;
  private backdropRequest: number = 0;
  private passiveRefresh: boolean = false;
  private refreshRetryAfter: number = 0;
  @State tabs: PhoneTab[] = [];
  @State address: string = '';
  @State @Watch('syncBarColors') currentUrl: string = '';
  @State @Watch('activeControlsChanged') activeId: number = -1;
  @State pageBookmarkId: string = '';
  private bookmarkRequest: number = 0;
  private bookmarkPage: string = '';
  @State @Watch('updateContinuation') regularWebDocument: boolean = false;
  @State @Watch('updateContinuation') pdfPreview: string = '';
  @StorageLink('phonePdfHintDays') pdfHintHistory: string = '';
  @StorageLink('phonePdfDownloadedDay') pdfDownloadedDay: number = 0;
  private pdfHintShown: boolean = false;
  @State private pdfHintDocument: string = '';
  @State private pdfHighlight: string = '';
  @State topInset: number = 0;
  @State bottomInset: number = 0;
  @State largeScreen: boolean = false;
  @State landscape: boolean = false;
  @State windowWidth: number = 0;
  @State windowHeight: number = 0;
  private ntpScroller: Scroller = new Scroller();
  private shortcutScroller: Scroller = new Scroller();
  @State private homePullTab: number = -1;
  @State private homePullRequest: number = 0;
  @State private homePullLogo: number = 0;
  private homePullTimer: number = -1;
  @State private ntpScrollY: number = 0;
  @State @Watch('syncBarColors') pageColor: number = -1;
  @State back: boolean = false;
  @State pullDistance: number = 0;
  @State private webRefreshing: boolean = false;
  private webRefreshTimer: number = -1;
  private webRefreshSettled: boolean = false;
  @State privateRefreshId: number = -1;
  @State toolbarDragX: number = 0;
  @State toolbarDragY: number = 0;
  @State private tabEntryX: number = 0;
  private pendingEntryTab: number = -1;
  private pendingEntryFromLeft: boolean = false;
  private tabEntryRun: number = 0;
  private tabEntryTimer: number = -1;
  @State private toolbarSwipePreview?: TabPreview = undefined;
  @State private toolbarSwipeFrame: TabBounds = { x: 0, y: 0, width: 1, height: 1 };
  @State private toolbarSwipeX: number = 0;
  private toolbarSwipeTarget: number = -1;
  private toolbarSwipeSide: number = 1;
  private toolbarSwipeSettling: boolean = false;
  private toolbarSwipeRevealStarted: boolean = false;
  private toolbarSwipeRun: number = 0;
  private toolbarSwipeRevealTimer: number = -1;
  private toolbarOutgoingCapture: number = -1;
  private toolbarAxis: string = '';
  private toolbarStartTab: number = -1;
  private toolbarStartPrivate: boolean = false;
  @State forward: boolean = false;
  @State @Watch('homeOverlayChanged') tabSheet: boolean = false;
  @State @Watch('secondaryChanged') library: string = '';
  @State libraryBack: number = 0;
  @State libraryChange: number = 0;
  @State libraryReply: LibraryReply = { request: 0, rows: [], next: '' };
  @State searchingSettings: boolean = false;
  @State settingsQuery: string = '';
  @StorageLink('phoneRecentSettings') recentSettings: string = '[]';
  @StorageLink('phoneDeveloperEnabled') developerEnabled: boolean = false;
  @StorageLink('phoneMultiprocess') multiprocess: boolean = false;
  @StorageProp('phoneProcessLaunch') processLaunch: string = '';
  @State processMode: string = '';
  @State preferences: SiteSetting[] = [];
  private googleVerification: PhoneGpmVerification = new PhoneGpmVerification();
  @StorageLink('phoneGoogleBiometrics') googleBiometrics: boolean = true;
  @State googleUvState: string = '';
  @State googleBiometricAvailable: boolean = false;
  @State passkeyProvider: string = '';
  @State passkeyPlatform: string = '';
  @State passkeyGoogle: boolean = false;
  @State passkeyCustom: boolean = false;
  @State passkeyPending: boolean = false;
  @State passwordAuthEnabled: boolean = false;
  @State passwordAuthAvailable: boolean = false;
  @State passwordAuthEditable: boolean = false;
  @State quickDelete: boolean = false;
  @State deleting: boolean = false;
  @State clearPeriod: number = 6;
  @State clearPreview: ClearPreview = { request: 0, sites: 0, domain: '', tabs: 0, historyAllowed: true };
  private menuNav: NavPathStack = new NavPathStack();
  private settingsNav: NavPathStack = new NavPathStack();
  private lastToolbarInset: string = '';
  private updatingViewport: boolean = false;
  private regularScrolling: boolean = false;
  private regularControlsLive: boolean = false;
  private controls: PhoneBrowserControls = new PhoneBrowserControls();
  private controlsRun: number = 0;
  private controlsUnlock: number = 0;
  private controlsPinned: boolean = false;
  private largeTablet: boolean = false;
  private desktopWindow: boolean = false;
  @State private controlsTarget: number = 56;
  @State private visibleBar: number = 56;
  private privateScrollTimer: number = -1;
  private privateScrollY: number = 0;
  private privateScrollMax: number = 0;
  private privateTouching: boolean = false;
  private privateMoved: boolean = false;
  private privateScrolling: boolean = false;
  @State zoom: number = 100;
  @StorageLink('phoneShowZoom') showZoom: boolean = false;
  @State zoomPanel: boolean = false;
  @State siteZoom: number = 100;
  @State zoomOrigin: string = '';
  @State downloadFolder: string = '';
  @State selectedEngineId: string = '';
  @State protectionLevel: number = -1;
  @State protectionEditable: boolean = false;
  @State privacy: PrivacyState = {};
  @State safety: SafetyState = {};
  @State safetyReady: boolean = false;
  @State siteRules: SiteRule[] = [];
  @State accessGroup: SiteAccessGroup = {key:'',name:'',summary:'',count:0};
  @State siteZooms: SiteZoom[] = [];
  @State guideStep: number = 0;
  @State siteData: SiteData[] = [];
  @State readingSites: boolean = false;
  @State siteHost: string = '';
  private siteRequest: number = 0;
  @State rulesFor: string = '';
  @State siteAdded: number = 0;
  @StorageLink('phonePrivateLock') privateLock: boolean = false;
  @State screenLockAvailable: boolean = false;
  @State privateLocked: boolean = false;
  private authEpoch: number = 0;
  private authenticating: boolean = false;
  @State preferredLanguages: PhoneLanguage[] = [];
  @State availableLanguages: PhoneLanguage[] = [];
  @State languageEditable: boolean = false;
  @State languageQuery: string = '';
  @State searchingLanguage: boolean = false;
  @State languagePickerMode: string = 'add';
  @State translateChoices: PhoneLanguage[] = [];
  @State translateAlways: PhoneLanguage[] = [];
  @State translateNever: PhoneLanguage[] = [];
  @State translateTarget: string = '';
  @State languageDrag: string = '';
  @State languageOffset: number = 0;
  @StorageLink('phoneUseCustomHome') useCustomHome: boolean = false;
  @StorageLink('phoneCustomHome') customHome: string = '';
  @StorageLink('phoneToolbarShortcutEnabled') shortcutEnabled: boolean = false;
  @StorageLink('phoneToolbarShortcutAction') shortcutAction: string = '分享此页';
  @State homeDraft: string = '';
  @State homeInvalid: boolean = false;
  @State private addressLeft: number = 0;
  @State private addressWidth: number = 0;
  @State private addressHero: boolean = false;
  private fromHomeSearch: boolean = false;
  private languageScroller: Scroller = new Scroller();
  private translationScroller: Scroller = new Scroller();
  private settingsScroller: Scroller = new Scroller();
  private settingsRailScroller: Scroller = new Scroller();
  @StorageLink('phoneToolbarBottom') @Watch('syncBarColors') bottomToolbar: boolean = false;
  @StorageLink('phoneDarkWebWanted') darkWebWanted: boolean = false;
  @State @Watch('syncBarColors') browserColorScheme: string = '';
  @StorageProp('phoneEffectiveColorMode') @Watch('syncBarColors') effectiveColorMode: number = -1;
  @State @Watch('syncBarColors') signinSheet: boolean = false;
  @State phrase: string = '';
  @State confirmPhrase: string = '';
  @State phraseError: string = '';
  @State creatingPhrase: boolean = false;
  @StorageLink('phoneCompletedSigninWelcome') welcomeDone: boolean = false;
  @StorageLink('phoneFirstRunSigninStarted') firstRunSigninStarted: boolean = false;
  @StorageLink('phoneNotificationPromptHandled') notificationPromptHandled: boolean = false;
  @State private pageVisible: boolean = false;
  private vaultAttached: boolean = false;
  private readonly vaultRequest: string = AppStorage.get<string>('phoneVaultRequest') || '';
  private vaultPending?: SyncResolution;
  private vaultTimer: number = -1;
  @State private vaultPhase: string = 'loading';
  @State private vaultLate: boolean = false;
  @State private vaultReturnFailed: boolean = false;
  private checkingNotifications: boolean = false;
  private notificationDialog?: CustomDialogController;
  private siteController?: CustomDialogController;
  @State @Watch('controlsLockChanged') private sitePromptId: number = 0;
  private privateChannel?: PrivateFillChannel;
  private privateForm?: PrivateForm;
  private privateStage: string = '';
  private privateStep: number = 0;
  private privateSheet?: CustomDialogController;
  private privateProbe: number = -1;
  private privateResume: number = -1;
  @State private privateBar: SiteDialogModel | undefined = undefined;
  private fillTimeout: number = -1;
  private fillResume: number = -1;
  private privateLinkDialog?: CustomDialogController;
  private privateLinkAnswer?: (choice: string) => void;
  private privateBackgroundIds: Set<number> = new Set();
  private privatePasswordMenu?: WebContextMenuResult;
  private privatePasswordUrl: string = '';
  private privatePasswordTimer: number = -1;
  @State @Watch('messageControlsChanged') private quietPermission: SiteDialogModel | undefined = undefined;
  @State @Watch('messageControlsChanged') private passwordNotice: SiteDialogModel | undefined = undefined;
  @State private fillingBar: SiteDialogModel | undefined = undefined;
  private touchedSelectionId: number = 0;
  @State selectionMenu: SiteDialogModel | undefined = undefined;
  @State private selectionExpanded: boolean = false;
  @State private privateMore: SiteDialogModel | undefined = undefined;
  @State private imagePreview?: PhoneImagePreviewInfo = undefined;
  @State private imagePreviewOpen: boolean = false;
  @State private imageFlightOpen: boolean = false;
  @State private imageFlightImage?: image.PixelMap = undefined;
  @State private imageFlightBounds: TabBounds = { x: 0, y: 0, width: 1, height: 1 };
  @State private imageFlightCorner: number = 28;
  @State private imageFlightOpacity: number = 1;
  private imageFlightExpanded: boolean = false;
  private imageFlightFading: boolean = false;
  private imageFlightRun: number = 0;
  private imageFlightFallback: number = -1;
  private imageFlightUrl: string = '';
  private imageFlightFrom: number = -1;
  private privateSelectionText: string = '';
  private privateSelectionX: number = 0;
  private privateSelectionY: number = 0;
  private emptyRegularHub: boolean = false;
  private siteDialogQueue: SiteDialogModel[] = [];
  private nextPrivatePromptId: number = -1;
  @State @Watch('homeOverlayChanged') signinStage: string = '';
  @State signinFailed: boolean = false;
  private signinOrigin: string = '';
  private signinSourceLibrary: string = '';
  private signinSourceSettings: string[] = [];
  private signinSourcePrivate: boolean = false;
  private signinSourceTab: number = -1;
  private signinTab: number = -1;
  private signinHistoryRevision: number = -1;
  private acceptingHistory: boolean = false;
  private signinExistingTabs: number[] = [];
  @State choosingAccount: boolean = false;
  @State knownKey: string = '';
  @StorageLink('phoneSyncMessageTime') syncMessageTime: number = 0;
  @State private syncProblem?: SyncIssue = undefined;
  @State @Watch('messageControlsChanged') private syncMessagePending: boolean = false;
  @State account: PhoneAccount = {
    revision: 0, email: '', allowed: false, status: 'loading', full: false, all: false, offerSync: false, types: []
  };
  @State engine: string = '';
  @State historyNotice: HistoryNotice = { request: 0, otherForms: false };
  @State historyClearResult: number = 0;
  @State engines: SearchEngine[] = [];
  @State siteSearchEnabled: boolean = false;
  @State siteSearchConfigured: boolean = false;
  @State siteSearchWritable: boolean = false;
  @State engineResult: number = 0;
  @State engineError: string = '';
  @State siteSettings: SiteSetting[] = [];
  @State suggestions: SearchSuggestion[] = [];
  @State @Watch('syncBarColors') finding: boolean = false;
  @State findText: string = '';
  @StorageLink('phoneShowHome') showHome: boolean = true;
  @State @Watch('syncBarColors') editing: boolean = false;
  @State @Watch('controlsLockChanged') menuOpen: boolean = false;
  @State toolbarPopup: ToolbarPopup | undefined = undefined;
  @State private stripMenuId: number = -1;
  @State private collapsedStripGroups: string[] = [];
  @State private stripMenuGroup: string = '';
  private stripGroupName?: string;
  private stripMenuAnchor: number = 0;
  private stripMenuPrivate: boolean = false;
  @State @Watch('syncBarColors') showStartPage: boolean = false;
  @State loadProgress: number = -1;
  @State @Watch('onPrivateModeChanged') privateMode: boolean = false;
  @State @Watch('controlsLockChanged') pageFullscreen: boolean = false;
  private privateFullscreenHandler?: FullScreenExitHandler;
  private privateFullscreenTab: number = -1;
  private changingSystemBars: boolean = false;
  private pendingFullscreenBars?: boolean;
  @State private startupState: BrowserStartupState = BrowserStartupState.Ready;
  private retryStartup?: () => void;
  private launchFrameReady: boolean = false;
  private launchResultReady: boolean = false;

  private updateStartup(state: BrowserStartupState, retry: () => void): void {
    this.startupState = state;
    this.retryStartup = state === BrowserStartupState.Ready ? undefined : retry;
    this.launchResultReady = true;
    this.finishLaunch();
  }

  private finishLaunch(): void {
    // NodeHandle can report before the first frame and XComponent after it.
    // During a brief profile handoff keep the existing splash over the host.
    if (!this.launchVisible || !this.launchFrameReady || !this.launchResultReady) { return; }
    this.getUIContext().animateTo({ duration: 160, curve: Curve.EaseOut }, () => {
      this.launchVisible = false;
    });
  }

  @State desktopSite: boolean = false;
  @State loading: boolean = false;
  @State @Watch('messageControlsChanged') translationPhase: string = '';
  @State translationDocument: string = '';
  private dismissedTranslations: Map<number, string> = new Map();
  @State translationFrom: string = '';
  @State translationTo: string = '';
  @State translationPicker: boolean = false;
  @State siteSheet: boolean = false;
  @State sitePane: string = '';
  @State showSiteUrl: boolean = false;
  @State siteDetails: PhoneSiteDetails = {};
  @State defaultBrowser: boolean = false;
  @State doodle: PhoneDoodle = {};
  @State private doodleRequest: number = 0;
  private doodleTimer: number = -1;
  @State private showingLogoProgress: boolean = false;
  private logoProgress: LogoProgress = new LogoProgress((visible: boolean) => { this.showingLogoProgress = visible; });
  private doodleTab: number = -1;
  private doodleValidUntil: number = 0;
  @State private homeProvider: HomeProvider = { google: false, hasLogo: false, images: false, site: '' };
  @State private animatedLogo: string = '';
  @State private searchImage: HomeSearchRequest | undefined = undefined;
  @State private voiceRequest: HomeSearchRequest | undefined = undefined;
  private selectingImage: boolean = false;
  private readonly voiceCapable: boolean = canIUse('SystemCapability.AI.SpeechRecognizer') &&
    canIUse('SystemCapability.Multimedia.Audio.Capturer');
  @State @Watch('messageControlsChanged') pageActionMessage: string = '';
  @State pageActionButton: string = '';
  @State feedbackSequence: number = 0;
  @State downloadDetail: string = '';
  private transferTask?: PhoneDownloadTask;
  private pageActionExpiry: number = -1;
  @StorageLink('phoneContinuationUrl') @Watch('receiveContinuation') continuationUrl: string = '';
  @StorageLink('phoneOpenFiles') @Watch('receiveFiles') openFiles: string[] = [];
  @StorageLink('phoneOpenDownloads') @Watch('openDownloadNotification') openDownloadsRequested: boolean = false;
  @State downloadId: string = '';
  @State bookmarkSheet: boolean = false;
  @State savedBookmark: LibraryRow = {title:''};
  @State savedTitle: string = '';
  @State savedLocation: string = '';
  private bookmarkTimer: number = -1;
  private bookmarkToEdit?: LibraryRow;
  @State siteOrigin: string = '';
  @State pageRules: SiteSetting[] = [];
  @State recent: LibraryRow[] = [];
  @State recentPending: boolean = false;
  @State @Watch('onPrivateModeChanged') hubPrivate: boolean = false;
  @StorageLink('phoneInactiveDays') inactiveDays: number = 21;
  @StorageLink('phoneInactiveDuplicates') inactiveDuplicates: number = -1;
  @StorageLink('phoneInactiveAutoClose') inactiveAutoClose: boolean = false;
  @StorageLink('phoneInactiveNotice') inactiveNotice: boolean = true;
  @State inactiveTabs: PhoneTab[] = [];
  @State @Watch('inactiveSceneChanged') inactiveScene: string = '';
  @State inactiveBack: number = 0;
  private lastInactiveScan: number = 0;
  private applyInactiveSettings: boolean = false;
  private openingInactive?: PhoneTabKey[];
  @State tileMenu: PhoneTab | undefined = undefined;
  private groupPrefsRequested: boolean = false;
  @State groupToolbarMenu: boolean = false;
  private groupNameInput: TextInputController = new TextInputController();
  private editingGroup?: GroupParams;
  private editingGroupPrivate: boolean = false;
  @State selectingMembers: boolean = false;
  @State removingMember: boolean = false;
  private groupOrigin: TabBounds | undefined = undefined;
  @State groupPrompt: GroupPrompt | undefined = undefined;
  @State groupPicker: GroupSelection | undefined = undefined;
  @State groupBack: number = 0;
  @StorageLink('phoneGroupHintCount') groupHintCount: number = 0;
  @State tileRect: TabBounds = { x: 0, y: 0, width: 1, height: 1 };
  @State tileBookmarked: boolean = false;
  @State tileCanSend: boolean = false;
  @State canSaveGroups: boolean = false;
  private closureTabs: Map<number, ClosedHubTab[]> = new Map<number, ClosedHubTab[]>();
  @State targetTab: PhoneTab | undefined = undefined;
  @State tileDevices: TileDevice[] = [];
  @State regularTabs: PhoneTab[] = [];
  // Keep visited native tab views (folder stack, search and scroll offset)
  // mounted in their model. Restoring a session must not query inactive tabs.
  private visitedManagers: Set<number> = new Set();
  @State private snackbars: PhoneSnackbarItem[] = [];
  private nextSnackbar: number = 0;
  private snackbarTimer: number = -1;
  private showNotice = (message: ResourceStr): void => {
    if (this.pageVisible) { this.postSnackbar('notice', message); }
  };
  private keepHubOnUndo: boolean = false;
  @State privateIds: number[] = [];
  @State privateWidget: number = 0;
  @State privateNativeTabs: PhoneTab[] = [];
  private privateState?: BrowserState;
  private privateStarting: boolean = false;
  private privateClosing: boolean = false;
  private privatePending: Array<() => void> = [];
  private privateStartupTimer: number = -1;
  private privateDesktopHosts: Map<string, boolean> = new Map();
  private privatePages: Map<number, PhonePrivateTab> = new Map();
  private mountedPrivatePages: Set<number> = new Set();
  @State endingPrivateSession: boolean = false;
  private arkWebInitialized: boolean = false;
  private nextPrivateId: number = 1;
  private activePrivate: number = -1;
  private regularState?: BrowserState;
  private continuationTarget: number = -1;
  private continuationTimer: number = -1;
  private cableAnnounced: boolean = false;
  private requestedRegular: boolean = false;
  private searchTemplate: string = '';
  @State languages: SearchEngine[] = [];
  @State customizingHome: boolean = false;
  @State closingCustomization: boolean = false;
  @State themePane: ThemePane = 'main';
  @State themeCollections: ThemeTile[] = [];
  @State themeImages: ThemeTile[] = [];
  @State selectedCollection: ThemeTile = { id:'', title:'', preview:'' };
  @State @Watch('syncBarColors') homeTheme: HomeTheme = {};
  @State @Watch('syncBarColors') paintedWallpaper: string = '';
  @State catalogLoading: boolean = false;
  @State imagesLoading: boolean = false;
  @State pendingDaily: boolean = false;
  @StorageLink('phoneNtpCards') cardsVisible: boolean = true;
  @StorageLink('phoneNtpDiscover') @Watch('discoverChanged') discoverEnabled: boolean = false;
  @State private discoverCards: DiscoverCard[] = [];
  @State private discoverRequest: number = 0;
  @State private discoverStatus: string = '';
  private discoverTab: number = -1;
  private discoverTimer: number = -1;
  private discoverNext: number = 0;
  private discoverRetries: number = 0;
  private homeRevision: number = 0;
  @StorageLink('phoneNtpColor') @Watch('syncBarColors') colorName: string = '';
  @StorageLink('phoneNtpNextColor') nextColor: number = 0;
  @State defaultTiles: FrequentSite[] = [];
  @StorageLink('phoneNtpBackground') @Watch('syncBarColors') backgroundName: string = '';
  @StorageLink('phoneDismissedDefaultTiles') dismissedTiles: string = '[]';
  @StorageLink('phoneVisibleShortcuts') visibleShortcuts: boolean = true;
  @StorageLink('phoneResumeCard') showResume: boolean = true;
  private recentRequest: number = 0;
  @State previews: Map<number, TabPreview> = new Map();
  @State savedPreviews: Map<string, SavedTabPreview> = new Map();
  private previewCache?: PhoneTabPreviews;
  private scheduledPreview: string = '';
  private previewTimer: number = -1;
  @State sites: FrequentSite[] = [];
  @State tabQuery: string = '';
  @State private hubSearchOpen: boolean = false;
  private hubSearchFocused: boolean = false;
  private hubSearchRun: number = 0;
  @State @Watch('groupChanged') groupId: string = '';
  @State private groupFromPage: boolean = false;
  @State groupsPane: boolean = false;
  @State savedGroups: SavedPhoneGroup[] = [];
  @State groupUpdates: GroupUpdate[] = [];
  @State addingShortcut: boolean = false;
  @State shortcutTitle: string = '';
  @State shortcutUrl: string = '';
  @State shortcutError: string = '';
  @State lastWebTab: number = -1;
  @State hubImage: image.PixelMap | undefined = undefined;
  @State hubImageTab: number = -1;
  @State hubImageAspect: number = 1;
  @State homePreviews: HomeTabPreview[] = [];
  private hubImageUrl: string = '';
  @State hubBounds: TabBounds = { x: 0, y: 0, width: 1, height: 1 };
  @State flightPage: TabPageBounds = { x: 0, y: 0, width: 1, height: 1, bottomControls: 0 };
  @State private openingTab?: TabPageBounds = undefined;
  private openingSource: number = -1;
  @State hubFlying: boolean = false;
  @State hubOpacity: number = 1;
  @State hubCornerFraction: number = 0;
  @State flightPreview?: TabPreview = undefined;
  @State flightTab: PhoneTab | undefined = undefined;
  private hubRun: number = 0;
  private hubSelection?: PhoneTab = undefined;
  private coveredHubRun: number = -1;
  private pendingHubPlay?: () => void;
  private groupsScroller: Scroller = new Scroller();
  private groupTabsScroller: Scroller = new Scroller();
  private hubScroller: Scroller = new Scroller();
  @StorageLink('phoneShortcuts') savedShortcuts: string = '[]';
  @State choosingTabs: boolean = false;
  @State chosenTabs: number[] = [];
  private icons: SiteIcons = new SiteIcons();
  private tilesFor: number = -1;
  private surfaceBounds?: WindowBound;
  private widget: number = 0;
  private timer: number = -1;
  private nativeContext: NativeContext = JsBindingUtils.getNativeContext(ContextType.kMainProcess);
  private useNodes: boolean = this.nativeContext.IsSupportNodeHandleFeature();

  aboutToAppear(): void {
    if (this.vaultRequest) {
      this.widget = Number(this.windowId.substring(ConfigData.WINDOW_PREFIX.length));
      if (!bound) {
        JsBindingUtils.bindFunction('PhoneBrowser.State', receiveState);
        bound = true;
      }
      listeners.set(this.widget, (state: BrowserState) => {
        if (state.googleVerification) {
          this.answerGoogleVerification(state.googleVerification);
          return;
        }
        if (state.vaultState && this.vaultPhase !== 'done') {
          if (!this.vaultAttached) {
            this.vaultAttached = true;
            if (this.surfaceBounds) { this.resizeWebSurface(this.surfaceBounds); }
          }
          this.vaultPhase = state.vaultState;
          if (this.vaultPhase === 'done') { clearTimeout(this.vaultTimer); this.stopTimer(); }
        }
      });
      this.watchVaultPage();
      this.mountingEngine = true;
      return;
    }
    this.updateWindowPrivacy();
    this.getUIContext().getHostContext()?.eventHub.on(PHONE_NOTICE_EVENT, this.showNotice);
    this.getUIContext().getHostContext()?.eventHub.on(CLIPBOARD_BLOCKED_EVENT, this.clipboardBlocked);
    const context = this.getUIContext().getHostContext();
    if (context) {
      try {
        const stage = (context as common.UIAbilityContext).windowStage;
        stage.on('windowStageEvent', this.onPaintStage);
        this.paintStage = stage;
      } catch {
        // Page hide still handles ordinary backgrounding without a stage.
      }
      this.previewCache = new PhoneTabPreviews(context.cacheDir, (key: string, preview?: SavedTabPreview) => {
        if (preview) {
          this.savedPreviews.set(key, preview);
          if (this.previews.size) {
            const tab = this.regularTabs.find((t: PhoneTab) => t.previewKey === key);
            if (tab) { this.previews.delete(tab.id); }
          }
        }
        else { this.savedPreviews.delete(key); }
      });
    }
    const external = !!this.launchUri && !this.isStart(this.launchUri);
    this.emptyRegularHub = !external && this.lastRegularSurface === 'hub';
    this.tabSheet = this.emptyRegularHub;
    this.showStartPage = !external && this.lastRegularSurface === 'home';
    this.restoringWebPage = !this.showStartPage && !this.emptyRegularHub;
    this.engine = this.lastSearchEngine;
    if (this.lastHomeProvider) {
      try { this.homeProvider = JSON.parse(this.lastHomeProvider) as HomeProvider; }
      catch { this.lastHomeProvider = ''; }
    } else if (this.engine === 'Google') {
      this.homeProvider = { google: true, hasLogo: true, images: true, site: '', aiLabel: 'AI 模式' };
    }
    if (!this.savedBackdrop && (!this.welcomeDone || this.backgroundName || this.colorName)) {
      this.savedBackdrop = '{}';
    }
    if (this.savedBackdrop) {
      try { this.homeTheme = JSON.parse(this.savedBackdrop) as HomeTheme; } catch { this.savedBackdrop = ''; }
    }
    this.wallpaperPalette = restorePalette(this.savedPalette, this.activeThemeSource());
    if (this.wallpaperPalette) { console.info('PhonePalette restored'); }
    if (!this.welcomeDone) { this.signinStage = 'welcome'; this.signinOrigin = 'welcome'; }
    // This is the same unbranded default tile list packaged by Chromium for Android.
    try {
      const raw = this.getUIContext().getHostContext()?.resourceManager.getRawFileContentSync('phone_default_popular_sites.json');
      if (raw) { this.defaultTiles = JSON.parse(util.TextDecoder.create('utf-8').decodeWithStream(raw)) as FrequentSite[]; }
    } catch {}
    this.widget = Number(this.windowId.substring(ConfigData.WINDOW_PREFIX.length));
    if (!bound) {
      JsBindingUtils.bindFunction('PhoneBrowser.State', receiveState);
      bound = true;
    }
    this.transferTask = new PhoneDownloadTask(this.getUIContext().getHostContext() as common.UIAbilityContext,
      (message: string) => this.showNotice(message));
    listeners.set(this.widget, (state: BrowserState) => {
      if (state.privateCloseCancelled !== undefined) {
        if (state.privateCloseCancelled === this.privateWidget) {
          this.privateClosing = false;
          this.sendPrivate('state');
        }
        return;
      }
      if (state.privateClosed !== undefined || state.privateFailed !== undefined) {
        const widget = state.privateClosed ?? state.privateFailed;
        if (widget && widget === this.privateWidget) { this.dropPrivateWindow(state.privateFailed !== undefined); }
        return;
      }
      if (state.scrollPhase) { this.regularScroll(state); return; }
      if (state.downloadCount !== undefined) {
        this.transferTask?.update(state.downloadCount, state.downloadReceived || 0, state.downloadTotal || 0);
        return;
      }
      if (state.googleVerification) {
        this.answerGoogleVerification(state.googleVerification);
        return;
      }
      if (state.privatePasswords) {
        this.receivePrivatePasswords(state.privatePasswords);
        return;
      }
      if (state.passkeyNotice !== undefined) {
        this.showPasskeyNotice(state.passkeyTab, state.passkeyNotice);
        return;
      }
      if (state.passkeyUnlock !== undefined) {
        if (this.pageVisible && !this.privateMode && this.account.email &&
            this.account.revision === state.passkeyUnlock && this.account.vaultRestartRequired) {
          if (this.account.passkeySync === 'active') {
            this.confirmVaultRestart({revision: state.passkeyUnlock, error: 0, passkeys: true});
          } else {
            this.showNotice(passkeySyncSummary(this.account.passkeySync));
          }
        }
        return;
      }
      if (state.phoneBiometricResult !== undefined) {
        if (this.pageVisible && !this.privateMode) {
          this.showNotice(state.phoneBiometricResult ? '已启用生物验证' : '未能启用生物验证，请稍后重试');
          this.readPasskeySettings();
        }
        return;
      }
      if (state.vaultRestart !== undefined) {
        this.finishVaultPreparation(state.vaultRestart);
        return;
      }
      if (state.phoneResolvedClosures) {
        this.removeClosureIds(state.phoneResolvedClosures);
        return;
      }
      if (state.phoneCanSaveGroups !== undefined) { this.canSaveGroups = state.phoneCanSaveGroups; }
      if (state.pendingClosedTabs) {
        this.showClosure(state.pendingClosedTabs);
        return;
      }
      if (state.siteDialogUpdate !== undefined) {
        const entry = this.siteDialogQueue.find((item: SiteDialogModel) =>
          item.id === state.siteDialogUpdate && item.tab === this.activeId);
        if (entry?.kind === 'pageContext' && entry.imageUrl && state.imagePreviewData &&
            this.pageVisible && !this.privateMode && !this.tabSheet && !this.library) {
          entry.imagePreviewData = 'data:image/jpeg;base64,' + state.imagePreviewData;
          entry.updateImagePreview?.(entry.imagePreviewData);
        } else if (entry?.kind === 'httpAuth' && state.httpAuthUser !== undefined) {
          entry.savedUser = state.httpAuthUser;
          entry.updateSavedUser?.(state.httpAuthUser);
        } else if (entry?.kind === 'devices' && state.devices) {
          entry.devices = state.devices;
          entry.updateDevices?.(state.devices);
        }
        return;
      }
      if (state.siteDialog !== undefined) {
        if (state.siteDialog.kind === 'passwordSave') {
          if (this.passwordNotice) { this.finishSiteDialog(this.passwordNotice.id, 'dismiss'); }
          this.passwordNotice = state.siteDialog;
          if (!this.pageVisible || this.privateMode || state.siteDialog.tab !== this.activeId) {
            this.finishSiteDialog(state.siteDialog.id, 'dismiss');
          }
          return;
        }
        if (state.siteDialog.kind === 'passwordBar' || state.siteDialog.kind === 'autofillBar' ||
            state.siteDialog.kind === 'generatePassword') {
          this.offerAccessory(state.siteDialog);
          return;
        }
        if (this.selectionMenu && this.selectionMenu.id !== state.siteDialog.id) {
          this.finishSiteDialog(this.selectionMenu.id, 'dismiss');
        }
        this.siteDialogQueue.push(state.siteDialog);
        this.showNextSiteDialog();
        return;
      }
      if (state.siteDialogClosed !== undefined) {
        this.removeSiteDialog(state.siteDialogClosed);
        this.showNextSiteDialog();
        return;
      }
      if (state.phoneSavedGroups !== undefined) {
        if (this.showSavedGroups()) {
          this.groupUpdates = state.phoneGroupUpdates || [];
          this.savedGroups = state.phoneSavedGroups;
        }
        return;
      }
      if (state.phoneSavedGroupsChanged && this.showSavedGroups()) { this.send('listSavedGroups'); }
      if (state.backgroundTabFrom !== undefined) {
        if (this.pageVisible && !this.privateMode && !this.tabSheet && !this.library &&
            state.backgroundTabFrom === this.activeId) {
          this.showBackgroundTabToast();
        }
        return;
      }
      if (state.privateLink !== undefined) {
        if (this.pageVisible && !this.privateMode && state.shareTab === this.activeId && /^https?:\/\//i.test(state.privateLink)) {
          this.switchMode(true);
          this.privateCommand('open', state.privateLink);
        }
        return;
      }
      if (state.netLogFormat !== undefined) {
        if (state.shareTab === this.activeId) { this.shareNetLog(state.shareTab, state.netLogFormat); }
        return;
      }
      if (state.scanRegular !== undefined) { this.applyArchiveScan(state); return; }
      if (state.tileOptionsId !== undefined) {
        if (this.tileMenu && !this.hubPrivate && this.tileMenu.id === state.tileOptionsId) {
          this.tileMenu.muted = !!state.tileMuted;
          this.tileBookmarked = !!state.tileBookmarked;
          this.tileCanSend = !!state.tileCanSend;
        }
        return;
      }
      if (state.tileDeviceId !== undefined) {
        if (this.targetTab?.id === state.tileDeviceId && !this.hubPrivate) { this.tileDevices = state.tileDevices || []; }
        return;
      }
      if (state.tileSent !== undefined) {
        this.showNotice(state.tileSent ? '已发送' : '发送失败');
        return;
      }
      if (state.shareUrl !== undefined) {
        if (!this.privateMode && this.pageVisible && state.shareTab === this.activeId) {
          this.showSystemShare(state.shareUrl, state.shareTitle || '');
        }
        return;
      }
      if (state.leavePhoneWindow) {
        this.backgroundPhoneWindow();
        return;
      }
      if (state.bookmarkRequest !== undefined) {
        if (state.bookmarkRequest === this.bookmarkRequest) { this.pageBookmarkId = state.pageBookmarkId || ''; }
        return;
      }
      if (state.bookmarkedTabs !== undefined) {
        this.showNotice(state.bookmarkedTabs > 0 ? '已为 ' + state.bookmarkedTabs + ' 个标签页添加书签' : '未能更新书签');
        return;
      }
      if (state.bookmarkResult !== undefined) {
        if (state.bookmarkItem && state.bookmarkResult === 'existing') {
          this.editSavedBookmark(state.bookmarkItem);
        } else if (state.bookmarkItem && state.bookmarkResult === 'saved') {
          this.savedBookmark = state.bookmarkItem;
          const folder = this.savedBookmark.parentTitle || '';
          this.savedTitle = state.accountFolders ? '已保存至“' + folder + '”' : '书签已保存';
          this.savedLocation = state.accountFolders ? (state.localBookmark ? '在这部设备上' : this.account.email || '') : '在 ' + folder + ' 中';
          this.bookmarkSheet = true;
          this.holdBookmarkSheet(false);
        } else {
          this.showNotice('未能更新书签');
        }
        return;
      }
      if (state.pageSave !== undefined) {
        if (state.pageSave === 'preparing') { this.showPageAction('正在下载文件…', '详情', '可在“下载内容”中查看进度'); }
        else { this.showPageAction('1 项下载失败', '详情'); }
        return;
      }
      if (state.downloadOperationError) {
        const reason = state.downloadOperationError;
        this.showNotice(reason === 'exists' ? '该文件名已存在' :
          reason === 'delete' ? '无法删除文件' : '无法重命名文件');
        if (this.showingScene('downloads')) { ++this.libraryChange; }
        return;
      }
      if (state.downloadComplete && state.downloadId) {
        const bytes = state.downloadBytes || 0;
        const size = bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + ' MB' :
          bytes >= 1024 ? (bytes / 1024).toFixed(1) + ' KB' : bytes + ' B';
        this.showPageAction('文件已下载完毕', '打开', '(' + size + ') ' + (state.downloadHost || ''), state.downloadId);
        return;
      }
      if (state.hapticTab !== undefined) {
        if (this.pageVisible && !this.privateMode && this.activeId === state.hapticTab &&
            !this.tabSheet && !this.editing && !this.library && !this.showStartPage && !this.nativeScene()) {
          if (state.hapticTick) {
            phoneHaptic('light');
          } else {
            // The gesture ACK and the hit-tested context menu travel on
            // separate channels. Resolve both at the next frame, once.
            const tab = state.hapticTab;
            this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
              if (!this.pageVisible || this.privateMode || this.activeId !== tab || this.tabSheet ||
                  this.editing || this.library || this.showStartPage || this.nativeScene()) { return; }
              const menu = this.siteDialogQueue.some((item: SiteDialogModel) =>
                item.tab === tab && item.kind === 'pageContext');
              phoneHaptic(menu ? 'medium' : 'light');
            }));
          }
        }
        return;
      }
      if (state.pullTab !== undefined) {
        if (this.pageVisible && !this.privateMode && this.activeId === state.pullTab && !this.pageFullscreen) {
          this.updateWebPull(state.pullDistance || 0, !!state.pullReload);
        }
        return;
      }
      if (state.fullscreenTab !== undefined) {
        // Switching models reuses this snapshot before the next native reply.
        const regular = this.regularState;
        if (regular && regular.tabs[regular.active]?.id === state.fullscreenTab) {
          regular.pageFullscreen = state.pageFullscreen;
          regular.fullscreenOrigin = state.fullscreenOrigin;
        }
        if (!this.privateMode && state.fullscreenTab === this.activeId) {
          this.setPageFullscreen(!!state.pageFullscreen, state.fullscreenOrigin);
        }
        return;
      }
      if (state.navigationTab !== undefined) {
        // Do not replay an expired preview when returning from private mode.
        const regular = this.regularState;
        if (regular && regular.tabs[regular.active]?.id === state.navigationTab) {
          // A progress message can invalidate the cached document and its
          // continuation offer. Only a full snapshot establishes a new URL.
          if (state.webDocument === false) { regular.webDocument = false; }
          if (regular.continuableDocument && !state.continuableDocument) {
            regular.continuableDocument = false;
            this.updateContinuation();
          }
          regular.desktopSite = state.desktopSite;
          regular.loading = state.loading;
          regular.loadProgress = state.loadProgress;
          regular.previewReady = state.previewReady;
          regular.restorePreviewKey = state.restorePreviewKey;
          regular.startupContentReady = state.startupContentReady;
          regular.paintPending = state.paintPending;
        }
        if (!this.privateMode && this.activeId === state.navigationTab) { this.updateNavigation(state); }
        return;
      }
      if (state.themeCollections !== undefined) {
        this.catalogLoading = false;
        this.themeCollections = state.themeCollections;
        return;
      }
      if (state.themeImages !== undefined) {
        if (state.themeCollectionId === this.selectedCollection.id) {
          this.themeImages = state.themeImages;
          this.imagesLoading = false;
        }
        return;
      }
      if (state.paletteRequest !== undefined) {
        this.receivePalette(state.paletteRequest, state.wallpaperColors);
        return;
      }
      if (state.browserColorScheme !== undefined) {
        this.browserColorScheme = state.browserColorScheme;
        this.syncDarkWebMode();
        if (AppStorage.get<string>('phoneUiTheme')) { AppStorage.set('phoneUiTheme', ''); }
        return;
      }
      if (state.themeRequestId !== undefined && state.themeRequestId !== this.backdropRequest) { return; }
      if (state.themeRefreshFailed) {
        this.refreshRetryAfter = Date.now() + 60000;
        if (!this.passiveRefresh && this.pendingDaily) { this.showNotice('无法刷新背景，请重试'); }
        this.pendingDaily = false;
        return;
      }
      if (state.phoneTheme !== undefined) {
        const theme = state.phoneTheme;
        if (theme.daily) { theme.refreshAfter = Date.now() + 86400000; }
        if (theme.url !== this.homeTheme.url || this.backgroundName) {
          this.resetWallpaperColors(!!theme.url);
        }
        this.homeTheme = theme;
        this.savedBackdrop = JSON.stringify(theme);
        if (this.homeTheme.url) {
          this.clearLocalImage();
          this.colorName = '';
          this.nextColor = 0;
        }
        this.pendingDaily = false;
        this.ensureThemeColors();
        return;
      }
      if (state.discoverRequest !== undefined) {
        this.receiveDiscover(state.discoverRequest, state.discoverCards || [], state.discoverStatus || 'network');
        return;
      }
      if (state.doodle !== undefined) {
        this.receiveDoodle(state.doodle);
        return;
      }
      if (state.translationLanguages !== undefined) { this.languages = state.translationLanguages; return; }
      if (state.translationTab !== undefined) {
        if (!this.privateMode && state.translationTab === this.activeId && state.translationDocument &&
            this.dismissedTranslations.get(this.activeId) !== state.translationDocument) {
          this.translationDocument = state.translationDocument;
          this.translationPhase = state.translationPhase || '';
          this.translationFrom = state.translationFrom || '';
          this.translationTo = state.translationTo || '';
        }
        return;
      }
      if (state.phonePage) {
        if (!this.privateMode && state.phonePageTab === this.activeId && nativeAddress(state.phonePage)) {
          this.openBrowserLink(state.phonePage);
        }
        return;
      }
      if (state.desktopPageUnavailable) {
        this.showNotice('手机版暂不支持此页面');
        return;
      }
      if (state.addressUnavailable) {
        this.showNotice('无法打开此地址');
        return;
      }
      if (state.readerUnavailable) {
        this.showNotice('此网页不支持阅读模式');
        return;
      }
      if (state.colorTab !== undefined) {
        if (!this.privateMode && state.colorTab === this.activeId) { this.pageColor = state.pageColor ?? -1; }
        return;
      }
      if (state.phraseAccepted !== undefined) {
        if (this.currentSettingsPage() === '加密') {
          this.clearPhrase();
          if (!state.phraseAccepted) { this.phraseError = '未能应用密码短语，请检查后重试。'; }
        }
        return;
      }
      if (state.signinWebTab !== undefined) {
        if (this.signinStage === 'starting' || this.signinStage === 'web' || this.signinStage === 'terms') {
          if (state.signinWebTab < 0) { this.failSignin(); }
          else {
            this.signinTab = state.signinWebTab;
            if (this.signinStage === 'starting') { this.signinStage = 'web'; }
          }
        }
        return;
      }
      if (state.account !== undefined) {
        if (this.account.status !== 'loading' && this.account.email !== state.account.email) {
          this.clearDiscover();
          this.resetDoodle();
          this.requestProviderLogo();
        }
        if (this.account.revision !== state.account.revision) { this.clearPhrase(); }
        this.updateSyncProblem(state.account);
        this.account = state.account;
        this.requestDiscover();
        if (!(this.account.accounts || []).some((a:PhoneSigninAccount) => a.key === this.knownKey)) {
          this.knownKey = this.account.accounts?.[0]?.key || '';
        }
        this.updateSignin();
        if (!this.account.email && ['账号', '个性化 Google 服务', '加密'].includes(this.currentSettingsPage())) {
          this.settingsNav.clear(false);
        }
        return;
      }
      if (state.iconFor !== undefined) {
        this.icons.accept(state.iconFor, state.png || '');
        return;
      }
      if (state.suggestFor !== undefined) {
        if (!this.privateMode && this.editing && !this.searchImage && state.suggestTab === this.activeId &&
            this.address === state.suggestFor) {
          this.suggestions = state.suggestions || [];
        }
        return;
      }
      if (state.pageInfoOrigin !== undefined) {
        if (this.siteSheet) { this.siteDetails = state; }
        return;
      }
      if (state.siteRequest !== undefined) {
        if (state.siteRequest === this.siteRequest) {
          this.siteData = this.developerEnabled ? state.siteData || [] : regularSiteData(state.siteData || []);
          this.readingSites = false;
        }
        return;
      }
      if (state.siteSettings !== undefined) {
        if (state.siteOrigin !== undefined) {
          if (this.siteSheet) {
            this.siteOrigin = state.siteOrigin;
            this.pageRules = this.developerEnabled ? state.siteSettings :
              state.siteSettings.filter((item: SiteSetting) => item.key !== 'darkWeb');
          }
        } else {
          this.siteSettings = state.siteSettings;
          if (state.siteZooms) { this.siteZooms = state.siteZooms; }
          this.syncDarkWebMode();
          if (state.rulesFor && state.rulesFor === this.rulesFor) {
            this.siteRules = state.siteRules || [];
            if (this.currentSettingsPage() === '网站访问权限' && !this.groupRules().length) {
              this.settingsNav.pop();
            }
            if (state.siteAdded !== undefined) {
              this.siteAdded = (Math.abs(this.siteAdded) + 1) * (state.siteAdded ? 1 : -1);
            }
          }
        }
        return;
      }
      if (state.imageSearchFailed) { this.showNotice('无法使用此图片搜索'); return; }
      if (state.siteSearchEnabled !== undefined) { this.siteSearchEnabled = state.siteSearchEnabled; }
      if (state.siteSearchConfigured !== undefined) { this.siteSearchConfigured = state.siteSearchConfigured; }
      if (state.siteSearchWritable !== undefined) { this.siteSearchWritable = state.siteSearchWritable; }
      if (state.engineError !== undefined) {
        this.engineError = state.engineError;
        this.engineResult++;
        if (this.engineError && (this.currentSettingsPage() !== '搜索引擎' || !this.siteSearchEnabled)) {
          this.showNotice(this.engineError);
        }
      }
      if (state.engine !== undefined) {
        const provider: HomeProvider = state.homeProvider ||
          { google: false, hasLogo: false, images: false, site: '' };
        const saved = JSON.stringify(provider);
        const changed = saved !== this.lastHomeProvider || this.engine !== state.engine;
        if (this.selectedEngineId !== (state.selectedEngineId || '') || changed) {
          this.resetDoodle();
          this.searchImage = undefined;
          this.voiceRequest = undefined;
          this.homeProvider = provider;
          if (saved !== this.lastHomeProvider) { this.lastHomeProvider = saved; }
        }
        this.searchTemplate = state.searchTemplate || '';
        this.selectedEngineId = state.selectedEngineId || '';
        this.engine = state.engine;
        if (this.lastSearchEngine !== state.engine) { this.lastSearchEngine = state.engine; }
        this.engines = state.engines || [];
        this.requestProviderLogo();
        if (changed) {
          this.clearDiscover(false);
          this.invalidateHomePreviews();
        }
        this.requestDiscover();
        this.flushHomeAction();
        return;
      }
      if (state.changed !== undefined) {
        if (this.showingScene(state.changed)) { this.libraryChange++; }
        return;
      }
      if (state.historyInfoRequest !== undefined) {
        this.historyNotice = { request: state.historyInfoRequest, otherForms: !!state.historyOtherForms };
        return;
      }
      if (state.preferredLanguages !== undefined) {
        this.preferredLanguages = state.preferredLanguages;
        this.availableLanguages = state.availableLanguages || [];
        this.languageEditable = !!state.languageEditable;
        this.translateChoices = state.translateChoices || [];
        this.translateTarget = state.translateTarget || '';
        this.translateAlways = state.translateAlways || [];
        this.translateNever = state.translateNever || [];
        return;
      }
      if (state.passkeyProvider !== undefined) {
        this.googleUvState = state.googleUvState || '';
        this.googleBiometricAvailable = biometricAvailable();
        this.passkeyProvider = state.passkeyProvider;
        this.passkeyPlatform = state.passkeyPlatform || 'unavailable';
        this.passkeyGoogle = !!state.passkeyGoogle;
        this.passkeyCustom = !!state.passkeyCustom;
        this.passkeyPending = false;
        return;
      }
      if (state.passwordAuthEnabled !== undefined) {
        this.passwordAuthEnabled = state.passwordAuthEnabled;
        this.passwordAuthAvailable = !!state.passwordAuthAvailable;
        this.passwordAuthEditable = !!state.passwordAuthEditable;
        return;
      }
      if (state.zoomTab !== undefined) {
        if (this.zoomPanel && !this.privateMode && state.zoomTab === this.activeId) {
          if (this.zoomOrigin && this.zoomOrigin !== state.zoomOrigin) { this.zoomPanel = false; return; }
          this.zoomOrigin = state.zoomOrigin || '';
          this.siteZoom = state.zoomPercent || 100;
        }
        return;
      }
      if (state.safety !== undefined) {
        this.safety = state.safety;
        this.safetyReady = true;
        return;
      }
      if (state.phonePreferences !== undefined) {
        if (state.privacy) { this.privacy = state.privacy; }
        this.protectionLevel = state.protectionLevel ?? -1;
        this.protectionEditable = !!state.protectionEditable;
        this.preferences = state.phonePreferences;
        this.zoom = state.defaultZoom || 100;
        this.downloadFolder = state.downloadsFolder || '';
        return;
      }
      if (state.clearPreview !== undefined) {
        this.clearPreview = { request: state.clearPreview, sites: state.clearSites || 0,
          domain: state.clearDomain || '', tabs: state.clearTabs || 0, historyAllowed: !!state.clearHistoryAllowed };
        return;
      }
      if (state.historyClearSucceeded !== undefined) {
        if (state.historyClearSucceeded) { this.clearDiscover(); }
        this.historyClearResult = (Math.abs(this.historyClearResult) + 1) * (state.historyClearSucceeded ? 1 : -1);
        return;
      }
      if (state.request !== undefined) {
        if (this.recentRequest === state.request && this.showingScene('最近打开的标签页')) {
          this.recent = state.rows || [];
          this.recentPending = state.next === 'loading';
          if (this.recentPending) {
            const request = this.recentRequest;
            setTimeout(() => {
              if (this.showingScene('最近打开的标签页') && this.recentRequest === request) { this.send('recent', String(request)); }
            }, 500);
          }
          return;
        }
        this.libraryReply = { request: state.request, rows: state.rows || [], next: state.next || '' };
        return;
      }
      if (state.sites !== undefined) {
        this.sites = state.sites;
        return;
      }
      if (state.paintKey !== undefined || state.paintUnavailable !== undefined) {
        this.receivePaint(state);
        return;
      }
      if (state.previewId !== undefined) {
        const origin = this.regularTabs.find((t: PhoneTab) => t.id === state.previewId);
        if (origin?.previewKey && origin.previewKey === state.previewKey && state.jpeg && state.previewWidth && state.previewHeight) {
          const width = state.previewWidth;
          const height = state.previewHeight;
          this.previews.set(origin.id, { key: origin.previewKey, url: origin.url, source: 'data:image/jpeg;base64,' + state.jpeg, aspect: width / height });
          const key = origin.previewKey;
          new util.Base64Helper().decode(state.jpeg).then((bytes: Uint8Array) => {
            this.previewCache?.save(key, width, height, bytes.buffer as ArrayBuffer);
          }).catch(() => {});
        }
        return;
      }
      if (!state.tabs) { return; }
      if (state.privateProfile) { return; }
      if (state.processMode !== undefined) { this.processMode = state.processMode; }
      // During close, PhoneTabCards can already omit the pending tab while
      // the model still selects it. Wait for the end-of-command snapshot
      // before changing the grid, strip or previews. The empty hub has its
      // own native marker and deliberately has no visible selection.
      if (state.active < 0 && !state.emptyOverview) { return; }
      // A poll can precede Browser registration. The first regular reply
      // confirms the widget exists. Start the session read before other queries.
      this.stopTimer();
      if (!this.requestedRegular) {
        this.requestedRegular = true;
        if (!state.regularModelReady) {
          this.send('resumeRegular', AppStorage.get<boolean>('phoneRecoverAfterCrash') ? 'recover' : '-1');
        }
      }
      if (!this.cableAnnounced) {
        this.cableAnnounced = true;
        this.send('phoneCable', cableAvailable() ? 'available' : 'unavailable');
      }
      if (state.tabs.length && !this.regularTabs.length) {
        if (this.surfaceBounds) { this.resizeWebSurface(this.surfaceBounds); }
        const oldTheme = AppStorage.get<string>('phoneUiTheme');
        this.send('themeInitColorScheme', oldTheme === '深色' ? 'dark' : oldTheme === '浅色' ? 'light' : '');
        this.send('engines'); this.send('account'); this.send('siteSettings');
      }
      if (this.previews.size || this.homePreviews.length || this.dismissedTranslations.size) {
        const liveUrls = new Map<number, string>();
        state.tabs.forEach((tab: PhoneTab) => { liveUrls.set(tab.id, tab.url); });
        state.inactiveTabs?.forEach((tab: PhoneTab) => { liveUrls.set(tab.id, tab.url); });
        for (const old of this.regularTabs.concat(this.inactiveTabs)) {
          if (liveUrls.get(old.id) !== old.url) {
            this.previews.delete(old.id);
            if (this.homePreviews.some((p: HomeTabPreview) => p.id === old.id)) {
              this.homePreviews = this.homePreviews.filter((p: HomeTabPreview) => p.id !== old.id);
            }
            this.dismissedTranslations.delete(old.id);
          }
        }
      }
      this.regularState = state;
      const firstTabs = !this.regularTabs.length && state.tabs.length > 0;
      this.inactiveTabs = state.inactiveTabs || [];
      if (this.tabSheet && !this.hubPrivate && !this.hubFlying && (state.tabs.length < this.regularTabs.length ||
          state.tabs.some((item: PhoneTab, i: number) => this.regularTabs[i]?.id !== item.id || this.regularTabs[i]?.group !== item.group))) {
        this.getUIContext().animateTo({ curve: settingsPageSpring }, () => { this.regularTabs = state.tabs; });
      } else {
        this.regularTabs = state.tabs;
      }
      if (!this.groupPrefsRequested && state.tabs.some((tab: PhoneTab) => !!tab.group)) {
        this.groupPrefsRequested = true;
        if (!this.preferences.length) { this.send('phonePreferences'); }
      }
      if (state.phoneCreatedGroup) { this.createdGroup(state.phoneCreatedGroup, false); }
      if (state.phoneReopenedGroup && this.showSavedGroups() &&
          this.regularTabs.some((tab: PhoneTab) => tab.group === state.phoneReopenedGroup)) {
        this.focusPane(false);
        this.groupOrigin = undefined;
        this.groupId = state.phoneReopenedGroup;
      }
      if (firstTabs) { this.ensureThemeColors(); }
      if (state.regularModelReady) {
        const keys = new Set<string>(state.pendingPreviews || []);
        state.tabs.forEach((tab: PhoneTab) => { if (tab.previewKey) { keys.add(tab.previewKey); } });
        this.inactiveTabs.forEach((tab: PhoneTab) => { if (tab.previewKey) { keys.add(tab.previewKey); } });
        this.previewCache?.retain(keys);
      }
      const focusOnRestore = this.awaitingRestore && state.regularModelReady && this.editing;
      if (this.awaitingRestore && state.regularModelReady) {
        this.awaitingRestore = false;
        this.maybeOfferNotifications();
      }
      if (!this.privateMode && !this.awaitingRestore) { this.presentRegular(state); }
      if (state.regularModelReady && !this.lastInactiveScan && !this.privateMode &&
          !AppStorage.get<boolean>('phoneRecoverAfterCrash')) { this.scanInactive(); }
      this.finishInactiveOpen();
      if (this.pendingStartupPaint && !this.awaitingRestore) { this.attachStartupPaint(); }
      if (focusOnRestore && !this.earlyCommand) { this.requestSuggestions(this.address); }
      if (!this.awaitingRestore && this.earlyCommand) {
        const cmd = this.earlyCommand;
        this.earlyCommand = '';
        this.action(cmd, this.earlyNavigation);
        this.earlyNavigation = '';
      }
      this.flushHomeAction();
      this.openDownloadNotification();
      this.receiveContinuation();
      this.receiveFiles();
    });
    // The window and state callbacks are ready. Attach the native surface
    // on the first build while retaining the existing splash and privacy layers.
    this.mountingEngine = true;
    this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
      this.launchFrameReady = true;
      this.finishLaunch();
    }));
  }

  private presentRegular(state: BrowserState, returningFromPrivate: boolean = false): void {
    this.desktopSite = !!state.desktopSite;
    this.pdfPreview = state.emptyOverview ? '' : state.pdfPreview || '';
    if (this.pdfHintDocument !== this.pdfPreview) { this.pdfHintDocument = ''; }
    if (state.emptyOverview) {
      if (this.toolbarSwipePreview) { this.resetToolbarSwipe(); }
      this.setPageFullscreen(false);
      this.updateRestorePreview('');
      if (this.lastRegularSurface !== 'hub') { this.lastRegularSurface = 'hub'; }
      if (!this.emptyRegularHub) {
        this.resetTabMotion();
        this.dismissSiteDialogs();
        this.groupId = '';
        this.chosenTabs = [];
        this.choosingTabs = false;
        this.showStartPage = false;
        this.regularWebDocument = false;
        this.loading = false;
        this.currentUrl = '';
        this.address = '';
        this.back = false;
        this.forward = false;
        this.activeId = -1;
        this.tabs = [];
        this.visitedManagers.clear();
      }
      if (this.groupId && !this.hubTabs().some((item: PhoneTab) => item.group === this.groupId)) {
        this.groupId = '';
      }
      this.cancelDiscover();
      this.emptyRegularHub = true;
      this.tabSheet = true;
      return;
    }
    const tab = state.tabs[state.active];
    if (!tab) {
      this.updateContinuation();
      return;
    }
    if (this.emptyRegularHub) {
      this.emptyRegularHub = false;
      this.tabSheet = (this.keepHubOnUndo || !!this.inactiveScene || !!this.openingInactive) && this.tabSheet;
      this.keepHubOnUndo = false;
    }
    const activated = this.activeId !== tab.id || this.currentUrl !== tab.url;
    const target = this.hubSelection;
    if (target && !this.tabSheet) {
      const selected = state.tabs.find((item: PhoneTab) => item.id === target.id);
      if (!selected || selected.url !== target.url || selected.previewKey !== target.previewKey ||
          (!returningFromPrivate && tab.id !== this.activeId && tab.id !== target.id)) {
        // The flight may outlive its tab, its document or the selection itself.
        this.resetTabMotion();
      }
    }
    this.trackExternalFile(tab.id, tab.url);
    if (activated) { this.clipboardNoticeShown = false; }
    this.tabs = state.tabs;
    if (this.groupId && !this.hubTabs().some((t: PhoneTab) => t.group === this.groupId)) { this.groupId = ''; }
    if (this.activeId !== tab.id || this.currentUrl && this.currentUrl !== tab.url) {
      this.translationPhase = ''; this.translationPicker = false; this.siteSheet = false;
    }
    if (this.activeId !== tab.id) {
      this.dismissSiteDialogs();
      this.updateWebPull();
      this.endHomePull();
      this.voiceRequest = undefined;
      this.searchImage = undefined;
    }
    if (this.activeId !== tab.id || this.currentUrl !== tab.url) { this.zoomPanel = false; }
    this.applyViewportState(() => {
      this.activeId = tab.id;
      this.currentUrl = this.isStart(tab.url) ? '' : tab.url;
      this.updateNavigation(state);
    });
    if (this.pendingEntryTab === tab.id) { this.startTabEntrySlide(); }
    this.pageColor = state.pageColor ?? -1;
    this.back = state.back;
    this.forward = state.forward;
    this.updateContinuation();
    if (activated && this.nativeScene() === '最近打开的标签页') { this.loadRecentTabs(); }
    if (activated && this.nativeScene() === 'history' && this.visitedManagers.has(tab.id)) { ++this.libraryChange; }
    this.updateNativeTabs();
    this.watchBookmark();
    if (/^https?:/.test(this.currentUrl)) { this.lastWebTab = tab.id; }
    if (this.showStartPage && this.tilesFor !== tab.id) {
      this.tilesFor = tab.id;
      if (!this.privateMode) {
        this.refreshHomeTheme();
        if (this.selectedEngineId) { this.send('engines'); }
        this.requestProviderLogo();
        this.send('topsites');
      }
    } else if (!this.showStartPage) {
      this.tilesFor = -1;
      this.doodleTab = -1;
    }
    this.requestDiscover();
    if (!this.editing) { this.address = this.currentUrl; }
    this.advanceImageFlight();
    if (this.pendingHubPlay && this.hubSelection?.id === tab.id && !this.tabSheet && !this.privateMode) {
      const play = this.pendingHubPlay;
      this.pendingHubPlay = undefined;
      play();
    }
    // A delayed selection can arrive after the grid expansion covered the
    // page. Give the selected viewport a frame before releasing the image.
    if (this.coveredHubRun === this.hubRun && this.hubSelection?.id === tab.id &&
        !this.tabSheet && !this.privateMode) {
      this.coveredHubRun = -1;
      const run = this.hubRun;
      const ui = this.getUIContext();
      ui.postFrameCallback(new PhoneMotionFrame(() => {
        if (run !== this.hubRun) { return; }
        ui.postFrameCallback(new PhoneMotionFrame(() => {
          if (run === this.hubRun && !this.tabSheet && !this.privateMode &&
              this.activeId === tab.id && this.hubSelection?.id === tab.id) { this.resetTabMotion(); }
        }));
      }));
    }
  }

  private updateNavigation(state: BrowserState): void {
    if (this.awaitingRestore) { return; }
    if (state.desktopSite !== undefined) { this.desktopSite = state.desktopSite; }
    if (state.pageFullscreen !== undefined) {
      this.setPageFullscreen(state.pageFullscreen, state.fullscreenOrigin);
    }
    this.regularWebDocument = !!state.webDocument;
    if (state.showStartPage !== undefined) {
      this.showStartPage = state.showStartPage;
      if (!this.showStartPage) { this.cancelDiscover(); }
      const surface = this.showStartPage ? 'home' : 'web';
      if (this.lastRegularSurface !== surface) { this.lastRegularSurface = surface; }
    }
    this.loading = !!state.loading;
    if (this.webRefreshing && this.webRefreshSettled && !this.loading) {
      this.updateWebPull();
    }
    this.loadProgress = state.loadProgress ?? -1;
    // Completion owns the rest of this load. A new navigation can also
    // restart the progress counter without an intervening stop event.
    if (this.completedPaintTab !== -1) {
      if (!this.loading || this.activeId !== this.completedPaintTab ||
          this.currentUrl !== this.completedPaintUrl ||
          (this.loadProgress >= 0 && this.loadProgress < this.completedPaintProgress)) {
        this.completedPaintTab = -1;
      } else if (this.loadProgress >= 0) {
        this.completedPaintProgress = this.loadProgress;
      }
    }
    const tab = this.regularTabs.find((t: PhoneTab) => t.id === this.activeId);
    const restore = !this.showStartPage && !state.startupContentReady && !this.privateMode &&
      !this.signinStage && !this.pageFullscreen && !!tab?.previewKey &&
      tab.previewKey === state.restorePreviewKey && /^https?:\/\//i.test(tab.url);
    if (this.paint) {
      if (!tab || this.paint.tab !== tab.id || this.paint.key !== tab.previewKey ||
          this.privateMode || this.signinStage || this.pageFullscreen || this.showStartPage ||
          this.pdfPreview || (!restore && !state.startupContentReady) ||
          (this.paintFading && (restore || this.currentUrl !== this.completedPaintUrl))) {
        this.clearPaint();
      } else if (state.startupContentReady) {
        if (this.paintVisible) {
          this.paintReady = true;
          this.finishPaint();
        } else {
          this.clearPaint();
        }
      }
    }
    if (!this.paintReady) { this.updateRestorePreview(restore ? state.restorePreviewKey! : ''); }
    this.paintPending = restore && !!state.paintPending && this.restoringWebPage && !this.paintVisible;
    // The selected surface now owns its own restore placeholder, if needed.
    // Do not leave a second bitmap over a live page until the network is idle.
    if (this.toolbarSwipePreview || this.toolbarSwipeSettling) {
      const next = this.regularTabs.find((item: PhoneTab) => item.id === this.toolbarSwipeTarget);
      if (!next || !this.toolbarSwipePreview || this.toolbarSwipePreview.key !== next.previewKey ||
          this.toolbarSwipePreview.url !== next.url || this.privateMode || this.signinStage ||
          (this.activeId === this.toolbarStartTab && this.adjacentTab(-this.toolbarSwipeSide)?.id !== next.id) ||
          (this.activeId !== this.toolbarStartTab && this.activeId !== next.id)) {
        this.resetToolbarSwipe();
      } else if (this.activeId === next.id) {
        if (this.toolbarSwipeSettling) { this.revealToolbarSwipe(); }
        else { this.resetToolbarSwipe(); }
      }
    }
    if (tab?.previewKey && (state.previewReady || this.isStart(tab.url))) { this.scheduleTabPreview(tab); }
  }

  // StartupPaintPreview attaches to the selected tab. The OHOS player and
  // the restored tab model arrive separately. Validate against the selected
  // document only after both are available, before exposing any pixels.
  private attachStartupPaint(): void {
    if (this.awaitingRestore || this.windowWidth <= 0) { return; }
    const pending = this.pendingStartupPaint;
    this.pendingStartupPaint = undefined;
    if (pending) { this.receivePaint(pending); }
  }

  private receivePaint(state: BrowserState): void {
    if (state.paintUnavailable !== undefined) {
      if (state.paintUnavailable === this.restorePreviewKey) { this.paintPending = false; }
      if (this.regularState?.restorePreviewKey === state.paintUnavailable) {
        this.regularState.paintPending = false;
      }
      return;
    }
    if ((this.awaitingRestore || this.windowWidth <= 0) && state.paintRow === 0 &&
        !this.paint && this.pageVisible && !this.privateMode && !this.signinStage &&
        !this.vaultRequest && state.paintKey && state.paintJpeg && !this.pendingStartupPaint) {
      this.pendingStartupPaint = state;
      return;
    }
    const tab = this.regularTabs.find((t: PhoneTab) => t.id === this.activeId);
    if (!state.paintKey) { return; }
    const row = state.paintRow;
    const current = this.paint;
    if (current && current.key === state.paintKey) {
      if (row === undefined || row !== this.requestedPaintRow || this.paintReady) { return; }
      this.requestedPaintRow = undefined;
      if (current.tab !== this.activeId || this.privateMode || !this.pageVisible) {
        this.clearPaint();
        return;
      }
      if (!state.paintJpeg) { this.paintTileFailed(current, row); return; }
      this.paintTiles = this.paintTiles.concat([this.makePaintTile(current, row, state.paintJpeg)]);
      this.updatePaintTiles(current);
      return;
    }
    const columns = state.paintColumns ?? 0;
    const extent = state.paintHeight ?? 0;
    const rows = state.paintRows ?? 0;
    const anchor = state.paintAnchor ?? -1;
    const viewport = state.paintViewport ?? 0;
    if (!this.pageVisible || !this.restoringWebPage || this.awaitingRestore || this.paint ||
        this.privateMode || this.signinStage || this.pageFullscreen || this.showStartPage ||
        this.tabSheet || this.pdfPreview || !tab || tab.url !== this.currentUrl ||
        state.paintKey !== this.restorePreviewKey || tab.previewKey !== state.paintKey ||
        !state.paintJpeg || row !== 0 || this.windowWidth <= 0 ||
        !Number.isInteger(columns) || columns < 1 || columns > 16384 ||
        !Number.isInteger(extent) || extent < 1 || extent > 100000 ||
        !(viewport >= 0.2 && viewport <= 5) || rows !== Math.max(1, Math.round(columns * viewport)) ||
        !Number.isInteger(anchor) || anchor < 0 || anchor > Math.max(0, extent - rows)) {
      if (state.paintKey === this.restorePreviewKey) { this.paintPending = false; }
      this.send('paintRelease', state.paintKey);
      return;
    }
    const width = this.windowWidth;
    const frame: StartupPaint = { key:state.paintKey, tab:tab.id, columns:columns, rows:rows,
      anchor:anchor, extent:extent, width:width, height:width * extent / columns,
      offset:anchor / columns, viewport:viewport };
    this.paintViewportHeight = 0;
    this.failedPaintRows = [];
    this.paintTiles = [this.makePaintTile(frame, 0, state.paintJpeg)];
    this.paint = frame;
  }

  private makePaintTile(frame: StartupPaint, row: number, jpeg: string): PaintTile {
    const y = frame.anchor + row * frame.rows;
    const start = Math.max(0, y);
    const end = Math.min(frame.extent, y + frame.rows);
    return { row:row, top:start / frame.columns, height:(end - start) / frame.columns,
      source:'data:image/jpeg;base64,' + jpeg };
  }

  private layoutPaint(frame: StartupPaint, width: number, height: number): void {
    if (this.paint?.key !== frame.key || !(width > 0 && height > 0)) { return; }
    if (Math.abs(width - frame.width) > 2) { this.clearPaint(); return; }
    // Browser controls change the visible clip, not the recorded tile grid.
    this.paintViewportHeight = height;
    this.updatePaintTiles(frame);
  }

  private paintTileFailed(frame: StartupPaint, row: number): void {
    if (this.paint?.key !== frame.key || this.paintReady) { return; }
    if (!this.paintVisible) { this.clearPaint(); return; }
    if (!this.failedPaintRows.includes(row)) { this.failedPaintRows.push(row); }
    this.paintTiles = this.paintTiles.filter((tile: PaintTile) => tile.row !== row);
    this.updatePaintTiles(frame);
  }

  // PlayerFrameBitmapState prioritizes intersecting tiles over adjacent
  // ones. Recompute after each reply so a fling cannot queue obsolete rows.
  private updatePaintTiles(frame: StartupPaint): void {
    if (this.paint?.key !== frame.key || !this.paintVisible || this.paintReady) { return; }
    const offset = this.paintScroller.currentOffset()?.yOffset ?? frame.offset * frame.width;
    const top = Math.max(0, offset * frame.columns / (frame.width * this.paintZoom));
    const visibleRows = this.paintViewportHeight > 0 ?
      this.paintViewportHeight * frame.columns / frame.width : frame.rows;
    const bottom = Math.min(frame.extent, top + visibleRows / this.paintZoom);
    const first = Math.floor((top - frame.anchor) / frame.rows);
    const last = Math.max(first, Math.ceil((bottom - frame.anchor) / frame.rows) - 1);
    const wanted: number[] = [];
    for (let row = first; row <= last; ++row) {
      if (this.failedPaintRows.includes(row)) { this.clearPaint(); return; }
      wanted.push(row);
    }
    if (frame.anchor + (last + 1) * frame.rows < frame.extent) { wanted.push(last + 1); }
    if (frame.anchor + first * frame.rows > 0) { wanted.push(first - 1); }
    const kept = this.paintTiles.filter((tile: PaintTile) => wanted.includes(tile.row));
    if (kept.length !== this.paintTiles.length) { this.paintTiles = kept; }
    if (this.requestedPaintRow !== undefined) { return; }
    for (const row of wanted) {
      if (this.failedPaintRows.includes(row) || kept.some((tile: PaintTile) => tile.row === row)) { continue; }
      this.requestedPaintRow = row;
      this.send('paintTile', JSON.stringify({key:frame.key, row:row}));
      break;
    }
  }

  private clearPaint(transferred: boolean = false): void {
    ++this.paintRun;
    this.settledPaintPoint = undefined;
    if (this.paint && !transferred && !this.paintFading) {
      // Release only the matching playback. A new background capture may
      // already be underway and must survive this notification.
      this.send('paintRelease', this.paint.key);
    }
    if (this.paintVisible) {
      clearTimeout(this.restoreTimer);
      this.restoringWebPage = false;
    }
    this.paintVisible = false;
    this.paintPending = false;
    this.paintFading = false;
    this.paintOpacity = 1;
    this.paintReady = false;
    this.paint = undefined;
    this.paintTiles = [];
    this.requestedPaintRow = undefined;
    this.paintPinch = undefined;
    this.paintZoom = 1;
    this.paintTouch = false;
    this.paintScrolling = false;
  }

  private paintDecoded(frame: StartupPaint): void {
    if (this.paint?.key !== frame.key || this.paintVisible || !this.restoringWebPage) { return; }
    this.paintPending = false;
    this.paintVisible = true;
    this.send('paintShown', frame.key);
    clearTimeout(this.restoreTimer);
    this.restoreTimer = setTimeout(() => {
      if (this.paint?.key === frame.key) {
        this.clearPaint();
      }
    }, 15000);
  }

  private paintPoint(frame: StartupPaint, x: number, y: number): PaintPoint {
    const offset = this.paintScroller.currentOffset();
    const width = frame.width * this.paintZoom;
    return { key: frame.key, x: ((offset?.xOffset ?? 0) + x) / width,
      y: ((offset?.yOffset ?? frame.offset * width) + y) / width, scale: this.paintZoom };
  }

  private finishPaint(): void {
    const frame = this.paint;
    if (!frame || !this.paintReady || this.paintFading || this.paintTouch || this.paintScrolling || this.paintPinch) { return; }
    // Read the settled position before a live-page layout can reset the
    // ArkUI scroller. A fractional horizontal inset is not horizontal travel.
    const settled = this.settledPaintPoint;
    const point = settled && settled.key === frame.key && settled.scale === this.paintZoom ?
      settled : this.paintPoint(frame, 0, 0);
    point.x = point.scale === 1 ? 0 : Math.max(0, Math.min(1, point.x));
    point.y = Math.max(0, Math.min(frame.height / frame.width, point.y));
    const moved = Math.abs(point.y - frame.offset) * frame.width > 1 || point.scale !== 1;
    // TabbedPaintPreview.remove releases native resources immediately, but
    // keeps the last decoded frame intact while the document takes input.
    clearTimeout(this.restoreTimer);
    this.settledPaintPoint = undefined;
    this.paintFading = true;
    this.restoringWebPage = false;
    this.restorePreviewKey = '';
    if (moved) { this.send('paintScroll', JSON.stringify(point)); }
    else { this.send('paintRelease', frame.key); }
    // Only cross-fade the preview. Keep the same load silent through completion.
    const run = ++this.paintRun;
    this.completedPaintTab = this.activeId;
    this.completedPaintUrl = this.currentUrl;
    this.completedPaintProgress = this.loadProgress;
    this.getUIContext().animateTo({duration:500, curve:Curve.EaseInOut, onFinish: () => {
      if (run === this.paintRun && this.paintFading) { this.clearPaint(true); }
    }}, () => { this.paintOpacity = 0; });
  }

  private showWebProgress(): boolean {
    if (this.privateMode) { return this.loadProgress >= 0; }
    return !this.paintVisible && !(this.paintPending && this.restoringWebPage) &&
      this.loadProgress >= 0 && this.completedPaintTab !== this.activeId;
  }

  private updateRestorePreview(key: string): void {
    // A late progress notification must not reopen a dismissed or timed-out
    // preview. Only a different tab/URL or a new restore gets another window.
    if (this.restorePreviewKey === key && (key || !this.restoringWebPage)) { return; }
    clearTimeout(this.restoreTimer);
    if (this.paint) { this.clearPaint(); }
    this.restorePreviewKey = key;
    this.restoringWebPage = !!key;
    if (key) {
      this.restoreTimer = setTimeout(() => {
        if (this.restorePreviewKey === key) {
          if (this.paint) { this.clearPaint(); }
          this.restoringWebPage = false;
        }
      }, 4000);
    }
  }

  private restoreImage(): TabPreview | undefined {
    const tab = this.regularTabs.find((candidate: PhoneTab) => candidate.id === this.activeId);
    if (!this.restorePreviewKey || tab?.previewKey !== this.restorePreviewKey ||
        tab.url !== this.currentUrl || this.privateMode) { return undefined; }
    return this.cardPreview(tab);
  }

  private invalidateHomePreviews(): void {
    // All native new tabs have the same URL even after the provider, account
    // or feed setting changes. Also invalidate captures still in flight.
    this.homeRevision++;
    this.homePreviews = [];
    for (const tab of this.regularTabs) {
      if (this.isStart(tab.url) && tab.previewKey) { this.previewCache?.discard(tab.previewKey); }
    }
    this.refreshHomePreview();
  }

  private refreshHomePreview(): void {
    if (!this.showStartPage || this.privateMode) { return; }
    this.scheduledPreview = '';
    const tab = this.regularTabs.find((item: PhoneTab) => item.id === this.activeId);
    if (tab?.previewKey && this.isStart(tab.url)) { this.scheduleTabPreview(tab); }
  }

  private scheduleTabPreview(tab: PhoneTab): void {
    if (this.privateMode || !this.pageVisible || this.tabSheet || this.scheduledPreview === tab.previewKey) { return; }
    clearTimeout(this.previewTimer);
    this.scheduledPreview = tab.previewKey!;
    this.previewTimer = setTimeout(() => {
      if (this.privateMode || !this.pageVisible || this.activeId !== tab.id || this.tabSheet ||
          this.regularTabs.find((t: PhoneTab) => t.id === tab.id)?.previewKey !== tab.previewKey) {
        this.scheduledPreview = '';
        return;
      }
      if (this.isStart(tab.url)) {
        const bounds = this.pageBounds();
        if (bounds && this.showStartPage) { this.captureTab(this.hubRun, tab.id, '', bounds, true); }
      } else { this.send('overview', String(tab.id)); }
    }, 180);
  }

  private requestInitialState(): void {
    this.stopTimer();
    this.send('state');
    this.timer = setInterval(() => this.send('state'), 750);
  }

  private browserSurface(): ResourceColor {
    if (this.showStartPage && !this.privateMode) { return this.ntpSurface(); }
    if (this.showStartPage && this.privateMode) { return this.colors.ntp; }
    return this.colors.toolbar;
  }

  // The ArkUI component transform drops custom getters. Read the live stack
  // through a regular method so system and toolbar Back see the same page.
  private currentSettingsPage(): string {
    const path = this.settingsNav.getAllPathName() || [];
    return path[path.length - 1] || '';
  }

  private pushSetting(name: string, animated: boolean = true, match: string = ''): void {
    if (this.currentSettingsPage() === name) { return; }
    const target: SettingsTarget | undefined = match ? { title: match } : undefined;
    this.settingsNav.pushPathByName(name, target, animated);
  }

  private homeOverlayChanged(): void {
    this.toolbarPopup = undefined;
    if (!this.tabSheet) {
      this.hubSearchRun++;
      this.hubSearchOpen = false;
      this.hubSearchFocused = false;
      this.tileMenu = undefined;
      this.groupToolbarMenu = false;
      this.groupPicker = undefined;
      this.targetTab = undefined;
      this.tileDevices = [];
      this.inactiveScene = '';
      this.openingInactive = undefined;
    }
    this.updateWindowPrivacy();
    this.syncBarColors();
    if (this.discoverEnabled && !this.tabSheet && !this.library && !this.signinStage) {
      this.requestDiscover();
    }
  }

  private secondaryChanged(): void {
    if (this.library) { this.openingInactive = undefined; }
    if (this.library && this.selectionMenu) { this.dismissSiteDialogs(); }
    this.homeOverlayChanged();
    const path = this.menuNav.getAllPathName() || [];
    if (!this.library) {
      if (path.length === 1) { this.menuNav.pop(); }
      else if (path.length > 1) { this.menuNav.clear(true); }
      if (this.nativeScene() === 'history') { ++this.libraryChange; }
    } else if (this.library !== path[path.length - 1]) {
      if (path.includes(this.library)) {
        this.menuNav.popToName(this.library);
        if (this.library === 'history') { ++this.libraryChange; }
      } else {
        this.menuNav.pushPathByName(this.library, undefined);
      }
    }
  }

  private secondarySurface(scene: string): ResourceColor {
    if (scene === 'settings' || scene === 'downloadSettings' || scene === '帮助和反馈') { return this.colors.ntp; }
    if (scene === 'bookmarks' || scene === 'history' || scene === 'clearData') {
      return this.colors.bookmarkSurface;
    }
    return scene === '最近打开的标签页' ? this.colors.module : this.colors.toolbar;
  }

  private bottomSurface(): ResourceColor {
    if (this.signinStage || this.signinSheet || this.library === '最近打开的标签页') { return this.colors.module; }
    if (this.library === 'bookmarks' || this.library === 'history' || this.library === 'clearData') { return this.colors.bookmarkSurface; }
    if (this.tabSheet) { return this.colors.toolbar; }
    if (this.library === 'settings' || this.library === '帮助和反馈') { return this.colors.ntp; }
    if (this.showStartPage && !this.library && !this.editing && !this.privateMode) {
      return this.ntpSurface();
    }
    return this.colors.page;
  }

  private signinCoversBrowser(): boolean {
    return ['welcome','history','starting','finishing'].includes(this.signinStage);
  }

  private visibleWebColor(): boolean {
    return !this.signinStage && !!this.currentUrl && !this.library && !this.editing && !this.tabSheet && !this.signinSheet && this.pageColor >= 0;
  }

  private resizeWebSurface(bounds: WindowBound): void {
    this.nativeContext.OnWindowRectChange(this.windowId, bounds, window.RectChangeReason.UNDEFINED);
    if (this.privateWidget && this.privateState) {
      this.nativeContext.OnWindowRectChange(ConfigData.WINDOW_PREFIX + this.privateWidget, bounds, window.RectChangeReason.UNDEFINED);
    }
  }

  private insetWindow?: window.Window;
  private privacyPending: boolean = false;
  private privacyReleaseTimer: number = -1;
  private privacyRequest: number = 0;
  private privacyTimer: number = -1;
  @State private privacyProtected: boolean = false;
  @State private privacyFailed: boolean = false;
  @State @Watch('controlsLockChanged') private keyboardHeight: number = 0;
  private keyboardHiding: boolean = false;
  private updateKeyboardHeight(height: number): void {
    const opened = this.keyboardHeight <= 0 && height > 0;
    if (height <= 0 && this.keyboardHeight > 0 && this.editingGroup) {
      this.commitGroupName();
      this.getUIContext().getFocusController().clearFocus();
    }
    this.keyboardHeight = height;
    if (this.privateMode && !this.privateWidget && opened) { this.schedulePrivateFill(this.activePrivate); }
    // Dismissing the IME doesn't necessarily blur the page. Query once per
    // opening, not on every resize (e.g. switching input methods).
    if (opened && this.widget > 0 && this.activeId > 0 && !this.sitePromptId &&
        this.canOfferAccessory(this.activeId) && /^https?:\/\//i.test(this.currentUrl)) {
      if (this.privateMode) { this.sendPrivate('keyboardShown', String(this.activeId)); }
      else { this.send('keyboardShown', String(this.activeId)); }
    }
  }

  // Private pickers do not enter the regular tab's site dialog queue.
  private sheetViewport?: SheetViewport;
  private observeSheetViewport(resize: SheetViewport): () => void {
    this.sheetViewport = resize;
    this.updateSheetViewport();
    return () => {
      if (this.sheetViewport === resize) { this.sheetViewport = undefined; }
    };
  }

  private updateSheetViewport(): void {
    if (!this.sheetViewport || !this.windowHeight) { return; }
    const keyboard = this.getUIContext().px2vp(this.keyboardHeight);
    this.sheetViewport(this.windowHeight - this.topInset, keyboard, this.bottomInset);
  }

  private onKeyboardHeight = (height: number): void => {
    this.updateKeyboardHeight(height);
    this.updateSheetViewport();
  };
  private onKeyboardWillHide = (): void => { this.keyboardHiding = true; };
  private onKeyboardDidHide = (): void => {
    this.keyboardHeight = 0;
    this.keyboardHiding = false;
    this.updateSheetViewport();
    if (this.privateStage === 'probe' || this.privateStage === 'bar') { this.stopPrivateFill(); }
  };
  private onInsetsChanged = (_event: window.AvoidAreaOptions): void => { this.readInsets(); };

  private onDisplayChanged = (_id: number): void => { this.readInsets(); };
  private onWindowSized = (_size: window.Size): void => { this.readInsets(); };

  private readLayout(win: window.Window): void {
    const ui = this.getUIContext();
    const props = win.getWindowProperties();
    const rect = props.windowRect;
    if (rect.width <= 0 || rect.height <= 0) { return; }
    const width = Math.round(ui.px2vp(rect.width));
    const height = Math.round(ui.px2vp(rect.height));
    const wide = rect.width > rect.height;
    let tablet = this.largeScreen;
    let largeTablet = this.largeTablet;
    try {
      const screen = props.displayId === undefined ? display.getDefaultDisplaySync() :
        display.getDisplayByIdSync(props.displayId);
      if (screen.width > 0 && screen.height > 0 && screen.densityPixels > 0) {
        tablet = tabletDisplay(screen.width, screen.height, screen.densityPixels);
        largeTablet = Math.round(Math.min(screen.width, screen.height) / screen.densityPixels) >= 1200;
      }
    } catch (_) {
      // A display can disappear between the window event and the display query.
      // Keep the last classification until the replacement display arrives.
      if (!this.windowWidth) { tablet = Math.round(ui.px2vp(Math.min(rect.width, rect.height))) >= 600; }
    }
    let desktopWindow = false;
    try {
      desktopWindow = deviceInfo.deviceType === '2in1' ||
        (tablet && win.getWindowStatus() === window.WindowStatusType.FLOATING);
    } catch (_) {}
    if (this.windowWidth === width && this.windowHeight === height &&
        this.largeScreen === tablet && this.largeTablet === largeTablet &&
        this.desktopWindow === desktopWindow && this.landscape === wide) { return; }
    this.desktopWindow = desktopWindow;
    this.largeTablet = largeTablet;
    this.resetControls();
    // A tab flight's endpoints are no longer valid after a bounds change.
    if (this.openingTab) {
      this.selectNewTab();
      this.openingTab = undefined;
    }
    if (this.hubFlying) { this.resetTabMotion(); }
    if (this.toolbarAxis || this.toolbarSwipePreview) { this.resetToolbarSwipe(); }
    // HubToolbarMediator uses the window width, including split screen.
    // Keep an ongoing filter and its input across fold and rotation.
    if (this.tabSheet && (width >= 600) !== (this.windowWidth >= 600)) {
      this.hubSearchRun++;
      this.hubSearchOpen = width >= 600 && (this.hubSearchFocused || !!this.tabQuery);
    }
    this.toolbarPopup = undefined;
    this.windowWidth = width;
    this.windowHeight = height;
    if (this.pendingStartupPaint) { this.attachStartupPaint(); }
    this.landscape = wide;
    this.largeScreen = tablet;
    this.syncBarColors();
  }

  private setPageFullscreen(enabled: boolean, origin?: string): void {
    if (this.pageFullscreen === enabled) { return; }
    this.pageFullscreen = enabled;
    this.updateWebPull();
    this.syncToolbarInset();
    this.updateFullscreenBars(enabled);
    if (enabled && this.pageVisible) {
      // Only the requesting frame can identify the origin of an embedded player.
      this.postSnackbar('fullscreen', origin ? $r('app.string.phone_fullscreen_exit_origin', origin) :
        $r('app.string.phone_fullscreen_exit'));
    } else {
      this.clearSnackbars('fullscreen');
    }
  }

  // Serialize requests so a quick exit cannot leave the system bars hidden.
  // Keep the edge-to-edge window and its split/floating bounds intact.
  private async updateFullscreenBars(enabled: boolean): Promise<void> {
    this.pendingFullscreenBars = enabled;
    if (this.changingSystemBars) { return; }
    this.changingSystemBars = true;
    try {
      while (this.pendingFullscreenBars !== undefined) {
        const visible = !this.pendingFullscreenBars;
        this.pendingFullscreenBars = undefined;
        const win = this.insetWindow;
        if (!win) { break; }
        try {
          await win.setSpecificSystemBarEnabled('status', visible);
        } catch (e) { console.debug('Status bar unavailable: ' + (e as BusinessError).code); }
        try {
          await win.setSpecificSystemBarEnabled('navigationIndicator', visible);
        } catch (e) { console.debug('Navigation indicator unavailable: ' + (e as BusinessError).code); }
      }
    } finally {
      this.changingSystemBars = false;
      this.readInsets();
      this.syncBarColors();
    }
  }

  private leavePageFullscreen(): boolean {
    if (!this.pageFullscreen) { return false; }
    if (this.privateMode && !this.privateWidget) {
      try { this.privateFullscreenHandler?.exitFullScreen(); }
      catch (_) { this.endPrivateFullscreen(this.privateFullscreenTab); }
    } else {
      this.pageCommand('exitPageFullscreen', String(this.activeId));
    }
    return true;
  }

  private endPrivateFullscreen(id: number): void {
    if (id !== this.privateFullscreenTab) { return; }
    this.privateFullscreenHandler = undefined;
    this.privateFullscreenTab = -1;
    if (this.privateMode) { this.setPageFullscreen(false); }
  }

  private stripHeight(): number {
    if (this.pageFullscreen) { return 0; }
    return this.signinStage === 'web' || this.signinStage === 'terms' ||
      !showStrip(this.largeScreen, this.windowWidth) ? 0 : STRIP_HEIGHT;
  }

  private toolbarTop(): number {
    return this.pageFullscreen ? 0 : this.topInset + this.stripHeight();
  }

  private fullToolbar(): boolean {
    return this.largeScreen && this.windowWidth >= 600;
  }

  private tabletButtons(): TabletToolbar {
    return tabletToolbar(this.windowWidth, this.showHome, this.shouldShowToolbarShortcut(),
      this.privateMode, !this.showStartPage && !!this.currentUrl);
  }

  private readInsets(): void {
    const win = this.insetWindow;
    if (!win) { return; }
    try {
      const ui = this.getUIContext();
      this.applyViewportState(() => {
        this.readLayout(win);
        const status = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM).topRect.height;
        const cutout = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT).topRect.height;
        this.topInset = ui.px2vp(Math.max(status, cutout));
        this.bottomInset = ui.px2vp(win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR).bottomRect.height);
        this.updateSheetViewport();
      });
    } catch (e) {
      console.debug('Window changing displays: ' + (e as BusinessError).code);
    }
  }

  private observeInsets(): void {
    if (this.insetWindow) { return; }
    const name = this.getUIContext().getWindowName();
    if (!name) { return; }
    try {
      this.insetWindow = window.findWindow(name);
      this.controlsAccessibility();
      try {
        accessibility.on('accessibilityStateChange', this.controlsAccessibility);
        accessibility.on('touchGuideStateChange', this.controlsAccessibility);
      } catch (_) { /* Older devices may only support the initial query. */ }
      this.insetWindow.on('avoidAreaChange', this.onInsetsChanged);
      this.insetWindow.on('windowSizeChange', this.onWindowSized);
      this.readInsets();
      try { display.on('change', this.onDisplayChanged); } catch (_) {}
      this.insetWindow.on('keyboardHeightChange', this.onKeyboardHeight);
      if (deviceInfo.sdkApiVersion >= 20) {
        this.insetWindow.on('keyboardWillHide', this.onKeyboardWillHide);
        this.insetWindow.on('keyboardDidHide', this.onKeyboardDidHide);
      }
    } catch (e) {
      console.warn('Phone window insets unavailable: ' + (e as BusinessError).code);
    }
  }

  private updateWindowMetrics(area: Area): void {
    const width = Number(area.width);
    const height = Number(area.height);
    if (width <= 0 || height <= 0) { return; }
    const ui = this.getUIContext();
    try {
      const win = window.findWindow(ui.getWindowName());
      const rect = win.getWindowProperties().windowRect;
      // Views encloses physical bounds in whole DIPs. Keep both vertical edges
      // inside the surface so a fixed footer's last CSS pixel stays visible.
      const screenTop = ui.px2vp(rect.top) + Number(area.globalPosition.y);
      const top = Math.ceil(ui.vp2px(Math.ceil(screenTop)));
      const bottom = Math.floor(ui.vp2px(Math.floor(screenTop + height)));
      const bounds: WindowBound = {
        left: rect.left + Math.round(ui.vp2px(Number(area.globalPosition.x))), top: top,
        width: Math.round(ui.vp2px(width)), height: Math.max(1, bottom - top)
      };
      // Repeated area callbacks can round to the same physical rectangle.
      // Initial attachment still explicitly replays the last measured bounds.
      const previous = this.surfaceBounds;
      if (previous && previous.left === bounds.left && previous.top === bounds.top &&
          previous.width === bounds.width && previous.height === bounds.height) { return; }
      this.surfaceBounds = bounds;
      if (this.activeId >= 0 || this.vaultAttached) { this.resizeWebSurface(bounds); }
    } catch (e) {
      console.debug('Viewport unavailable: ' + (e as BusinessError).code);
    }
  }

  private toolbarAtBottom(): boolean {
    return !this.pageFullscreen && !this.largeScreen && !this.signinStage && this.bottomToolbar && !this.showStartPage && !this.editing && !this.finding;
  }

  // A top-bar address pill can share its geometry with the focused input card.
  private addressHeroId(): string {
    return !this.editing && !this.toolbarAtBottom() && !this.pageFullscreen && !this.signinStage &&
      (this.largeScreen || !this.showStartPage || this.privateMode) ? 'phoneAddressHero' : '';
  }

  private pageGroup(): string {
    return this.tabs.find((tab: PhoneTab) => tab.id === this.activeId)?.group || '';
  }

  private showGroupBar(): boolean {
    return !this.pageFullscreen && !this.stripHeight() && !this.signinStage && !this.editing &&
      !this.finding && !this.keyboardHeight && !this.toolbarSwipePreview && !!this.pageGroup();
  }

  private groupBarHeight(): number {
    return this.showGroupBar() ? PHONE_GROUP_BAR_HEIGHT : 0;
  }

  private groupBarAction(action: string, id: number): void {
    const group = this.pageGroup();
    if (!group || !this.showGroupBar() || this.tabSheet || this.hubFlying || this.library ||
        this.lockCoversTabs() || !this.tabs.some((item: PhoneTab) => item.id === id && item.group === group)) { return; }
    if (action === 'select' && id !== this.activeId) { this.action('select', String(id)); return; }
    if (id !== this.activeId) { return; }
    if (action === 'close') { this.closeStripTab(id); }
    else if (action === 'new') {
      const params: GroupParams = { group };
      this.pageCommand('newInGroup', JSON.stringify(params));
    } else if (action === 'open') {
      this.hubPrivate = this.privateMode;
      this.groupsPane = false;
      this.tabQuery = '';
      this.choosingTabs = false;
      this.groupId = group;
      this.groupFromPage = true;
      this.tabSheet = true;
    }
  }

  private groupChanged(): void {
    this.commitGroupName();
    if (this.groupToolbarMenu || this.tileMenu?.group) { this.tileMenu = undefined; }
    this.groupToolbarMenu = false;
    if (this.groupPicker?.fromGroupDialog) { this.groupPicker = undefined; }
    if (this.selectingMembers) { this.finishMemberSelection(); }
    if (!this.groupId) { this.groupOrigin = undefined; }
    if (!this.groupId && this.groupFromPage) {
      this.tabSheet = false;
      this.groupFromPage = false;
    }
  }

  private themeMode(): ThemeColorMode {
    // Global settings use the profile theme even when opened from a private tab.
    const privateSurface = this.usesPrivateTheme();
    if (privateSurface || this.browserColorScheme === 'dark') { return ThemeColorMode.DARK; }
    return this.browserColorScheme === 'light' ? ThemeColorMode.LIGHT : ThemeColorMode.SYSTEM;
  }

  private darkArtwork(): boolean {
    const mode = this.themeMode();
    if (mode !== ThemeColorMode.SYSTEM) { return mode === ThemeColorMode.DARK; }
    const system = this.effectiveColorMode >= 0 ? this.effectiveColorMode : (this.getUIContext().getHostContext() as common.UIAbilityContext)?.config.colorMode;
    return system === resourceManager.ColorMode.DARK;
  }

  private controlsMessageVisible(): boolean {
    return !!this.pageActionMessage || !this.privateMode && (!!this.translationPhase ||
      this.passwordNotice?.tab === this.activeId || this.quietPermission?.tab === this.activeId ||
      this.syncMessagePending && !!this.syncProblem);
  }

  private messageControlsChanged(): void {
    // ChromeMessageQueueMediator holds a persistent controls token while a banner is shown.
    if (!this.controlsMessageVisible()) { return; }
    this.controlsUnlock = Date.now() + 3000;
    this.revealControls();
  }

  // Android's floating text action mode uses the current visible insets.
  // It does not pin the browser controls like a modal site prompt.
  private modalSitePrompt(): boolean {
    return !!this.sitePromptId && this.sitePromptId !== this.selectionMenu?.id;
  }

  private controlsAllowed(): boolean {
    return this.tabCanReturnToTop(true) && !this.finding && !this.showStartPage && !this.nativeScene() &&
      !this.modalSitePrompt() && !this.keyboardHeight && !this.toolbarAxis && !this.webRefreshing &&
      !this.pullDistance && !this.paintFading && !this.restoringWebPage &&
      (this.privateMode ? !!this.privateWidget || this.privatePages.get(this.activePrivate)?.controlsLocked === false :
        !this.pdfPreview && !this.awaitingRestore) &&
      Date.now() >= this.controlsUnlock && !this.controlsPinned &&
      !this.controlsMessageVisible() && !this.desktopWindow && !(this.largeTablet && this.stripHeight() > 0);
  }

  private controlsAccessibility = (): void => {
    try {
      this.controlsPinned = accessibility.isScreenReaderOpenSync() ||
        accessibility.isOpenTouchGuideSync() || (accessibility.isOpenAccessibilitySync() &&
          accessibility.getAccessibilityExtensionListSync('all', 'enable')
            .some((service: accessibility.AccessibilityAbilityInfo) => service.capabilities.includes('gesture')));
    } catch (_) {
      this.controlsPinned = accessibility.isOpenAccessibilitySync();
    }
    if (this.controlsPinned) { this.resetControls(); }
  };

  private activeControlsChanged(): void {
    this.dismissToolbarPopup();
    this.controlsUnlock = Date.now() + 3000;
    this.resetControls();
  }

  private resetControls(): void {
    this.cancelPrivateScroll();
    this.regularScrolling = false;
    this.regularControlsLive = false;
    this.controls.reset();
    ++this.controlsRun;
    this.controlsTarget = 56;
    this.visibleBar = 56;
    // A compositor animation can be in flight even if the last reserved
    // bounds were fully shown. Reassert the lock on every explicit reset.
    this.lastToolbarInset = '';
    this.syncToolbarInset();
  }

  private revealControls(): void {
    if (!this.privateMode || this.privateWidget) { this.resetControls(); return; }
    this.cancelPrivateScroll();
    this.controls.cancel();
    if (!this.controls.hidden) { return; }
    this.controls.hidden = false;
    this.controls.animating = true;
    this.animateControls(200);
  }

  private controlsLockChanged(): void {
    if (this.menuOpen || this.keyboardHeight || this.modalSitePrompt() || this.pageFullscreen ||
        this.pdfPreview && !this.privateMode) { this.resetControls(); }
    else { this.syncToolbarInset(); }
  }

  private beginControls(): void {
    if (!this.controlsAllowed()) { this.controls.cancel(); return; }
    this.controls.begin(this.topControlsHeight(), this.bottomControlsHeight());
  }

  private regularScroll(state: BrowserState): void {
    if ((this.privateMode && !this.privateWidget) || state.scrollTab !== this.activeId) { return; }
    if (state.scrollPhase === 'lock') { this.resetControls(); return; }
    if (state.scrollPhase === 'begin') {
      if (!this.controlsAllowed()) { this.resetControls(); return; }
      this.regularControlsLive = true;
      this.regularScrolling = true;
      return;
    }
    // cc may finish snapping after ScrollEnd. A lock or tab switch, however,
    // invalidates all pending frames until the next accepted gesture.
    if (!this.regularControlsLive) { return; }
    if (!this.controlsAllowed()) { this.resetControls(); return; }
    if (state.scrollPhase === 'end' || state.scrollPhase === 'cancel') {
      this.regularScrolling = false;
      this.syncToolbarInset();
      return;
    }
    const ratio = state.scrollRatio;
    if (state.scrollPhase !== 'ratio' || ratio === undefined || !Number.isFinite(ratio) ||
        ratio < 0 || ratio > 1) { return; }
    // Use the exact compositor frame for all bars. A second ArkUI spring
    // would drift relative to the moving page and its fixed elements.
    this.visibleBar = 56 * ratio;
    this.controls.hidden = ratio === 0;
    this.controls.animating = ratio > 0 && ratio < 1;
    if (!this.controls.animating) { this.syncToolbarInset(); }
  }

  private animateControls(duration: number = this.controls.durationMs): void {
    const run = ++this.controlsRun;
    const target = this.controls.hidden ? 0 : 56;
    this.getUIContext().animateTo({ curve: toolbarSpring, duration: duration, onFinish: () => {
      if (this.controlsRun !== run) { return; }
      this.applyControlsFrame(target);
    } }, () => { this.controlsTarget = target; });
  }

  private applyControlsFrame(height: number): void {
    if (!this.privateMode || !this.controls.animating || !Number.isFinite(height)) { return; }
    const previous = this.visibleBar;
    // Ignore a late measurement from an interrupted spring. Complete at
    // the visual endpoint so the next swipe can immediately reverse it.
    const target = this.controls.hidden ? 0 : 56;
    this.visibleBar = this.controls.hidden ? Math.max(0, Math.min(previous, height)) :
      Math.min(56, Math.max(previous, height));
    if (!this.toolbarAtBottom() && this.visibleBar !== previous) {
      // Keep the same document line under the finger when the top edge moves.
      const page = this.privatePages.get(this.activePrivate);
      try {
        if (page && this.privateScrollY > 0) {
          const change = Math.max(-this.privateScrollY,
            (this.visibleBar - previous) * (56 + this.stripHeight()) / 56);
          page.controller.scrollBy(0, change, 0);
          this.privateScrollY += change;
        }
      } catch (_) { /* A closing Web may already have lost its controller. */ }
    }
    if (this.visibleBar === target) {
      ++this.controlsRun;
      if (this.controls.finish()) { this.animateControls(); }
    }
  }

  private topControlsHeight(): number {
    return this.pageFullscreen || this.toolbarAtBottom() ? 0 : 56 + this.stripHeight();
  }

  private bottomControlsHeight(): number {
    if (this.pageFullscreen) { return 0; }
    const bars = (this.toolbarAtBottom() ? 56 : 0) + this.groupBarHeight();
    // Android's EdgeToEdgeBottomChinMediator scrolls the navigation backing
    // away with the bottom stack. Only the system gesture indicator remains.
    return bars ? bars + this.bottomInset : 0;
  }

  private visibleTop(): number {
    return this.topControlsHeight() * this.visibleBar / 56;
  }

  private visibleBottom(): number {
    return this.bottomControlsHeight() * this.visibleBar / 56;
  }

  private bottomControlsTranslation(): number {
    return this.bottomControlsHeight() * (1 - this.visibleBar / 56);
  }

  // ArkUI watchers run while a window or tab snapshot is being applied.
  // Send only the completed geometry, without delaying it to another frame.
  private applyViewportState(update: () => void): void {
    const outer = this.updatingViewport;
    this.updatingViewport = true;
    try {
      update();
    } finally {
      this.updatingViewport = outer;
    }
    if (!outer) { this.syncToolbarInset(); }
  }

  private syncToolbarInset(): void {
    if (this.updatingViewport) { return; }
    if (this.activeId < 0 || !this.widget || (this.privateMode && !this.privateWidget)) { return; }
    // Match Chrome's two renderer sizes. Keep the previous layout while
    // scrolling or animating, even when unrelated window insets change.
    if (this.regularScrolling || this.controls.animating) { return; }
    const top = this.topControlsHeight();
    // Views uses whole DIPs. Include the gesture backing in the total
    // travel and leave no fixed bottom inset when the controls are hidden.
    const bottom = Math.ceil(this.bottomControlsHeight());
    const covered = this.visibleBar === 56;
    const inset = [covered ? top : 0, covered ? bottom : 0, top, bottom, 0].join(',');
    if (inset !== this.lastToolbarInset) {
      this.lastToolbarInset = inset;
      if (this.privateMode) { this.sendPrivate('toolbarInset', inset); }
      else { this.send('toolbarInset', inset); }
    }
  }

  private cancelPrivateScroll(): void {
    clearTimeout(this.privateScrollTimer);
    this.privateScrollTimer = -1;
    this.privateScrolling = false;
    this.privateTouching = false;
    this.privateMoved = false;
  }

  private privateScrollTouch(id: number, event: TouchEvent): void {
    if (!this.privateMode || this.activePrivate !== id) { return; }
    if (event.type === TouchType.Cancel || event.touches.length > 1) {
      this.cancelPrivateScroll();
      this.controls.cancel();
    } else if (event.type === TouchType.Down) {
      this.cancelPrivateScroll();
      this.controls.cancel();
      if (!this.controlsAllowed()) { return; }
      try {
        const page = this.privatePages.get(id);
        if (!page) { return; }
        this.privateScrollY = Math.max(0, -page.controller.getPageOffset().y);
        this.privateTouching = true;
      } catch (_) { return; }
    } else if (event.type === TouchType.Move && this.privateTouching) {
      this.privateMoved = true;
    } else if (event.type === TouchType.Up && this.privateTouching) {
      this.privateTouching = false;
      if (this.privateMoved) { this.waitForPrivateScrollEnd(id); }
    }
  }

  // ArkWeb reports global offsets but has no ScrollEnd callback. Keep a short
  // idle timeout through the fling and discard callbacks from the old tab.
  private waitForPrivateScrollEnd(id: number): void {
    clearTimeout(this.privateScrollTimer);
    this.privateScrollTimer = setTimeout(() => {
      if (!this.privateMode || this.activePrivate !== id) { return; }
      if (this.privateScrolling && this.controlsAllowed() &&
          this.controls.end(this.privateScrollY, this.privateScrollMax)) { this.animateControls(); }
      this.cancelPrivateScroll();
    }, 100);
  }

  private privateScrolled(id: number, offset: number): void {
    if (!this.privateMode || id !== this.activePrivate || !Number.isFinite(offset) ||
        !this.controlsAllowed()) { return; }
    const y = Math.max(0, offset);
    if (!this.privateMoved) {
      // ArkWeb can return to the top from a status-bar tap, without a drag.
      this.privateScrollY = y;
      if (!y && this.controls.hidden) { this.revealControls(); }
      return;
    }
    const delta = y - this.privateScrollY;
    this.privateScrollY = y;
    if (!delta) { return; }
    const page = this.privatePages.get(id);
    if (!page) { return; }
    try {
      const height = this.windowHeight - this.topInset - this.visibleTop() - this.visibleBottom();
      this.privateScrollMax = Math.max(0, page.controller.getPageHeight() - height);
    } catch (_) { return; }
    if (!this.privateScrolling) {
      this.privateScrolling = true;
      this.beginControls();
    }
    if (this.controls.update(y - delta, this.privateScrollMax, delta, Date.now(), !this.privateTouching)) {
      this.animateControls();
    }
    if (!this.privateTouching) { this.waitForPrivateScrollEnd(id); }
  }

  private homeWallpaperSource(): string {
    return this.backgroundName ? this.backgroundUri() : (this.homeTheme.url || '');
  }

  private hasWallpaperToolbar(): boolean {
    return !this.largeScreen && this.showStartPage && !this.privateMode && !this.editing &&
      !!this.paintedWallpaper && this.paintedWallpaper === this.homeWallpaperSource();
  }

  private usesPrivateTheme(): boolean {
    return privateTheme(this.privateMode, this.tabSheet, this.hubPrivate, this.library === 'settings');
  }

  private activeThemeSource(): string {
    return themeSource(this.homeWallpaperSource(), this.colorName);
  }

  private syncTheme(): void {
    const tints = themeTints(this.wallpaperPalette, this.activeThemeSource(), this.darkArtwork(),
      this.usesPrivateTheme(), this.previousWallpaperColors);
    if (this.lastTints !== tints) {
      this.lastTints = tints;
      this.colors = new PhoneColors(tints, this.darkArtwork());
    }
  }

  private windowColor(resources: resourceManager.ResourceManager, color: ResourceColor): number {
    if (typeof color === 'string') { return parseInt(color.slice(1), 16) & 0xFFFFFF; }
    if (typeof color === 'number') { return color & 0xFFFFFF; }
    return resources.getColorSync((color as Resource).id) & 0xFFFFFF;
  }

  private toolbarInk(): ResourceColor {
    return this.hasWallpaperToolbar() ? Color.White : this.colors.ink;
  }

  private toolbarSurface(): ResourceColor {
    if (this.hasWallpaperToolbar()) { return Color.Transparent; }
    return this.largeScreen || this.colors.arkTheme ? this.colors.toolbar : this.browserSurface();
  }

  private onPrivateModeChanged(): void {
    this.pdfHintDocument = '';
    if (this.hubPrivate) { this.openingInactive = undefined; }
    this.activeControlsChanged();
    this.toolbarPopup = undefined;
    this.syncBarColors();
    this.updateWindowPrivacy();
  }

  private clearPrivacyTimer(): void {
    if (this.privacyTimer >= 0) {
      clearTimeout(this.privacyTimer);
      this.privacyTimer = -1;
    }
  }

  private needsWindowPrivacy(): boolean {
    return this.privateMode || (this.tabSheet && this.hubPrivate);
  }

  private updateWindowPrivacy(force: boolean = false): void {
    const enabled = this.needsWindowPrivacy();
    if (this.privacyReleaseTimer >= 0) {
      clearTimeout(this.privacyReleaseTimer);
      this.privacyReleaseTimer = -1;
    }
    if (!enabled) { this.privacyFailed = false; }
    // Serialize OS calls. In particular an older disable must never finish
    // after a newer enable while the private pane is visible.
    if (this.privacyPending || (!force && enabled === this.privacyProtected)) { return; }
    if (!enabled && this.privacyProtected) {
      // Keep the outgoing tab / overview covered until its exit animation ends.
      this.privacyReleaseTimer = setTimeout(() => {
        this.privacyReleaseTimer = -1;
        if (!this.needsWindowPrivacy()) { this.applyWindowPrivacy(false); }
      }, 500);
      return;
    }
    this.applyWindowPrivacy(enabled);
  }

  private applyWindowPrivacy(enabled: boolean): void {
    const request = ++this.privacyRequest;
    this.privacyFailed = false;
    try {
      const win = window.findWindow(this.getUIContext().getWindowName());
      if (win.getWindowProperties().isPrivacyMode === enabled) {
        this.privacyProtected = enabled;
        return;
      }
      this.privacyProtected = false;
      this.privacyPending = true;
      this.privacyTimer = setTimeout(() => {
        if (request !== this.privacyRequest) { return; }
        this.privacyTimer = -1;
        this.privacyFailed = this.needsWindowPrivacy();
      }, privacyModeTimeoutMs);
      win.setWindowPrivacyMode(enabled).then(() => {
        this.finishWindowPrivacy(request, enabled, true);
      }).catch((err: BusinessError) => {
        console.warn('Window privacy mode failed: ' + err.code);
        this.finishWindowPrivacy(request, enabled, false);
      });
    } catch (_) {
      this.finishWindowPrivacy(request, enabled, false);
    }
  }

  private finishWindowPrivacy(request: number, enabled: boolean, ok: boolean): void {
    if (request !== this.privacyRequest) { return; }
    this.clearPrivacyTimer();
    this.privacyPending = false;
    this.privacyProtected = enabled && ok;
    this.privacyFailed = this.needsWindowPrivacy() && !ok;
    if (enabled !== this.needsWindowPrivacy()) { this.updateWindowPrivacy(true); }
  }

  private releaseWindowPrivacy(): void {
    // This is a window property. Never clear it while the last private frame
    // is still visible to the task switcher. A new page rechecks onPageShow.
    this.clearPrivacyTimer();
    if (this.privacyReleaseTimer >= 0) {
      clearTimeout(this.privacyReleaseTimer);
      this.privacyReleaseTimer = -1;
    }
    this.privacyRequest++;
    this.privacyPending = false;
    this.privacyProtected = false;
  }

  private updateContinuation(): void {
    if (!this.widget) { return; }
    // The regular tab grid still has an active tab. Merely showing it must
    // not tear down discovery and force the other device to rediscover us.
    const regular = this.regularState;
    const tab = regular?.tabs[regular.active];
    const visible = this.pageVisible && !this.vaultRequest && !this.privateMode && !this.hubPrivate &&
      !this.awaitingRestore && !this.library && !this.editing && !this.signinStage && !this.signinSheet;
    const current = tab && tab.id === this.activeId && tab.url === this.currentUrl;
    if (this.continuationTarget >= 0) {
      const target = regular?.tabs.find((item: PhoneTab) => item.id === this.continuationTarget);
      if (visible && target && (!current || tab?.id !== target.id ||
          (!regular?.continuableDocument && regular?.loading && !regular?.pdfPreview))) {
        // Never send a grid card's URL. It only determines whether an
        // existing offer may survive the wait for the active tab.
        setContinuationUrl(this.widget, '', !!continuationPage(target.url));
        return;
      }
      clearTimeout(this.continuationTimer);
      this.continuationTarget = -1;
      if (!target || target.id !== tab?.id) {
        setContinuationUrl(this.widget, '');
        return;
      }
    }
    setContinuationUrl(this.widget, visible && current && tab && regular?.continuableDocument &&
      !this.showStartPage && !this.pdfPreview && this.regularWebDocument ? tab.url : '');
  }

  private trackExternalFile(id: number, url: string): void {
    if (this.externalFileTab !== id) { this.externalFileTab = -1; }
    if (!this.pendingFilePath || id === this.fileSourceTab || !url.startsWith('file:///')) { return; }
    try {
      if (decodeURIComponent(url.substring('file://'.length)) === this.pendingFilePath) {
        this.externalFileTab = id;
        this.pendingFilePath = '';
      }
    } catch {}
  }

  private receiveFiles(): void {
    if (!this.openFiles.length || !this.pageVisible || this.awaitingRestore || this.vaultRequest) { return; }
    const files = this.openFiles;
    this.openFiles = [];
    for (const path of files) {
      if (!path) { this.showNotice('无法打开此文件'); continue; }
      this.changeModel(false, 'page');
      this.fileSourceTab = this.activeId;
      this.pendingFilePath = path;
      this.action('openFile', path);
    }
  }

  private receiveContinuation(): void {
    if (!this.continuationUrl || !this.pageVisible || this.awaitingRestore || this.vaultRequest) { return; }
    const page = this.continuationUrl;
    this.continuationUrl = '';
    // Preserve every private tab, including a locked session, and bring the
    // regular model forward before sending the new-tab command.
    this.changeModel(false, 'page');
    this.action('new', page);
  }

  private async syncBarColors(): Promise<void> {
    if ((this.regularScrolling || this.controls.hidden || this.controls.animating) &&
        !this.controlsAllowed()) { this.resetControls(); }
    this.updateContinuation();
    this.syncTheme();
    this.syncToolbarInset();
    const ui = this.getUIContext();
    const name = ui.getWindowName();
    let resources = ui.getHostContext()?.resourceManager;
    if (!name || !resources) { return; }
    try {
      if (this.themeMode() !== ThemeColorMode.SYSTEM) {
        const config = resources.getConfigurationSync();
        config.colorMode = this.themeMode() === ThemeColorMode.DARK ? resourceManager.ColorMode.DARK : resourceManager.ColorMode.LIGHT;
        resources = resources.getOverrideResourceManager(config);
      }
      const win = window.findWindow(name);
      const background = this.visibleWebColor() ? this.pageColor : this.windowColor(resources, this.bottomSurface());
      win.setWindowBackgroundColor('#' + background.toString(16).padStart(6, '0'));
      const wallpaperStatusBar = this.hasWallpaperToolbar() && !this.library &&
        !this.tabSheet && !this.finding && !this.signinStage;
      const ink = wallpaperStatusBar ? 'ffffff' :
        this.windowColor(resources, this.colors.ink).toString(16).padStart(6, '0');
      await win.setWindowSystemBarProperties({
        statusBarColor: '#00000000', statusBarContentColor: '#' + ink,
        navigationBarColor: '#00000000', navigationBarContentColor: (299 * ((background >> 16) & 255) + 587 * ((background >> 8) & 255) +
          114 * (background & 255)) >= 128000 ? '#161616' : '#FFFFFF'
      });
    } catch (e) {
      console.debug('Window bar colors unavailable: ' + (e as BusinessError).code);
    }
  }

  private onPaintStage = (event: window.WindowStageEventType): void => {
    if (event === window.WindowStageEventType.PAUSED) {
      this.pauseStartupPaint();
    } else if (event === window.WindowStageEventType.RESUMED && this.pageVisible) {
      this.resumeStartupPaint();
    }
  };

  private pauseStartupPaint(): void {
    // Recents can dismiss the mission before onPageHide gets a turn.
    // INACTIVE alone (e.g. a dialog taking focus) is not a capture signal.
    if (!this.pageVisible || this.awaitingRestore || this.privateMode || this.vaultRequest ||
        this.signinStage || this.loading || this.restoringWebPage || this.pageFullscreen ||
        this.showStartPage || this.pdfPreview || this.tabSheet) { return; }
    const tab = this.regularTabs.find((t: PhoneTab) => t.id === this.activeId);
    if (!tab?.previewKey || tab.url !== this.currentUrl || !/^https?:\/\//i.test(tab.url) ||
        this.pausedPaintKey === tab.previewKey || previewMemory.blocksCapture()) { return; }
    this.pausedPaintKey = tab.previewKey;
    this.paintBackgrounded = true;
    this.send('paintCapture');
  }

  private hideStartupPaint(): void {
    if (this.privateMode || this.awaitingRestore || this.vaultRequest) { return; }
    // Capture() removes the previous recording first. Do not interrupt a
    // pending capture for the same document when PAUSED is followed by HIDDEN.
    const tab = this.regularTabs.find((t: PhoneTab) => t.id === this.activeId);
    if (this.pausedPaintKey && tab?.previewKey === this.pausedPaintKey &&
        tab.url === this.currentUrl) { return; }
    this.paintBackgrounded = true;
    // The user can leave while the startup player still owns the page.
    // Ask native to keep only that displayed recording, never a thumbnail.
    const frame = this.paint;
    const retain = frame && this.paintVisible && this.restoringWebPage && !this.paintReady &&
      !this.paintFading && !this.signinStage && !this.pageFullscreen && !this.showStartPage &&
      !this.pdfPreview && !this.tabSheet && tab && frame.tab === tab.id &&
      frame.key === this.restorePreviewKey && frame.key === tab.previewKey && tab.url === this.currentUrl;
    // Returning an already displayed recording does not allocate a new one.
    if (!retain && previewMemory.blocksCapture()) {
      this.send('paintForget');
      return;
    }
    this.send('paintCapture', retain && frame ? frame.key : '');
  }

  private resumeStartupPaint(): void {
    this.pausedPaintKey = '';
    if (this.paintBackgrounded) {
      this.paintBackgrounded = false;
      this.send('paintForget');
    }
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateWindowPrivacy(true);
    if (this.privateMode && this.privateWidget && !this.privateLocked) {
      this.sendPrivate('phoneSurface', 'show');
      this.sendPrivate('state');
    }
    if (this.vaultRequest) {
      this.observeInsets();
      this.readInsets();
      if (this.vaultPhase !== 'done') { this.requestInitialState(); }
      return;
    }
    // A warm return never plays the background recording. On the first
    // foreground notification leave the previous process's recording alone.
    this.resumeStartupPaint();
    this.transferTask?.foreground();
    this.receiveContinuation();
    this.receiveFiles();
    this.openDownloadNotification();
    this.requestDiscover();
    this.requestProviderLogo();
    this.maybeOfferNotifications();
    this.observeInsets();
    this.readInsets();
    if (this.pageFullscreen) { this.updateFullscreenBars(true); }
    if (this.activeId >= 0 && this.showStartPage && !this.privateMode) {
      this.send('engines');
      this.refreshHomeTheme();
    }
    this.ensureThemeColors();
    this.syncBarColors();
    if (this.mountingEngine) { this.requestInitialState(); }
  }

  onPageHide(): void {
    this.pdfHintDocument = '';
    this.resetControls();
    this.toolbarPopup = undefined;
    if (this.pendingStartupPaint?.paintKey) {
      this.send('paintRelease', this.pendingStartupPaint.paintKey);
      this.pendingStartupPaint = undefined;
    }
    this.openingTab = undefined;
    this.dismissPageAction();
    this.googleVerification.cancel();
    if (this.siteDialogQueue.some((p: SiteDialogModel) => p.id === this.sitePromptId && !!p.qrImage)) {
      this.finishSiteDialog(this.sitePromptId, 'dismiss');
    }
    if (this.privateStage !== 'vault' || this.privateLock) { this.stopPrivateFill(); }
    if (this.vaultRequest) {
      this.stopTimer();
      this.pageVisible = false;
      return;
    }
    this.vaultPending = undefined;
    clearTimeout(this.vaultTimer);
    this.stripMenuId = -1;
    this.authEpoch++;
    this.authenticating = false;
    if (this.privateLock && this.privateIds.length) {
      this.privateLocked = true;
      if (this.privateMode || this.hubPrivate) {
        this.menuOpen = false;
        this.siteSheet = false;
        this.bookmarkSheet = false;
        this.translationPicker = false;
        this.clearPrivateSelection();
        this.getUIContext().getFocusController().clearFocus();
      }
    }
    this.cancelDiscover();
    this.endHomePull();
    this.updateWebPull();
    this.pendingHomeAction = undefined;
    this.voiceRequest = undefined;
    this.clearSnackbars();
    if (!this.awaitingRestore) {
      this.send('saveRegular');
      this.hideStartupPaint();
    }
    if (this.paint) { this.clearPaint(); this.restoringWebPage = false; }
    if (!this.privateMode && !this.showStartPage && !this.tabSheet && this.activeId >= 0) { this.send('overview', String(this.activeId)); }
    this.scheduledPreview = '';
    if (this.privateMode && this.privateWidget) { this.sendPrivate('phoneSurface', 'hide'); }
    this.pageVisible = false;
    this.updateContinuation();
    this.onKeyboardDidHide();
    this.clearPrivateSelection();
    this.dismissSiteDialogs(true);
    this.resetTabMotion();
    this.resetImagePreview();
    this.resetToolbarSwipe();
    this.clearPhrase();
    this.stopTimer();
  }

  private stopTimer(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  aboutToDisappear(): void {
    ++this.controlsRun;
    this.cancelPrivateScroll();
    try {
      accessibility.off('accessibilityStateChange', this.controlsAccessibility);
      accessibility.off('touchGuideStateChange', this.controlsAccessibility);
    } catch (_) {}
    try {
      this.paintStage?.off('windowStageEvent', this.onPaintStage);
    } catch {
      // The stage may already be gone.
    }
    this.paintStage = undefined;
    this.clearPaint();
    this.pageVisible = false;
    this.updateContinuation();
    this.logoProgress.cancel();
    this.releaseWindowPrivacy();
    this.transferTask?.dispose();
    this.transferTask = undefined;
    this.googleVerification.cancel();
    this.stopPrivateFill();
    clearTimeout(this.vaultTimer);
    clearTimeout(this.paletteTimer);
    this.paletteRequest.clear();
    this.setPageFullscreen(false);
    ++this.authEpoch;
    this.cancelDiscover();
    this.endHomePull();
    this.updateWebPull();
    clearTimeout(this.doodleTimer);
    this.getUIContext().getHostContext()?.eventHub.off(PHONE_NOTICE_EVENT, this.showNotice);
    this.getUIContext().getHostContext()?.eventHub.off(CLIPBOARD_BLOCKED_EVENT, this.clipboardBlocked);
    this.clearSnackbars();
    clearTimeout(this.bookmarkTimer);
    clearTimeout(this.previewTimer);
    clearTimeout(this.restoreTimer);
    this.dismissSiteDialogs();
    this.dismissPageAction();
    this.pageVisible = false;
    this.resetTabMotion();
    this.resetImagePreview();
    this.resetToolbarSwipe();
    this.insetWindow?.off('avoidAreaChange', this.onInsetsChanged);
    this.insetWindow?.off('windowSizeChange', this.onWindowSized);
    try { display.off('change', this.onDisplayChanged); } catch (_) {}
    this.insetWindow?.off('keyboardHeightChange', this.onKeyboardHeight);
    if (deviceInfo.sdkApiVersion >= 20 && this.insetWindow) {
      try {
        this.insetWindow.off('keyboardWillHide', this.onKeyboardWillHide);
        this.insetWindow.off('keyboardDidHide', this.onKeyboardDidHide);
      } catch (_) {}
    }
    this.insetWindow = undefined;
    this.stopTimer();
    if (this.privateWidget) {
      this.sendPrivate('closePrivate');
      listeners.delete(this.privateWidget);
      clearTimeout(this.privateStartupTimer);
      this.privatePending = [];
    }
    listeners.delete(this.widget);
  }

  private send(action: string, value: string = ''): void {
    if (action === 'select' && !this.privateMode) {
      clearTimeout(this.continuationTimer);
      this.continuationTarget = Number(value);
      // Withdraw after a stalled switch. Keep checking the target ID so
      // a delayed update from the previous tab cannot offer it again.
      this.continuationTimer = setTimeout(() => {
        setContinuationUrl(this.widget, '');
      }, 1000);
      this.updateContinuation();
    }
    this.nativeContext.ExecuteCommand(CommandType.kOpenURL, {
      url: value, user_data: this.widget.toString() + '/' + action,
      is_sync: false, is_webapp: false
    });
  }

  private isStart(url: string): boolean {
    return url === 'about:blank#newtab' || url === 'chrome://newtab/' || url === 'chrome://new-tab-page/';
  }

  private host(url: string): string {
    if (/^(chrome|about):/i.test(url)) { return internalAddressLabel(url); }
    // A local document has no authority. Keep the file URL, as in Android's UrlBarData.
    if (url.startsWith('file:///')) { return url; }
    return url.replace(/^https?:\/\/(www\.)?/i, '').split(/[/?#]/)[0] || url;
  }

  private nativeScene(): string {
    return nativeTabScene(this.currentUrl, this.privateMode);
  }

  private updateNativeTabs(): void {
    const scene = this.nativeScene();
    if (this.visitedManagers.size) {
      const live = new Set(this.tabs.filter((tab: PhoneTab) => !!nativeTabScene(tab.url, this.privateMode))
        .map((tab: PhoneTab) => tab.id));
      this.visitedManagers.forEach((id: number) => {
        if (!live.has(id)) { this.visitedManagers.delete(id); }
      });
    }
    if (!scene) { return; }
    this.visitedManagers.add(this.activeId);
    if (!this.privateMode) {
      this.regularWebDocument = false;
      this.restoringWebPage = false;
    }
    this.showStartPage = false;
  }

  private showingScene(scene: string): boolean {
    return this.library === scene || this.nativeScene() === scene;
  }

  private sceneInFront(scene: string, tabId: number): boolean {
    if (tabId < 0) { return this.library === scene; }
    return !this.library && !this.tabSheet && this.activeId === tabId && this.nativeScene() === scene;
  }

  private closeScene(tabId: number): void {
    if (tabId < 0) { this.exitSecondary(); }
    else if (this.activeId === tabId) { this.pageCommand('systemBack'); }
  }

  private loadRecentTabs(): void {
    this.send('account');
    this.recent = [];
    this.recentPending = true;
    this.recentRequest = nextLibraryRequest();
    this.send('recent', String(this.recentRequest));
  }

  // ChromeAsyncTabLauncher opens a FROM_CHROME_UI tab for menu commands.
  // A URL entered in the address bar still navigates the current tab.
  private openDownloadNotification(): void {
    if (!this.openDownloadsRequested || !this.pageVisible || this.awaitingRestore || this.vaultRequest) { return; }
    this.openDownloadsRequested = false;
    if (this.privateLocked || this.privateMode || this.showingScene('downloads')) { return; }
    this.menuOpen = false;
    this.tabSheet = false;
    this.openManager('chrome://downloads/');
  }

  private openManager(url: string): void {
    this.dismissPageAction();
    if (this.largeScreen && nativeTabScene(url, this.privateMode)) {
      this.library = '';
      this.action('new', url);
    } else {
      this.action('open', url);
    }
  }

  private navigationReady(): boolean {
    return this.privateMode || this.regularTabs.length > 0;
  }

  private editAddress(fromHomeSearch: boolean = false): void {
    this.toolbarPopup = undefined;
    this.pendingHomeAction = undefined;
    if (this.privateMore) { this.clearPrivateSelection(); }
    if (this.selectionMenu) { this.dismissSiteDialogs(); }
    if (!this.navigationReady() && !(this.awaitingRestore && this.showStartPage)) { return; }
    this.menuOpen = false;
    const recent = this.library === '最近打开的标签页';
    if (recent) { this.library = ''; }
    this.fromHomeSearch = fromHomeSearch || !!this.searchImage;
    this.addressHero = !fromHomeSearch && !this.searchImage && !!this.addressHeroId();
    // On touch focus the active URL is context for EditUrlSuggestion, not
    // typed input. The recent-tabs overlay is not the tab underneath it.
    this.address = recent ? 'chrome://recent-tabs' :
      this.showStartPage || omniboxPage(this.currentUrl, this.privateMode) ? '' : this.currentUrl;
    if (this.addressHero) {
      this.getUIContext().animateTo({ curve: settingsPageSpring }, () => { this.editing = true; });
    } else {
      this.editing = true;
    }
    this.requestSuggestions(this.address);
  }

  private requestSuggestions(text: string): void {
    if (!this.editing || this.privateMode || this.awaitingRestore || this.searchImage) {
      this.suggestions = [];
      return;
    }
    // Keep Chromium's current rows while the next keystroke is being
    // classified. Dropping them on each key collapses and reopens the popup.
    if (/^chrome-native:/i.test(text.trim())) {
      this.suggestions = [];
      this.send('suggest', '');
      return;
    }
    if (!text) {
      this.suggestions = [];
      // Restoring a document directly may never have mounted the NTP.
      if (!this.showStartPage && omniboxPage(this.currentUrl, this.privateMode)) { this.send('topsites'); }
    }
    this.send(text ? 'suggest' : 'suggestFocus', text);
  }

  private useClipboard(item: ClipboardSuggestion): void {
    if (!this.editing || this.address || this.searchImage || this.awaitingRestore ||
        !this.pageVisible || this.privateMode || this.library || this.tabSheet) { return; }
    if (item.link) {
      if (item.destination) { this.action('open', item.destination); }
    } else {
      // Use the existing current-tab search path. Never feed clipboard text
      // to the autocomplete service or interpret it as a browser command.
      const request: HomeSearchRequest = { tab: this.activeId, provider: this.selectedEngineId, query: item.text };
      if (this.canSearchHome(request)) { this.action('homeVoice', JSON.stringify(request)); }
    }
  }

  private submitAddress(text: string = this.address): void {
    const value = text.trim();
    if (this.searchImage) { this.submitSearchImage(); }
    else if (value) { this.action('submit', value); }
  }

  // URLs explicitly selected in browser UI can open WebUI. Keep this separate
  // from external navigation and from free text, which can become a search.
  private openBrowserLink(url: string): void {
    this.action(/^(chrome|chrome-native|about):/i.test(url) ? 'internalLink' : 'open', url);
  }

  private stopEditing(): void {
    if (!this.editing) { return; }
    this.editing = false;
    this.addressHero = false;
    this.searchImage = undefined;
    if (!this.privateMode && !this.awaitingRestore) { this.send('suggest', ''); }
    this.suggestions = [];
    this.getUIContext().getFocusController().clearFocus();
  }

  private action(command: string, value: string = ''): void {
    this.toolbarPopup = undefined;
    this.pendingHomeAction = undefined;
    const address = command === 'submit' || command === 'internalLink';
    const navigating = command === 'open' || address;
    if (!this.privateMode && this.awaitingRestore && this.showStartPage &&
        (navigating || command === 'new' && !!nativeTabScene(value, false))) {
      this.earlyNavigation = value; this.earlyCommand = command;
      this.stopEditing();
      return;
    }
    if (navigating && !this.navigationReady()) { return; }
    this.resetTabMotion();
    this.menuOpen = false;
    this.tabSheet = false;
    this.stopEditing();
    if (this.finding) { this.endFind(); }
    if (address && /^(chrome|chrome-native|about):/i.test(value)) {
      // Android OverrideUrlLoadingDelegateImpl handles this in the omnibox.
      if (/^chrome-native:\/\/gts\/?$/i.test(value)) {
        this.showTabs();
        return;
      }
      const native = nativeAddress(value);
      if (native) {
        command = 'open';
        value = native;
      } else if (/^chrome-native:/i.test(value)) {
        this.showNotice('手机版暂不支持此页面');
        return;
      } else if (this.privateMode) {
        this.showNotice('无法在无痕模式下打开此页面');
        return;
      }
    }
    if (this.library === '最近打开的标签页' && command !== 'open') { this.library = ''; }
    if (command === 'reload' && this.nativeScene()) {
      if (this.nativeScene() === '最近打开的标签页') { this.loadRecentTabs(); }
      else { ++this.libraryChange; }
      return;
    }
    if (command === 'open') {
      const internal = value.match(/^chrome:\/\/(history|bookmarks|downloads|recent-tabs)(?:[/?#]|$)/i);
      if (internal && !this.bookmarkToEdit) {
        const url = 'chrome://' + internal[1].toLowerCase() + '/';
        const scene = nativeTabScene(url, this.privateMode);
        if (!scene || (!this.largeScreen && scene === 'privateHistory')) {
          this.showNotice('无法在无痕模式下打开此页面');
          return;
        }
        if (this.largeScreen) {
          this.pageCommand(this.privateMode ? 'new' : 'open', url);
          return;
        }
      }
      if (/^chrome:\/\/recent-tabs\/?$/i.test(value) && !this.privateMode) { this.openExtra('最近打开的标签页'); return; }
      const route = value.match(/^chrome:\/\/(history|bookmarks|downloads|settings)(?:[/?#]|$)/i);
      if (route) {
        this.library = route[1].toLowerCase();
        if (this.library === 'settings' || this.library === 'history') { this.send('account'); }
        if (this.library === 'settings') {
          this.settingsNav.clear(false);
          this.searchingSettings = false;
          this.settingsQuery = '';
          this.send('phonePreferences'); this.send('engines'); this.send('siteSettings');
          const pane = settingsAddressPage(value);
          if (pane === '账号') {
            if (this.account.email) { this.pushSetting('账号', false); }
            else if (this.account.allowed) { this.openAccount(); }
          } else if (pane === 'unsupported') {
            this.showNotice('手机版不支持此设置，已打开设置首页');
          } else if (pane) { this.openPreference(pane); }
        }
        return;
      }
      if (/^chrome:\/\/(newtab|new-tab-page)\/?$/i.test(value)) { value = 'about:blank#newtab'; }
    }
    if (command === 'bookmark') {
      const params: PhoneBookmarkCommand = { tab: this.activeId };
      if (this.privateMode) {
        const page = this.privateTabList().find((tab: PhoneTab) => tab.id === this.activePrivate);
        if (!page) { return; }
        params.privateUrl = page.url;
        params.title = page.title;
      }
      this.send('bookmark', JSON.stringify(params));
      return;
    }
    if (command === 'translate') { this.dismissedTranslations.delete(this.activeId); }
    this.pageCommand(command, value);
    if (command === 'desktopSite' && !this.privateMode) { this.send('siteSettings'); }
  }

  private resetTabMotion(): void {
    ++this.hubRun;
    this.hubSelection = undefined;
    this.pendingHubPlay = undefined;
    this.coveredHubRun = -1;
    this.hubFlying = false;
    this.hubOpacity = 1;
    this.hubImage = undefined;
    this.hubImageTab = -1;
    this.hubImageUrl = '';
    this.flightPreview = undefined;
    this.flightTab = undefined;
  }

  // The omnibox can jump to any open tab. Slide the whole page in from the
  // side matching its relative position in the tab strip; the toolbar stays fixed.
  private openOmniboxTab(id: number): void {
    if (id === this.activeId) {
      this.action('select', String(id));
      return;
    }
    const from = this.tabs.findIndex((tab: PhoneTab) => tab.id === this.activeId);
    const to = this.tabs.findIndex((tab: PhoneTab) => tab.id === id);
    if (to < 0) {
      this.action('select', String(id));
      return;
    }
    // Invalidate an in-flight slide and wait for the selected tab state.
    ++this.tabEntryRun;
    this.pendingEntryTab = id;
    this.pendingEntryFromLeft = from > to;
    if (this.tabEntryTimer >= 0) { clearTimeout(this.tabEntryTimer); }
    this.tabEntryTimer = setTimeout(() => {
      if (this.pendingEntryTab === id) {
        this.pendingEntryTab = -1;
        this.tabEntryTimer = -1;
        this.tabEntryX = 0;
      }
    }, 800);
    this.action('select', String(id));
  }

  private startTabEntrySlide(): void {
    const fromLeft = this.pendingEntryFromLeft;
    this.pendingEntryTab = -1;
    if (this.tabEntryTimer >= 0) {
      clearTimeout(this.tabEntryTimer);
      this.tabEntryTimer = -1;
    }
    const run = ++this.tabEntryRun;
    this.tabEntryX = fromLeft ? -this.windowWidth : this.windowWidth;
    const ui = this.getUIContext();
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.tabEntryRun) { return; }
      ui.animateTo({ curve: settingsPageSpring, onFinish: () => {
        if (run === this.tabEntryRun) { this.tabEntryX = 0; }
      } }, () => { this.tabEntryX = 0; });
    }));
  }

  private pageBounds(bottom: boolean = this.toolbarAtBottom()): TabPageBounds | undefined {
    const ui = this.getUIContext();
    try {
      const nodes = ui.getComponentUtils();
      const root = nodes.getRectangleById('phoneTabScene');
      const host = nodes.getRectangleById('phoneViewportHost');
      const toolbar = nodes.getRectangleById('phoneBrowserToolbar');
      const strip = this.stripHeight() * this.visibleBar / 56;
      const group = this.groupBarHeight() * this.visibleBar / 56 +
        (this.showGroupBar() && !this.toolbarAtBottom() ? this.bottomInset : 0);
      if (this.visibleBar < 56) {
        return { x: ui.px2vp(host.windowOffset.x - root.windowOffset.x),
          y: ui.px2vp(host.windowOffset.y - root.windowOffset.y) + this.visibleTop(),
          width: ui.px2vp(host.size.width),
          height: ui.px2vp(host.size.height) - this.visibleTop() - this.visibleBottom(),
          bottomControls: this.toolbarAtBottom() ? this.visibleBottom() : 0 };
      }
      return tabPageBounds({
        x: ui.px2vp(host.windowOffset.x - root.windowOffset.x),
        y: ui.px2vp(host.windowOffset.y - root.windowOffset.y) + strip,
        width: ui.px2vp(host.size.width), height: ui.px2vp(host.size.height) - strip - group
      }, ui.px2vp(toolbar.windowOffset.y - root.windowOffset.y) - (this.toolbarAtBottom() ? group : 0),
        ui.px2vp(toolbar.size.height),
        this.bottomInset, this.toolbarAtBottom(), bottom);
    } catch (_) { return undefined; }
  }

  private thumbnailBounds(id: number, entering: boolean = false): TabBounds | undefined {
    const ui = this.getUIContext();
    try {
      const root = ui.getComponentUtils().getRectangleById('phoneTabScene');
      const tab = this.hubTabs().find((item: PhoneTab) => item.id === id);
      const tileId = tab?.group && !this.groupId && !this.tabQuery ? 'phoneGroupTile' + tab.group : 'phoneThumbnail' + id;
      const tile = ui.getComponentUtils().getRectangleById(tileId);
      const y = tile.windowOffset.y - root.windowOffset.y;
      if (tile.size.width <= 0 || tile.size.height <= 0 || y >= root.size.height || y + tile.size.height <= 0) { return undefined; }
      if (entering) {
        const grid = ui.getComponentUtils().getRectangleById('phoneTabGrid');
        if (!tabTargetVisible(tile.windowOffset.y, tile.size.height, grid.windowOffset.y, grid.size.height)) {
          return undefined;
        }
      }
      return { x: ui.px2vp(tile.windowOffset.x - root.windowOffset.x), y: ui.px2vp(y),
        width: ui.px2vp(tile.size.width), height: ui.px2vp(tile.size.height) };
    } catch (_) { return undefined; }
  }

  private animateTab(entering: boolean, page?: TabPageBounds, tile?: TabBounds): void {
    const run = ++this.hubRun;
    const enteringPaint = entering ? this.paint : undefined;
    const ui = this.getUIContext();
    const tab = this.flightTab;
    // A wide grid or an offscreen tile may have no flying image. The
    // selection still determines when the underlying page can take input.
    this.pendingHubPlay = undefined;
    this.hubSelection = !entering && !this.hubPrivate ? tab : undefined;
    const target = this.hubSelection?.id;
    const hasImage = !!this.flightPreview || (!!tab && !this.hubPrivate && !!this.hubImage &&
      this.hubImageTab === tab.id && this.hubImageUrl === (this.isStart(tab.url) ? '' : tab.url));
    const start = entering ? page : tile;
    let end = entering ? tile : page;
    this.hubFlying = true;
    this.hubOpacity = entering ? 0 : 1;
    this.hubCornerFraction = entering ? 0 : 1;
    if (page && start && end && (hasImage || !this.hubPrivate && !!tab)) {
      this.hubBounds = start;
      this.flightPage = page;
    }
    else { this.flightTab = undefined; }
    let waitingForTab = false;
    const finish = (): void => {
      if (run !== this.hubRun || waitingForTab) { return; }
      if (target !== undefined && !this.tabSheet && !this.privateMode &&
          this.hubSelection?.id === target && this.activeId !== target) {
        // Whichever finishes first must leave the grid covering the old page.
        // presentRegular releases it after the selection and a presented frame.
        waitingForTab = true;
        this.coveredHubRun = run;
        setTimeout(() => {
          if (run === this.hubRun) { this.resetTabMotion(); }
        }, 800);
        return;
      }
      this.hubFlying = false;
      // Android HubLayout hides the current tab after the entry animation.
      // Keep its visible preview for the snapshot and the entire transition.
      // An interrupted entry must never dismiss the next tab's player.
      if (enteringPaint && this.tabSheet && this.paint === enteringPaint &&
          this.activeId === enteringPaint.tab) {
        this.clearPaint();
      }
      if (!this.tabSheet) { this.resetTabMotion(); }
    };
    let retries = 0;
    const play = (): void => {
      if (run !== this.hubRun) { return; }
      // Without a flying tile a fade or slide would expose the old page.
      // Keep the mounted grid in place until the selected model is ready.
      if (!this.flightTab && target !== undefined && !this.tabSheet && !this.privateMode && this.activeId !== target) {
        this.pendingHubPlay = play;
        setTimeout(() => {
          if (run === this.hubRun && this.pendingHubPlay === play) { this.resetTabMotion(); }
        }, 800);
        return;
      }
      // The two presentation frames also let Grid finish scrolling. Only
      // shrink towards a stable target. Expansion starts at the tapped rect,
      // even when the user has scrolled part of that card out of view.
      if (entering && this.flightTab) {
        const latest = this.thumbnailBounds(this.flightTab.id, true);
        const stable = sameTabBounds(end, latest);
        end = latest;
        if (!stable && ++retries < 8) {
          ui.postFrameCallback(new PhoneMotionFrame(play));
          return;
        }
        if (!stable) { this.flightTab = undefined; }
      }
      // Match Android HubAnimationConstants for translation and expansion.
      // The spring can otherwise intercept taps long after the grid is gone.
      if (target !== undefined) { setTimeout(finish, this.largeScreen ? 300 : 325); }
      ui.animateTo({ curve: settingsPageSpring, onFinish: finish }, () => {
        this.hubOpacity = entering ? 1 : 0;
        if (start && end && this.flightTab) {
          this.hubBounds = end;
          this.hubCornerFraction = entering ? 1 : 0;
        }
      });
    };
    // onFrame precedes layout. Present the bitmap once at its starting size
    // before starting the animation clock, including when it is already cached.
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run === this.hubRun) { ui.postFrameCallback(new PhoneMotionFrame(play)); }
    }));
  }

  private async captureTab(run: number, id: number, url: string, page: TabBounds, homeOnly: boolean = false): Promise<void> {
    const ui = this.getUIContext();
    const win = this.insetWindow;
    if (!win) { return; }
    try {
      // A home snapshot belongs to the page subtree. Capturing the whole window
      // can accidentally photograph the hub that is being mounted above it.
      const home = this.showStartPage;
      const revision = this.homeRevision;
      // A tab switch can still use the live frame for its zoom animation.
      // Never keep a frozen spinner in the tab grid or on disk.
      const pendingLogo = home && this.waitingForLogo();
      if (homeOnly && pendingLogo) { return; }
      const arkSurface = home || !!nativeTabScene(url, false);
      const picture = arkSurface ? await ui.getComponentSnapshot().get('phoneTabSurface') : await win.snapshot();
      let cropped: image.PixelMap;
      try {
        if (run !== this.hubRun) { return; }
        const root = ui.getComponentUtils().getRectangleById('phoneTabScene');
        const source = ui.getComponentUtils().getRectangleById('phoneTabSurface');
        const size = picture.getImageInfoSync().size;
        const x = Math.max(0, Math.round(root.windowOffset.x + ui.vp2px(page.x) - (arkSurface ? source.windowOffset.x : 0)));
        const y = Math.max(0, Math.round(root.windowOffset.y + ui.vp2px(page.y) - (arkSurface ? source.windowOffset.y : 0)));
        const width = Math.min(size.width - x, Math.round(ui.vp2px(page.width)));
        const height = Math.min(size.height - y, Math.round(ui.vp2px(page.height)));
        if (width <= 0 || height <= 0) { return; }
        const scale = Math.min(1, 720 / width);
        cropped = await picture.createCroppedAndScaledPixelMap({x, y, size:{width, height}}, scale, scale);
      } finally { await picture.release(); }
      if (run !== this.hubRun || (home && revision !== this.homeRevision) ||
          (!homeOnly && (!this.tabSheet || this.hubPrivate)) || this.privateMode ||
          this.activeId !== id || this.currentUrl !== url || this.groupsPane) {
        await cropped.release();
        return;
      }
      const aspect = page.width / page.height;
      if (!homeOnly) {
        this.hubImage = cropped;
        this.hubImageTab = id;
        this.hubImageUrl = url;
        this.hubImageAspect = aspect;
      }
      if (home && !pendingLogo) {
        const older = this.homePreviews.filter((p: HomeTabPreview) => p.id !== id).slice(-2);
        this.homePreviews = older.concat([{ id, image: cropped, aspect }]);
        const key = this.regularTabs.find((t: PhoneTab) => t.id === id)?.previewKey;
        // A personalized feed can appear below the fold. Keep its snapshot
        // in the current session only, even if the home page was scrolled.
        if (key && !this.discoverCards.length) {
          const size = cropped.getImageInfoSync().size;
          const packer = image.createImagePacker();
          try {
            const jpeg = await packer.packToData(cropped, {format:'image/jpeg', quality:75});
            if (revision === this.homeRevision && !this.discoverCards.length) { this.previewCache?.save(key, size.width, size.height, jpeg); }
          }
          finally { await packer.release(); }
        }
      }
    } catch (_) { /* The grid uses the card fallback if capture is unavailable. */ }
  }

  private expandTab(id: number): void {
    const current = this.hubTabs().find((t: PhoneTab) => t.id === id);
    this.flightTab = current;
    if (this.largeScreen || !current) { this.animateTab(false); return; }
    const tile = this.thumbnailBounds(id);
    const home = !this.hubPrivate && this.isStart(current.url) ? this.homePreview(id) : undefined;
    if (home) {
      this.hubImage = home.image;
      this.hubImageAspect = home.aspect;
      this.hubImageTab = id;
      this.hubImageUrl = '';
    }
    if (this.hubPrivate || !this.hubImage || id !== this.hubImageTab ||
        (this.isStart(current.url) ? '' : current.url) !== this.hubImageUrl) {
      this.flightPreview = this.cardPreview(current);
    } else { this.flightPreview = undefined; }
    this.animateTab(false, this.pageBounds(!this.largeScreen && this.bottomToolbar && !this.isStart(current.url)), tile);
  }

  private showTabs(): void {
    if (this.toolbarSwipePreview) { this.resetToolbarSwipe(); }
    this.stopPrivateFill();
    if (this.privateMore) { this.clearPrivateSelection(); }
    if (this.selectionMenu) { this.dismissSiteDialogs(); }
    if (this.tabSheet) { return; }
    // Hide the IME while the web page still owns input. Keep capturing this
    // window so a cached preview cannot replace the live page mid-transition.
    this.hideVisibleKeyboard();
    const canCapture = !this.privateMode && !this.editing && !this.library &&
      !this.menuOpen && !this.finding && !!this.insetWindow;
    this.resetTabMotion();
    if (this.library === '最近打开的标签页') { this.library = ''; }
    this.stopEditing();
    this.menuOpen = false;
    this.tabQuery = '';
    this.groupId = '';
    this.choosingTabs = false;
    this.chosenTabs = [];
    this.hubPrivate = this.privateMode;
    this.groupsPane = false;
    if (!this.privateMode) { this.scanInactive(); }
    if (!this.privateMode && !this.showStartPage && !this.nativeScene()) { this.send('overview', String(this.activeId)); }
    // HubLayout uses TranslateHubLayoutAnimationFactory on tablets. Enter
    // immediately, independently of grid layout, scroll and thumbnail readback.
    if (this.largeScreen) {
      this.tabSheet = true;
      this.animateTab(true);
      if (canCapture && (this.showStartPage || this.nativeScene())) {
        const bounds = this.pageBounds();
        if (bounds) { this.captureTab(this.hubRun, this.activeId, this.currentUrl, bounds); }
      }
      return;
    }
    const id = this.hubActive();
    const tab = this.hubTabs().find((item: PhoneTab) => item.id === id);
    if (!tab) { this.tabSheet = true; return; }
    const run = this.hubRun;
    const preview = this.isStart(tab.url) ? undefined : this.cardPreview(tab);
    const page = this.pageBounds();
    this.hubOpacity = 0;
    this.flightTab = tab;
    const ui = this.getUIContext();
    let attempts = 0;
    const enter = (): void => {
      if (run !== this.hubRun || !this.tabSheet) { return; }
      if (id !== this.hubActive() || this.groupsPane) { this.animateTab(true); return; }
      const tile = this.thumbnailBounds(id, true);
      // A frame callback can precede the grid's first layout or its scroll to
      // the active tab. Keep the page visible until the thumbnail has bounds.
      if (!tile && ++attempts < 8) {
        ui.postFrameCallback(new PhoneMotionFrame(enter));
        return;
      }
      this.flightPreview = this.hubImage ? undefined : (this.cardPreview(tab) || preview);
      this.animateTab(true, page || this.pageBounds(), tile);
    };
    if (canCapture && page) {
      let scheduled = false;
      const schedule = (): void => {
        if (scheduled || run !== this.hubRun) { return; }
        scheduled = true;
        ui.postFrameCallback(new PhoneMotionFrame(enter));
      };
      const deadline = setTimeout(schedule, 100);
      this.captureTab(run, id, this.currentUrl, page).finally(() => {
        clearTimeout(deadline);
        schedule();
      });
    } else {
      ui.postFrameCallback(new PhoneMotionFrame(enter));
    }
    this.tabSheet = true;
  }

  private hideVisibleKeyboard(): boolean {
    if (this.keyboardHiding) { return true; }
    let visible = this.keyboardHeight > 0;
    try {
      visible = visible || (this.insetWindow?.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height ?? 0) > 0;
    } catch (_) {}
    if (visible) {
      // ArkUI and private Web fields use the system controller. The Chromium
      // surface attaches its own native text editor and must hide that session.
      if ((!this.privateMode || this.privateWidget) && !this.editing && !this.finding && !this.library && !this.tabSheet &&
          (!this.showStartPage || this.signinStage === 'web') && !this.sitePromptId) {
        this.pageCommand('hideKeyboard');
      }
      inputMethod.getController().hideTextInput().catch((err: BusinessError) => {
        console.debug('Phone IME hide: ' + err.code);
      });
      return true;
    }
    return false;
  }

  onBackPress(): boolean {
    if (this.openingTab) { this.openingTab = undefined; return true; }
    if (this.vaultRequest) {
      if (!this.hideVisibleKeyboard()) { this.returnFromVault(); }
      return true;
    }
    if (this.groupPrompt) { this.groupBack++; return true; }
    if (this.groupPicker) { this.groupPicker = undefined; return true; }
    if (this.tileMenu) { this.tileMenu = undefined; this.groupToolbarMenu = false; return true; }
    if (this.targetTab) { this.targetTab = undefined; return true; }
    if (this.inactiveScene && this.tabSheet && !this.library) { this.inactiveBack++; return true; }
    if (this.toolbarPopup) { this.toolbarPopup = undefined; return true; }
    if (this.stripMenuId >= 0) { this.stripMenuId = -1; return true; }
    if (this.lockCoversTabs()) { this.changeModel(false, 'tabs'); return true; }
    if (this.voiceRequest) { this.voiceRequest = undefined; return true; }
    if (this.privateMore) { this.clearPrivateSelection(); return true; }
    if (this.selectionMenu) { this.finishSiteDialog(this.selectionMenu.id, 'clearSelection'); return true; }
    if (this.editing) { this.stopEditing(); return true; }
    return this.hideVisibleKeyboard() || this.leavePageFullscreen() || this.navigateBack();
  }

  private consumeSettingsBack(): boolean {
    const page = this.currentSettingsPage();
    if (page === '隐私指南' && this.guideStep > 0) {
      this.getUIContext().animateTo({curve:settingsPageSpring}, () => { this.guideStep--; });
      return true;
    }
    if (this.isLanguagePicker(page) && this.searchingLanguage) {
      this.searchingLanguage = false; this.languageQuery = ''; return true;
    }
    if (page === '删除浏览数据' && this.deleting) { return true; }
    if (page === '首页' && this.useCustomHome && !this.commitHomepage()) { this.useCustomHome = !!this.customHome; }
    if (page === '加密') { this.clearPhrase(); }
    return false;
  }

  private backgroundPhoneWindow(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    context.moveAbilityToBackground().catch((err: BusinessError) => console.warn('Background failed: ' + err.code));
  }

  private navigateBack(): boolean {
    if (this.signinSheet) {
      if (this.choosingAccount && this.signinOrigin !== 'welcome') { this.choosingAccount = false; }
      else { this.signinSheet = false; }
      return true;
    }
    if (this.signinStage === 'welcome') {
      this.backgroundPhoneWindow();
      return true;
    }
    if (this.signinStage === 'history' || this.signinStage === 'finishing') { this.endSignin(); return true; }
    if (this.signinStage === 'web' || this.signinStage === 'terms') { this.cancelSignin(); return true; }
    if (this.signinStage === 'starting') { return true; }
    if (this.quickDelete || this.library === 'clearData') { if (!this.deleting) { this.exitDeletion(); } return true; }
    if (this.menuOpen) { this.menuOpen = false; return true; }
    if (this.bookmarkSheet) { this.bookmarkSheet = false; return true; }
    if (this.customizingHome) { this.backInCustomization(); return true; }
    if (this.addingShortcut) { this.addingShortcut = false; return true; }
    if (this.extraPage()) { this.exitSecondary(); return true; }
    if (this.library === 'settings') {
      if (this.consumeSettingsBack()) { return true; }
      if (this.settingsNav.size() > 0) { this.settingsNav.pop(); }
      else if (this.searchingSettings) { this.closeSettingsSearch(); }
      else { this.exitSecondary(); }
    } else if (this.library) {
      this.libraryBack++;
    } else if (this.tabSheet && this.selectingMembers) {
      this.finishMemberSelection();
    } else if (this.tabSheet && this.groupId) {
      this.groupId = '';
    } else if (this.tabSheet && this.choosingTabs) {
      this.choosingTabs = false;
      this.chosenTabs = [];
    } else if (this.tabSheet && this.hubSearchOpen) {
      this.setHubSearch(false);
    } else if (this.tabSheet) {
      if (!this.privateMode && this.emptyRegularHub) {
        this.clearSnackbars('tabs');
        this.send('systemBack');
        return true;
      }
      if (this.largeScreen || this.hubPrivate === this.privateMode) { this.expandTab(this.hubActive()); }
      else { this.resetTabMotion(); }
      this.tabSheet = false;
    } else if (this.editing) {
      this.stopEditing();
    } else if (this.finding) {
      this.endFind();
    } else if (['history', 'bookmarks', 'downloads'].includes(this.nativeScene())) {
      ++this.libraryBack;
    } else if (this.showStartPage) {
      this.backgroundPhoneWindow();
    } else if (this.activeId >= 0) {
      this.clearSnackbars('tabs');
      // ChromeTabbedActivity returns to the caller on Back from an
      // externally opened tab. The native command handles the last tab.
      if (!this.privateMode && this.activeId === this.externalFileTab && !this.back &&
          this.currentUrl.startsWith('file:///') && this.tabs.length > 1) {
        this.backgroundPhoneWindow();
      }
      this.pageCommand('systemBack');
    } else {
      return false;
    }
    return true;
  }

  @Builder
  icon(source: () => Resource, size: number = 24, onToolbar: boolean = false) {
    Image(source()).width(size).height(size).objectFit(ImageFit.Contain)
      .fillColor(onToolbar ? this.toolbarInk() : this.colors.ink).focusable(false)
  }


  private adjacentTab(dx: number): PhoneTab | undefined {
    const i = this.tabs.findIndex((tab: PhoneTab) => tab.id === this.activeId);
    return i < 0 || !dx ? undefined : this.tabs[i + (dx < 0 ? 1 : -1)];
  }

  private startToolbarDrag(): void {
    if (this.toolbarSwipeSettling) { return; }
    this.toolbarAxis = '';
    this.toolbarStartTab = this.activeId;
    this.toolbarStartPrivate = this.privateMode;
    ++this.toolbarSwipeRun;
    this.toolbarOutgoingCapture = -1;
    this.dropToolbarSwipePreview();
  }

  private captureToolbarOutgoingPreview(): void {
    if (this.privateMode || this.toolbarStartPrivate || this.showStartPage) { return; }
    const tab = this.tabs.find((item: PhoneTab): boolean => item.id === this.activeId);
    if (!tab?.previewKey || this.isStart(tab.url) || this.toolbarOutgoingCapture === tab.id) { return; }
    this.toolbarOutgoingCapture = tab.id;
    // Native overview only captures the active tab. Refresh the page being
    // left now, before select moves it to the background.
    this.send('overview', String(tab.id));
  }

  private toolbarDragAllowed(): boolean {
    return this.pageVisible && this.toolbarStartTab >= 0 && !this.editing && !this.menuOpen &&
      !this.library && !this.finding && !this.tabSheet && !this.toolbarSwipeSettling && this.activeId === this.toolbarStartTab &&
      this.privateMode === this.toolbarStartPrivate;
  }

  private toolbarSwipeTabPreview(tab: PhoneTab): TabPreview | undefined {
    if (this.privateMode || this.toolbarStartPrivate) { return undefined; }
    const preview = this.previews.get(tab.id);
    if (preview && preview.url === tab.url && preview.key === tab.previewKey) { return preview; }
    const saved = tab.previewKey ? this.savedPreviews.get(tab.previewKey) : undefined;
    return saved ? { key: tab.previewKey, url: tab.url, source: saved.source, aspect: saved.aspect } : undefined;
  }

  private dropToolbarSwipePreview(): void {
    this.toolbarSwipePreview = undefined;
    this.toolbarSwipeTarget = -1;
    this.toolbarSwipeX = 0;
  }

  private updateToolbarSwipePreview(dx: number): void {
    if (this.toolbarSwipeSettling) { return; }
    const tab = this.adjacentTab(dx);
    if (!dx || !tab) {
      this.dropToolbarSwipePreview();
      return;
    }
    const side = dx < 0 ? 1 : -1;
    if (!this.toolbarSwipePreview || this.toolbarSwipeTarget !== tab.id || this.toolbarSwipeSide !== side) {
      const preview = this.toolbarSwipeTabPreview(tab);
      const bounds = preview ? this.pageBounds() : undefined;
      if (!preview || !bounds) {
        this.dropToolbarSwipePreview();
        return;
      }
      this.toolbarSwipeTarget = tab.id;
      this.toolbarSwipeSide = side;
      this.toolbarSwipeFrame = { x: bounds.x, y: bounds.y, width: bounds.width, height: bounds.height };
      this.toolbarSwipePreview = preview;
    }
    // As in ToolbarSwipeLayout.swipeUpdated, move the two pages together
    // with the finger. Keep resistance only at an edge without a preview.
    this.toolbarDragX = Math.max(-this.windowWidth, Math.min(this.windowWidth, dx));
    this.toolbarSwipeX = side * this.windowWidth + this.toolbarDragX;
  }

  private moveToolbarDrag(e: GestureEvent): void {
    if (!this.toolbarDragAllowed()) { return; }
    if (!this.toolbarAxis) {
      if (Math.abs(e.offsetX) > Math.abs(e.offsetY) * 1.25) { this.toolbarAxis = 'x'; }
      else if (Math.abs(e.offsetY) > Math.abs(e.offsetX) * 1.25) { this.toolbarAxis = 'y'; }
    }
    if (this.toolbarAxis === 'x') {
      const limit: number = this.adjacentTab(e.offsetX) ? 92 : 18;
      this.toolbarDragX = resistedDrag(e.offsetX, limit) * 0.72;
      this.updateToolbarSwipePreview(e.offsetX);
      if (this.adjacentTab(e.offsetX)) { this.captureToolbarOutgoingPreview(); }
    } else if (this.toolbarAxis === 'y') {
      this.toolbarDragY = resistedDrag(Math.max(0, this.toolbarAtBottom() ? -e.offsetY : e.offsetY), 112);
    }
  }

  private returnToolbarDrag(): void {
    const run = this.toolbarSwipeRun;
    const exitX = this.toolbarSwipeSide > 0 ? this.windowWidth : -this.windowWidth;
    this.getUIContext().animateTo({ curve: settingsPageSpring, onFinish: () => {
      if (run === this.toolbarSwipeRun && !this.toolbarSwipeSettling) { this.dropToolbarSwipePreview(); }
    } }, () => {
      this.toolbarDragX = 0;
      this.toolbarDragY = 0;
      if (this.toolbarSwipePreview) { this.toolbarSwipeX = exitX; }
    });
  }

  private commitToolbarSwipe(targetId: number, dx: number, velocityX: number): void {
    const run = this.toolbarSwipeRun;
    this.toolbarSwipeSettling = true;
    this.toolbarSwipeRevealStarted = false;
    const direction = this.toolbarSwipeSide > 0 ? -1 : 1;
    const width = Math.max(1, this.windowWidth);
    const offset = direction * width;
    // Android ToolbarSwipeLayout projects a fling by 1/30 s (up to half a
    // screen) and budgets 500 ms per remaining screen. Our spring starts
    // at the actual drag position, so even a fling projecting past the edge
    // needs the corresponding fraction of the 300 ms slide to cover the page.
    const kick = Math.max(-width / 2, Math.min(width / 2, velocityX / 30));
    const moved = Math.max(0, Math.min(width, direction * (dx + kick)));
    const remaining = Math.min(width, Math.abs(this.toolbarSwipeX));
    const handoff = Math.min(300, Math.floor(Math.max(500 * (width - moved), 300 * remaining) / width));
    let committed = false;
    const select = (): void => {
      if (run !== this.toolbarSwipeRun || committed) { return; }
      committed = true;
      // A close, tab switch or navigation can finish during the spring.
      const next = this.tabs.find((tab: PhoneTab) => tab.id === targetId);
      if (this.privateMode || this.tabSheet || this.library || !next ||
          this.activeId !== this.toolbarStartTab || this.toolbarSwipePreview?.url !== next.url ||
          this.toolbarSwipePreview?.key !== next.previewKey) {
        this.resetToolbarSwipe();
        return;
      }
      // Remain bounded if the reply or either presentation frame is lost.
      this.toolbarSwipeRevealTimer = setTimeout(() => {
        if (run === this.toolbarSwipeRun) { this.resetToolbarSwipe(); }
      }, 800);
      this.action('select', String(targetId));
    };
    // As in PhoneForegroundTab, do not wait for the spring's long tail.
    setTimeout(select, handoff);
    this.getUIContext().animateTo({ curve: settingsPageSpring, onFinish: select }, () => {
      this.toolbarDragX = offset;
      this.toolbarSwipeX = 0;
    });
  }

  private revealToolbarSwipe(): void {
    if (!this.toolbarSwipeSettling || this.toolbarSwipeRevealStarted) { return; }
    this.toolbarSwipeRevealStarted = true;
    // Only recenter the live surface once it belongs to the selected tab.
    this.toolbarDragX = 0;
    this.toolbarDragY = 0;
    const run = this.toolbarSwipeRun;
    const ui = this.getUIContext();
    // onFrame runs before layout. Let the selected viewport (or its keyed
    // restore image) be presented once before removing the gesture image.
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.toolbarSwipeRun) { return; }
      ui.postFrameCallback(new PhoneMotionFrame(() => {
        if (run === this.toolbarSwipeRun) { this.resetToolbarSwipe(); }
      }));
    }));
  }

  private resetToolbarSwipe(): void {
    ++this.toolbarSwipeRun;
    // Invalidate any late PanGesture updates/end after a display or lifecycle change.
    this.toolbarStartTab = -1;
    this.toolbarAxis = '';
    if (this.toolbarSwipeRevealTimer >= 0) {
      clearTimeout(this.toolbarSwipeRevealTimer);
      this.toolbarSwipeRevealTimer = -1;
    }
    this.toolbarDragX = 0;
    this.toolbarDragY = 0;
    this.toolbarSwipeSettling = false;
    this.toolbarSwipeRevealStarted = false;
    this.dropToolbarSwipePreview();
  }

  private endToolbarDrag(e?: GestureEvent): void {
    if (this.toolbarSwipeSettling) { return; }
    const allowed = this.toolbarDragAllowed();
    const axis = this.toolbarAxis;
    this.toolbarAxis = '';
    const inward = e ? (this.toolbarAtBottom() ? -e.offsetY : e.offsetY) : 0;
    if (!e || !allowed) {
      this.returnToolbarDrag();
      return;
    }
    const next = axis === 'x' ? this.adjacentTab(e.offsetX) : undefined;
    const commit = !!next && (Math.abs(e.offsetX) >= 56 ||
      (Math.abs(e.offsetX) >= 24 && e.offsetX * e.velocityX > 0 && Math.abs(e.velocityX) >= 700));
    if (commit && next) {
      this.captureToolbarOutgoingPreview();
      const side = e.offsetX < 0 ? 1 : -1;
      if (this.toolbarSwipePreview && this.toolbarSwipeTarget === next.id && this.toolbarSwipeSide === side) {
        this.commitToolbarSwipe(next.id, e.offsetX, e.velocityX);
      } else {
        this.returnToolbarDrag();
        this.action('select', String(next.id));
      }
      return;
    }
    this.returnToolbarDrag();
    if (axis === 'y' && inward >= 48) { this.showTabs(); }
  }

  @Builder
  toolbarSwipePlaceholder() {
    if (this.toolbarSwipePreview) {
      Stack({ alignContent: Alignment.TopStart }) {
        Stack({ alignContent: Alignment.TopStart }) {
          Image(this.toolbarSwipePreview.source)
            .width('100%').aspectRatio(this.toolbarSwipePreview.aspect)
            .constraintSize({ maxHeight: 10000 }).position({ x: 0, y: 0 })
            .objectFit(ImageFit.Contain).syncLoad(true)
            .onError(() => { if (!this.toolbarSwipeSettling) { this.dropToolbarSwipePreview(); } })
        }.width(this.toolbarSwipeFrame.width).height(this.toolbarSwipeFrame.height)
          .position({ x: this.toolbarSwipeFrame.x, y: this.toolbarSwipeFrame.y }).clip(true)
      }.width('100%').height('100%').backgroundColor(this.browserSurface())
        .translate({ x: this.toolbarSwipeX })
        .hitTestBehavior(HitTestMode.Block).accessibilityLevel('no')
    }
  }

  @Builder
  toolbarDragHint() {
    if (this.toolbarDragY > 0) {
      Row() { this.icon(() => $r('app.media.phone_tabs'), 22) }.width(44).height(44).justifyContent(FlexAlign.Center)
        .backgroundColor(this.colors.module).borderRadius(22).shadow(ShadowStyle.OUTER_DEFAULT_XS)
        .translate({y:(this.toolbarAtBottom() ? -1 : 1) * this.toolbarDragY * 0.35})
    }
  }

  @Builder
  tabletStatusIcon() {
    if (this.showStartPage || !this.currentUrl) {
      if (this.homeProvider.google) {
        Image($r('app.media.phone_google_g')).width(24).height(24)
      } else if (!this.privateMode && this.homeProvider.site) {
        PhoneSiteIcon({url:this.homeProvider.site, searchEngine:true, diameter:24,
          icons:this.icons, fetch:(url: string) => this.send('favicon', url)})
      } else {
        this.icon(() => $r('app.media.phone_search'))
      }
    } else if (/^http:/i.test(this.currentUrl)) {
      this.icon(() => $r('app.media.phone_omnibox_http_warning'), 32)
    } else if (this.privateMode) {
      this.icon(() => $r('app.media.phone_menu_incognito'))
    } else if (/^https:/i.test(this.currentUrl)) {
      this.icon(() => $r('app.media.phone_omnibox_page_info'))
    } else {
      Image($r('app.media.phone_chromium')).width(24).height(24)
    }
  }

  private hasSiteControls(): boolean {
    return !this.privateMode && !this.showStartPage && /^https?:/i.test(this.currentUrl);
  }

  @Builder
  addressStatus() {
    Button({ type: ButtonType.Circle }) {
      if (this.largeScreen) {
        this.tabletStatusIcon()
      } else if (this.hasSiteControls()) {
        this.icon(() => $r('app.media.phone_tune'), 18)
      } else {
        this.icon(() => this.privateMode ? $r('app.media.phone_menu_incognito') : $r('app.media.phone_search'), 18)
      }
    }.id('phoneAddressStatus').width(this.largeScreen ? 48 : 40).height(this.largeScreen ? 48 : 40)
      .padding({ left: this.largeScreen ? 0 : 4 }).backgroundColor(Color.Transparent)
      .accessibilityText(this.hasSiteControls() ? '网站控件' : '编辑网址')
      .onClick(() => {
        if (this.hasSiteControls()) { this.openSiteControls(); }
        else { this.editAddress(); }
      })
  }

  @Builder
  addressText() {
    // Keep URL entry and toolbar buttons independent; long press uses the same
    // pure-text MD3 menu as the shortcut button.
    Button({ type: ButtonType.Normal, stateEffect: false }) {
      Text() {
        if (!this.largeScreen) {
          Span(this.currentUrl ? this.host(this.currentUrl) : '搜索或输入网址').fontColor(this.colors.ink)
        } else if (this.showStartPage || !this.currentUrl) {
          Span(this.searchHint()).fontColor(this.colors.subtle)
        } else {
          Span(tabletLocation(this.currentUrl).origin).fontColor(this.colors.ink)
          Span(tabletLocation(this.currentUrl).rest).fontColor(this.colors.subtle)
        }
      }.width('100%').fontSize(16).maxLines(1).textAlign(TextAlign.Start)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }.id('phoneAddressText').height(this.largeScreen ? 48 : 40).layoutWeight(1)
      .padding({ left: 0, right: this.largeScreen ? (this.tabletButtons().bookmark ? 0 : 16) : 12 })
      .backgroundColor(Color.Transparent).hoverEffect(HoverEffect.None).draggable(false)
      .accessibilityText('地址栏').onClick(() => this.editAddress())
      .priorityGesture(LongPressGesture({ duration: 500 }).onAction(() => {
        if (!this.editing && (!this.largeScreen || (!this.showStartPage && !!this.currentUrl))) {
          this.openToolbarMenu('address', 'phoneAddressText');
        }
      }))
  }

  @Builder
  tabletAddress() {
    // Android's modern_toolbar_tablet_text_box_background has 4 dp insets.
    // Anchor the focused popover to the full hit area, not the inset fill.
    Stack() {
      Row().width('100%').height(40).borderRadius(24).backgroundColor(this.colors.field)
        .hitTestBehavior(HitTestMode.None)
      Row() {
        this.addressStatus()
        this.addressText()
        if (this.tabletButtons().bookmark) {
          Button({type:ButtonType.Circle}) {
            Image(this.canSharePage() ? this.bookmarkIcon() : $r('app.media.phone_menu_star')).width(24).height(24)
              .fillColor(this.canSharePage() && this.pageBookmarkId ? this.colors.accent : this.colors.ink)
          }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
            .enabled(this.canSharePage()).opacity(this.canSharePage() ? 1 : 0.4)
            .accessibilityText(this.canSharePage() && this.pageBookmarkId ? '编辑书签' : '添加书签')
            .onClick(() => this.action('bookmark'))
        }
      }.width('100%').height(48)
    }.layoutWeight(1).height(48).borderRadius(24).clip(true)
      .opacity(this.editing ? 0 : 1).geometryTransition(this.addressHeroId())
      .onAreaChange((_old: Area, area: Area) => {
        this.addressLeft = Number(area.position.x);
        this.addressWidth = Number(area.width);
      })
  }

  @Builder
  browserToolbar() {
    Row() {
      if (this.largeScreen ? this.tabletButtons().home : this.showHome) {
        Stack() {
          PhoneActionButton({ source: $r('app.media.phone_home'), label: '主页', activate: () => this.action('open',
            this.useCustomHome && this.customHome ? this.customHome : (this.privateMode ? PRIVATE_START : 'about:blank#newtab')), available: true, tint: this.toolbarInk() })
        }.id('phoneToolbarHome').width(48).height(48)
          .priorityGesture(LongPressGesture({ duration: 500 }).onAction(() => this.openToolbarMenu('home', 'phoneToolbarHome')))
      }
      if (this.largeScreen && this.tabletButtons().back) {
        PhoneActionButton({ source: $r('app.media.phone_back'), label: '后退', tint: this.toolbarInk(),
          activate: () => this.action('back'), available: this.back })
      }
      if (this.largeScreen && this.tabletButtons().forward) {
        PhoneActionButton({ source: $r('app.media.phone_forward'), label: '前进', tint: this.toolbarInk(),
          activate: () => this.action('forward'), available: this.forward })
      }
      if (this.largeScreen && this.tabletButtons().reload) {
        PhoneActionButton({ source: this.loading ? $r('app.media.phone_close') : $r('app.media.phone_refresh'),
          label: this.loading ? '停止加载' : '刷新', tint: this.toolbarInk(), available: !this.showStartPage,
          activate: () => this.action(this.loading ? 'stop' : 'reload') })
      }
      if (this.largeScreen) {
        this.tabletAddress()
      } else if (!this.showStartPage || this.privateMode) {
        Row() {
          this.addressStatus()
          this.addressText()
        }.height(40).layoutWeight(1).borderRadius(20).clip(true)
          .backgroundColor(this.colors.field).geometryTransition(this.addressHeroId())
      } else {
        Blank().layoutWeight(1)
        Button({ type: ButtonType.Circle }) { this.accountAvatar(28, true) }
          .width(48).height(48).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('Google 账号').onClick(() => this.openAccount())
      }
      if (this.largeScreen ? this.tabletButtons().shortcut : this.shouldShowToolbarShortcut()) {
        Stack() {
          PhoneActionButton({ source: this.shortcutIcon(), tint: this.toolbarInk(),
            label: this.shortcutAction === '添加到书签' && this.pageBookmarkId ? '编辑书签' : this.shortcutAction,
            activate: () => this.runShortcut() })
        }.id('phoneToolbarShortcut').width(48).height(48)
          .priorityGesture(LongPressGesture({ duration: 500 }).onAction(() => this.openToolbarMenu('shortcut', 'phoneToolbarShortcut')))
      }
      if (this.largeScreen && this.tabletButtons().account) {
        Button({ type: ButtonType.Circle }) { this.accountAvatar(24, true) }
          .width(48).height(48).padding(0).backgroundColor(Color.Transparent)
          .id('phoneTabletAccount').accessibilityText('Google 账号').onClick(() => this.openAccount())
      }
      Stack() {
        Button({ type: ButtonType.Circle }) {
          Text(this.tabs.length > 99 ? ':D' : this.tabs.length.toString()).fontSize(12)
            .fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).fontColor(this.toolbarInk())
            .border({ width: 2, radius: 5, color: this.toolbarInk() }).width(22).height(22)
        }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('切换标签页').onClick(() => this.showTabs())
      }.id('phoneToolbarTabs').width(48).height(48)
        .priorityGesture(LongPressGesture({ duration: 500 }).onAction(() => this.openToolbarMenu('tabs', 'phoneToolbarTabs')))
      PhoneActionButton({ source: $r('app.media.phone_more'), label: '浏览器菜单', activate: () => this.openMenu(), available: true, tint: this.toolbarInk() })
        .bindPopup(!!this.pdfHintDocument && !this.privateMode && this.tabCanReturnToTop(), {
          message: '您可以在此处下载 PDF 文件', placement: this.toolbarAtBottom() ? Placement.Top : Placement.Bottom,
          popupColor: this.colors.menu, backgroundBlurStyle: BlurStyle.NONE,
          messageOptions: { textColor: this.colors.ink, font: { size: 14 } },
          mask: false, autoCancel: true, targetSpace: 4,
          onStateChange: (event: PopupStateChangeParam) => this.pdfHintVisibility(event.isVisible)
        })
    }.id('phoneBrowserToolbar').width('100%').height(56).padding({ left: this.largeScreen ? 4 : 2, right: 4 })
      .priorityGesture(PanGesture({ fingers: 1, distance: 8 })
        .onActionStart(() => this.startToolbarDrag())
        .onActionUpdate((e: GestureEvent) => this.moveToolbarDrag(e))
        .onActionEnd((e: GestureEvent) => this.endToolbarDrag(e))
        .onActionCancel(() => this.endToolbarDrag()))
  }

  private bookmarkIcon(): Resource {
    return this.pageBookmarkId ? $r('app.media.phone_menu_star_filled') : $r('app.media.phone_menu_star');
  }

  private shouldShowToolbarShortcut(): boolean {
    if (!this.shortcutEnabled || this.showStartPage) { return false; }
    if (this.largeScreen && (this.shortcutAction === '添加到书签' ||
        (this.shortcutAction === '打开新的标签页' && this.stripHeight() > 0))) { return false; }
    if (this.shortcutAction === '打开新的标签页') { return true; }
    return this.canSharePage() && (!this.privateMode || this.shortcutAction !== '翻译');
  }

  private shortcutIcon(): Resource {
    if (this.shortcutAction === '打开新的标签页') { return $r('app.media.phone_add'); }
    if (this.shortcutAction === '添加到书签') { return this.bookmarkIcon(); }
    if (this.shortcutAction === '翻译') { return $r('app.media.phone_menu_translate'); }
    return $r('app.media.phone_share');
  }

  private selectNewTab(): void {
    if (!this.openingTab || this.openingSource !== this.activeId || this.tabSheet || this.library) { return; }
    this.openingSource = -1;
    this.switchMode(this.privateMode);
  }

  private runShortcut(): void {
    if (this.shortcutAction === '打开新的标签页') {
      if (this.openingTab) { return; }
      const page = this.largeScreen ? undefined : this.pageBounds();
      if (!page) { this.switchMode(this.privateMode); return; }
      this.openingSource = this.activeId;
      this.openingTab = page;
    }
    else if (this.shortcutAction === '添加到书签') { this.action('bookmark'); }
    else if (this.shortcutAction === '翻译') { this.action('translate'); }
    else { this.sharePage(); }
  }

  private async copyAddressLink(address: string = this.currentUrl): Promise<void> {
    try {
      await pasteboard.getSystemPasteboard().setData(
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, address));
      this.showNotice('已复制网址');
    } catch (_) { this.showNotice('无法复制网址'); }
  }

  private canFillPrivate(tab: number): boolean {
    return this.privateMode && this.pageVisible && !this.privateLocked && this.activePrivate === tab &&
      this.activeId === tab && !!this.privatePages.get(tab)?.attached && !this.showStartPage &&
      !this.library && !this.tabSheet && !this.editing && !this.finding && !this.signinStage &&
      !this.signinSheet && !this.menuOpen && !this.siteSheet && !this.pageFullscreen &&
      !this.sitePromptId && !this.nativeScene();
  }

  private stopPrivateFill(): void {
    clearTimeout(this.privateProbe);
    clearTimeout(this.privateResume);
    const channel = this.privateChannel;
    this.privateChannel = undefined;
    this.privateForm = undefined;
    this.privateBar = undefined;
    this.privateStage = '';
    this.privateStep = 0;
    const dialog = this.privateSheet;
    this.privateSheet = undefined;
    dialog?.close();
    if (channel) {
      channel.close();
      const request: PrivatePasswordRequest = {action: 'cancel', session: channel.session};
      this.send('privatePasswords', JSON.stringify(request));
    }
  }

  // ArkWeb can change the focused field without closing the IME. Rebind the
  // offer on a new tap, but never while our sheet owns the keyboard.
  private schedulePrivateFill(tab: number): void {
    if (!this.canFillPrivate(tab) || this.keyboardHeight <= 0 || this.keyboardHiding ||
        (this.privateStage && this.privateStage !== 'bar' && this.privateStage !== 'probe')) { return; }
    this.stopPrivateFill();
    this.privateProbe = setTimeout(() => {
      const page = this.privatePages.get(tab);
      if (!page || !this.canFillPrivate(tab) || this.keyboardHeight <= 0 || this.keyboardHiding ||
          !page.url.startsWith('https://')) { return; }
      let channel: PrivateFillChannel;
      try {
        channel = new PrivateFillChannel(page.controller, page.url, tab, ++privateFillSerial,
          () => this.canFillPrivate(tab) && this.privatePages.get(tab) === page);
      } catch (_) { return; }
      this.privateChannel = channel;
      this.privateStage = 'probe';
      channel.open((form: PrivateForm) => {
        if (channel !== this.privateChannel || !channel.valid()) { return; }
        this.privateForm = form;
        const request: PrivatePasswordRequest = {action: 'start', session: channel.session, origin: channel.origin};
        this.send('privatePasswords', JSON.stringify(request));
      }, () => {
        if (channel !== this.privateChannel) { return; }
        const interrupted = this.privateStage === 'filling';
        this.stopPrivateFill();
        if (interrupted) { this.showNotice('请重新点按登录框后填充'); }
      });
    }, 60);
  }

  private receivePrivatePasswords(reply: PrivatePasswordReply): void {
    const channel = this.privateChannel;
    const form = this.privateForm;
    if (!channel || !form || reply.session !== channel.session || reply.step <= this.privateStep ||
        this.privateStage === 'filling' || this.privateStage === 'vault') { return; }
    if (!channel.valid() || reply.kind === 'closed' || reply.kind === 'failed') {
      if (reply.kind === 'failed' && reply.body && channel.valid()) { this.showNotice(reply.body); }
      this.stopPrivateFill();
      return;
    }
    this.privateStep = reply.step;
    if (reply.kind === 'picked' && this.privateStage === 'waiting') {
      // The one selected login must never enter a reactive model or the
      // cached regular browser state. The store closes immediately after it.
      this.commitPrivateFill(channel, reply.username || '', reply.password || '', 40);
      return;
    }
    const model: SiteDialogModel = {id: -channel.session, tab: channel.tab, kind: reply.kind,
      privateLogin: true, origin: channel.origin, hasLoginForm: true, accounts: reply.accounts,
      title: reply.title || '', body: reply.body, positive: reply.positive || '', negative: reply.negative,
      denyPrimary: reply.denyPrimary, rows: reply.rows, hasUsername: !!form.usernameBounds,
      usernameBounds: form.usernameBounds, passwordBounds: form.passwordBounds, passwordFocused: form.passwordFocused};
    if (reply.kind === 'passwordBar' && this.privateStage === 'probe' && this.keyboardHeight > 0 && !this.keyboardHiding) {
      this.privateStage = 'bar';
      this.privateBar = model;
    } else if (this.privateStage === 'waiting' &&
        (reply.kind === 'allPasswords' || reply.kind === 'confirmation')) {
      this.openPrivateSheet(channel, model);
    } else { this.stopPrivateFill(); }
  }

  private openPrivateSheet(channel: PrivateFillChannel, model: SiteDialogModel): void {
    this.privateStage = model.kind;
    const step = this.privateStep;
    const answer = (choice: string): void => {
      if (this.privateChannel !== channel || this.privateStage !== model.kind || this.privateStep !== step) { return; }
      this.choosePrivatePassword(channel, model, choice);
    };
    this.privateSheet = new CustomDialogController({
      builder: PhoneSiteDialog({colors: this.colors, model, mode: this.themeMode(), answer,
        observeViewport: (resize: SheetViewport) => this.observeSheetViewport(resize)}),
      autoCancel: true, customStyle: true,
      alignment: model.kind === 'confirmation' ? DialogAlignment.Center : DialogAlignment.Bottom,
      keyboardAvoidMode: model.kind === 'allPasswords' ? KeyboardAvoidMode.NONE : KeyboardAvoidMode.DEFAULT,
      cancel: () => answer('dismiss')
    });
    this.privateSheet.open();
  }

  private choosePrivatePassword(channel: PrivateFillChannel, model: SiteDialogModel, choice: string): void {
    if (channel !== this.privateChannel || model.id !== -channel.session) { return; }
    if (!channel.valid() || choice === 'dismiss' || choice === 'deny') { this.stopPrivateFill(); return; }
    this.privateStage = 'waiting';
    this.privateBar = undefined;
    const dialog = this.privateSheet;
    this.privateSheet = undefined;
    dialog?.close();
    this.hideVisibleKeyboard();
    if (choice === 'choose') {
      model.kind = 'passwordSources';
      model.title = '选择密码';
      this.openPrivateSheet(channel, model);
    } else if (choice === 'vault') {
      this.privateStage = 'vault';
      this.requestSystemFill(model, (result: string) => {
        if (channel !== this.privateChannel || this.privateStage !== 'vault') { return; }
        if (!result) { this.stopPrivateFill(); return; }
        const values = JSON.parse(result) as SystemFillValues;
        this.commitPrivateFill(channel, values.username, values.password, 40);
      });
    } else {
      const request: PrivatePasswordRequest = {action: 'choose', session: channel.session, step: this.privateStep, choice};
      this.send('privatePasswords', JSON.stringify(request));
    }
  }

  private commitPrivateFill(channel: PrivateFillChannel, username: string, password: string, attempts: number): void {
    if (channel !== this.privateChannel) { return; }
    this.privateStage = 'filling';
    let ready = this.pageVisible;
    try { if (ready && this.insetWindow) { ready = this.insetWindow.isFocused(); } } catch (_) { ready = false; }
    if (!ready && attempts > 0 && !this.privateLocked) {
      this.privateResume = setTimeout(() => this.commitPrivateFill(channel, username, password, attempts - 1), 50);
      return;
    }
    if (!ready || !channel.valid() || !password) {
      this.stopPrivateFill();
      if (ready) { this.showNotice(password ? '请重新点按登录框后填充' : '密码保险箱未返回可填充的密码'); }
      return;
    }
    channel.fill(username, password, (ok: boolean) => {
      if (channel !== this.privateChannel) { return; }
      this.stopPrivateFill();
      if (!ok) { this.showNotice('请重新点按登录框后填充'); }
    });
  }

  private canOfferAccessory(tab: number): boolean {
    return tab === this.activeId && this.pageVisible && (!this.privateMode || (!!this.privateWidget && !this.privateLocked)) && !this.showStartPage &&
      !this.library && !this.tabSheet && !this.editing && !this.signinStage && !this.signinSheet &&
      !this.menuOpen && !this.siteSheet && !this.pageFullscreen && !this.selectionMenu;
  }

  private offerAccessory(model: SiteDialogModel): void {
    // A keyboard accessory isn't a modal site prompt. Don't block permissions,
    // text selection or a save prompt when the login is submitted.
    const available = model.kind === 'generatePassword' ? !!model.title :
      model.kind === 'autofillBar' ? !!model.rows?.length :
      !!model.accounts?.length || !!model.passkeys?.length || !!model.hasLoginForm;
    if (!available || !this.canOfferAccessory(model.tab) || this.sitePromptId) {
      // A late notification from an inactive tab must not evict the live offer.
      const reply: SiteDialogAnswer = { id: model.id, decision: 'dismiss' };
      if (model?.privateWidget) {
        if (model.privateWidget === this.privateWidget) { this.sendPrivate('siteDialogReply', JSON.stringify(reply)); }
      } else { this.send('siteDialogReply', JSON.stringify(reply)); }
      return;
    }
    if (this.fillingBar && this.fillingBar.id !== model.id) {
      this.finishSiteDialog(this.fillingBar.id, 'dismiss');
    }
    this.fillingBar = model;
  }

  private acceptAccessory(model: SiteDialogModel, choice: string): void {
    if (model.privateLogin) {
      if (this.privateChannel && this.privateBar?.id === model.id && this.privateStage === 'bar' &&
          this.keyboardHeight > 0 && !this.keyboardHiding) {
        this.choosePrivatePassword(this.privateChannel, model, choice);
      }
      return;
    }
    if (this.fillingBar?.id === model.id && this.canOfferAccessory(model.tab) &&
        !this.sitePromptId && this.keyboardHeight > 0 && !this.keyboardHiding) {
      this.finishSiteDialog(model.id, choice);
    }
  }

  private autofillEvent(model: SiteDialogModel, decision: string): void {
    // A delayed tap from an old set of rows must not select a newer offer.
    if (model.kind !== 'autofillBar' || this.fillingBar?.id !== model.id ||
        !this.canOfferAccessory(model.tab) || this.sitePromptId || this.keyboardHeight <= 0 || this.keyboardHiding) { return; }
    const reply: SiteDialogAnswer = { id: model.id, decision };
    this.send('autofillEvent', JSON.stringify(reply));
  }

  // ViewData is reconstructed by the provider. Only use the two node roles
  // submitted by this request. The requesting tab owns the destination.
  private systemFillResult(model: SiteDialogModel, bundle: string, filled: autoFillManager.ViewData): string {
    if (!filled?.pageNodeInfos || !model.origin || filled.bundleName !== bundle || !filled.pageUrl) { return ''; }
    if (filled.pageUrl !== model.origin) {
      try {
        const page = new url.URL(filled.pageUrl);
        if ((page.protocol !== 'https:' && page.protocol !== 'http:') || page.origin !== model.origin) { return ''; }
      } catch (_) { return ''; }
    }
    const passwords = filled.pageNodeInfos.filter(n => n.autoFillType === autoFillManager.AutoFillType.PASSWORD);
    const names = filled.pageNodeInfos.filter(n => n.autoFillType === autoFillManager.AutoFillType.USER_NAME);
    if (passwords.length > 1 || names.length > 1 ||
        (passwords.length && passwords[0].id !== 2) || (names.length && names[0].id !== 1)) { return ''; }
    const username = model.hasUsername ? names[0]?.value || '' : '';
    const password = passwords[0]?.value || '';
    // Never erase the other field when the provider returns a partial result.
    if (!(model.passwordFocused ? password : username)) { return ''; }
    return JSON.stringify({ username, password });
  }

  private resumeSystemFill(model: SiteDialogModel, result: string, attempts: number): void {
    if (this.sitePromptId !== model.id) { return; }
    if (model.tab !== this.activeId || this.privateMode !== !!model.privateWidget ||
        (model.privateWidget && (this.privateLocked || model.privateWidget !== this.privateWidget)) ||
        this.library || this.tabSheet || this.editing ||
        this.signinSheet || this.signinStage || this.showStartPage) {
      this.finishSiteDialog(model.id, 'dismiss');
      return;
    }
    if (!result) {
      this.finishSiteDialog(model.id, 'dismiss');
      this.showNotice('密码保险箱未返回可填充的凭据');
      return;
    }
    let ready = this.pageVisible;
    try { if (ready && this.insetWindow) { ready = this.insetWindow.isFocused(); } } catch (_) { ready = false; }
    if (ready) {
      if (!model.passwordFocused && !(JSON.parse(result) as SystemFillValues).password) {
        // An arbitrary single selection needs confirmation before it goes
        // into a visible field. Never echo the actual value in this dialog.
        this.getUIContext().showAlertDialog({
          title: '填入账号？', message: '系统只返回了一项内容。账号框会明文显示，请确认选择的是账号。',
          primaryButton: { value: '取消', action: () => this.finishSiteDialog(model.id, 'dismiss') },
          secondaryButton: { value: '填入账号', action: () => {
            const valid = this.sitePromptId === model.id && this.activeId === model.tab && this.pageVisible &&
              this.privateMode === !!model.privateWidget && (!model.privateWidget ||
                (model.privateWidget === this.privateWidget && !this.privateLocked)) &&
              !this.library && !this.tabSheet && !this.editing && !this.showStartPage;
            this.finishSiteDialog(model.id, valid ? result : 'dismiss');
          } },
          cancel: () => this.finishSiteDialog(model.id, 'dismiss')
        });
        return;
      }
      this.finishSiteDialog(model.id, result);
      return;
    }
    if (!attempts) {
      this.finishSiteDialog(model.id, 'dismiss');
      this.showNotice('请返回原网页后重新选择密码');
      return;
    }
    this.fillResume = setTimeout(() => this.resumeSystemFill(model, result, attempts - 1), 50);
  }

  private requestSystemFill(model: SiteDialogModel, privateResult?: (result: string) => void): void {
    const cancel = (): void => {
      if (privateResult) { privateResult(''); }
      else { this.finishSiteDialog(model.id, 'dismiss'); }
    };
    const ui = this.getUIContext();
    const context = ui.getHostContext() as common.UIAbilityContext;
    const surface: WindowBound | undefined = this.surfaceBounds ?? (privateResult ? {
      left: 0, top: 0, width: Math.round(ui.vp2px(this.windowWidth)), height: Math.round(ui.vp2px(this.windowHeight))
    } : undefined);
    if (!context || !surface || !model.origin || !model.passwordBounds || deviceInfo.sdkApiVersion < 26) {
      cancel();
      return;
    }
    const page: autoFillManager.AutoFillRect = { left: surface.left, top: surface.top,
      width: surface.width, height: surface.height };
    const node = (id: number, kind: autoFillManager.AutoFillType, focused: boolean,
      bounds: PhoneFieldBounds): autoFillManager.PageNodeInfo => ({
        id, autoFillType: kind, isFocus: focused, value: '',
        rect: { left: page.left + Math.round(ui.vp2px(bounds.left)), top: page.top + Math.round(ui.vp2px(bounds.top)),
          width: Math.round(ui.vp2px(bounds.width)), height: Math.round(ui.vp2px(bounds.height)) }
      });
    const nodes: autoFillManager.PageNodeInfo[] = [];
    if (model.hasUsername && model.usernameBounds) {
      nodes.push(node(1, autoFillManager.AutoFillType.USER_NAME, !model.passwordFocused, model.usernameBounds));
    }
    nodes.push(node(2, autoFillManager.AutoFillType.PASSWORD, !!model.passwordFocused, model.passwordBounds));
    const data: autoFillManager.ViewData = { bundleName: context.abilityInfo.bundleName, pageUrl: model.origin,
      pageNodeInfos: nodes, pageRect: page };
    try {
      if (!privateResult) { this.fillTimeout = setTimeout(cancel, 120000); }
      autoFillManager.requestAutoFill(ui, { viewData: data,
        type: model.passwordFocused ? autoFillManager.AutoFillType.PASSWORD : autoFillManager.AutoFillType.USER_NAME,
        // Only reached from an explicit vault action. AUTO_REQUEST asks for
        // matched form data. MANUAL_REQUEST pastes one arbitrary value into
        // the focused node, even a password into a visible username input.
        triggerType: autoFillManager.AutoFillTriggerType.AUTO_REQUEST }, {
        onSuccess: (filled: autoFillManager.ViewData) => {
          if (privateResult) {
            privateResult(this.systemFillResult(model, data.bundleName, filled));
            return;
          }
          if (this.sitePromptId !== model.id) { return; }
          this.resumeSystemFill(model, this.systemFillResult(model, data.bundleName, filled), 40);
        },
        onFailure: () => { cancel(); }
      });
    } catch (err) {
      cancel();
      this.showNotice('无法打开系统自动填充');
    }
  }

  private askPrivateRepost(tab: number, handler: DataResubmissionHandler): void {
    if (this.privateRefreshId === tab) { this.privateRefreshId = -1; }
    if (!this.privateMode || tab !== this.activePrivate || !this.pageVisible ||
        this.privateLocked || this.tabSheet || this.library || this.editing) {
      handler.cancel();
      return;
    }
    this.cancelPrivateRepost(tab);
    // Positive IDs belong to Chromium. Never send an ArkWeb reply to a regular tab.
    this.siteDialogQueue.push({ id: this.nextPrivatePromptId--, kind: 'repost', tab,
      title: '', positive: '', privateRepost: handler });
    this.showNextSiteDialog();
  }

  private cancelPrivateRepost(tab: number): void {
    const prompt = this.siteDialogQueue.find((p: SiteDialogModel) => !!p.privateRepost && p.tab === tab);
    if (prompt) { this.finishSiteDialog(prompt.id, 'dismiss'); }
  }

  private pendingClipboardPrompt: number = 0;
  private clipboardNoticeShown: boolean = false;

  private clipboardPageActive(tab: number): boolean {
    return this.pageVisible && !this.privateMode && !this.tabSheet && !this.library && !this.editing &&
      !this.signinStage && !this.signinSheet && !this.awaitingRestore && this.activeId === tab;
  }

  // Chromium can remember a site's Allow decision longer than the OS grant.
  // Never block the native clipboard callback on a system permission dialog.
  private clipboardBlocked = (): void => {
    const tab = this.activeId;
    if (this.clipboardNoticeShown || this.sitePromptId || !this.clipboardPageActive(tab) ||
        !this.regularWebDocument || !/^https?:\/\//i.test(this.currentUrl)) { return; }
    this.clipboardNoticeShown = true;
    const page = this.currentUrl;
    this.postSnackbar('notice', $r('app.string.phone_clipboard_blocked'), $r('app.string.phone_clipboard_allow'),
      (accepted: boolean) => {
        if (accepted && !this.sitePromptId && this.clipboardPageActive(tab) && page === this.currentUrl) {
          this.enableClipboard(tab);
        }
      });
  };

  private async enableClipboard(tab: number): Promise<void> {
    const granted = await requestClipboardRead(this.getUIContext().getHostContext() as common.UIAbilityContext);
    if (this.clipboardPageActive(tab)) {
      this.showNotice(granted ? '已允许读取剪贴板，请重试' : '请在系统设置中允许 Chromium 读取剪贴板');
    }
  }

  private async answerSiteDialog(model: SiteDialogModel, decision: string): Promise<void> {
    if (model.kind !== 'permission' || model.permission !== 'clipboard' ||
        (decision !== 'allow' && decision !== 'once')) {
      this.finishSiteDialog(model.id, decision);
      return;
    }
    if (this.sitePromptId !== model.id || this.pendingClipboardPrompt === model.id) { return; }
    this.pendingClipboardPrompt = model.id;
    let granted = await requestClipboardRead(this.getUIContext().getHostContext() as common.UIAbilityContext);
    if (granted && this.sitePromptId === model.id && this.siteController) {
      // The OS window can be focused while the site dialog still owns focus.
      // Keep the original prompt pending until its exit transition completes
      // and the web surface can deliver the focus event to Blink.
      const dialog = this.siteController;
      this.siteController = undefined;
      granted = await new Promise<boolean>((resolve) => {
        const timeout = setTimeout(() => { resolve(false); }, 1500);
        model.clipboardDialogClosed = () => {
          clearTimeout(timeout);
          setTimeout(() => { resolve(true); }, 50);
        };
        dialog.close();
      });
      model.clipboardDialogClosed = undefined;
    }
    if (this.pendingClipboardPrompt !== model.id) { return; }
    this.pendingClipboardPrompt = 0;
    if (this.sitePromptId !== model.id) { return; }
    const current = this.clipboardPageActive(model.tab);
    // A system denial must not save an Allow or Block rule for this site.
    this.finishSiteDialog(model.id, granted && current ? decision : 'dismiss');
    if (!granted && current) { this.showNotice('请在系统设置中允许 Chromium 读取剪贴板'); }
  }

  private showNextSiteDialog(): void {
    if (this.sitePromptId || !this.siteDialogQueue.length) { return; }
    const model = this.siteDialogQueue[0];
    if (!this.pageVisible || this.privateMode !== !!(model.privateRepost || model.privateWidget) || !!this.library ||
        this.tabSheet || this.editing || !!this.signinStage || this.signinSheet || model.tab !== this.activeId) {
      this.finishSiteDialog(model.id, 'dismiss');
      return;
    }
    if (model.kind === 'permission' && model.quiet) {
      this.sitePromptId = model.id;
      this.quietPermission = model;
      return;
    }
    if (model.kind === 'external' && !canOfferExternalLink(model.externalUrl || '', !!model.paymentRedirect)) {
      this.finishSiteDialog(model.id, 'dismiss');
      return;
    }
    const credentials = model.kind === 'passwordSources' || model.kind === 'allPasswords' ||
      model.kind === 'passkeySheet';
    if (credentials) {
      if (!this.canOfferAccessory(model.tab)) {
        this.finishSiteDialog(model.id, 'dismiss');
        return;
      }
      this.hideVisibleKeyboard();
    }
    if (model.offerBiometrics) {
      model.offerBiometrics = !!this.account.email && this.account.passkeySync === 'active' &&
        !this.privateMode && biometricAvailable();
    }
    if (model.kind === 'textSelection') {
      this.selectionExpanded = false;
      // The sitePromptId watcher must already see the matching menu.
      this.selectionMenu = model;
      this.sitePromptId = model.id;
      return;
    }
    this.sitePromptId = model.id;
    if (model.kind === 'repost') { this.updateWebPull(); }
    if (model.kind === 'credentialFill') { this.requestSystemFill(model); return; }
    this.siteController = new CustomDialogController({
      builder: PhoneSiteDialog({ colors: this.colors, model: model, mode: this.themeMode(),
        cableAdvert: (value: string) => {
          if (this.sitePromptId === model.id && this.pageVisible && !this.privateMode &&
              this.activeId === model.tab && model.kind === 'passkeySheet' && model.qrImage) {
            this.send('phoneCableAdvert', JSON.stringify({ id: model.id, decision: value }));
          }
        },
        observeViewport: (resize: SheetViewport) => this.observeSheetViewport(resize),
        submitPin: (value: string) => this.submitPasskeyPin(model, value),
        answer: (choice: string) => this.answerSiteDialog(model, choice) }),
      autoCancel: true, alignment: credentials ? DialogAlignment.Bottom : DialogAlignment.Center,
      keyboardAvoidMode: model.pinDigits !== undefined || model.kind === 'allPasswords' ?
        KeyboardAvoidMode.NONE : KeyboardAvoidMode.DEFAULT,
      customStyle: true,
      onDidDisappear: () => { model.clipboardDialogClosed?.(); },
      cancel: () => this.finishSiteDialog(model.id, 'dismiss')
    });
    this.siteController.open();
  }

  private showPasskeyNotice(tab: number | undefined, event: string): void {
    // Completion can arrive during a same-tab redirect. Keep the notice on
    // that page without opening another dialog or handling a credential.
    if (tab !== this.activeId || !this.pageVisible || this.privateMode || this.tabSheet || this.library) { return; }
    switch (event) {
      case 'saved': this.showNotice($r('app.string.phone_passkey_saved')); break;
      case 'systemSaved': this.showNotice($r('app.string.phone_passkey_system_saved')); break;
      case 'systemPermission': this.showNotice($r('app.string.phone_passkey_system_permission')); break;
      case 'systemIntegrity': this.showNotice($r('app.string.phone_passkey_system_integrity')); break;
      case 'systemTimeout': this.showNotice($r('app.string.phone_passkey_system_timeout')); break;
      case 'systemFull': this.showNotice($r('app.string.phone_passkey_system_full')); break;
      case 'systemNoMatch': this.showNotice($r('app.string.phone_passkey_system_no_match')); break;
      case 'systemExists': this.showNotice($r('app.string.phone_passkey_system_exists')); break;
      case 'systemFailed': this.showNotice($r('app.string.phone_passkey_system_failed')); break;
      case 'savedWithPin': this.showNotice($r('app.string.phone_passkey_saved_with_pin')); break;
      case 'updated': this.showNotice($r('app.string.phone_passkey_updated')); break;
      case 'deleted': this.showNotice($r('app.string.phone_passkey_deleted')); break;
      case 'notAccepted': this.showNotice($r('app.string.phone_passkey_not_accepted')); break;
      case 'upgraded': this.showNotice($r('app.string.phone_passkey_upgraded')); break;
    }
  }

  private submitPasskeyPin(model: SiteDialogModel, value: string): void {
    if (model.kind !== 'passkeySheet' || model.pinDigits === undefined ||
        this.sitePromptId !== model.id || !this.siteDialogQueue.includes(model)) { return; }
    if (!this.canOfferAccessory(model.tab) || model.allowDisabled ||
        !this.nativeContext.SubmitPhonePin(model.id, value)) {
      this.finishSiteDialog(model.id, 'dismiss');
      return;
    }
    // The one-shot native handler sends siteDialogClosed on the original tab.
    // Keep this dialog modal until then, including while the IME is closing.
  }

  private removeSiteDialog(id: number): void {
    if (this.quietPermission?.id === id) { this.quietPermission = undefined; }
    if (this.passwordNotice?.id === id) { this.passwordNotice = undefined; }
    if (this.fillingBar?.id === id) { this.fillingBar = undefined; }
    if (this.selectionMenu?.id === id) { this.selectionMenu = undefined; }
    this.siteDialogQueue = this.siteDialogQueue.filter((p: SiteDialogModel) => p.id !== id);
    if (this.sitePromptId === id) {
      clearTimeout(this.fillTimeout);
      clearTimeout(this.fillResume);
      this.sitePromptId = 0;
      const dialog = this.siteController;
      this.siteController = undefined;
      dialog?.close();
    }
  }

  private finishSiteDialog(id: number, decision: string): void {
    const model = this.fillingBar?.id === id ? this.fillingBar :
      this.siteDialogQueue.find((p: SiteDialogModel) => p.id === id);
    if (this.fillingBar?.id !== id && this.passwordNotice?.id !== id && !model) { return; }
    if ((model?.kind === 'passwordSources' || model?.kind === 'allPasswords' ||
        model?.kind === 'passkeySheet') &&
        (this.sitePromptId !== id || !this.canOfferAccessory(model.tab))) {
      decision = 'dismiss';
    }
    const enableBiometrics = decision === 'enableBiometrics' &&
      model?.kind === 'passkeySheet' && model.offerBiometrics;
    if (enableBiometrics) { decision = 'dismiss'; }
    const manage = model?.kind === 'passwordSources' && decision === 'manage';
    const imagePreview = model?.kind === 'pageContext' && decision === PHONE_IMAGE_PREVIEW_COMMAND &&
      this.pageVisible && !this.privateMode && model.tab === this.activeId && !this.tabSheet && !this.library ?
      phoneImageContext(model.imageUrl, model.imagePreviewData) : undefined;
    this.removeSiteDialog(id);
    if (model?.privateRepost) {
      if (decision === 'resend' && this.pageVisible && this.privateMode && !this.privateLocked &&
          model.tab === this.activePrivate && !this.tabSheet && !this.library) {
        model.privateRepost.resend();
      } else {
        model.privateRepost.cancel();
      }
    } else {
      const reply: SiteDialogAnswer = { id, decision: manage || imagePreview ? 'dismiss' : decision };
      if (model?.privateWidget) {
        if (model.privateWidget === this.privateWidget) { this.sendPrivate('siteDialogReply', JSON.stringify(reply)); }
      } else { this.send('siteDialogReply', JSON.stringify(reply)); }
      if (manage) { this.action('open', 'chrome://settings/passwords'); }
      if (enableBiometrics) { this.enableGoogleBiometrics(); }
    }
    this.showNextSiteDialog();
    if (imagePreview) { this.presentImagePreview(imagePreview); }
  }

  private showBackgroundTabToast(grouped: boolean = false, incognito: boolean = false): void {
    if (!this.pageVisible || this.privateMode !== incognito || this.tabSheet || this.library) { return; }
    this.getUIContext().getPromptAction().showToast({
      message: $r('app.string.phone_background_tab_opened'),
      duration: 2000,
      bottom: (this.toolbarAtBottom() ? this.visibleBar : 0) +
        (grouped && !this.stripHeight() ? PHONE_GROUP_BAR_HEIGHT : this.groupBarHeight()) * this.visibleBar / 56 + 16
    });
  }

  private presentImagePreview(image: PhoneImagePreviewInfo): void {
    this.imagePreview = image;
    this.imagePreviewOpen = true;
  }

  private imagePreviewBounds(): TabBounds | undefined {
    const ui = this.getUIContext();
    try {
      const rect = ui.getComponentUtils().getRectangleById('phoneImagePreviewContent');
      const width = ui.px2vp(rect.size.width);
      const height = ui.px2vp(rect.size.height);
      if (width <= 0 || height <= 0) { return undefined; }
      return { x: ui.px2vp(rect.windowOffset.x), y: ui.px2vp(rect.windowOffset.y), width: width, height: height };
    } catch (_) {
      return undefined;
    }
  }

  private async cropImagePreviewContent(source: image.PixelMap): Promise<image.PixelMap | undefined> {
    const ui = this.getUIContext();
    try {
      const surface = ui.getComponentUtils().getRectangleById('phoneImagePreviewSurface');
      const content = ui.getComponentUtils().getRectangleById('phoneImagePreviewContent');
      const pixels = source.getImageInfoSync().size;
      const x = Math.max(0, Math.round(content.windowOffset.x - surface.windowOffset.x));
      const y = Math.max(0, Math.round(content.windowOffset.y - surface.windowOffset.y));
      const width = Math.min(pixels.width - x, Math.round(content.size.width));
      const height = Math.min(pixels.height - y, Math.round(content.size.height));
      if (width <= 0 || height <= 0) { return undefined; }
      return await source.createCroppedAndScaledPixelMap({ x: x, y: y, size: { width: width, height: height } }, 1, 1);
    } catch (_) {
      return undefined;
    }
  }

  private async openPreviewInChromium(): Promise<void> {
    if (!this.imagePreviewOpen || !this.imagePreview || this.imageFlightOpen || this.imageFlightFading) { return; }
    const ui = this.getUIContext();
    const run = ++this.imageFlightRun;
    const info = this.imagePreview;
    const bounds = this.imagePreviewBounds();
    let picture: image.PixelMap | undefined = undefined;
    let whole: image.PixelMap | undefined = undefined;
    if (bounds) {
      try {
        whole = await ui.getComponentSnapshot().get('phoneImagePreviewSurface');
        if (whole) { picture = await this.cropImagePreviewContent(whole); }
      } catch (_) {
        picture = undefined;
      } finally {
        if (whole) { whole.release().catch(() => {}); }
      }
    }
    if (run !== this.imageFlightRun || !this.imagePreviewOpen || this.imagePreview?.url !== info.url) {
      if (picture) { picture.release().catch(() => {}); }
      return;
    }
    if (!bounds || !picture) {
      if (picture) { picture.release().catch(() => {}); }
      this.imagePreviewOpen = false;
      this.action('new', info.url);
      return;
    }
    this.imageFlightImage = picture;
    this.imageFlightBounds = bounds;
    this.imageFlightCorner = 0;
    this.imageFlightOpacity = 1;
    this.imageFlightExpanded = false;
    this.imageFlightFading = false;
    this.imageFlightUrl = info.url;
    this.imageFlightFrom = this.activeId;
    this.imageFlightOpen = true;
    this.imagePreviewOpen = false;
    const page = this.pageBounds();
    this.action('new', info.url);
    // Animate just the image viewport. The sheet's handle and toolbar
    // dismiss on their own, and the image grows into the new tab viewport.
    const target: TabBounds = page ? { x: page.x, y: page.y, width: page.width, height: page.height } :
      { x: 0, y: 0, width: this.windowWidth, height: this.windowHeight };
    const play = (): void => {
      if (run !== this.imageFlightRun || !this.imageFlightOpen) { return; }
      ui.animateTo({ curve: settingsPageSpring, onFinish: () => this.imageFlightArrived(run) }, () => {
        this.imageFlightBounds = target;
      });
    };
    // Mount the cropped ArkWeb content above the dismissing sheet before the
    // spring starts. Both callback frames precede the next layout pass.
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      ui.postFrameCallback(new PhoneMotionFrame(play));
    }));
  }

  private imageFlightReady(): boolean {
    return this.imageFlightOpen && this.activeId !== this.imageFlightFrom && this.currentUrl === this.imageFlightUrl &&
      !this.showStartPage && !this.loading && !this.privateMode && this.nativeScene() === '';
  }

  private imageFlightArrived(run: number): void {
    if (run !== this.imageFlightRun || !this.imageFlightOpen || this.imageFlightFading) { return; }
    this.imageFlightExpanded = true;
    if (this.imageFlightReady()) {
      this.fadeImageFlight();
      return;
    }
    this.imageFlightFallback = setTimeout(() => {
      if (run === this.imageFlightRun) { this.fadeImageFlight(); }
    }, 1800);
  }

  private fadeImageFlight(): void {
    if (!this.imageFlightOpen || this.imageFlightFading) { return; }
    this.imageFlightFading = true;
    if (this.imageFlightFallback >= 0) {
      clearTimeout(this.imageFlightFallback);
      this.imageFlightFallback = -1;
    }
    const run = this.imageFlightRun;
    this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut, onFinish: () => {
      if (run === this.imageFlightRun) { this.closeImageFlight(); }
    } }, () => {
      this.imageFlightOpacity = 0;
    });
  }

  private advanceImageFlight(): void {
    if (this.imageFlightOpen && this.imageFlightExpanded && !this.imageFlightFading && this.imageFlightReady()) {
      this.fadeImageFlight();
    }
  }

  private closeImageFlight(): void {
    const picture = this.imageFlightImage;
    this.imageFlightOpen = false;
    this.imageFlightImage = undefined;
    this.imageFlightOpacity = 1;
    this.imageFlightExpanded = false;
    this.imageFlightFading = false;
    this.imageFlightUrl = '';
    this.imageFlightFrom = -1;
    if (!this.imagePreviewOpen) { this.imagePreview = undefined; }
    if (this.imageFlightFallback >= 0) {
      clearTimeout(this.imageFlightFallback);
      this.imageFlightFallback = -1;
    }
    if (picture) {
      // Keep the bitmap alive until the cover has unmounted.
      setTimeout(() => { picture.release().catch(() => {}); }, 120);
    }
  }

  private resetImagePreview(): void {
    ++this.imageFlightRun;
    if (this.imageFlightFallback >= 0) {
      clearTimeout(this.imageFlightFallback);
      this.imageFlightFallback = -1;
    }
    const picture = this.imageFlightImage;
    this.imagePreviewOpen = false;
    this.imageFlightOpen = false;
    this.imageFlightImage = undefined;
    this.imageFlightOpacity = 1;
    this.imageFlightExpanded = false;
    this.imageFlightFading = false;
    this.imageFlightUrl = '';
    this.imageFlightFrom = -1;
    this.imagePreview = undefined;
    if (picture) { picture.release().catch(() => {}); }
  }

  private dismissSiteDialogs(allowSystemSheet: boolean = false): void {
    const keep = allowSystemSheet ? this.siteDialogQueue.find(
      (item: SiteDialogModel) => item.id === this.sitePromptId && item.kind === 'credentialFill' &&
        item.tab === this.activeId && this.privateMode === !!item.privateWidget &&
        (!item.privateWidget || (this.privateWidget === item.privateWidget && !this.privateLocked))) : undefined;
    const pending = this.siteDialogQueue.filter((item: SiteDialogModel) => item !== keep);
    this.siteDialogQueue = keep ? [keep] : [];
    if (this.passwordNotice) { pending.push(this.passwordNotice); this.passwordNotice = undefined; }
    if (this.fillingBar) { pending.push(this.fillingBar); this.fillingBar = undefined; }
    if (this.sitePromptId && !keep) { this.removeSiteDialog(this.sitePromptId); }
    pending.forEach((model: SiteDialogModel) => {
      if (model.privateRepost) { model.privateRepost.cancel(); return; }
      const reply: SiteDialogAnswer = { id: model.id, decision: 'dismiss' };
      if (model?.privateWidget) {
        if (model.privateWidget === this.privateWidget) { this.sendPrivate('siteDialogReply', JSON.stringify(reply)); }
      } else { this.send('siteDialogReply', JSON.stringify(reply)); }
    });
  }

  private canSharePage(): boolean {
    if (this.nativeScene()) { return false; }
    return this.privateMode ? /^https?:/.test(this.currentUrl) : this.regularWebDocument;
  }

  private shareOmniboxPage(tab: number, address: string): void {
    if (!this.editing || !this.pageVisible || this.tabSheet || this.library || this.showStartPage ||
        this.searchImage || this.address || tab !== this.activeId || address !== this.currentUrl ||
        !omniboxPage(address, this.privateMode)) { return; }
    this.stopEditing();
    if (/^chrome:\/\//i.test(address)) {
      // WebUI is not a system hyperlink. Share only the internal page name,
      // never the page's diagnostic data, query, fragment or subpath.
      this.shareSelection(address.split('/', 3).join('/'));
    } else {
      this.sharePage();
    }
  }

  private sharePage(): void {
    this.menuOpen = false;
    if (!this.privateMode) {
      this.send('sharePage', this.activeId.toString());
      return;
    }
    if (this.privateWidget) { this.sendPrivate('sharePage', String(this.activeId)); return; }
    const page = this.privatePages.get(this.activePrivate);
    if (page?.attached) { this.showSystemShare(page.controller.getUrl(), page.title); }
  }

  private async shareNetLog(tab: number, format: string): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context || this.privateMode || !this.pageVisible) { return; }
    if (format !== 'json' && format !== 'jsonl') { this.showNotice('无法找到网络日志'); return; }
    try {
      const file = context.getApplicationContext().tempDir + '/net-export/chrome-net-export-log.' + format;
      if (!await fileIo.access(file)) { this.showNotice('无法找到网络日志'); return; }
      if (this.privateMode || !this.pageVisible || this.activeId !== tab ||
          !/^chrome:\/\/net-export(?:[/?#]|$)/.test(this.currentUrl)) { return; }
      const data = new systemShare.SharedData({
        utd: uniformTypeDescriptor.UniformDataType.FILE, uri: fileUri.getUriFromPath(file)
      });
      await new systemShare.ShareController(data).show(context, {});
    } catch { this.showNotice('无法分享网络日志'); }
  }

  private async showSystemShare(pageUrl: string, pageTitle: string): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context || !/^https?:\/\//i.test(pageUrl)) { return; }
    try {
      const link = new url.URL(pageUrl);
      link.username = '';
      link.password = '';
      const data = new systemShare.SharedData({
        utd: uniformTypeDescriptor.UniformDataType.HYPERLINK, content: link.href,
        title: pageTitle && !/^chrome:\/\//i.test(pageTitle) ? pageTitle : link.href
      });
      await new systemShare.ShareController(data).show(context, {});
    } catch (e) {
      console.warn('System share unavailable, code ' + (e as BusinessError).code);
    }
  }

  private endFind(): void {
    this.finding = false;
    this.getUIContext().getFocusController().clearFocus();
    this.findText = '';
    this.pageCommand('endFind');
  }

  @Builder
  findToolbar() {
    Row() {
      TextInput({ text: this.findText, placeholder: '在网页中查找' }).id('phoneFindInput').layoutWeight(1)
        .onVisibleAreaChange([0.01], (visible: boolean) => {
          if (visible && this.finding) { this.getUIContext().getFocusController().requestFocus('phoneFindInput'); }
        })
        .height(44).backgroundColor(Color.Transparent)
        .onChange((v: string) => { this.findText = v; this.pageCommand('find', v); })
        .onSubmit(() => this.pageCommand('find', this.findText))
      PhoneActionButton({ source: $r('app.media.phone_up'), label: '上一个匹配项', activate: () => this.pageCommand('findPrevious', this.findText), available: !!this.findText })
      PhoneActionButton({ source: $r('app.media.phone_down'), label: '下一个匹配项', activate: () => this.pageCommand(this.privateMode ? 'findNext' : 'find', this.findText), available: !!this.findText })
      PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭查找', activate: () => this.endFind() })
    }.width('100%').height(56).backgroundColor(this.colors.toolbar)
  }

  private searchOriginY(): number {
    if (!this.fromHomeSearch || !this.showStartPage) { return 0; }
    const header = this.hasLogoArea() ? this.logoMargin() + this.ntpLogoHeight() + 20 : 24;
    return Math.max(0, 56 + header - this.ntpScrollY);
  }

  @Builder
  focusedAddress() {
    Stack({alignContent:Alignment.Top}) {
      Column() {
        if (this.fullToolbar()) { this.browserToolbar() }
      }.width('100%').padding({top:this.toolbarTop()}).backgroundColor(this.colors.toolbar)
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      Column() {
        PhoneOmnibox({
          clipboardTab: this.pageVisible && !this.awaitingRestore && !this.privateMode && !this.library &&
            !this.tabSheet && !this.signinStage && !this.signinSheet && !this.voiceRequest ? this.activeId : -1,
          selectClipboard: (item: ClipboardSuggestion) => this.useClipboard(item),
          query:$address, suggestions:$suggestions, tablet:this.fullToolbar(), viewport:this.windowWidth,
          addressHero:this.addressHero,
          largeScreen:this.largeScreen, landscape:this.landscape, currentTab:this.activeId,
          openTabs: this.privateMode ? [] : this.tabs.map((tab: PhoneTab): PhoneOpenTab =>
            ({ id: tab.id, url: tab.url })),
          availableHeight:this.windowHeight - this.toolbarTop() -
            Math.max(this.bottomInset, this.getUIContext().px2vp(this.keyboardHeight)),
          anchorLeft:this.addressLeft, anchorWidth:this.addressWidth, startY:this.searchOriginY(),
          startWidth:this.fromHomeSearch ? homeSearchWidth(this.largeScreen, this.windowWidth, this.ntpInset()) : 0,
          home:this.showStartPage, currentUrl:this.currentUrl,
          currentTitle:this.tabs.find((tab: PhoneTab) => tab.id === this.activeId)?.title || '',
          hint:this.searchHint(), privateMode:this.privateMode, voice:this.voiceCapable, provider:this.homeProvider,
          preview:this.searchImage?.jpeg || '', sites:this.privateMode ? [] : this.sites, icons:this.icons,
          fetchIcon:(url: string) => { if (!this.privateMode) { this.send('favicon', url); } },
          suggest:(text: string) => this.requestSuggestions(text), submit:() => this.submitAddress(),
          accept:(text: string) => this.submitAddress(text),
          open:(url: string) => this.openBrowserLink(url), dismiss:() => this.stopEditing(),
          activateTab:(id: number) => this.openOmniboxTab(id),
          share:(tab: number, address: string) => this.shareOmniboxPage(tab, address),
          remove:(url: string) => { if (!this.privateMode && this.editing) { this.send('deleteSuggestion', url); } },
          notice:(message: string) => this.showNotice(message),
          startVoice:() => this.startVoiceSearch(),
          selectImage:(kind: ImageSourceKind) => this.chooseSearchImage(kind),
          dropImage:() => { this.searchImage = undefined; this.requestSuggestions(this.address); }
        })
      }.width('100%').height('100%').padding({top:this.toolbarTop()})
    }.width('100%').height('100%')
      .backgroundColor(this.fullToolbar() ? Color.Transparent : this.colors.tile)
  }

  private shortcuts(): FrequentSite[] {
    const saved: FrequentSite[] = JSON.parse(this.savedShortcuts) as FrequentSite[];
    const tiles = saved.concat(this.sites.filter((site: FrequentSite) => !saved.some((other: FrequentSite) => other.url === site.url)));
    const hidden: string[] = JSON.parse(this.dismissedTiles) as string[];
    if (tiles.length < 4) {
      return tiles.concat(this.defaultTiles.filter((site: FrequentSite) =>
        !hidden.includes(site.url) && !tiles.some((other: FrequentSite) => other.url === site.url)).slice(0, 4 - tiles.length));
    }
    return tiles;
  }

  private saveShortcut(): void {
    let url = this.shortcutUrl.trim();
    if (!url.includes('://')) { url = 'https://' + url; }
    if (!/^https?:\/\/[^\s/?#]+(?:[/?#][^\s]*)?$/i.test(url)) {
      this.shortcutError = '请输入有效的网址';
      return;
    }
    const saved: FrequentSite[] = JSON.parse(this.savedShortcuts) as FrequentSite[];
    const tile: FrequentSite = { title: this.shortcutTitle.trim() || this.host(url), url };
    this.savedShortcuts = JSON.stringify([tile].concat(saved.filter((old: FrequentSite) => old.url !== url)));
    this.addingShortcut = false;
  }

  @Builder
  shortcutDialog() {
    Stack() {
      Column().height('100%').width('100%').backgroundColor('#60000000').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => { this.addingShortcut = false; })
      Column({ space: 12 }) {
        Text('添加快捷方式').fontSize(22).width('100%').fontColor(this.colors.ink)
        TextInput({ placeholder: '名称', text: this.shortcutTitle }).onChange((v: string) => { this.shortcutTitle = v; })
        TextInput({ placeholder: '网址', text: this.shortcutUrl }).onChange((v: string) => { this.shortcutUrl = v; this.shortcutError = ''; })
        if (this.shortcutError) { Text(this.shortcutError).fontSize(14).fontColor(this.colors.ink) }
        Row({ space: 12 }) {
          Button('取消').type(ButtonType.Capsule).backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .onClick(() => { this.addingShortcut = false; })
          Button('添加').type(ButtonType.Capsule).enabled(!!this.shortcutUrl.trim())
            .fontColor(this.colors.onSelected).backgroundColor(this.colors.selected).onClick(() => this.saveShortcut())
        }.width('100%').justifyContent(FlexAlign.End)
      }.width('88%').constraintSize({ maxWidth: 360 }).padding(24).borderRadius(28).backgroundColor(this.colors.module).transition(popupTransition())
    }.height('100%').width('100%')
  }

  @Builder
  resumeCard(tab: PhoneTab) {
    Column({ space: 12 }) {
      Row() {
        Text('继续使用此标签页').fontSize(14).lineHeight(20).fontWeight(FontWeight.Medium).fontColor(this.colors.subtle).layoutWeight(1)
        Text('查看更多').fontSize(14).lineHeight(20).fontWeight(FontWeight.Medium).fontColor(this.colors.accent)
          .responseRegion({ x: -8, y: -12, width: '130%', height: 44 }).onClick(() => this.openExtra('最近打开的标签页'))
      }.width('100%')
      Row({ space: 20 }) {
        Stack({ alignContent: Alignment.BottomEnd }) {
          if (this.cardPreview(tab)) {
            Image(this.cardPreview(tab)?.source).width(114).height(114).objectFit(ImageFit.Cover)
              .borderRadius(12).margin(1)
            Stack() {
              PhoneSiteIcon({ url: tab.url, strip: true, diameter: 16, icons: this.icons,
                fetch: (url: string) => this.send('favicon', url) })
            }.width(24).height(24).borderRadius(4).backgroundColor(this.colors.module)
              .margin({ right: 9, bottom: 9 })
          } else {
            Stack() {
              PhoneSiteIcon({ url: tab.url, diameter: 40, icons: this.icons,
                fetch: (url: string) => this.send('favicon', url) })
            }.width('100%').height('100%')
          }
        }.width(116).height(116).borderRadius(12).clip(true).backgroundColor(this.colors.tile)
        Column() {
          Text(tab.title || this.host(tab.url)).fontSize(18).lineHeight(24).fontWeight(FontWeight.Medium)
            .width('100%').maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.colors.subtle)
          Blank()
          Text(this.host(tab.url)).fontSize(12).lineHeight(16).width('100%').maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.colors.subtle).margin({ bottom: 2 })
        }.height(116).layoutWeight(1)
      }.width('100%').onClick(() => this.action('select', String(tab.id)))
    }.id('phoneNtpResume').width('100%').padding({ top: 16, bottom: 20, left: 20, right: 20 }).borderRadius(24)
      .backgroundColor(this.colors.module).margin({ top: 16 })
  }

  private watchBookmark(refresh: boolean = false): void {
    const key = (this.privateMode ? 'private' : 'regular') + this.activeId + '/' + this.currentUrl;
    if (key !== this.bookmarkPage) {
      this.bookmarkPage = key;
      this.pageBookmarkId = '';
    } else if (!refresh) {
      return;
    }
    const request = ++this.bookmarkRequest;
    const params = this.privateMode ? JSON.stringify({ request, privateUrl: this.currentUrl }) :
      JSON.stringify({ request });
    this.send('watchBookmark', params);
  }

  private canDownloadPage(): boolean {
    return !this.privateMode && this.regularWebDocument &&
      this.pdfPreview !== 'loading' && this.pdfPreview !== 'error';
  }

  private downloadPage(): void {
    if (!this.canDownloadPage()) { return; }
    if (this.pdfPreview) {
      this.pdfDownloadedDay = Math.floor(Date.now() / 86400000);
      this.action('savePdf', this.pdfPreview);
    } else {
      this.action('save', this.activeId.toString());
    }
  }

  private offerPdfHint(source: string): void {
    if (this.pdfHintShown || !source || source !== this.pdfPreview ||
        !this.canDownloadPage() || !this.tabCanReturnToTop() || this.sitePromptId) { return; }
    if (pdfHintDays(this.pdfHintHistory, this.pdfDownloadedDay, Math.floor(Date.now() / 86400000)).length) {
      this.pdfHintDocument = source;
    }
  }

  private pdfHintVisibility(visible: boolean): void {
    if (!visible) {
      this.pdfHintDocument = '';
      // Keep the menu target highlighted through the click that opens it.
      if (this.pdfHighlight) { setTimeout(() => { this.pdfHighlight = ''; }, 200); }
      return;
    }
    if (!this.pdfHintDocument || this.pdfHintDocument !== this.pdfPreview ||
        this.pdfHintShown || !this.canDownloadPage()) { return; }
    const days = pdfHintDays(this.pdfHintHistory, this.pdfDownloadedDay, Math.floor(Date.now() / 86400000));
    if (!days.length) { this.pdfHintDocument = ''; return; }
    this.pdfHintHistory = days.join(',');
    this.pdfHighlight = this.pdfHintDocument;
    this.pdfHintShown = true;
  }

  private highlightDownload(): boolean {
    return !this.privateMode && !!this.pdfPreview && this.pdfHighlight === this.pdfPreview;
  }

  private openMenu(): void {
    if (this.privateMore) { this.clearPrivateSelection(); }
    if (!this.tabSheet && !this.privateMode) { this.send('state'); }
    if (!this.tabSheet) { this.watchBookmark(true); }
    try { this.defaultBrowser = defaultAppMgr.isDefaultApplicationSync(defaultAppMgr.ApplicationType.BROWSER); } catch {}
    this.menuOpen = true;
  }

  // Use the live renderer mode, never the preference saved for the next launch.
  private chromiumPrivate(): boolean {
    return this.processMode === 'fork' || this.processMode === 'native';
  }

  private sendPrivate(action: string, value: string = ''): void {
    const widget = this.privateWidget;
    if (!widget || this.privateClosing) { return; }
    if (this.privateState && this.privatePending.length &&
        ['open', 'new', 'select', 'close', 'back', 'stop', 'systemBack'].includes(action)) {
      this.privatePending = [];
    }
    if (!this.privateState && action !== 'closePrivate') {
      this.privatePending.push(() => {
        if (this.privateWidget === widget) { this.sendPrivate(action, value); }
      });
      return;
    }
    this.nativeContext.ExecuteCommand(CommandType.kOpenURL, {
      url: value, user_data: widget.toString() + '/otr:' + action, is_sync: false, is_webapp: false
    });
  }

  private createPrivateWindow(): void {
    const id = allocatePrivateWidget();
    if (!id || id === this.widget || listeners.has(id)) { this.dropPrivateWindow(true); return; }
    this.privateStarting = true;
    listeners.set(id, (state: BrowserState) => {
      if (this.privateWidget === id && !this.privateClosing) { this.receivePrivateState(state); }
    });
    this.privateWidget = id;
    this.activeId = -1;
    this.tabs = [];
    this.showStartPage = true;
    this.currentUrl = '';
    this.address = '';
    this.back = false;
    this.forward = false;
    this.loading = false;
    this.loadProgress = -1;
    this.privateStartupTimer = setTimeout(() => {
      if (this.privateWidget !== id || this.privateState) { return; }
      this.sendPrivate('closePrivate');
      this.dropPrivateWindow(true);
    }, 15000);
  }

  private startIncognitoBrowser(widget: number): void {
    if (!this.privateStarting || this.privateWidget !== widget || this.privateClosing) { return; }
    this.privateStarting = false;
    this.send('createPrivate', String(widget));
  }

  private dropPrivateWindow(failed: boolean): void {
    if (this.privateWidget) { listeners.delete(this.privateWidget); }
    clearTimeout(this.privateStartupTimer);
    this.privatePending = [];
    this.privateState = undefined;
    this.privateStarting = false;
    this.privateClosing = false;
    this.privateWidget = 0;
    this.privateNativeTabs = [];
    this.privateIds = [];
    this.activePrivate = -1;
    this.privateLocked = false;
    this.collapsedStripGroups = this.collapsedStripGroups.filter((key: string) => !key.startsWith('i:'));
    if (this.groupPrompt?.priv) { this.groupPrompt = undefined; }
    if (this.groupPicker?.priv) { this.groupPicker = undefined; }
    if (this.hubPrivate) { this.groupId = ''; this.hubPrivate = false; }
    if (this.privateMode) { this.changeModel(false, this.tabSheet ? 'tabs' : 'page'); }
    if (failed) { this.showNotice('无法打开无痕式标签页，请重试'); }
  }

  // OpenEmptyWindow publishes a tab before the initial NTP commits. An
  // immediate download can otherwise lose its tab-bound consent dialog when
  // the first document replaces the initial empty page.
  private flushPrivateStart(state: BrowserState): void {
    if (!this.privatePending.length || !state.startupContentReady) { return; }
    const pending = this.privatePending;
    this.privatePending = [];
    if (!this.privateMode || !this.pageVisible || this.privateLocked || this.privateClosing) { return; }
    pending.forEach((run: () => void) => run());
  }

  private receivePrivateState(state: BrowserState): void {
    if (state.closePrivateModel) { this.endPrivateSession(); return; }
    if (state.tabs) {
      if (!state.privateProfile || !state.tabs[state.active] || state.processMode !== this.processMode) { return; }
      const first = !this.privateState;
      this.privateState = state;
      this.privateNativeTabs = state.tabs;
      this.privateIds = state.tabs.map((tab: PhoneTab) => tab.id);
      this.activePrivate = state.tabs[state.active].id;
      if (first) {
        clearTimeout(this.privateStartupTimer);
        if (this.surfaceBounds) { this.resizeWebSurface(this.surfaceBounds); }
        this.sendPrivate('phoneSurface', this.privateMode && this.pageVisible && !this.privateLocked ? 'show' : 'hide');
      }
      if (this.privateMode) { this.presentNativePrivate(state); }
      this.flushPrivateStart(state);
      return;
    }
    if (state.navigationTab === this.activePrivate) { this.flushPrivateStart(state); }
    if (state.siteDialogClosed !== undefined) {
      this.removeSiteDialog(state.siteDialogClosed);
      this.showNextSiteDialog();
      return;
    }
    if (state.siteDialog) {
      const model = state.siteDialog;
      if (!this.privateMode || !this.pageVisible || this.privateLocked || model.tab !== this.activeId ||
          model.kind === 'passwordSave' || model.kind === 'generatePassword' || model.kind === 'autofillBar') {
        const answer: SiteDialogAnswer = { id: model.id, decision: 'dismiss' };
        this.sendPrivate('siteDialogReply', JSON.stringify(answer));
        return;
      }
      model.privateWidget = this.privateWidget;
      if (model.kind === 'passwordBar') { this.offerAccessory(model); return; }
      this.siteDialogQueue.push(model);
      this.showNextSiteDialog();
      return;
    }
    if (state.phoneCreatedGroup) { this.createdGroup(state.phoneCreatedGroup, true); return; }
    if (!this.privateMode || this.privateLocked || !this.pageVisible) { return; }
    if (state.scrollPhase) { this.regularScroll(state); }
    if (state.navigationTab === this.activeId) {
      this.loading = !!state.loading;
      this.loadProgress = state.loadProgress ?? -1;
      if (state.desktopSite !== undefined) { this.desktopSite = state.desktopSite; }
      if (this.webRefreshing && !this.loading) { this.updateWebPull(); }
    }
    if (state.fullscreenTab === this.activeId) { this.setPageFullscreen(!!state.pageFullscreen, state.fullscreenOrigin); }
    if (state.colorTab === this.activeId) { this.pageColor = state.pageColor ?? -1; }
    if (state.pullTab === this.activeId && !this.pageFullscreen) { this.updateWebPull(state.pullDistance || 0, !!state.pullReload); }
    if (state.shareUrl && state.shareTab === this.activeId) { this.showSystemShare(state.shareUrl, state.shareTitle || ''); }
    if (state.addressUnavailable) { this.showNotice('无法打开此地址或搜索引擎暂不可用'); }
  }

  private presentNativePrivate(state: BrowserState): void {
    const tab = state.tabs[state.active];
    if (!this.privateMode || !tab) { return; }
    this.applyViewportState(() => {
      if (this.activeId !== tab.id) {
        this.dismissSiteDialogs();
        this.updateWebPull();
      }
      this.tabs = state.tabs;
      this.activeId = tab.id;
      this.showStartPage = state.showStartPage ?? this.isStart(tab.url);
      this.currentUrl = this.showStartPage ? '' : tab.url;
      if (!this.editing) { this.address = this.currentUrl; }
      this.pageColor = state.pageColor ?? -1;
      this.back = state.back;
      this.forward = state.forward;
      this.desktopSite = !!state.desktopSite;
      this.loading = !!state.loading;
      this.loadProgress = state.loadProgress ?? -1;
      this.updateNativeTabs();
      if (state.pageFullscreen !== undefined) { this.setPageFullscreen(state.pageFullscreen, state.fullscreenOrigin); }
    });
    if (this.groupId && !this.hubTabs().some((t: PhoneTab) => t.group === this.groupId)) { this.groupId = ''; }
  }

  private privateTabList(): PhoneTab[] {
    if (this.privateWidget) { return this.privateNativeTabs; }
    return this.privateIds.map((id: number): PhoneTab => {
      const page = this.privatePages.get(id)!;
      return { id, title: page.title, url: page.url, group: page.group, groupName: page.groupName, groupColor: page.groupColor };
    });
  }

  private refreshPrivateTabs(): void {
    if (this.privateMode) { this.tabs = this.privateTabList(); }
    if (this.hubPrivate && this.groupId && !this.privateTabList().some((item: PhoneTab) => item.group === this.groupId)) {
      this.groupId = '';
    }
  }

  private presentPrivate(): void {
    if (this.privateWidget) {
      if (this.privateState) { this.presentNativePrivate(this.privateState); }
      return;
    }
    const page = this.privatePages.get(this.activePrivate);
    if (!page || !this.privateMode) { return; }
    this.refreshPrivateTabs();
    if (this.pageFullscreen && (page.id !== this.privateFullscreenTab || page.url === PRIVATE_START)) {
      this.leavePageFullscreen();
      this.endPrivateFullscreen(this.privateFullscreenTab);
    }
    if (this.activeId !== page.id) {
      this.stopPrivateFill();
      this.privateBackgroundIds.clear();
      this.cancelPrivateRepost(this.activeId);
      this.clearPrivateSelection();
    }
    this.activeId = page.id;
    this.showStartPage = page.url === PRIVATE_START;
    this.currentUrl = this.showStartPage ? '' : page.url;
    this.updateNativeTabs();
    this.watchBookmark();
    if (!this.editing) { this.address = this.currentUrl; }
    this.pageColor = -1;
    this.loadProgress = page.progress;
    this.loading = page.progress >= 0;
    this.desktopSite = page.desktop;
    this.back = page.attached && page.controller.accessBackward();
    this.forward = page.attached && page.controller.accessForward();
  }

  private closePrivatePasswordMenu(): void {
    clearTimeout(this.privatePasswordTimer);
    const menu = this.privatePasswordMenu;
    this.privatePasswordMenu = undefined;
    this.privatePasswordUrl = '';
    if (menu) {
      this.privateMore = undefined;
      try { menu.closeContextMenu(); } catch (_) {}
    }
  }

  private clearPrivateSelection(): void {
    this.privateLinkAnswer?.('dismiss');
    this.closePrivatePasswordMenu();
    this.privateMore = undefined;
    this.privateSelectionText = '';
  }

  private privateLinkActive(page: PhonePrivateTab, address: string): boolean {
    if (!this.privateMode || !this.pageVisible || this.privateLocked || !page.attached ||
        page.id !== this.activePrivate || page.id !== this.activeId || this.privatePages.get(page.id) !== page ||
        this.showStartPage || this.tabSheet || this.library || this.editing || this.menuOpen || this.siteSheet ||
        this.privateSheet || this.nativeScene() || page.url !== address) { return false; }
    try { return page.controller.getUrl() === address; } catch (_) { return false; }
  }

  private privateLinkTarget(value: string): string {
    if (!/^https?:\/\//i.test(value)) { return ''; }
    try {
      const parsed = new url.URL(value);
      return parsed.hostname && !parsed.username && !parsed.password ? parsed.href : '';
    } catch (_) { return ''; }
  }

  // Use ArkWeb's filtered link, not the raw href, a DOM probe or the
  // containing image URL. Leave editable fields and non-links to ArkWeb.
  private privateLinkContext(id: number, event: OnContextMenuShowEvent): boolean {
    const source = this.privatePages.get(id);
    if (!source || !this.privateLinkActive(source, source.url) || event.param.isEditable() ||
        event.param.getSelectionText()) { return false; }
    const link = this.privateLinkTarget(event.param.getLinkUrl());
    if (!link) { return false; }
    const origin = source.url;
    const image = event.param.existsImageContents();
    const src = image ? this.privateLinkTarget(event.param.getSourceUrl()) : '';
    const result = event.result;
    this.clearPrivateSelection();
    const actions: PhoneMenuAction[] = [
      { key: 'newLink', label: '' }, { key: 'groupLink', label: '' },
      { key: 'copyLink', label: '复制链接地址' }, { key: 'shareLink', label: '' }
    ];
    if (image) {
      if (src) { actions.push({ key: 'newImage', label: '' }); }
      if (typeof result.saveImage === 'function') { actions.push({ key: 'saveImage', label: '下载图片' }); }
      actions.push({ key: 'copyImage', label: '复制图片' });
      if (src) { actions.push({ key: 'copyImageLink', label: '复制图片地址' }); }
    }
    const model: SiteDialogModel = { id, tab: id, kind: 'pageContext', title: '', body: link, positive: '', actions };
    const answer = (choice: string): void => {
      if (this.privateLinkAnswer !== answer) { return; }
      this.privateLinkAnswer = undefined;
      const dialog = this.privateLinkDialog;
      this.privateLinkDialog = undefined;
      dialog?.close();
      let handled = false;
      try {
        if (!actions.some((item: PhoneMenuAction) => item.key === choice) ||
            !this.privateLinkActive(source, origin)) { return; }
        if (choice === 'newLink' || choice === 'groupLink' || choice === 'newImage') {
          this.openPrivateBackground(source, choice === 'newImage' ? src : link, choice === 'groupLink');
        } else if (choice === 'copyLink' || choice === 'copyImageLink') {
          this.copyAddressLink(choice === 'copyImageLink' ? src : link);
        } else if (choice === 'shareLink') {
          this.showSystemShare(link, '');
        } else if (choice === 'copyImage' || choice === 'saveImage') {
          if (choice === 'copyImage') { result.copyImage(); } else { result.saveImage(); }
          handled = true;
        }
      } catch (_) {
        this.showNotice('无法完成操作，请重试');
      } finally {
        if (!handled && choice !== 'hidden') {
          try { result.closeContextMenu(); } catch (_) {}
        }
      }
    };
    this.privateLinkAnswer = answer;
    this.privateLinkDialog = new CustomDialogController({
      builder: PhoneSiteDialog({ colors: this.colors, model, mode: this.themeMode(), answer }),
      autoCancel: true, customStyle: true, alignment: DialogAlignment.Center,
      cancel: () => answer('dismiss')
    });
    this.privateLinkDialog.open();
    return true;
  }

  // TabModelOrderControllerImpl keeps consecutive background opens together.
  // Clamp a grouped child to the source group, or an independent child to the
  // nearest outer boundary. Opening either must not activate the child.
  private openPrivateBackground(source: PhonePrivateTab, address: string, grouped: boolean): void {
    const index = this.privateIds.indexOf(source.id);
    if (index < 0 || !address) { return; }
    const group = grouped ? source.group || util.generateRandomUUID(true) : undefined;
    let at = index + 1;
    for (let i = this.privateIds.length - 1; i > index; --i) {
      if (this.privateBackgroundIds.has(this.privateIds[i])) { at = i + 1; break; }
    }
    if (grouped) {
      if (!source.group) { source.group = group; }
      let end = index + 1;
      while (end < this.privateIds.length && this.privatePages.get(this.privateIds[end])?.group === group) { end++; }
      at = Math.min(at, end);
    } else if (at < this.privateIds.length) {
      const adjacent = this.privatePages.get(this.privateIds[at])?.group;
      if (adjacent) {
        let start = at;
        let end = at;
        while (start > 0 && this.privatePages.get(this.privateIds[start - 1])?.group === adjacent) { start--; }
        while (end < this.privateIds.length && this.privatePages.get(this.privateIds[end])?.group === adjacent) { end++; }
        at = at - start < end - at ? start : end;
      }
    }
    this.newPrivatePage(group, address, at);
    this.showBackgroundTabToast(grouped, true);
  }

  // Keep ArkWeb's system action for fields outside the paired login flow,
  // including password inputs in a subframe.
  private privatePasswordContext(id: number, event: OnContextMenuShowEvent): boolean {
    if (!this.privateMode || id !== this.activePrivate || this.privateLocked || !this.pageVisible ||
        this.tabSheet || this.library || this.editing || !event.param.isEditable() ||
        event.param.getInputFieldType() !== ContextMenuInputFieldType.Password) { return false; }
    const page = this.privatePages.get(id);
    if (!page?.attached || !page.url.startsWith('https://') || page.controller.getUrl() !== page.url) { return false; }
    this.clearPrivateSelection();
    const actions: PhoneMenuAction[] = [];
    const flags = event.param.getEditStateFlags();
    if (flags & ContextMenuEditStateFlags.CAN_PASTE) {
      actions.push({ key: 'paste', operation: 'paste', label: '粘贴' });
    }
    if (flags & ContextMenuEditStateFlags.CAN_SELECT_ALL) {
      actions.push({ key: 'all', operation: 'all', label: '全选' });
    }
    actions.push({ key: 'vault', operation: 'vault', label: '自动填充' });
    this.privatePasswordUrl = page.url;
    this.privatePasswordMenu = event.result;
    this.privateMore = { id, tab: id, kind: 'textSelection', title: '', positive: '', actions };
    this.privatePasswordTimer = setTimeout(() => this.closePrivatePasswordMenu(), 30000);
    return true;
  }

  private answerPrivateMenu(action: string): void {
    const target = this.privatePasswordMenu;
    const id = this.privateMore?.tab;
    if (!target || id === undefined) { this.clearPrivateSelection(); return; }
    this.privateMore = undefined;
    try {
      const page = this.privatePages.get(id);
      if (!this.privateMode || id !== this.activePrivate || !this.pageVisible || this.privateLocked ||
          this.tabSheet || this.library || this.editing || !page || page.url !== this.privatePasswordUrl ||
          page.controller.getUrl() !== this.privatePasswordUrl) { return; }
      // The system vault applies its own authentication and unlock policy.
      if (action === 'vault') {
        if (this.privateBar && this.privateChannel && this.privateBar.passwordFocused) {
          this.choosePrivatePassword(this.privateChannel, this.privateBar, 'choose');
        } else { target.requestPasswordAutoFill(); }
      }
      if (action === 'paste') { target.paste(); }
      if (action === 'all') { target.selectAll(); }
    } catch (_) {
      this.showNotice('无法完成操作，请重试');
    } finally {
      this.closePrivatePasswordMenu();
    }
  }

  private privateEditMenu(id: number): EditMenuOptions {
    const more = TextMenuItemId.of('chromium.more');
    return {
      onCreateMenu: (items: TextMenuItem[]): TextMenuItem[] => {
        if (deviceInfo.sdkApiVersion < 23) { return items; }
        items = items.filter(item => !item.id.equals(TextMenuItemId.passwordVault) && !item.id.equals(TextMenuItemId.autoFill));
        if (!items.some(item => item.id.equals(TextMenuItemId.COPY))) { return items; }
        const editing = [TextMenuItemId.COPY, TextMenuItemId.CUT, TextMenuItemId.PASTE, TextMenuItemId.SELECT_ALL,
          TextMenuItemId.TRANSLATE];
        const leading = items.filter(item => editing.some(id => id.equals(item.id)));
        leading.push({id: more, content: '更多'});
        return leading.concat(items.filter(item => !editing.some(id => id.equals(item.id)) &&
          ![TextMenuItemId.SEARCH, TextMenuItemId.SHARE, TextMenuItemId.askAI].some(id => id.equals(item.id))));
      },
      onMenuItemClick: (item: TextMenuItem): boolean => {
        if (this.activePrivate !== id || !this.privateMode) { return false; }
        if (item.id.equals(more)) {
          if (this.privateSelectionText) {
            this.privateMore = {id, tab: id, kind: 'textSelection', title: '', positive: '',
              selectedText: this.privateSelectionText, actions: [{key: 'copy', operation: 'copy', label: '复制'}]};
          }
          return false;
        }
        if (item.id.equals(TextMenuItemId.SEARCH) && deviceInfo.sdkApiVersion >= 23) {
          this.searchPrivateSelection(id, this.privateSelectionText);
          return true;
        }
        return false;
      }
    };
  }

  private searchPrivateSelection(id: number, text: string): void {
    if (!this.privateMode || this.activePrivate !== id || !text.trim()) { return; }
    const url = privateSearchDestination(text, this.searchTemplate);
    this.clearPrivateSelection();
    if (url) { this.privateCommand('new', url); }
    else { this.showNotice('当前搜索引擎不可用'); }
  }

  private privateLocation(id: number, url: string): void {
    const page = this.privatePages.get(id);
    if (!page || !url || url === 'about:blank') { return; }
    if (page.nativeUrl && url === page.nativeEntry()) {
      page.showNativePage();
      if (this.activePrivate === id) { this.presentPrivate(); }
      else { this.refreshPrivateTabs(); }
      return;
    }
    if (page.url !== url && this.activePrivate === id) {
      this.stopPrivateFill();
      this.clearPrivateSelection();
    }
    page.url = url;
    if (this.activePrivate === id) { this.presentPrivate(); }
    else { this.refreshPrivateTabs(); }
  }

  private privateLoaded(id: number, url: string): void {
    const page = this.privatePages.get(id);
    if (!page) { return; }
    page.attached = true;
    if (page.pending) {
      const next = page.pending;
      page.pending = '';
      page.loadUrl(next);
      return;
    }
    this.privateLocation(id, url);
    if (this.activePrivate === id) { this.presentPrivate(); }
  }

  private newPrivatePage(group?: string, background: string = '', at: number = -1): void {
    if (this.chromiumPrivate()) {
      if (!this.privateWidget) { this.createPrivateWindow(); }
      else { this.sendPrivate('new'); }
      return;
    }
    if (!this.arkWebInitialized) {
      webview.WebviewController.initializeWebEngine();
      if (typeof webview.WebviewController.setUserAgentClientHintsEnabled === 'function') {
        webview.WebviewController.setUserAgentClientHintsEnabled(true);
      }
      PhonePrivateTab.initializeUserAgents();
      this.arkWebInitialized = true;
    }
    const page = new PhonePrivateTab(this.nextPrivateId++);
    page.desktopForUrl = (address:string):boolean => {
      if (!/^https?:\/\//i.test(address)) { return false; }
      try {
        const host = new url.URL(address).hostname.toLowerCase();
        return this.privateDesktopHosts.get(host) ??
          desktopForHost(this.siteSettings.find((item:SiteSetting) => item.key === 'desktop'),host,this.windowWidth);
      } catch (_) { return false; }
    };
    page.group = group;
    const member = group ? this.privateTabList().find((t: PhoneTab) => t.group === group) : undefined;
    page.groupName = member?.groupName;
    page.groupColor = member?.groupColor;
    this.privatePages.set(page.id, page);
    if (background && at >= 0) {
      page.pending = background;
      page.url = background;
      page.title = this.host(background);
      this.privateBackgroundIds.add(page.id);
      const ids = this.privateIds.slice();
      ids.splice(at, 0, page.id);
      this.privateIds = ids;
      this.refreshPrivateTabs();
      return;
    }
    this.activePrivate = page.id;
    const ids = this.privateIds.slice();
    let insert = ids.length;
    if (group) {
      for (let i = ids.length - 1; i >= 0; --i) {
        if (this.privatePages.get(ids[i])?.group === group) { insert = i + 1; break; }
      }
    }
    ids.splice(insert, 0, page.id);
    this.privateIds = ids;
    this.presentPrivate();
  }

  private endPrivateSession(): void {
    if (this.privateWidget) {
      this.sendPrivate('closePrivate');
      this.privatePending = [];
      this.privateClosing = true;
      return;
    }
    this.collapsedStripGroups = this.collapsedStripGroups.filter((key: string) => !key.startsWith('i:'));
    this.stopPrivateFill();
    this.privateLocked = false;
    this.clearPrivateSelection();
    this.endingPrivateSession = true;
    if (this.groupPrompt?.priv) { this.groupPrompt = undefined; }
    if (this.groupPicker?.priv) { this.groupPicker = undefined; }
    this.privateIds = [];
    this.privateBackgroundIds.clear();
    this.privatePages.clear();
    this.privateDesktopHosts.clear();
    this.activePrivate = -1;
    this.finishPrivateSession();
  }

  private finishPrivateSession(): void {
    if (!this.endingPrivateSession || this.mountedPrivatePages.size) { return; }
    // The system's incognito store outlives individual Web components.
    webview.WebCookieManager.clearAllCookiesSync(true);
    webview.WebStorage.deleteAllData(true);
    webview.WebviewController.removeAllCache(false);
    webview.GeolocationPermissions.deleteAllGeolocation(true);
    this.endingPrivateSession = false;
  }

  private closePrivatePage(id: number): void {
    if (this.privateWidget) { this.sendPrivate('close', String(id)); return; }
    const index = this.privateIds.indexOf(id);
    if (index < 0) { return; }
    this.privateIds = this.privateIds.filter((key: number) => key !== id);
    this.cancelPrivateRepost(id);
    this.privateBackgroundIds.delete(id);
    this.privatePages.delete(id);
    if (!this.privatePages.size) { this.privateDesktopHosts.clear(); }
    if (this.activePrivate === id) {
      this.activePrivate = this.privateIds[Math.min(index, this.privateIds.length - 1)] ?? -1;
    }
    if (!this.privateIds.length) {
      this.endPrivateSession();
      this.hubPrivate = false;
      this.groupId = '';
      if (this.privateMode) { this.changeModel(false, this.tabSheet ? 'tabs' : 'page'); }
      return;
    }
    this.presentPrivate();
  }

  private pageCommand(command: string, value: string = ''): void {
    if (command === 'groupTabs') {
      this.chooseGroup(JSON.parse(value) as number[], this.privateMode);
    } else if (this.privateMode) { this.privateCommand(command, value); }
    else { this.send(command, value); }
  }

  private privateCommand(command: string, value: string): void {
    if (this.chromiumPrivate()) {
      if (command === 'submit') {
        value = privateDestination(value, this.searchTemplate);
        if (!value) { this.showNotice('无法打开此地址或搜索引擎暂不可用'); return; }
        command = 'open';
      }
      this.sendPrivate(command === 'findNext' ? 'find' : command, value);
      return;
    }
    if (command === 'new' || command === 'newGroup' || command === 'newInGroup') {
      const group = command === 'newGroup' ? util.generateRandomUUID(true) :
        command === 'newInGroup' ? (JSON.parse(value) as GroupParams).group : undefined;
      this.newPrivatePage(group);
      if (command === 'newGroup' && group) {
        const page = this.privatePages.get(this.activePrivate);
        if (page && value) { page.groupColor = (JSON.parse(value) as GroupParams).color; }
        this.refreshPrivateTabs();
        this.createdGroup(group, true);
      }
      if (command === 'new' && value) { this.privateCommand('open', value); }
      return;
    }
    if (command === 'select') {
      if (this.privatePages.has(Number(value))) { this.activePrivate = Number(value); this.presentPrivate(); }
      return;
    }
    if (command === 'close') { this.closePrivatePage(Number(value)); return; }
    if (command === 'groupTabs' || command === 'ungroup' || command === 'ungroupAll' || command === 'nameGroup') {
      this.privateGroupCommand(command, value);
      return;
    }
    const page = this.privatePages.get(this.activePrivate);
    if (!page) { return; }
    if (command === 'open' || command === 'submit') {
      const dest = command === 'submit' ? privateDestination(value, this.searchTemplate) : value;
      // Keep this entry in the private controller's own back/forward list.
      // Never send it to the regular tab model or load chrome:// in Web.
      if (command === 'open' && nativeTabScene(dest, true)) {
        page.nativeUrl = dest;
        page.showNativePage();
        this.presentPrivate();
        if (page.attached) { page.loadUrl(page.nativeEntry()); } else { page.pending = page.nativeEntry(); }
        return;
      }
      if (!/^https?:\/\//i.test(dest) && dest !== PRIVATE_START) {
        this.showNotice('无法打开此地址或搜索引擎暂不可用');
        return;
      }
      page.url = dest;
      page.title = dest === PRIVATE_START ? '新的无痕式标签页' : this.host(dest);
      this.presentPrivate();
      if (page.attached) { page.loadUrl(dest); } else { page.pending = dest; }
      return;
    }
    if (command === 'systemBack' && (!page.attached || !page.controller.accessBackward())) {
      this.closePrivatePage(page.id);
      return;
    }
    if (!page.attached) { return; }
    const controller = page.controller;
    if (command === 'back' || command === 'systemBack') { controller.backward(); }
    else if (command === 'forward') { controller.forward(); }
    else if (command === 'reload') { controller.refresh(); }
    else if (command === 'stop') { controller.stop(); }
    else if (command === 'find') { if (value) { controller.searchAllAsync(value); } else { controller.clearMatches(); } }
    else if (command === 'findPrevious' || command === 'findNext') { controller.searchNext(command === 'findNext'); }
    else if (command === 'endFind') { controller.clearMatches(); }
    else if (command === 'desktopSite') {
      const host = new url.URL(page.url).hostname.toLowerCase();
      this.privateDesktopHosts.set(host, value === 'true');
      page.requestDesktopSite(value === 'true');
      this.presentPrivate();
    }
  }

  private switchMode(toPrivate: boolean): void {
    this.changeModel(toPrivate, 'new');
  }

  private dismissPageAction(): void {
    clearTimeout(this.pageActionExpiry);
    this.pageActionMessage = '';
    this.pageActionButton = '';
    this.downloadId = '';
    this.downloadDetail = '';
  }

  private showPageAction(message: string, button: string, detail: string = '', id: string = ''): void {
    this.dismissPageAction();
    if (!this.pageVisible || this.privateMode || this.showingScene('downloads')) { return; }
    // The banner's own timer only runs while mounted. Do not replay a hidden
    // completion when a menu, the tab switcher or another page closes later.
    this.pageActionExpiry = setTimeout(() => this.dismissPageAction(), this.topMessageTimeout(6000));
    this.downloadDetail = detail;
    this.downloadId = id;
    this.pageActionButton = button;
    this.pageActionMessage = message;
    ++this.feedbackSequence;
  }

  private editSavedBookmark(bookmark: LibraryRow): void {
    this.dismissPageAction();
    clearTimeout(this.bookmarkTimer);
    this.bookmarkSheet = false;
    this.bookmarkToEdit = bookmark;
    this.action('open', 'chrome://bookmarks/');
  }

  private holdBookmarkSheet(held: boolean): void {
    clearTimeout(this.bookmarkTimer);
    if (!held && this.bookmarkSheet && !accessibility.isOpenAccessibilitySync()) {
      this.bookmarkTimer = setTimeout(() => { this.bookmarkSheet = false; }, 10000);
    }
  }

  private searchHint(): string {
    return this.engine ? '在 ' + this.engine + ' 中搜索或输入网址' : '搜索或输入网址';
  }

  private canSearchHome(request: HomeSearchRequest): boolean {
    return this.pageVisible && (this.showStartPage || this.editing) && !this.privateMode && !this.tabSheet && !this.library &&
      request.tab === this.activeId && request.provider === this.selectedEngineId && this.navigationReady();
  }

  // The cached home UI can be visible before the engine and restored tab arrive.
  private runHomeAction(run: () => void): void {
    const engine = this.engine;
    this.pendingHomeAction = () => {
      if (this.pageVisible && this.showStartPage && !this.privateMode && !this.tabSheet && !this.library &&
          !this.editing && !this.menuOpen && !this.signinStage && this.engine === engine) { run(); }
    };
    this.flushHomeAction();
  }

  private flushHomeAction(): void {
    if (!this.pendingHomeAction || this.awaitingRestore || !this.selectedEngineId || this.activeId < 0) { return; }
    const run = this.pendingHomeAction;
    this.pendingHomeAction = undefined;
    run();
  }

  private async chooseSearchImage(kind: ImageSourceKind): Promise<void> {
    if (this.selectingImage || !this.homeProvider.images) { return; }
    const tab = this.activeId;
    const provider = this.selectedEngineId;
    this.selectingImage = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const uri = await pickSearchImage(context, kind);
      if (!uri) { return; }
      const preview = await prepareSearchImage(uri, provider, tab);
      if (!this.canSearchHome(preview) || !this.homeProvider.images) { return; }
      this.searchImage = preview;
      if (!this.editing) { this.editAddress(); }
      else { this.suggestions = []; this.send('suggest', ''); }
    } catch (error) {
      if ((error as BusinessError).code !== 13900042) { this.showNotice('无法打开图片'); }
    } finally { this.selectingImage = false; }
  }

  private submitSearchImage(): void {
    const request = this.searchImage;
    if (!request || !this.canSearchHome(request)) { return; }
    request.query = this.address.trim();
    this.action('homeImage', JSON.stringify(request));
  }

  private async startVoiceSearch(): Promise<void> {
    const request: HomeSearchRequest = { tab: this.activeId, provider: this.selectedEngineId };
    try {
      if (!await allowVoiceSearch(this.getUIContext().getHostContext() as common.UIAbilityContext)) {
        this.showNotice('请允许 Chromium 使用麦克风');
        return;
      }
      if (this.canSearchHome(request)) { this.voiceRequest = request; }
    } catch { this.showNotice('无法使用麦克风'); }
  }

  private submitVoiceSearch(query: string): void {
    const request = this.voiceRequest;
    this.voiceRequest = undefined;
    if (!request || !this.canSearchHome(request)) { return; }
    request.query = query;
    this.action('homeVoice', JSON.stringify(request));
  }

  private openHomeAI(): void {
    const request: HomeSearchRequest = { tab: this.activeId, provider: this.selectedEngineId };
    if (this.canSearchHome(request)) { this.action('homeAI', JSON.stringify(request)); }
  }

  // Chromium owns overscroll, cancellation, POST confirmation and the reload.
  // Only its release acknowledgement starts the native loading animation.
  private updateWebPull(distance: number = 0, reload: boolean = false): void {
    clearTimeout(this.webRefreshTimer);
    this.pullDistance = distance;
    this.webRefreshing = reload;
    if ((distance > 0 || reload) && (this.controls.hidden || this.controls.animating)) { this.revealControls(); }
    if (!reload) { return; }
    this.webRefreshSettled = false;
    const minimum = 350;
    this.webRefreshTimer = setTimeout(() => {
      if (!this.loading) { this.updateWebPull(); return; }
      // Navigation normally ends the animation. Bound it even for stalled pages.
      this.webRefreshSettled = true;
      this.webRefreshTimer = setTimeout(() => this.updateWebPull(), 10000 - minimum);
    }, minimum);
  }

  private endHomePull(): void {
    clearTimeout(this.homePullTimer);
    this.homePullTab = -1;
    this.homePullRequest = 0;
    this.homePullLogo = 0;
  }

  private pullingHome(): boolean {
    return this.activeId >= 0 && (this.homePullTab === this.activeId ||
      (this.homePullLogo > 0 && this.homePullLogo === this.doodleRequest && this.doodleTab === this.activeId) ||
      (this.homePullRequest > 0 && this.homePullRequest === this.discoverRequest && this.discoverTab === this.activeId));
  }

  private refreshHome(): void {
    if (this.pullingHome() || !this.pageVisible || !this.showStartPage || this.activeId < 0 || this.privateMode ||
        this.awaitingRestore || this.tabSheet || this.library || this.signinStage || this.editing) { return; }
    // Like FeedSurfaceMediator.manualRefresh, only refresh an available stream.
    // Keep local tiles usable without Discover, a network or a signed-in account.
    this.endHomePull();
    this.homePullTab = this.activeId;
    this.homePullTimer = setTimeout(() => { this.homePullTab = -1; }, 350);
    this.send('topsites');
    this.refreshHomeTheme();
    if (!this.selectedEngineId && !this.canShowDiscover()) { this.send('engines'); }
    this.requestProviderLogo(true);
    this.homePullLogo = this.doodleRequest;
    this.requestDiscover(true);
    this.homePullRequest = this.discoverRequest;
  }

  private discoverChanged(): void {
    this.clearDiscover(false);
    this.invalidateHomePreviews();
    this.requestDiscover();
  }

  private cancelDiscover(): void {
    clearTimeout(this.discoverTimer);
    this.discoverTab = -1;
    if (this.discoverRequest) {
      this.discoverRequest = 0;
      this.send('discover', '0');
    }
  }

  private clearDiscover(invalidate: boolean = true): void {
    this.cancelDiscover();
    this.discoverNext = 0;
    this.discoverStatus = '';
    if (this.discoverCards.length) {
      this.discoverCards = [];
      if (invalidate) { this.invalidateHomePreviews(); }
    }
  }

  private canShowDiscover(): boolean {
    return this.discoverEnabled && this.homeProvider.google && this.showStartPage &&
      !this.privateMode && !this.awaitingRestore && this.activeId >= 0;
  }

  private canRequestDiscover(): boolean {
    return this.canShowDiscover() && this.pageVisible && !this.tabSheet && !this.library && !this.signinStage;
  }

  private requestDiscover(force: boolean = false): void {
    if (this.discoverTab >= 0 && this.discoverTab !== this.activeId) { this.cancelDiscover(); }
    if (!this.canRequestDiscover() || this.discoverRequest ||
        ((!force || this.discoverStatus === 'throttled') && Date.now() < this.discoverNext)) { return; }
    // The first state snapshot can race browser registration. Re-read missing
    // local state once per tab, and let either reply resume the request.
    if (!this.selectedEngineId || this.account.status === 'loading') {
      if (this.discoverTab === this.activeId && !force) { return; }
      this.discoverTab = this.activeId;
      clearTimeout(this.discoverTimer);
      if (force) { this.checkDiscoverContext(); }
      else { this.discoverTimer = setTimeout(() => this.checkDiscoverContext(), 1000); }
      return;
    }
    clearTimeout(this.discoverTimer);
    this.discoverRetries = 0;
    this.discoverTab = this.activeId;
    this.discoverRequest = ++nextDiscoverRequest;
    this.sendDiscover(this.discoverRequest);
  }

  private checkDiscoverContext(): void {
    if (!this.canRequestDiscover() || this.discoverTab !== this.activeId) {
      this.discoverTab = -1;
      return;
    }
    this.discoverStatus = 'pending';
    if (!this.selectedEngineId) { this.send('engines'); }
    if (this.account.status === 'loading') { this.send('account'); }
  }

  private sendDiscover(request: number): void {
    if (request !== this.discoverRequest) { return; }
    if (!this.canRequestDiscover() || this.discoverTab !== this.activeId) {
      this.cancelDiscover();
      return;
    }
    // Arm before dispatch. Only an actual request or a scheduled retry owns
    // the loading indicator, never a freshness or rate-limit timestamp.
    this.discoverTimer = setTimeout(() => {
      if (this.discoverRequest !== request) { return; }
      this.receiveDiscover(request, [], 'network');
      this.send('discover', '0');
    }, 23000);
    try {
      this.send('discover', request.toString());
    } catch {
      this.receiveDiscover(request, [], 'network');
    }
  }

  private receiveDiscover(request: number, cards: DiscoverCard[], status: string = 'ok'): void {
    if (!request || request !== this.discoverRequest) { return; }
    clearTimeout(this.discoverTimer);
    if (!this.canShowDiscover() || !this.pageVisible || this.discoverTab !== this.activeId) {
      this.discoverRequest = 0;
      this.discoverTab = -1;
      return;
    }
    // The visible NTP can precede the committed navigation. A cooldown alone
    // never wakes an idle tab. Retry only this refresh, with distinct IDs.
    if (status === 'pending' && this.discoverRetries < 3) {
      const delay = 350 * Math.pow(2, this.discoverRetries++);
      const retry = ++nextDiscoverRequest;
      this.discoverRequest = retry;
      if (this.homePullRequest === request) { this.homePullRequest = retry; }
      this.discoverTimer = setTimeout(() => this.sendDiscover(retry), delay);
      return;
    }
    this.discoverRequest = 0;
    this.discoverTab = -1;
    this.discoverStatus = status;
    const delay = cards.length || status === 'throttled' ? 900000 : 120000;
    this.discoverNext = Date.now() + delay;
    if (this.discoverCards.length && ['pending', 'network', 'throttled'].includes(status)) { return; }
    this.discoverCards = cards;
    this.refreshHomePreview();
  }

  private requestProviderLogo(force: boolean = false): void {
    if (!this.pageVisible || !this.showStartPage || this.privateMode || !this.homeProvider.hasLogo ||
        !this.selectedEngineId || this.activeId < 0 ||
        (this.doodleTab === this.activeId && (!force || this.doodleRequest > 0))) { return; }
    this.doodleTab = this.activeId;
    // Revalidate on a manual pull without flashing back to the bundled logo.
    if (this.doodle.light && Date.now() < this.doodleValidUntil) {
      if (!force) { return; }
    } else {
      this.animatedLogo = '';
      this.doodle = {};
    }
    const request = ++nextDoodleRequest;
    this.doodleRequest = request;
    clearTimeout(this.doodleTimer);
    this.doodleTimer = setTimeout(() => this.receiveDoodle({ request: request, status: 'failed' }), 10000);
    // Google already has a bundled logo while its Doodle is in flight.
    if (!this.homeProvider.google && !this.doodle.light) { this.logoProgress.start(); }
    this.send('doodle', request.toString());
  }

  private resetDoodle(): void {
    clearTimeout(this.doodleTimer);
    this.logoProgress.cancel();
    this.animatedLogo = '';
    this.doodleRequest = 0;
    this.doodleTab = -1;
    this.doodleValidUntil = 0;
    this.doodle = {};
  }

  private receiveDoodle(reply: DoodleReply): void {
    if (!this.homeProvider.hasLogo || !reply.request || reply.request !== this.doodleRequest) { return; }
    if (reply.status === 'cached' && this.doodle.light && Date.now() < this.doodleValidUntil) { return; }
    if (reply.light || reply.status === 'empty') { this.animatedLogo = ''; }
    if (reply.light) { this.doodle = reply; }
    // A fingerprint match refreshes the expiry without resending image bytes.
    if (reply.light || (reply.status === 'unchanged' && this.doodle.light && reply.expires)) {
      this.doodleValidUntil = Math.min(Date.now() + 3600000, reply.expires || Number.MAX_SAFE_INTEGER);
    } else if (reply.status === 'empty') {
      this.doodle = {};
      this.doodleValidUntil = 0;
    }
    if (reply.status !== 'cached') {
      clearTimeout(this.doodleTimer);
      this.doodleRequest = 0;
    }
    if (this.doodle.light) { this.logoProgress.finish(); }
    else if (!this.doodleRequest) { this.logoProgress.cancel(); }
    if (reply.light || reply.status === 'empty' || (!this.homeProvider.google && !this.doodle.light)) {
      this.refreshHomePreview();
    }
  }

  private changeModel(toPrivate: boolean, route: string, discardPrivate: boolean = false,
                      selectingTab: boolean = false): void {
    if (toPrivate && (!this.processMode || this.privateClosing)) { return; }
    const regularSelection = selectingTab && !toPrivate && !this.privateMode;
    const switching = toPrivate !== this.privateMode && this.chromiumPrivate();
    if (toPrivate) {
      if (this.paint) { this.clearPaint(); this.restoringWebPage = false; }
      this.cancelDiscover(); this.clearSnackbars('tabs');
    }
    if (toPrivate !== this.privateMode) {
      this.resetToolbarSwipe();
      this.resetImagePreview();
      if (this.leavePageFullscreen()) {
        if (this.privateMode && !this.privateWidget) { this.endPrivateFullscreen(this.privateFullscreenTab); }
        this.setPageFullscreen(false);
      }
      this.visitedManagers.clear();
      this.clearPrivateSelection();
      this.dismissSiteDialogs();
    }
    if (this.largeScreen && this.tabSheet && route === 'new') { this.animateTab(false); }
    else if (route !== 'page' || (toPrivate !== this.privateMode && !this.hubFlying)) { this.resetTabMotion(); }
    this.library = '';
    this.menuOpen = false;
    this.stopEditing();
    if (this.finding) { this.endFind(); }
    this.updateWebPull();
    this.translationPhase = '';
    this.hubSearchRun++;
    this.hubSearchOpen = false;
    this.tabQuery = '';
    this.dismissPageAction();
    this.zoomPanel = false;
    this.stopPrivateFill();
    if (switching) {
      this.lastToolbarInset = '';
      if (toPrivate) { this.send('phoneSurface', 'hide'); }
      else { this.sendPrivate('phoneSurface', 'hide'); }
    }
    this.privateMode = toPrivate;
    this.hubPrivate = toPrivate;
    this.tabSheet = route === 'tabs' || route === 'groups';
    this.groupsPane = route === 'groups';
    if (switching) {
      if (!toPrivate) { this.send('phoneSurface', 'show'); }
      else if (this.privateWidget) { this.sendPrivate('phoneSurface', 'show'); this.sendPrivate('state'); }
    }
    if (discardPrivate) { this.endPrivateSession(); }
    if (toPrivate) {
      if (route === 'new' || this.activePrivate < 0) { this.newPrivatePage(); }
      else { this.presentPrivate(); }
    } else if (!regularSelection) {
      // Selecting within the regular grid already requests the new model.
      // Do not refresh the outgoing tab or request its state ahead of select.
      this.ensureThemeColors();
      this.requestProviderLogo();
      // The outgoing ID belongs to the private model. Restore the regular
      // toolbar, but keep the chosen tile until select publishes its model.
      if (this.regularState) { this.presentRegular(this.regularState, selectingTab); }
      if (route === 'new') { this.send('new'); } else if (!selectingTab) { this.send('state'); }
    }
    this.syncBarColors();
  }

  @Builder
  privateInfoList(heading: Resource, entries: Resource[]) {
    Column() {
      Text(heading).fontSize(14).lineHeight(22).fontWeight(FontWeight.Medium)
        .fontColor(this.colors.ink)
      ForEach(entries, (entry: Resource) => {
        Row({ space: 8 }) {
          Text('•').fontSize(14).lineHeight(22).fontColor(this.colors.subtle).accessibilityLevel('no')
          Text(entry).fontSize(14).lineHeight(22).fontColor(this.colors.subtle).layoutWeight(1)
        }.alignItems(VerticalAlign.Top).padding({ left: 8 })
      }, (entry: Resource) => String(entry.id))
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder
  privateStartPage() {
    Column() {
      Blank().height(this.toolbarTop() + 56).flexGrow(0)
      PhonePageScroll({ content: this.privateHomeContent.bind(this), backToTop: this.tabCanReturnToTop() })
        .width('100%').layoutWeight(1)
    }.width('100%').height('100%').backgroundColor(this.colors.ntp)
  }

  @Builder
  privateHomeContent() {
    Column({ space: 18 }) {
      this.icon(() => $r('app.media.phone_menu_incognito'), this.largeScreen ? 120 : 72)
      Text($r('app.string.incognito_title')).fontSize(24).fontColor(this.colors.ink)
      Text($r('app.string.incognito_subtitle')).fontSize(14).lineHeight(22).fontColor(this.colors.subtle)
      this.privateInfoList($r('app.string.incognito_not_saved'), [$r('app.string.incognito_history'),
        $r('app.string.incognito_site_data'), $r('app.string.incognito_forms')])
      this.privateInfoList($r('app.string.incognito_visible'), [$r('app.string.incognito_sites'),
        $r('app.string.incognito_employer'), $r('app.string.incognito_provider')])
      Button($r('app.string.incognito_learn_more')).height(48).padding(0).backgroundColor(Color.Transparent)
        .fontColor(this.colors.accent).onClick(() => this.action('open', 'https://support.google.com/chrome/?p=incognito'))
    }.width('100%').constraintSize({ maxWidth: 600 }).alignItems(HorizontalAlign.Start)
      .padding({ left: 24, right: 24, top: 24, bottom: 24 + this.bottomInset })
  }

  @Builder
  homeAction(source: Resource, label: string, click: () => void, customIcon: string = '') {
    Button({type: ButtonType.Capsule}) {
      Row({space: 8}) {
        if (customIcon) {
          Image(customIcon).width(20).height(20).alt(source).objectFit(ImageFit.Contain)
        } else { Image(source).width(20).height(20).fillColor(this.homeSearchInk()) }
        Text(label).fontColor(this.homeSearchInk()).fontSize(14).maxLines(1)
          .textOverflow({overflow:TextOverflow.Ellipsis}).flexShrink(1)
      }
    }.height(this.largeScreen ? 48 : 44).layoutWeight(1).padding({left:8,right:8}).backgroundColor(this.ntpAccent()).accessibilityText(label).onClick(click)
  }

  @Builder
  shortcutMenu(site: FrequentSite) {
    Menu() {
      MenuItem({content: '在新标签页中打开'}).onClick(() => this.action('new', site.url))
      MenuItem({content: '移除'}).onClick(() => {
        const saved: FrequentSite[] = JSON.parse(this.savedShortcuts) as FrequentSite[];
        this.savedShortcuts = JSON.stringify(saved.filter((item: FrequentSite) => item.url !== site.url));
        this.sites = this.sites.filter((item: FrequentSite) => item.url !== site.url);
        if (this.defaultTiles.some((tile: FrequentSite) => tile.url === site.url)) {
          const hidden: string[] = JSON.parse(this.dismissedTiles) as string[];
          if (!hidden.includes(site.url)) { this.dismissedTiles = JSON.stringify(hidden.concat([site.url])); }
        }
        this.send('hideShortcut', site.url);
      })
    }
  }

  private resetWallpaperColors(replacing: boolean = false): void {
    clearTimeout(this.paletteTimer);
    this.paletteRequest.clear();
    this.paletteRetries = 0;
    // Retain the last good colors only as a visual fallback. Never cache
    // them for the new source or let them suppress its sampling request.
    this.previousWallpaperColors = replacing ? this.wallpaperPalette?.colors ?? this.previousWallpaperColors : undefined;
    this.wallpaperPalette = undefined;
    if (!replacing) { this.savedPalette = ''; }
  }

  private receivePalette(id: number, colors?: WallpaperColors): void {
    const source = this.activeThemeSource();
    if (!this.paletteRequest.matches(id, source)) { return; }
    if (!colors || !validWallpaperColors(colors)) {
      this.retryPalette(id);
      return;
    }
    clearTimeout(this.paletteTimer);
    this.paletteRequest.finish(id);
    this.paletteRetries = 0;
    const palette: WallpaperPalette = { source, colors, sampled: true };
    this.previousWallpaperColors = undefined;
    this.wallpaperPalette = palette;
    this.savedPalette = JSON.stringify(palette);
    console.info('PhonePalette applied ' + (this.backgroundName ? 'photo' : this.homeTheme.url ? 'collection' : 'preset'));
  }

  private retryPalette(id: number): void {
    const source = this.activeThemeSource();
    if (!this.paletteRequest.matches(id, source)) { return; }
    clearTimeout(this.paletteTimer);
    this.paletteRequest.finish(id);
    if (!this.pageVisible || this.privateMode || this.paletteRetries >= 2) { return; }
    ++this.paletteRetries;
    this.paletteTimer = setTimeout(() => {
      if (source === this.activeThemeSource()) { this.ensureThemeColors(); }
    }, this.paletteRetries === 1 ? 500 : 2500);
  }

  private async ensureThemeColors(): Promise<void> {
    if (!this.widget || !this.regularTabs.length || this.privateMode || !this.pageVisible) { return; }
    const source = this.activeThemeSource();
    const wallpaper = this.homeWallpaperSource();
    // Upgrade legacy component snapshots once. A restored web tab might never
    // mount the new tab page, so don't wait for Image.onComplete.
    if (!source || (this.wallpaperPalette?.source === source && (!wallpaper || this.wallpaperPalette.sampled))) {
      return;
    }
    const id = this.paletteRequest.start(source);
    if (!id) { return; }
    clearTimeout(this.paletteTimer);
    this.paletteTimer = setTimeout(() => this.retryPalette(id), 12000);
    try {
      if (wallpaper) {
        const pixels = await this.readWallpaper(wallpaper, id);
        if (!this.paletteRequest.matches(id, this.activeThemeSource())) { return; }
        const rgba = await new util.Base64Helper().encodeToString(pixels);
        if (!this.paletteRequest.matches(id, this.activeThemeSource())) { return; }
        this.send('themePalette', JSON.stringify({ id, rgba }));
        return;
      }
      const preset = PALETTES.find((item: Palette) => item.name === this.colorName);
      const resources = this.getUIContext().getHostContext()?.resourceManager;
      if (!preset || !resources) { this.retryPalette(id); return; }
      // Android resolves the primary resource separately in day and night mode.
      const light = resources.getConfigurationSync();
      light.colorMode = resourceManager.ColorMode.LIGHT;
      const lightSeed = resources.getOverrideResourceManager(light).getColorSync(preset.primary.id) & 0xFFFFFF;
      const dark = resources.getConfigurationSync();
      dark.colorMode = resourceManager.ColorMode.DARK;
      const darkSeed = resources.getOverrideResourceManager(dark).getColorSync(preset.primary.id) & 0xFFFFFF;
      this.send('themePalette', JSON.stringify({ id, lightSeed, darkSeed }));
    } catch {
      this.retryPalette(id);
    }
  }

  private async readWallpaper(source: string, id: number): Promise<Uint8Array> {
    try {
      if (this.backgroundName) {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        return await samplePhoto(context.filesDir + '/' + this.backgroundName);
      }
      return await sampleBackdrop(source);
    } catch {
      // Offline, ArkUI may still have the full image cached. Capture just
      // that node, with room for pixel rounding on fractional display scales.
      if (!this.paletteRequest.matches(id, this.homeWallpaperSource()) ||
          this.privateMode || this.paintedWallpaper !== source) {
        throw new Error('Wallpaper not ready');
      }
      const ui = this.getUIContext();
      const size = ui.getComponentUtils().getRectangleById('phoneWallpaperImage').size;
      if (size.width <= 0 || size.height <= 0) { throw new Error('Wallpaper not laid out'); }
      const scale = Math.min(1, 96 / Math.max(size.width, size.height));
      const map = await ui.getComponentSnapshot().get('phoneWallpaperImage', { scale, waitUntilRenderFinished: true });
      try {
        return await wallpaperPixels(map);
      } finally {
        await map.release();
      }
    }
  }

  // Android computes the center-crop matrix from the full window. On
  // tablets the FeedSurface starts below the system inset and tab strip,
  // with the toolbar drawn over it. Phones keep the immersive origin.
  private wallpaperTop(): number {
    return this.largeScreen ? this.toolbarTop() : 0;
  }

  @Builder
  homeWallpaper(source: string) {
    Image(source).id('phoneWallpaperImage').width('100%').height('100%').objectFit(ImageFit.Cover)
      .accessibilityLevel('no').hitTestBehavior(HitTestMode.None)
      .onComplete((event) => {
        if (event?.loadingStatus === 1 && source === this.homeWallpaperSource()) {
          this.paintedWallpaper = source;
          this.ensureThemeColors();
        }
      })
      .onError(() => { if (this.paintedWallpaper === source) { this.paintedWallpaper = ''; } })
      .onDisAppear(() => { if (this.paintedWallpaper === source) { this.paintedWallpaper = ''; } })
    if (this.paintedWallpaper === source) {
      // Android's ntp_customized_background_image_gradient_overlay spans the top 120 dp.
      Column().width('100%').height(120).linearGradient({ direction: GradientDirection.Bottom,
        colors: [['#4D000000', 0], ['#1A000000', 0.5], ['#00000000', 1]] })
        .accessibilityLevel('no').hitTestBehavior(HitTestMode.None)
    }
  }

  private ntpInset(): number {
    const available = this.landscape && !this.largeScreen ? this.windowHeight - this.toolbarTop() - 56 : 0;
    return homeSideInset(this.largeScreen, this.windowWidth, available);
  }

  private ntpSearchWidth(): Length {
    if (!this.windowWidth) { return '100%'; }
    return homeSearchWidth(this.largeScreen, this.windowWidth, this.ntpInset());
  }

  private shortcutLayout(count: number = 0): HomeTileLayout {
    const width = homeSearchWidth(this.largeScreen, this.windowWidth, this.ntpInset());
    return homeTileLayout(this.largeScreen, this.landscape, this.windowWidth, this.windowHeight,
      width, count);
  }

  private hasLogoArea(): boolean {
    return this.homeProvider.google || !!this.doodle.light || (this.homeProvider.hasLogo && this.doodleRequest > 0);
  }

  private waitingForLogo(): boolean {
    return this.showingLogoProgress || (!this.homeProvider.google && !this.doodle.light && this.doodleRequest > 0);
  }

  private ntpHeaderOpacity(): number {
    if (!this.largeScreen || !this.hasLogoArea()) { return 1; }
    const top = 56 + this.logoMargin() + this.ntpLogoHeight() + 20;
    return homeHeaderAlpha(this.ntpScrollY, top, this.stripHeight());
  }

  private ntpLogoHeight(): number {
    if (this.doodle.light || (!this.homeProvider.google && this.doodleRequest)) {
      return this.largeScreen ? (this.windowWidth < WIDE_CONTENT_WIDTH ? 84 : 104) : 76;
    }
    return this.largeScreen ? 72 : 48;
  }

  @Builder
  startPage() {
    Stack({alignContent: Alignment.Top}) {
      if (this.backgroundName || this.homeTheme.url) {
        Stack({ alignContent: Alignment.Top }) {
          Stack({ alignContent: Alignment.Top }) {
            ForEach([this.homeWallpaperSource()], (source: string) => {
              this.homeWallpaper(source)
            }, (source: string) => source)
          }.width('100%').height('100%').translate({ y: this.wallpaperTop() })
        }.width('100%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
      }
      Column() {
        PhonePageScroll({ bar: BarState.Off, endInset: this.bottomInset, content: this.homeContent.bind(this),
          scroller: this.ntpScroller, backToTop: this.tabCanReturnToTop(), didScroll: () => {
            // Avoid invalidating the header on every frame deep in Discover.
            this.ntpScrollY = Math.min(300, this.ntpScroller.currentOffset()?.yOffset ?? 0);
          },
          refreshEnabled: true, refreshing: this.pullingHome(), refresh: () => this.refreshHome() })
      }.id('phoneNtpSurface').onDisAppear(() => { this.ntpScrollY = 0; this.endHomePull(); }).width('100%').height('100%').padding({ top: this.toolbarTop() + 56 })
        .backgroundColor((this.backgroundName || this.homeTheme.url) ? Color.Transparent : this.ntpSurface())
      if (this.largeScreen && this.ntpInset() >= 72) {
        Button({type:ButtonType.Circle}) {
          Image($r('app.media.phone_menu_customize')).width(24).height(24)
            .fillColor(this.homeWallpaperSource() ? Color.White : this.homeSearchInk())
        }.id('phoneEditNtp').width(40).height(40).padding(0)
          .backgroundColor(this.homeWallpaperSource() ? '#991B1B1F' : this.ntpAccent())
          .position({right:16, bottom:16 + this.bottomInset}).accessibilityText('自定义新标签页')
          .onClick(() => this.openExtra('自定义新标签页'))
      }
    }.id('phoneRegularHome').width('100%').height('100%').backgroundColor(this.ntpSurface())
  }

  private providerLogo(): ResourceStr {
    if (this.animatedLogo) { return this.animatedLogo; }
    if (this.doodle.light) {
      return this.darkArtwork() && this.doodle.dark ? this.doodle.dark : this.doodle.light;
    }
    return $r('app.media.phone_search_logo');
  }

  private logoMargin(): number {
    if (this.largeScreen) { return 64; }
    if (this.homeProvider.google && this.doodle.light) { return this.landscape ? 8 : 20; }
    return this.landscape ? 12 : 32;
  }

  private activateLogo(): void {
    const animation = this.darkArtwork() && this.doodle.darkAnimated ? this.doodle.darkAnimated : this.doodle.animated;
    if (animation && !this.animatedLogo) { this.animatedLogo = animation; }
    else if (this.doodle.url) { this.action('open', this.doodle.url); }
  }

  @Builder
  homeSearchBox() {
    Row() {
      if (this.homeProvider.images) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.homeSearchInk())
        }
          .width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('添加图片')
          .bindMenu([
            { value: '相机', icon: $r('app.media.phone_permission_camera'), action: () => this.runHomeAction(() => this.chooseSearchImage('camera')) },
            { value: '照片', icon: $r('app.media.phone_dl_image'), action: () => this.runHomeAction(() => this.chooseSearchImage('gallery')) },
            { value: '文件', icon: $r('app.media.phone_dl_file'), action: () => this.runHomeAction(() => this.chooseSearchImage('file')) }
          ], menuBlurOptions(this.colors))
      }
      Button({ type: ButtonType.Normal }) {
        Row({ space: 12 }) {
          if (!this.homeProvider.images) {
            if (this.homeProvider.google) {
              Image($r('app.media.phone_google_g')).width(26).height(26)
            } else {
              PhoneSiteIcon({ url: this.homeProvider.site, searchEngine: true, diameter: 26, searchTint: this.homeSearchInk(true),
                icons: this.icons, fetch: (url: string) => this.send('favicon', url) })
            }
          }
          Text(this.searchHint()).fontSize(16).fontColor(this.homeSearchInk(true)).layoutWeight(1)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%')
      }.layoutWeight(1).height('100%').padding({ left: this.homeProvider.images ? 1 : 20, right: 4 })
        .backgroundColor(Color.Transparent).accessibilityText(this.searchHint()).onClick(() => this.editAddress(true))
      if (this.voiceCapable) {
        PhoneActionButton({ source: $r('app.media.phone_permission_microphone'), label: '语音搜索', tint: this.homeSearchInk(),
          activate: () => this.runHomeAction(() => this.startVoiceSearch()) })
      }
    }.id('phoneNtpSearch').width('100%').height(this.homeProvider.aiLabel ? 72 : 64)
      .padding({ left: this.homeProvider.images ? 9 : 0, right: this.voiceCapable ? 8 : 20 })
      .backgroundColor(this.ntpAccent()).borderRadius(36).clip(true)
      .opacity(this.editing && !this.largeScreen ? 0 : this.ntpHeaderOpacity()).enabled(this.ntpHeaderOpacity() > 0)
  }

  // Read window state inside the builder. A by-value layout argument can
  // otherwise freeze the initial zero-size window across rotation or folding.
  @Builder
  shortcutRow() {
    PhoneHomeCard({ scroller: this.shortcutScroller, overflow: this.shortcutLayout(this.shortcuts().length + 1).overflow }) {
      Scroll(this.shortcutScroller) {
        Row({ space: this.shortcutLayout().gap }) {
          ForEach(this.shortcuts(), (site: FrequentSite) => {
            Column({ space: 8 }) {
              PhoneSiteIcon({ url: site.url, diameter: 48, tile: true, icons: this.icons,
                fetch: (url: string) => this.send('favicon', url) })
              Text(site.title || this.host(site.url)).fontSize(12).lineHeight(16).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.colors.subtle)
            }.width(this.shortcutLayout().width).height(118).padding({ top: 24, left: this.shortcutLayout().inset, right: this.shortcutLayout().inset })
              .onClick(() => this.action('open', site.url))
              .bindContextMenu(this.shortcutMenu(site), ResponseType.LongPress, menuBlurOptions(this.colors, true))
          }, (site: FrequentSite) => site.url)
          Column({ space: 8 }) {
            Stack() { this.icon(() => $r('app.media.phone_add'), 24) }
              .width(48).height(48).borderRadius(24).backgroundColor(this.colors.tile)
            Text('添加').fontSize(12).lineHeight(16).maxLines(1).fontColor(this.colors.subtle)
          }.id('phoneNtpAddTile').width(this.shortcutLayout().width).height(118).padding({ top: 24 }).onClick(() => {
            this.shortcutTitle = ''; this.shortcutUrl = ''; this.shortcutError = ''; this.addingShortcut = true;
          })
        }.padding({ left: this.shortcutLayout(this.shortcuts().length + 1).edge,
          right: this.shortcutLayout(this.shortcuts().length + 1).edge })
      }.id('phoneNtpTiles').scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None).width('100%').height(118).borderRadius(24).clip(true)
        .backgroundColor(this.colors.module)
        .margin({ top: this.homeProvider.aiLabel || (!this.hasLogoArea() && !this.largeScreen) ? 16 : 12 })
    }
  }

  @Builder
  homeContent() {
    Column() {
      // One centered column keeps every module aligned when the window resizes.
      Column() {
        if (this.hasLogoArea()) {
          Stack() {
            if (this.homeProvider.google || this.doodle.light) {
              Image(this.providerLogo()).id('phoneNtpLogo').width('100%').height('100%').objectFit(ImageFit.Contain)
                .opacity(this.showingLogoProgress ? 0 : 1)
                .animation({ duration:400, curve:Curve.Linear, onFinish:() => {
                  if (!this.homeProvider.google && this.doodle.light && !this.showingLogoProgress) {
                    this.refreshHomePreview();
                  }
                } })
                .enabled(!this.showingLogoProgress).accessibilityText(this.doodle.title || this.engine)
                .focusable(!!this.doodle.url || !!this.doodle.animated)
                .onError(() => { if (this.animatedLogo) { this.animatedLogo = ''; } })
                .onClick(() => this.activateLogo())
            }
            if (this.showingLogoProgress) {
              LoadingProgress().id('phoneNtpLogoLoading').width(48).height(48).color(this.colors.accent)
                .hitTestBehavior(HitTestMode.None).accessibilityText('正在加载' + this.engine + '图标')
            }
          }.width('100%').height(this.ntpLogoHeight()).margin({ top: this.logoMargin(), bottom: 20 })
            .opacity(this.ntpHeaderOpacity()).enabled(this.ntpHeaderOpacity() > 0)
        } else {
          Column().height(24)
        }
        this.homeSearchBox()
        if (this.homeProvider.aiLabel) {
          Row({space: 8}) {
            this.homeAction($r('app.media.phone_menu_ai'), this.homeProvider.aiLabel,
              () => this.runHomeAction(() => this.openHomeAI()), this.homeProvider.aiIcon || '')
            this.homeAction($r('app.media.phone_menu_incognito'), '无痕模式', () => this.switchMode(true))
          }.id('phoneNtpActions').width('100%').margin({top: 8})
        }
        if (this.visibleShortcuts && this.windowWidth > 0 && this.windowHeight > 0) {
          this.shortcutRow()
        }
        if (this.cardsVisible && this.showResume) {
          ForEach(this.tabs.filter((tab: PhoneTab) => tab.id === this.lastWebTab && /^https?:/.test(tab.url)),
            (tab: PhoneTab) => {
              PhoneHomeCard() { this.resumeCard(tab) }
            }, (tab: PhoneTab) => tab.id + tab.url)
        }
        if (this.canShowDiscover() && (this.discoverRequest > 0 || this.discoverStatus !== '')) {
          PhoneDiscover({ cards: this.discoverCards, status: this.discoverStatus,
            twoColumns: twoColumnFeed(this.largeScreen, this.windowWidth),
            loading: this.discoverRequest > 0,
            icons: this.icons, fetchIcon: (url: string) => this.send('favicon', url),
            refresh: () => this.requestDiscover(true),
            manage: () => { this.openExtra('自定义新标签页'); this.themePane = 'feed'; },
            share: (card: DiscoverCard) => { this.showSystemShare(card.url, card.title); },
            open: (url: string, newTab: boolean) => {
              if (!this.privateMode && this.showStartPage) { this.action(newTab ? 'new' : 'open', url); }
            } })
        }
      }.id('phoneNtpPrimary').width(this.ntpSearchWidth()).onAppear(() => this.requestDiscover())
    }.id('phoneNtpContent').width('100%').alignItems(HorizontalAlign.Center)
      .translate({y:this.editing && !this.largeScreen && this.fromHomeSearch ?
        -Math.max(0, this.searchOriginY() - 56 + (this.homeProvider.aiLabel ? 72 : 64)) : 0})
      .animation({duration:225, curve:Curve.FastOutSlowIn})
      .padding({left:this.ntpInset(), right:this.ntpInset(), bottom:16})
      .backgroundColor((this.backgroundName || this.homeTheme.url) ? Color.Transparent : this.ntpSurface())
  }

  private toggleTab(id: number): void {
    this.chosenTabs = this.chosenTabs.includes(id) ? this.chosenTabs.filter((old: number) => old !== id) :
      this.chosenTabs.concat([id]);
  }

  private hubTabs(): PhoneTab[] {
    return this.hubPrivate ? this.privateTabList() : this.regularTabs;
  }

  private hubActive(): number {
    return this.hubPrivate ? this.activePrivate : this.regularState?.tabs[this.regularState.active]?.id ?? -1;
  }

  private cardPreview(tab: PhoneTab): TabPreview | undefined {
    if (this.hubPrivate) { return undefined; }
    const preview = this.previews.get(tab.id);
    if (preview?.url === tab.url && preview.key === tab.previewKey) { return preview; }
    const saved = tab.previewKey ? this.savedPreviews.get(tab.previewKey) : undefined;
    return saved ? { key: tab.previewKey, url: tab.url, source: saved.source, aspect: saved.aspect } : undefined;
  }

  private archiveDuplicates(): boolean {
    return this.inactiveDuplicates < 0 ? defaultInactiveSettings(this.largeScreen).duplicates : this.inactiveDuplicates === 1;
  }

  private scanInactive(settingsChanged: boolean = false): void {
    if (!this.regularState?.regularModelReady || this.hubPrivate ||
        (!settingsChanged && Date.now() - this.lastInactiveScan < 86400000)) { return; }
    this.lastInactiveScan = Date.now();
    this.applyInactiveSettings = settingsChanged;
    this.send('scanPhoneTabs');
  }

  private sendTabKeys(command: string, tabs: PhoneTab[], ids: number[], open: boolean = false): void {
    const selected = new Set<number>(ids);
    const keys: PhoneTabKey[] = [];
    tabs.forEach((tab: PhoneTab) => {
      if (selected.has(tab.id)) { keys.push({ id: tab.id, key: tab.previewKey || '', group: tab.group }); }
    });
    if (!keys.length || keys.length !== selected.size) { return; }
    if (open) { this.openingInactive = keys; }
    this.send(command, JSON.stringify(keys));
  }

  private applyArchiveScan(state: BrowserState): void {
    const regular = state.scanRegular || [];
    const inactive = state.scanInactive || [];
    const active = state.scanActive ?? -1;
    const now = Date.now();
    if (!this.inactiveDays) {
      if (this.emptyRegularHub && inactive.length) { this.keepHubOnUndo = true; }
      this.sendTabKeys('rescuePhoneTabs', inactive, inactive.map((tab: PhoneTab) => tab.id));
      return;
    }
    if (!this.applyInactiveSettings && shouldSkipStartupArchive(regular, active, this.inactiveDays, now)) { return; }
    this.sendTabKeys('archivePhoneTabs', regular,
      inactiveCandidates(regular, active, this.inactiveDays, this.archiveDuplicates(), now));
    this.sendTabKeys('expirePhoneTabs', inactive, expiredInactive(inactive, this.inactiveAutoClose, now));
  }

  private inactiveSceneChanged(): void {
    this.openingInactive = undefined;
  }

  private inactiveSetting(key: string, value: number): void {
    this.openingInactive = undefined;
    if (key === 'days') { this.inactiveDays = value; }
    else if (key === 'duplicates') { this.inactiveDuplicates = value; }
    else if (key === 'autoClose') { this.inactiveAutoClose = value === 1; }
    this.scanInactive(true);
  }

  private inactiveAction(action: string, ids: number[]): void {
    this.openingInactive = undefined;
    if (this.hubPrivate || !this.tabSheet) { return; }
    if (action === 'dismissNotice') { this.inactiveNotice = false; return; }
    if (action === 'help') { this.openExtra('帮助和反馈'); return; }
    if (!ids.length) { return; }
    if (action === 'close') { this.sendTabKeys('closeInactivePhoneTabs', this.inactiveTabs, ids); return; }
    if (this.inactiveScene !== 'list') { return; }
    if (this.emptyRegularHub) { this.keepHubOnUndo = true; }
    this.sendTabKeys('restorePhoneTabs', this.inactiveTabs, ids, action === 'open');
  }

  private finishInactiveOpen(): void {
    const expected = this.openingInactive;
    if (!expected?.length) { return; }
    this.openingInactive = undefined;
    if (!this.tabSheet || this.hubPrivate || this.library || this.inactiveScene !== 'list') { return; }
    // A full snapshot may still precede the native restore. Wait only while
    // the original card is intact. Sync edits invalidate this click.
    const first = expected[0];
    const belongs = (tab: PhoneTab): boolean => first.group ? tab.group === first.group : tab.id === first.id;
    const parked = this.inactiveTabs.filter(belongs);
    const restored = this.regularTabs.filter(belongs);
    if (parked.length && restored.length) { return; }
    const members = parked.length ? parked : restored;
    if (members.length !== expected.length || members.some((item: PhoneTab, i: number) =>
      item.id !== expected[i].id || item.group !== expected[i].group || (item.previewKey || '') !== expected[i].key)) {
      return;
    }
    if (parked.length) { this.openingInactive = expected; return; }
    const tab = restored[0];
    this.inactiveScene = '';
    if (tab.group) { this.groupId = tab.group; }
    else { this.hubCommand({ command: 'select', ids: [tab.id] }); }
  }

  private inactiveCount(): number {
    return new Set<string>(this.inactiveTabs.map((tab: PhoneTab) => tab.group || 'tab-' + tab.id)).size;
  }

  private sendTileCommand(command: string, tab: PhoneTab, device?: string): void {
    if (this.hubPrivate) { return; }
    const key: PhoneTabKey = { id: tab.id, key: tab.previewKey || '', device };
    this.send(command, JSON.stringify(key));
  }

  private groupModel(priv: boolean): PhoneTab[] {
    return priv ? this.privateTabList() : this.regularTabs;
  }

  private nextGroupColor(priv: boolean): number {
    const used = new Map<string, number>();
    this.groupModel(priv).forEach((tab: PhoneTab) => {
      if (tab.group) { used.set(tab.group, tab.groupColor ?? 0); }
    });
    return suggestedGroupColor(Array.from(used.values()));
  }

  private chooseGroup(ids: number[], priv: boolean): void {
    if (this.lockCoversTabs() || !ids.length) { return; }
    if (this.groupModel(priv).some((tab: PhoneTab) => !!tab.group && !tab.groupShared)) {
      this.groupPicker = { ids: ids.slice(), priv };
      return;
    }
    this.addToGroup(ids, priv);
  }

  private addToGroup(ids: number[], priv: boolean, group?: string, target?: number): void {
    if (this.lockCoversTabs() || !ids.length || priv !== (this.tabSheet ? this.hubPrivate : this.privateMode)) { return; }
    const model = this.groupModel(priv);
    if (!ids.every((id: number) => model.some((t: PhoneTab) => t.id === id && !t.group && !t.pinned)) ||
        (group && !model.some((t: PhoneTab) => t.group === group && !t.groupShared))) { return; }
    const params: GroupParams = { ids, group, target, color: group ? undefined : this.nextGroupColor(priv) };
    if (priv) { this.privateCommand('groupTabs', JSON.stringify(params)); }
    else { this.send('groupTabs', JSON.stringify(params)); }
  }

  private mergeHubTabs(from: PhoneTab, target: PhoneTab): void {
    if (!this.tabSheet || this.groupId || this.choosingTabs || this.groupsPane || this.tabQuery ||
        from.group || from.id === target.id || from.pinned || target.pinned || target.groupShared) { return; }
    if (target.group) { this.addToGroup([from.id], this.hubPrivate, target.group); }
    else { this.addToGroup([target.id, from.id], this.hubPrivate, undefined, target.id); }
  }

  private privateGroupCommand(command: string, value: string): void {
    const params: GroupParams = command === 'ungroup' ? { ids: [Number(value)] } : JSON.parse(value) as GroupParams;
    const ids = params.ids || [];
    const items = this.privateTabList();
    const member = params.group ? items.find((t: PhoneTab) => t.group === params.group) : undefined;
    if (params.group && !member) { return; }
    if (command === 'nameGroup') {
      if (!params.group) { return; }
      this.privatePages.forEach((page: PhonePrivateTab) => {
        if (page.group !== params.group) { return; }
        if (params.title !== undefined) { page.groupName = params.title; }
        if (params.color !== undefined) { page.groupColor = params.color; }
      });
      this.privateIds = this.privateIds.slice();
    } else {
      if (!ids.length || !ids.every((id: number) => this.privatePages.has(id))) { return; }
      const joining = command === 'groupTabs';
      const group = joining ? params.group || util.generateRandomUUID(true) : undefined;
      const remaining = this.privateIds.filter((id: number) => !ids.includes(id));
      const anchor = member?.group || params.sourceGroup || (!joining ? this.privatePages.get(ids[0])?.group : undefined);
      const others = anchor ? remaining.filter((id: number) => this.privatePages.get(id)?.group === anchor) : [];
      const anchorIndex = this.privateIds.indexOf(params.target ?? ids[0]);
      const at = others.length ? remaining.indexOf(others[others.length - 1]) + 1 :
        this.privateIds.slice(0, anchorIndex).filter((id: number) => !ids.includes(id)).length;
      const ordered = params.target !== undefined ? ids : this.privateIds.filter((id: number) => ids.includes(id));
      remaining.splice(at, 0, ...ordered);
      for (const id of ids) {
        const page = this.privatePages.get(id)!;
        page.group = group;
        page.groupName = joining ? member?.groupName : undefined;
        page.groupColor = joining ? member?.groupColor ?? params.color : undefined;
      }
      this.getUIContext().animateTo({curve: settingsPageSpring}, () => { this.privateIds = remaining; });
      if (group && !params.group) { this.createdGroup(group, true); }
    }
    this.refreshPrivateTabs();
  }

  private createdGroup(group: string, priv: boolean): void {
    const tab = this.groupModel(priv).find((item: PhoneTab) => item.group === group);
    if (tab) { this.promptGroup('create', tab, priv); }
  }

  private confirmationKey(action: string): string {
    if (action === 'delete') { return 'skipGroupDelete'; }
    if (action === 'ungroup') { return 'skipGroupUngroup'; }
    if (action === 'close') { return 'skipGroupTabClose'; }
    if (action === 'remove') { return 'skipGroupTabRemove'; }
    return '';
  }

  private promptGroup(action: string, tab: PhoneTab, priv: boolean, move?: GroupParams): void {
    if (!tab.group || tab.groupShared || this.lockCoversTabs() || this.groupPrompt ||
        priv !== (this.tabSheet ? this.hubPrivate : this.privateMode)) { return; }
    const ids = this.groupModel(priv).filter((t: PhoneTab) => t.group === tab.group).map((t: PhoneTab) => t.id);
    if (!ids.length || !ids.includes(tab.id)) { return; }
    const hint = action === 'create' && !priv && this.groupHintCount < 3;
    const prompt: GroupPrompt = { action, group: tab.group, ids, name: tab.groupName || '',
      color: tab.groupColor ?? 0, priv, hint, move };
    const key = this.confirmationKey(action);
    if (key && (priv || this.preferenceEnabled(key))) {
      this.applyGroupAction(prompt, prompt.name, prompt.color);
      return;
    }
    if (hint) { this.groupHintCount++; }
    this.groupPrompt = prompt;
  }

  private finishGroupAction(accepted: boolean, name: string, color: number, stopShowing: boolean): void {
    const prompt = this.groupPrompt;
    this.groupPrompt = undefined;
    if (!prompt || this.lockCoversTabs() || prompt.priv !== (this.tabSheet ? this.hubPrivate : this.privateMode)) { return; }
    const key = this.confirmationKey(prompt.action);
    if (key && stopShowing && !prompt.priv) { this.writePhoneSwitch(key, true); }
    if (accepted) { this.applyGroupAction(prompt, name, color); }
  }

  private applyGroupAction(prompt: GroupPrompt, name: string, color: number): void {
    if (prompt.saved) {
      if (prompt.action === 'delete' && !prompt.priv) { this.deleteSavedGroup(prompt.saved); }
      return;
    }
    const members = this.groupModel(prompt.priv).filter((t: PhoneTab) => t.group === prompt.group);
    if (!members.length || members.some((t: PhoneTab) => !!t.groupShared)) { return; }
    if (prompt.move) {
      if (prompt.action === 'remove' && members.length === 1 && members[0].id === prompt.ids[0]) {
        this.placeToolbarTab({ ids: prompt.ids, priv: prompt.priv, sourceGroup: prompt.group,
          fromGroupDialog: prompt.move.fromGroupDialog }, prompt.move.group, true);
      }
      return;
    }
    const params: GroupParams = { group: prompt.group };
    let command = 'nameGroup';
    if (this.confirmationKey(prompt.action)) {
      // The sync service may have changed membership while confirmation was open.
      if (members.length !== prompt.ids.length || members.some((t: PhoneTab) => !prompt.ids.includes(t.id))) { return; }
      if (!prompt.priv && this.closureTabs?.size) { this.commitMemberClosures(prompt.ids); }
      params.ids = prompt.ids;
      command = prompt.action === 'delete' || prompt.action === 'close' ? 'deleteGroup' : 'ungroupAll';
    } else {
      if (prompt.action !== 'color' && name !== prompt.name) { params.title = name; }
      if (color !== prompt.color) { params.color = color; }
      if (params.title === undefined && params.color === undefined) { return; }
    }
    if (prompt.priv) {
      if (command === 'deleteGroup') { prompt.ids.forEach((id: number) => this.closePrivatePage(id)); }
      else { this.privateCommand(command, JSON.stringify(params)); }
    } else { this.send(command, JSON.stringify(params)); }
  }

  private lastMemberAction(action: string, id: number, priv: boolean): boolean {
    const model = this.groupModel(priv);
    const tab = model.find((t: PhoneTab) => t.id === id);
    if (!tab?.group || tab.groupShared || model.some((t: PhoneTab) => t.id !== id && t.group === tab.group)) {
      return false;
    }
    this.promptGroup(action === 'close' ? 'close' : 'remove', tab, priv);
    return true;
  }

  private finishMemberSelection(): void {
    this.selectingMembers = false;
    this.chosenTabs = [];
  }

  private selectedWebMembers(): PhoneTab[] {
    return this.hubTabs().filter((tab: PhoneTab) => tab.group === this.groupId && this.chosenTabs.includes(tab.id) &&
      /^https?:\/\/[^/@?#]+(?:[/?#]|$)/i.test(tab.url));
  }

  private useSelectedPages(action: string, pages: PhoneTab[], inGroup: boolean): void {
    if (!pages.length) { return; }
    if (action === 'share') {
      if (pages.length === 1) { this.showSystemShare(pages[0].url, pages[0].title); }
      else { this.shareSelection(pages.map((tab: PhoneTab, i: number) => (i + 1) + '. ' + tab.url).join('\n')); }
      return;
    }
    const params: PhoneBookmarkCommand = { tab: this.activeId };
    if (pages.length === 1) {
      if (this.hubPrivate) { params.privateUrl = pages[0].url; params.title = pages[0].title; }
      else { params.tile = pages[0].id; }
    } else {
      params.title = '新建文件夹 - ' + new Date().toLocaleString();
      params.selected = pages.map((tab: PhoneTab): MemberBookmark => {
        if (this.hubPrivate) { return { privateUrl: tab.url, title: tab.title }; }
        return { tile: tab.id, key: tab.previewKey || '' };
      });
    }
    if (inGroup) { this.finishMemberSelection(); }
    this.send('bookmark', JSON.stringify(params));
  }

  private selectedMembers(action: string): void {
    if (!this.groupId || !this.selectingMembers || this.lockCoversTabs()) { return; }
    const members = this.hubTabs().filter((tab: PhoneTab) => tab.group === this.groupId);
    if (!members.length || members.some((tab: PhoneTab) => !!tab.groupShared)) { return; }
    const ids = members.filter((tab: PhoneTab) => this.chosenTabs.includes(tab.id)).map((tab: PhoneTab) => tab.id);
    if (action === 'toggleAll') {
      this.chosenTabs = ids.length === members.length ? [] : members.map((tab: PhoneTab) => tab.id);
      return;
    }
    if (action === 'share' || action === 'bookmark') {
      this.useSelectedPages(action, this.selectedWebMembers(), true);
      return;
    }
    if (action !== 'close' && action !== 'ungroup') { return; }
    this.finishMemberSelection();
    if (!ids.length) { return; }
    if (ids.length === members.length) {
      this.promptGroup(action === 'close' ? 'close' : 'ungroup', members[0], this.hubPrivate);
    } else { this.hubCommand({command:action, ids}); }
  }

  private beginGroupName(): void {
    const member = this.hubTabs().find((tab: PhoneTab) => tab.group === this.groupId);
    if (!member?.group || member.groupShared || this.lockCoversTabs()) { return; }
    this.editingGroupPrivate = this.hubPrivate;
    this.editingGroup = { group: member.group };
    this.groupNameInput.setTextSelection(0, (member.groupName || '').length);
  }

  private commitGroupName(): void {
    const draft = this.editingGroup;
    this.editingGroup = undefined;
    if (!draft?.group || draft.title === undefined || this.lockCoversTabs() ||
        this.editingGroupPrivate !== this.hubPrivate) { return; }
    const members = this.hubTabs().filter((tab: PhoneTab) => tab.group === draft.group);
    if (!members.length || members[0].groupShared) { return; }
    const text = draft.title.trim();
    draft.title = text === members.length + ' 个标签页' ? '' : text;
    if (draft.title === (members[0].groupName || '')) { return; }
    if (this.hubPrivate) { this.privateCommand('nameGroup', JSON.stringify(draft)); }
    else { this.send('nameGroup', JSON.stringify(draft)); }
  }

  private newGroupMember(): void {
    const member = this.hubTabs().find((tab: PhoneTab) => tab.group === this.groupId);
    if (!member?.group || member.groupShared || this.lockCoversTabs()) { return; }
    this.commitGroupName();
    this.hideVisibleKeyboard();
    this.hubCommand({ command: 'newInGroup', group: member.group });
  }

  private openGroupToolbar(): void {
    const tab = this.hubTabs().find((item: PhoneTab) => item.group === this.groupId);
    if (!tab || this.lockCoversTabs()) { return; }
    this.commitGroupName();
    this.hideVisibleKeyboard();
    this.groupToolbarMenu = true;
    this.tileRect = { x: this.windowWidth * 0.97 - 48, y: this.windowHeight * 0.06,
      width: 48, height: 56 };
    this.tileMenu = tab;
  }

  private openTileMenu(tab: PhoneTab): void {
    if (!this.tabSheet || this.tileMenu || this.selectingMembers || this.choosingTabs || this.menuOpen || this.inactiveScene || this.lockCoversTabs()) { return; }
    const bounds = this.thumbnailBounds(tab.id);
    if (!bounds) { return; }
    const heading = 40;
    this.groupToolbarMenu = false;
    this.tileRect = { x: bounds.x, y: bounds.y - heading, width: bounds.width, height: bounds.height + heading };
    this.tileBookmarked = false;
    this.tileCanSend = false;
    this.tileMenu = tab;
    this.sendTileCommand('tileOptions', tab);
  }

  private tileAction(action: string): void {
    const requested = this.tileMenu;
    const toolbar = this.groupToolbarMenu;
    this.groupToolbarMenu = false;
    this.tileMenu = undefined;
    if (!requested || action === 'dismiss' || !this.tabSheet || this.lockCoversTabs()) { return; }
    const tab = this.hubTabs().find((item: PhoneTab) => item.id === requested.id);
    if (!tab || tab.url !== requested.url || tab.previewKey !== requested.previewKey || tab.group !== requested.group) { return; }
    if (toolbar && this.selectingMembers) {
      if (tab.group === this.groupId) { this.selectedMembers(action); }
      return;
    }
    const grouped = toolbar || (!!tab.group && !this.groupId && !this.tabQuery.trim());
    const ids = grouped ? this.hubTabs().filter((item: PhoneTab) => item.group === tab.group)
      .map((item: PhoneTab) => item.id) : [tab.id];
    if (toolbar && action === 'rename' && this.groupId === tab.group && !tab.groupShared) {
      this.getUIContext().getFocusController().requestFocus('phoneGroupName');
    } else if (action === 'group' && !tab.pinned && !tab.groupShared) {
      if (tab.group && (tab.group === this.groupId || !!this.tabQuery.trim())) {
        const request: GroupSelection = { fromGroupDialog: true, ids: [tab.id], priv: this.hubPrivate, sourceGroup: tab.group };
        if (this.hubTabs().some((other: PhoneTab) => !!other.group && other.group !== tab.group && !other.groupShared)) {
          this.groupPicker = request;
        } else { this.placeToolbarTab(request); }
      } else if (!tab.group) { this.hubCommand({ command: 'groupTabs', ids }); }
    }
    else if (grouped && ['rename', 'color', 'ungroup', 'delete'].includes(action)) {
      this.promptGroup(action, tab, this.hubPrivate);
    } else if (action === 'close' || action === 'ungroup') {
      this.hubCommand({ command: action, ids, wholeGroup: grouped });
    } else if (action === 'selectGroup') {
      this.chosenTabs = [];
      this.selectingMembers = true;
    } else if (action === 'select') {
      if (this.groupId && tab.group === this.groupId) {
        this.selectingMembers = true;
        this.chosenTabs = [tab.id];
      } else {
        this.chooseTabs();
        const card = tab.group ? this.hubTabs().find((item: PhoneTab) => item.group === tab.group) : tab;
        this.chosenTabs = [card?.id ?? tab.id];
      }
    } else if (action === 'share') { this.showSystemShare(tab.url, tab.title); }
    else if (action === 'bookmark') {
      const params: PhoneBookmarkCommand = { tab: this.activeId };
      if (this.hubPrivate) { params.privateUrl = tab.url; params.title = tab.title; }
      else { params.tile = tab.id; }
      this.send('bookmark', JSON.stringify(params));
    } else if (action === 'pin' || action === 'mute') {
      this.sendTileCommand(action === 'pin' ? 'tilePin' : 'tileMute', tab);
    } else if (action === 'send' && !this.hubPrivate) {
      this.tileDevices = [];
      this.targetTab = tab;
      this.sendTileCommand('tileDevices', tab);
    }
  }

  @Builder
  tileDevicePicker() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#66000000').onClick(() => { this.targetTab = undefined; })
      Column() {
        Text('发送到您的设备').width('100%').fontSize(20).fontColor(this.colors.ink).padding(20)
        if (!this.tileDevices.length) {
          Text('没有可用的设备').fontSize(16).fontColor(this.colors.subtle).padding(20)
        }
        Scroll() {
          Column() {
            ForEach(this.tileDevices, (device: TileDevice) => {
              Column({ space: 4 }) {
                Text(device.name).width('100%').fontSize(16).fontColor(this.colors.ink)
                Text(device.active).width('100%').fontSize(14).fontColor(this.colors.subtle)
              }.width('100%').padding({ left: 20, right: 20, top: 10, bottom: 10 }).onClick(() => {
                if (this.targetTab) { this.sendTileCommand('tileSend', this.targetTab, device.id); }
                this.targetTab = undefined;
              })
            }, (device: TileDevice) => device.id)
          }.width('100%')
        }.constraintSize({ maxHeight: this.windowHeight * 0.5 })
      }.width('100%').constraintSize({ maxWidth: 480 }).padding({ bottom: this.bottomInset + 12 })
        .borderRadius({ topLeft: 24, topRight: 24 }).backgroundColor(this.colors.menu)
    }.width('100%').height('100%')
  }

  private inactiveVisible(): boolean {
    return this.inactiveTabs.length > 0 && !this.hubPrivate && !this.choosingTabs &&
      !this.groupsPane && !this.tabQuery.trim();
  }

  private inactiveOffset(): number {
    return !this.groupId && this.inactiveVisible() ? 1 : 0;
  }

  @Builder
  inactiveEntry() {
    Row({ space: 12 }) {
      Image($r('app.media.phone_inactive_tabs')).width(24).height(24).fillColor(this.colors.ink)
      Column({ space: 2 }) {
        Text(this.inactiveCount() + ' 个闲置标签页').width('100%').fontSize(16).fontColor(this.colors.ink)
        Text('未使用或重复的标签页和标签页分组').width('100%').fontSize(12).fontColor(this.colors.subtle)
      }.layoutWeight(1)
      Image($r('app.media.phone_theme_chevron')).width(24).height(24).fillColor(this.colors.ink)
    }.width('100%').padding({ top: 12, bottom: 12, left: 16, right: 12 }).borderRadius(16)
      .backgroundColor(this.colors.hubSwitch).onClick(() => { this.inactiveScene = 'list'; })
  }

  @State private draggedTileId: number = -1;
  private dragFrame?: TabBounds;
  private dragScroll: number = 0;
  private dragColumns: number = 0;
  private dragSnapshot: PhoneTab[] = [];
  private dragOrigin: number = -1;
  @State private reorderTileIndex: number = -1;
  @State private hoveredTileId: number = -1;
  private dragPrivate: boolean = false;
  private dragGroup: string = '';
  private tileTouchId: number = -1;
  private tileStartX: number = 0;
  private tileStartY: number = 0;
  private tileHoldTimer: number = -1;
  private tileMoved: boolean = false;
  private tileBlockClick: number = -1;
  @State private heldTileId: number = -1;

  private dragTiles(): PhoneTab[] {
    return this.groupId ? this.hubTabs().filter((tab: PhoneTab) => tab.group === this.groupId) : this.shownTabs();
  }

  private tileSceneMatches(): boolean {
    return this.tabSheet && !this.selectingMembers && this.hubPrivate === this.dragPrivate && this.groupId === this.dragGroup &&
      !this.tabQuery && !this.choosingTabs && (!this.groupsPane || !!this.groupId);
  }

  private liftTile(id: number): void {
    if (this.heldTileId === id) { return; }
    this.tileBlockClick = id;
    phoneHaptic();
    this.getUIContext().animateTo({curve:settingsPageSpring}, () => { this.heldTileId = id; });
  }

  private cancelTileTouch(): void {
    clearTimeout(this.tileHoldTimer);
    this.tileTouchId = -1;
    this.draggedTileId = -1;
    this.dragFrame = undefined;
    this.dragOrigin = -1;
    this.reorderTileIndex = -1;
    this.removingMember = false;
    this.dragSnapshot = [];
    if (this.heldTileId >= 0 || this.hoveredTileId >= 0) {
      this.getUIContext().animateTo({curve:settingsPageSpring}, () => {
        this.heldTileId = -1;
        this.hoveredTileId = -1;
      });
    }
  }

  // Once ArkUI owns the drag, movement can arrive via onItemDragMove
  // instead of the original GridItem. Both report window coordinates in vp.
  private trackTileMovement(x: number, y: number): void {
    if (this.tileTouchId < 0 || this.tileMoved) { return; }
    const dx = x - this.tileStartX;
    const dy = y - this.tileStartY;
    // Cancel early on a normal pan. Once selected, use Android's
    // long_press_cancel_threshold even when the card moves back later.
    const slop = this.heldTileId === this.tileTouchId ? 20 : 10;
    if (dx * dx + dy * dy > slop * slop) {
      clearTimeout(this.tileHoldTimer);
      this.tileMoved = true;
      if (this.tileMenu?.id === this.tileTouchId) { this.tileMenu = undefined; }
    }
  }

  // ArkUI Grid owns the native drag recognizer. Attaching another long press
  // to a GridItem prevents its parent from starting the reorder. Observe the
  // same contact instead, as in TabGridItemLongPressOrchestrator.
  private tileTouch(tab: PhoneTab, e: TouchEvent): void {
    if (e.type === TouchType.Cancel || e.touches.length > 1) {
      this.cancelTileTouch();
      return;
    }
    if (e.type === TouchType.Down && e.touches.length) {
      this.cancelTileTouch();
      this.tileBlockClick = -1;
      this.dragPrivate = this.hubPrivate;
      this.dragGroup = this.groupId;
      if (!this.tileSceneMatches()) { return; }
      this.tileTouchId = tab.id;
      this.tileMoved = false;
      this.tileStartX = e.touches[0].windowX;
      this.tileStartY = e.touches[0].windowY;
      this.tileHoldTimer = setTimeout(() => {
        if (this.tileTouchId === tab.id && this.tileSceneMatches() && !this.tileMoved) {
          this.liftTile(tab.id);
        }
      }, 400);
      return;
    }
    if (this.tileTouchId !== tab.id) { return; }
    if (e.type === TouchType.Move && e.touches.length) {
      this.trackTileMovement(e.touches[0].windowX, e.touches[0].windowY);
    } else if (e.type === TouchType.Up && this.draggedTileId < 0) {
      const menu = !this.tileMoved && this.heldTileId === tab.id && this.tileSceneMatches();
      this.cancelTileTouch();
      if (menu) { this.openTileMenu(tab); }
    }
  }

  @Builder
  tileDragPreview(tab: PhoneTab, width: number, offsetX: number, offsetY: number) {
    // ArkUI centres the snapshot on the pointer. Pad the opposite side so
    // the lifted card keeps its original position relative to the finger.
    Stack() {
      Stack() {
        if (tab.group && !this.groupId) { this.groupCard(tab) } else { this.tabCardContent(tab) }
      }.width(width).scale({x:0.8, y:0.8})
    }.width(width + 2 * Math.abs(offsetX))
      .padding({ left: Math.max(0, 2 * offsetX), right: Math.max(0, -2 * offsetX),
        top: Math.max(0, 2 * offsetY), bottom: Math.max(0, -2 * offsetY) }).hitTestBehavior(HitTestMode.None)
  }

  private startTileDrag(index: number, event?: ItemDragInfo): CustomBuilder {
    const tiles = this.dragTiles();
    const tile = tiles[index];
    if (!tile || tile.id !== this.tileTouchId || !this.tileSceneMatches()) { return; }
    let width = 0;
    let offsetX = 0;
    let offsetY = 0;
    try {
      const rect = (this.groupId ? this.groupTabsScroller : this.hubScroller).getItemRect(index + this.inactiveOffset());
      width = rect.width;
      if (!this.groupId && rect.height > 0) {
        const ui = this.getUIContext();
        const grid = ui.getComponentUtils().getRectangleById('phoneTabGrid');
        const x = event?.x ?? this.tileStartX;
        const y = event?.y ?? this.tileStartY;
        offsetX = ui.px2vp(grid.windowOffset.x) + rect.x + width / 2 - x;
        offsetY = ui.px2vp(grid.windowOffset.y) + rect.y + rect.height / 2 - y;
        this.dragScroll = this.hubScroller.currentOffset()?.yOffset ?? 0;
        this.dragColumns = tabColumns(this.largeScreen, this.windowWidth).split(' ').length;
        this.dragFrame = { x, y, width, height: rect.height };
        this.dragSnapshot = tiles;
        this.dragOrigin = index;
        this.reorderTileIndex = index;
      }
    } catch (_) {
      // A concurrent close can detach the grid before ArkUI starts the drag.
      this.cancelTileTouch();
      return;
    }
    if (width <= 0) { this.cancelTileTouch(); return; }
    clearTimeout(this.tileHoldTimer);
    this.liftTile(tile.id);
    this.draggedTileId = tile.id;
    // Like TabGridItemLongPressOrchestrator, keep tracking displacement
    // after the menu opens. A drag beyond the slop dismisses it again.
    this.tileHoldTimer = setTimeout(() => {
      if (this.draggedTileId === tile.id && !this.tileMoved && this.tileSceneMatches() && !this.tileMenu) {
        this.openTileMenu(tile);
      }
    }, 500);
    return this.tileDragPreview(tile, width, offsetX, offsetY);
  }

  // Keep Grid's indices stable for the native drag recognizer. Animate only
  // the card contents into the vacant slot, including across row boundaries.
  private tileShift(tab: PhoneTab): TranslateOptions {
    const to = this.reorderTileIndex;
    const from = this.dragOrigin;
    const frame = this.dragFrame;
    if (!frame || to < 0 || from === to) { return { x: 0, y: 0 }; }
    const i = this.dragSnapshot.findIndex((item: PhoneTab) => item.id === tab.id);
    const slot = i > from && i <= to ? i - 1 : i < from && i >= to ? i + 1 : i;
    const columns = tabColumns(this.largeScreen, this.windowWidth).split(' ').length;
    return { x: (slot % columns - i % columns) * (frame.width + 16),
      y: (Math.floor(slot / columns) - Math.floor(i / columns)) * (frame.height + 16) };
  }

  // ItemTouchHelper2.moveIfNecessary / chooseDropTarget and
  // TabListRecyclerView.isOverlap. All geometry uses the *layout* bounds.
  // The 0.8 lift animation never changes the collision rectangle.
  private hoverTile(e?: ItemDragInfo): void {
    if (e) { this.trackTileMovement(e.x, e.y); }
    const frame = this.dragFrame;
    const from = this.dragOrigin;
    const current = this.reorderTileIndex;
    let to = current;
    let hover = -1;
    if (e && frame && this.tileMoved && this.tileSceneMatches() && this.dragSnapshot[from]) {
      const columns = tabColumns(this.largeScreen, this.windowWidth).split(' ').length;
      if (columns !== this.dragColumns) { this.cancelTileTouch(); return; }
      // Express every rectangle relative to the original grid slot. Account
      // for auto-scroll even if the source GridItem has scrolled off screen.
      const stepX = frame.width + 16;
      const stepY = frame.height + 16;
      const col = from % columns;
      const row = Math.floor(from / columns);
      const x = e.x - frame.x;
      const y = e.y - frame.y + (this.hubScroller.currentOffset()?.yOffset ?? 0) - this.dragScroll;
      const slotX = (current % columns - col) * stepX;
      const slotY = (Math.floor(current / columns) - row) * stepY;
      const dx = x - slotX;
      const dy = y - slotY;
      const canMove = Math.abs(dx) >= frame.width / 2 || Math.abs(dy) >= frame.height / 2;
      const source = this.dragSnapshot[from];
      let best = 0;
      let nearest = Number.MAX_VALUE;
      // Uniform cells mean at most four neighbours intersect the dragged
      // rectangle. Include both sides of a gutter, not just the pointer cell.
      const left = col + Math.floor(x / stepX);
      const top = row + Math.floor(y / stepY);
      for (let r = Math.max(0, top); r <= top + 1; r++) {
        for (let c = Math.max(0, left); c <= left + 1 && c < columns; c++) {
          const slot = r * columns + c;
          if (slot === current || slot >= this.dragSnapshot.length) { continue; }
          const occupant = slot >= from && slot < current ? slot + 1 : slot <= from && slot > current ? slot - 1 : slot;
          const target = this.dragSnapshot[occupant];
          if (!target || !!target.pinned !== !!source.pinned) { continue; }
          const tx = (c - col) * stepX;
          const ty = (r - row) * stepY;
          const overlapX = frame.width - Math.abs(x - tx);
          const overlapY = frame.height - Math.abs(y - ty);
          if (overlapX < 0 || overlapY < 0) { continue; }
          // Rank crossed edges in the direction of travel, then prefer
          // the closest centre (Android's findSwapTargets order).
          if (canMove) {
            const across = dx > 0 && tx > slotX ? x - tx : dx < 0 && tx < slotX ? tx - x : 0;
            const down = dy > 0 && ty > slotY ? y - ty : dy < 0 && ty < slotY ? ty - y : 0;
            const score = Math.max(across, down);
            const distance = (x - tx) * (x - tx) + (y - ty) * (y - ty);
            if (score > 0 && (score > best || (score === best && distance <= nearest))) {
              best = score;
              nearest = distance;
              to = slot;
            }
          }
          if (!source.group && !source.pinned && !target.groupShared &&
              overlapX * overlapY > frame.width * frame.height * 0.5) {
            hover = target.id;
          }
        }
      }
    }
    // onMove cancels the previous hover. An empty area keeps the vacancy.
    if (to !== current) { hover = -1; }
    if (this.hoveredTileId !== hover || current !== to) {
      this.getUIContext().animateTo({curve:settingsPageSpring}, () => {
        this.hoveredTileId = hover;
        this.reorderTileIndex = to;
      });
    }
  }

  private dropTile(index: number, insertAt: number, accepted: boolean, e?: ItemDragInfo): void {
    // ACTION_UP commits the visible hover or vacancy. Never reinterpret
    // the release coordinate as a new merge after the last drag frame.
    const tiles = this.dragTiles();
    const from = tiles[index];
    if (e && this.dragFrame) {
      if (index !== this.dragOrigin || this.dragSnapshot.length !== tiles.length ||
          this.dragSnapshot.some((item: PhoneTab, i: number) => item.id !== tiles[i].id ||
            item.group !== tiles[i].group || !!item.pinned !== !!tiles[i].pinned)) {
        this.cancelTileTouch();
        return;
      }
      insertAt = this.reorderTileIndex;
    }
    const target = this.groupId ? tiles[Math.min(insertAt, tiles.length - 1)] : tiles[insertAt];
    const id = this.draggedTileId;
    const mergeIndex = this.dragSnapshot.findIndex((item: PhoneTab) => item.id === this.hoveredTileId);
    const candidate = this.dragSnapshot[mergeIndex];
    this.cancelTileTouch();
    if (!accepted || !from || from.id !== id || !this.tileSceneMatches()) { return; }
    if (candidate) {
      const current = tiles[mergeIndex];
      if (current && current.id === candidate.id && current.group === candidate.group && current.id !== id &&
          !current.pinned && !from.group && !from.pinned && !this.groupId) {
        this.mergeHubTabs(from, current);
      }
      return;
    }
    if (!target) { return; }
    if (from.id === target.id) {
      if (!this.tileMoved) { this.openTileMenu(from); }
      return;
    }
    if (!!from.pinned !== !!target.pinned) { return; }
    this.moveTab(from, target, !!this.groupId, this.hubPrivate, index < insertAt);
  }

  private moveStripTab(index: number, at: number): void {
    const from = this.tabs[index];
    const target = this.tabs[at];
    if (!from || !target || from.id === target.id) { return; }
    this.moveTab(from, target, !!from.group && from.group === target.group, this.privateMode, index < at);
  }

  private moveTab(from: PhoneTab, target: PhoneTab, inside: boolean, incognito: boolean, after: boolean): void {
    const move: TabMove = {from:from.id, target:target.id, inside};
    if (!incognito) { this.send('movePhoneTab', JSON.stringify(move)); return; }
    if (this.privateWidget) { this.sendPrivate('movePhoneTab', JSON.stringify(move)); return; }
    const all = this.privateTabList();
    const moving = all.filter((t: PhoneTab) => !move.inside && from.group ? t.group === from.group : t.id === from.id);
    const destination = all.filter((t: PhoneTab) => !move.inside && target.group ? t.group === target.group : t.id === target.id);
    const remaining = this.privateIds.filter((key: number) => !moving.some((t: PhoneTab) => t.id === key));
    const anchor = destination[after ? destination.length - 1 : 0];
    if (!anchor || !remaining.includes(anchor.id)) { return; }
    remaining.splice(remaining.indexOf(anchor.id) + (after ? 1 : 0), 0, ...moving.map((t: PhoneTab) => t.id));
    this.getUIContext().animateTo({curve:settingsPageSpring}, () => { this.privateIds = remaining; });
    this.refreshPrivateTabs();
  }

  private swipeHubHeader(dx: number): void {
    if (Math.abs(dx) < 40 || this.choosingTabs || this.groupId) { return; }
    const panes = this.privateIds.length ? ['regular','private','groups'] : ['regular','groups'];
    const current = this.groupsPane ? 'groups' : this.hubPrivate ? 'private' : 'regular';
    const next = panes[panes.indexOf(current) + (dx < 0 ? 1 : -1)];
    if (next) { this.focusPane(next === 'private', next === 'groups'); }
  }

  private focusPane(incognito: boolean, groups: boolean = false): void {
    if (this.hubPrivate === incognito && this.groupsPane === groups) { return; }
    this.resetTabMotion();
    if (incognito) { this.clearSnackbars('tabs'); }
    if (this.groupsPane !== groups) {
      // Change both flags in one frame, including direct incognito ↔ groups switches.
      this.getUIContext().animateTo({ curve: settingsPageSpring }, () => {
        this.hubPrivate = incognito;
        this.groupsPane = groups;
      });
    } else {
      this.hubPrivate = incognito;
    }
    this.groupId = '';
    this.hubSearchRun++;
    this.hubSearchOpen = false;
    this.tabQuery = '';
    this.chosenTabs = [];
    this.choosingTabs = false;
    this.getUIContext().getFocusController().clearFocus();
  }

  private closeStripTab(id: number): void {
    if (!this.tabs.some((tab: PhoneTab) => tab.id === id)) { return; }
    if (id === this.activeId) {
      this.stopEditing();
      if (this.finding) { this.endFind(); }
    }
    if (this.lastMemberAction('close', id, this.privateMode)) { return; }
    if (this.privateMode) { this.closePrivatePage(id); }
    else { this.send('stagePhoneClose', JSON.stringify([id])); }
  }

  private hubCommand(intent: HubIntent): void {
    const ids = intent.ids || [];
    const priv = this.hubPrivate;
    if ((intent.command === 'close' || intent.command === 'ungroup') && !intent.wholeGroup &&
        ids.length === 1 && this.lastMemberAction(intent.command, ids[0], priv)) { return; }
    const opens = ['select', 'newGroup', 'newInGroup'].includes(intent.command);
    if (opens && this.hubFlying && !this.tabSheet) { return; }
    // HubLayout.selectTabAndHideHubLayout selects before starting the exit
    // animation. Queue the async selection before measuring the tile and
    // updating the window. Finish any old-tab commands first when needed.
    const selectEarly = intent.command === 'select' && !priv && !this.privateMode &&
      !this.finding && !this.editing;
    if (selectEarly) { this.send('select', String(ids[0])); }
    if (opens) {
      if (this.groupFromPage) { this.resetTabMotion(); }
      else if (intent.command === 'select') { this.expandTab(ids[0]); }
      else if (this.largeScreen) { this.animateTab(false); }
      else { this.resetTabMotion(); }
      this.changeModel(priv, 'page', false, intent.command === 'select');
      this.tabSheet = false;
      this.groupId = '';
    }
    const dispatch = (command: string, value: string): void => {
      if (priv) { this.privateCommand(command, value); } else { this.send(command, value); }
    };
    if (intent.command === 'select') {
      if (!selectEarly) { dispatch('select', String(ids[0])); }
    }
    else if (intent.command === 'close' && !priv) {
      if (ids.length) {
        if (this.closureTabs?.size && intent.wholeGroup) { this.commitMemberClosures(ids); }
        this.send('stagePhoneClose', JSON.stringify(ids));
      }
    } else if (intent.command === 'close' || intent.command === 'ungroup') {
      const update = (): void => { ids.forEach((id: number) => dispatch(intent.command, String(id))); };
      if (priv && intent.command === 'close' && ids.length < this.hubTabs().length) {
        this.getUIContext().animateTo({ curve: settingsPageSpring }, update);
      } else { update(); }
    } else if (intent.command === 'groupTabs') { this.chooseGroup(ids, priv); }
    else if (intent.command === 'newGroup') {
      const params: GroupParams = { color: this.nextGroupColor(priv) };
      dispatch('newGroup', JSON.stringify(params));
    }
    else {
      const params: GroupParams = { group: intent.group || '', title: intent.title };
      dispatch(intent.command, JSON.stringify(params));
    }
  }

  private shownTabs(): PhoneTab[] {
    const query = this.tabQuery.trim().toLowerCase();
    const visible = this.hubTabs().filter((tab: PhoneTab) =>
      (tab.title + ' ' + tab.url + ' ' + (tab.groupName || '')).toLowerCase().includes(query));
    if (query) { return visible; }
    return visible.filter((tab: PhoneTab, index: number) => !tab.group ||
      visible.findIndex((other: PhoneTab) => other.group === tab.group) === index);
  }

  // TabCardThemeUtil.getTabThumbnailAspectRatio uses the available page
  // bounds in landscape. All hub cards share the same preview geometry.
  private hubThumbnailRatio(): number {
    if (!this.landscape || this.windowWidth <= 0) { return 0.85; }
    const height = this.windowHeight - this.toolbarTop() - this.bottomInset - (this.toolbarAtBottom() ? 0 : 56);
    return height > 0 ? this.windowWidth / height : 0.85;
  }

  private groupTileSelected(tab: PhoneTab): boolean {
    const active = this.hubActive();
    return this.hubTabs().some((item: PhoneTab) => item.id === active && item.group === tab.group);
  }

  @Builder
  groupThumbnail(child: PhoneTab) {
    Stack({ alignContent: Alignment.TopStart }) {
      if (!this.hubPrivate && this.cardPreview(child)) {
        PhoneGridThumbnail(this.cardPreview(child)!.source, this.cardPreview(child)!.aspect, this.hubThumbnailRatio(), false)
      }
      Stack() {
        if (this.isStart(child.url)) {
          Image(this.hubPrivate ? $r('app.media.phone_menu_incognito') : $r('app.media.phone_chromium'))
            .width(16).height(16).objectFit(ImageFit.Contain)
        } else if (this.hubPrivate) {
          PhoneSiteIcon({ url: child.url, diameter: 16, strip: true })
        } else {
          PhoneSiteIcon({ url: child.url, diameter: 16, strip: true, icons: this.icons,
            fetch: (url: string) => { if (!this.hubPrivate) { this.send('favicon', url); } } })
        }
      }.width(24).height(24).borderRadius(12).backgroundColor(this.colors.field).margin({ left: 8, top: 8 })
    }.width('100%').height('100%')
  }

  // Android MultiThumbnailCardProvider keeps all four slots. Over four
  // members, the last slot counts every member not in the first three.
  @Builder
  groupCard(tab: PhoneTab) {
    this.groupCardBody(tab, this.hubTabs().filter((item: PhoneTab) => item.group === tab.group),
      this.choosingTabs ? this.chosenTabs.includes(tab.id) : this.groupTileSelected(tab))
  }

  @Builder
  groupCardBody(tab: PhoneTab, members: PhoneTab[], selected: boolean) {
    Column() {
      Row() {
        Circle().width(18).height(18).fill(groupColorHex(tab.groupColor ?? 0, this.darkArtwork()))
          .accessibilityLevel('no')
        Text(tab.groupName || members.length + ' 个标签页').layoutWeight(1)
          .fontSize(14).fontWeight(FontWeight.Medium).maxLines(1).margin({ left: 8 })
          .textOverflow({ overflow: TextOverflow.MARQUEE }).marqueeOptions({ start: false, fadeout: true })
          .fontColor(selected ? this.colors.onSelected : this.colors.ink)
        if (this.choosingTabs) {
          PhoneHubSelectionMark({ checked: this.chosenTabs.includes(tab.id) })
        } else {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.phone_more')).width(20).height(20)
              .fillColor(selected ? this.colors.onSelected : this.colors.ink)
          }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
            .id('phoneGroupMenu' + tab.id).accessibilityText('标签页组的更多选项').onClick(() => {
              if (this.tileBlockClick !== tab.id) { this.openTileMenu(tab); }
            })
        }
      }.height(40).width('100%').padding({ left: 7, right: 4 })
      Grid() {
        ForEach([0, 1, 2, 3], (i: number) => {
          GridItem() {
            if (i === 3 && members.length > 4) {
              Text('+' + (members.length - 3)).fontSize(18).fontColor(this.colors.ink)
            } else if (i < members.length) {
              this.groupThumbnail(members[i])
            }
          }.backgroundColor(this.colors.page).borderRadius(8).clip(true)
        }, (i: number) => String(i) + ':' + (members[i]?.id ?? -1) + ':' + (members[i]?.url || '') + ':' + members.length)
      }.id('phoneGroupTile' + tab.group).width('100%').aspectRatio(this.hubThumbnailRatio())
        .columnsTemplate('1fr 1fr').rowsTemplate('1fr 1fr').columnsGap(4).rowsGap(4)
        .borderRadius({ topLeft: 12, topRight: 12, bottomLeft: 20, bottomRight: 20 })
        .clip(true).hitTestBehavior(HitTestMode.None)
    }.width('100%').padding({ left: 4, right: 4, bottom: 4 }).borderRadius(24)
      .backgroundColor(selected ? this.colors.selected : this.colors.card)
      .onClick(() => {
        if (this.tileBlockClick !== tab.id && !this.tileMenu) {
          if (this.choosingTabs) { this.toggleTab(tab.id); return; }
          this.groupOrigin = this.thumbnailBounds(tab.id);
          this.groupId = tab.group || '';
        }
      })
  }

  // TabGridDialogView scales the content uniformly from the card's top edge.
  private groupTransition(): TransitionEffect {
    const origin = this.groupOrigin;
    if (!origin || this.windowWidth <= 0 || this.windowHeight <= 0) { return popupTransition(); }
    const scale = Math.min(1, (origin.width + 8) / (this.windowWidth * 0.94));
    return TransitionEffect.translate({
      x: origin.x + origin.width / 2 - this.windowWidth / 2,
      y: origin.y - 44 + (0.88 * this.windowHeight * scale - this.windowHeight) / 2
    }).combine(TransitionEffect.scale({ x: scale, y: scale }))
      .combine(TransitionEffect.OPACITY).animation({ curve: settingsPageSpring });
  }

  private memberDropTarget(event: ItemDragInfo): boolean {
    if (!this.groupId || !this.tileMoved || !this.tileSceneMatches() || this.draggedTileId < 0) { return false; }
    try {
      const ui = this.getUIContext();
      // Use the grid's bottom edge, not the moving drop bar's transition bounds.
      const rect = ui.getComponentUtils().getRectangleById('phoneGroupGrid');
      const left = ui.px2vp(rect.windowOffset.x);
      const bottom = ui.px2vp(rect.windowOffset.y + rect.size.height);
      return rect.size.height > 0 && event.x >= left && event.x <= left + ui.px2vp(rect.size.width) &&
        event.y >= bottom - 56 && event.y <= bottom;
    } catch (_) { return false; }
  }

  private dropMember(event: ItemDragInfo, index: number, at: number, ok: boolean): void {
    const tab = this.dragTiles()[index];
    if (tab && tab.id === this.draggedTileId && tab.group === this.groupId && this.tileSceneMatches() &&
        !this.tileMoved && this.heldTileId === tab.id) {
      this.cancelTileTouch();
      this.openTileMenu(tab);
      return;
    }
    if (ok && tab && tab.id === this.draggedTileId && tab.group === this.groupId && !tab.groupShared &&
        this.memberDropTarget(event)) {
      this.cancelTileTouch();
      this.hubCommand({command:'ungroup', ids:[tab.id]});
      return;
    }
    this.dropTile(index, at, ok);
  }

  @Builder
  groupDialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#66000000').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM]).onClick(() => { this.groupId = ''; }).transition(fadeSurface())
      // An ArkUI overlay intercepts the panel even while empty, and its
      // contents cannot be measured by getRectangleById during a drag.
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          if (this.selectingMembers) {
            Row() {
              PhoneActionButton({ source: $r('app.media.phone_back'), label: '取消选择', activate: () => this.finishMemberSelection() })
              Text(this.chosenTabs.length ? '已选择 ' + this.chosenTabs.length + ' 项' : '选择内容').layoutWeight(1).fontSize(16).fontColor(this.colors.ink)
              PhoneActionButton({ source: $r('app.media.phone_more'), label: '更多选项',
                activate: () => this.openGroupToolbar() }).id('phoneMemberSelectionMore')
            }.height(56).width('100%').transition(popupTransition())
          } else {
            Row() {
              PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回标签页', activate: () => { this.groupId = ''; } })
              Button({type:ButtonType.Circle}) {
                Circle().width(16).height(16).fill(groupColorHex(this.hubTabs().find((tab: PhoneTab) =>
                  tab.group === this.groupId)?.groupColor ?? 0, this.darkArtwork()))
              }.width(32).height(40).backgroundColor(Color.Transparent).padding(0).accessibilityText('修改分组颜色')
                .onClick(() => {
                  const member = this.hubTabs().find((tab: PhoneTab) => tab.group === this.groupId);
                  if (member) { this.promptGroup('color', member, this.hubPrivate); }
                })
              TextInput({ controller: this.groupNameInput,
                text: this.hubTabs().find((tab: PhoneTab) => tab.group === this.groupId)?.groupName || '',
                placeholder: this.hubTabs().filter((tab: PhoneTab) => tab.group === this.groupId).length + ' 个标签页' })
                .layoutWeight(1).fontSize(18).backgroundColor(Color.Transparent)
                .enabled(!this.hubTabs().find((tab: PhoneTab) => tab.group === this.groupId)?.groupShared)
                .id('phoneGroupName').onFocus(() => this.beginGroupName())
                .onChange((text: string) => { if (this.editingGroup) { this.editingGroup.title = text; } })
                .onBlur(() => this.commitGroupName()).onSubmit(() => this.commitGroupName())
              if (!this.hubTabs().find((tab: PhoneTab) => tab.group === this.groupId)?.groupShared) {
                PhoneActionButton({ source: $r('app.media.phone_add'), label: '在组内新建标签页',
                  activate: () => this.newGroupMember() }).id('phoneGroupDialogNewTab')
              }
              PhoneActionButton({ source: $r('app.media.phone_more'), label: '标签页组的更多选项',
                activate: () => this.openGroupToolbar() }).id('phoneGroupDialogMore')
            }.height(56).width('100%')
          }
          PhoneEdgeStretch({ scroller: this.groupTabsScroller, blocked: () => this.draggedTileId >= 0 }) {
            Grid(this.groupTabsScroller) {
              ForEach(this.hubTabs().filter((tab: PhoneTab) => tab.group === this.groupId), (tab: PhoneTab) => {
                GridItem() { this.card(tab, this.hubPrivate, false) }
                  .onTouch((e: TouchEvent) => this.tileTouch(tab, e))
                  .scale({x:this.heldTileId === tab.id ? 0.8 : 1, y:this.heldTileId === tab.id ? 0.8 : 1})
              }, (tab: PhoneTab) => tab.id + ':' + !!tab.pinned + ':' + tab.title + ':' + tab.url)
            }.id('phoneGroupGrid').edgeEffect(EdgeEffect.None).columnsTemplate(tabColumns(this.largeScreen, this.windowWidth))
            .rowsGap(12).columnsGap(12).width('100%').layoutWeight(1).padding(12)
            .editMode(!this.tabQuery && !this.choosingTabs && !this.selectingMembers).supportAnimation(true)
            .onItemDragStart((_e: ItemDragInfo, index: number) => this.startTileDrag(index))
            .onItemDragMove((e: ItemDragInfo) => {
              this.trackTileMovement(e.x, e.y);
              this.removingMember = this.memberDropTarget(e);
            })
            .onItemDragLeave(() => { this.removingMember = false; })
            .onItemDrop((e: ItemDragInfo, index: number, at: number, ok: boolean) => this.dropMember(e, index, at, ok))
            .onDisAppear(() => this.cancelTileTouch())
          }
        }.width('100%').height('100%')
        this.memberDropBar()
      }.id('phoneGroupPanel').width('94%').height('88%').borderRadius(20)
        .backgroundColor(this.colors.toolbar).clip(true).transition(this.groupTransition())
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }

  @Builder
  memberDropBar() {
    if (this.draggedTileId >= 0 && this.groupId &&
        this.hubTabs().some((tab: PhoneTab) => tab.id === this.draggedTileId && !tab.groupShared && tab.group === this.groupId)) {
      Text(this.dragTiles().length === 1 ? '移除标签页并删除分组' : '从分组中移除标签页')
        .id('phoneRemoveFromGroup').fontSize(14).fontWeight(FontWeight.Medium)
        .textAlign(TextAlign.Center).height(56).width('100%')
        .fontColor(this.removingMember ? this.colors.onSelected : this.colors.ink)
        .backgroundColor(this.removingMember ? this.colors.accent : this.colors.folderTile)
        .animation({ curve: settingsPageSpring }).hitTestBehavior(HitTestMode.None)
        .transition(barTransition(56))
    }
  }

  private swipeTile(tab: PhoneTab, priv: boolean, wholeGroup: boolean): void {
    if (!this.tabSheet || priv !== this.hubPrivate || this.choosingTabs) { return; }
    const tabs = this.hubTabs();
    const current = tabs.find((item: PhoneTab) => item.id === tab.id);
    if (!current || current.pinned || current.group !== tab.group) { return; }
    const closing = wholeGroup && current.group ?
      tabs.filter((item: PhoneTab) => item.group === current.group) : [current];
    if (closing.some((item: PhoneTab) => !!item.pinned)) { return; }
    this.hubCommand({command:'close', ids:closing.map((item: PhoneTab) => item.id), wholeGroup});
  }

  @Builder
  card(tab: PhoneTab, priv: boolean, wholeGroup: boolean) {
    PhoneSwipeDismiss({ enabledSwipe: !this.selectingMembers && !this.choosingTabs && !tab.pinned && this.heldTileId !== tab.id,
      dismiss: () => this.swipeTile(tab, priv, wholeGroup) }) {
      if (wholeGroup) { this.groupCard(tab) } else { this.tabCardContent(tab) }
    }
  }

  @Builder
  tabCardContent(tab: PhoneTab) {
    Column() {
      Row() {
        if (this.isStart(tab.url)) {
          Image($r('app.media.phone_chromium')).width(16).height(16).objectFit(ImageFit.Contain)
        } else {
          PhoneSiteIcon({ url: tab.url, diameter: 20, icons: this.icons, fetch: (url: string) => { if (!this.hubPrivate) { this.send('favicon', url); } } })
        }
        Text(this.isStart(tab.url) ? '新标签页' : (tab.title || this.host(tab.url)))
          .fontSize(14).fontWeight(FontWeight.Medium).maxLines(1).margin({ left: 8 })
          .textOverflow({ overflow: TextOverflow.MARQUEE }).marqueeOptions({ start: false, fadeout: true })
          .layoutWeight(1).fontColor((this.choosingTabs || this.selectingMembers ? this.chosenTabs.includes(tab.id) : tab.id === this.hubActive()) ? this.colors.onSelected : this.colors.ink)
        if (tab.pinned) {
          Image($r('app.media.phone_tile_pin')).width(16).height(16).accessibilityText('已固定')
            .fillColor((this.choosingTabs || this.selectingMembers ? this.chosenTabs.includes(tab.id) : tab.id === this.hubActive()) ? this.colors.onSelected : this.colors.ink)
        }
        if (this.choosingTabs || this.selectingMembers) {
          PhoneHubSelectionMark({ checked: this.chosenTabs.includes(tab.id) })
        } else {
          Button({ type: ButtonType.Circle }) { Image($r('app.media.phone_close')).width(18).height(18).fillColor((this.choosingTabs || this.selectingMembers ? this.chosenTabs.includes(tab.id) : tab.id === this.hubActive()) ? this.colors.onSelected : this.colors.ink) }
            .width(32).height(32).padding(0).backgroundColor(Color.Transparent)
            .id('phoneCloseTab' + tab.id).accessibilityText('关闭标签页').onClick(() => {
              if (this.tileBlockClick !== tab.id) { this.hubCommand({ command: 'close', ids: [tab.id] }); }
            })
        }
      }.height(40).width('100%').padding({ left: 7, right: 4 })
      Stack() {
        if (this.hubPrivate && this.isStart(tab.url)) {
          this.icon(() => $r('app.media.phone_menu_incognito'), 40)
        } else if (!this.hubPrivate && tab.id === this.hubImageTab && this.hubImage &&
            (this.isStart(tab.url) ? '' : tab.url) === this.hubImageUrl) {
          PhoneGridThumbnail(this.hubImage, this.hubImageAspect, this.hubThumbnailRatio(), true)
        } else if (!this.hubPrivate && this.isStart(tab.url) && this.homePreview(tab.id)) {
          PhoneGridThumbnail(this.homePreview(tab.id)!.image, this.homePreview(tab.id)!.aspect, this.hubThumbnailRatio(), true)
        } else if (this.cardPreview(tab)) {
          this.gridCachedTabImage(this.cardPreview(tab)!)
        } else { this.previewPlaceholder(tab) }
      }.id('phoneThumbnail' + tab.id).alignContent(Alignment.Top).width('100%').aspectRatio(this.hubThumbnailRatio())
        .opacity(this.hubFlying && this.flightTab?.id === tab.id ? 0 : 1)
        .borderRadius({ topLeft: 12, topRight: 12, bottomLeft: 20, bottomRight: 20 }).clip(true)
        .backgroundColor(this.isStart(tab.url) ? this.colors.ntp : this.colors.page)
    }.id('phoneTabCard' + tab.id).width('100%').padding({ left: 4, right: 4, bottom: 4 }).borderRadius(24)
      .backgroundColor((this.choosingTabs || this.selectingMembers ? this.chosenTabs.includes(tab.id) : tab.id === this.hubActive()) ? this.colors.selected : this.colors.card)
      .opacity(this.animatingBottomToolbar() && this.flightTab?.id === tab.id ? this.hubOpacity : 1)
      .onClick(() => {
        if (this.tileBlockClick === tab.id) { return; }
        if (this.choosingTabs || this.selectingMembers) { this.toggleTab(tab.id); } else { this.hubCommand({ command: 'select', ids: [tab.id] }); }
      })
  }

  @Builder
  previewPlaceholder(tab: PhoneTab) {
    if (this.isStart(tab.url)) {
      if (this.homeProvider.google || this.doodle.light) {
        Image(this.providerLogo()).width('55%').height(40).objectFit(ImageFit.Contain)
      } else {
        Text(this.searchHint()).fontSize(12).fontColor(this.homeSearchInk(true)).maxLines(1)
          .padding(10).backgroundColor(this.ntpAccent()).borderRadius(22)
      }
    } else if (nativeTabScene(tab.url, this.hubPrivate)) {
      PhoneSiteIcon({url:tab.url, diameter:40})
    } else {
      Text(this.host(tab.url)).fontSize(15).fontColor(this.colors.subtle)
        .maxLines(2).textAlign(TextAlign.Center).padding(12)
    }
  }

  private homePreview(id: number): HomeTabPreview | undefined {
    return this.homePreviews.find((p: HomeTabPreview) => p.id === id);
  }

  private discardTabPreview(preview: TabPreview): void {
    if (preview.key) { this.previewCache?.discard(preview.key, preview.source); }
    if (this.flightPreview?.source === preview.source) { this.flightPreview = undefined; }
  }

  @Builder
  gridCachedTabImage(preview: TabPreview) {
    PhoneGridThumbnail(preview.source, preview.aspect, this.hubThumbnailRatio(), true, () => this.discardTabPreview(preview))
  }

  // Match the card's crop at the grid end of the animation. Keep the
  // viewport at 1:1 at the page end, even after a display change.
  private flightImageWidth(): number {
    const aspect = this.flightPreview?.aspect ?? (this.hubImage ? this.hubImageAspect : 0);
    return this.hubBounds.width + this.hubCornerFraction * Math.max(0, this.hubBounds.height * aspect - this.hubBounds.width);
  }

  @Builder
  cachedTabImage(preview: TabPreview) {
    Image(preview.source).draggable(false).width('100%').aspectRatio(preview.aspect).constraintSize({maxHeight:10000})
      .position({x:0, y:0}).objectFit(ImageFit.Contain).syncLoad(true)
      .onError(() => this.discardTabPreview(preview))
  }

  @Builder
  tabMotionImage() {
    Image(this.hubImage).draggable(false).width('100%').aspectRatio(this.hubImageAspect)
      .constraintSize({maxHeight:10000}).position({x:0, y:0}).objectFit(ImageFit.Fill).syncLoad(true)
  }

  private setHubSearch(open: boolean): void {
    if (!this.tabSheet || this.windowWidth < 600 || this.choosingTabs || this.hubSearchOpen === open) { return; }
    const ui = this.getUIContext();
    const run = ++this.hubSearchRun;
    if (!open) {
      this.hideVisibleKeyboard();
      ui.getFocusController().clearFocus();
      this.hubSearchFocused = false;
      this.tabQuery = '';
    }
    ui.animateTo({ curve: settingsPageSpring }, () => { this.hubSearchOpen = open; });
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.hubSearchRun || !this.tabSheet || this.hubSearchOpen !== open ||
          this.windowWidth < 600 || this.library || this.inactiveScene || this.groupId ||
          this.menuOpen || this.choosingTabs || this.lockCoversTabs()) { return; }
      ui.getFocusController().requestFocus(open ? 'phoneHubSearchInput' : 'phoneHubSearchButton');
    }));
  }

  @Builder
  tabGrid() {
    Column() {
      Stack() {
      Row({ space: 2 }) {
        if (this.choosingTabs) {
          PhoneHubSelection({ tabs: this.hubTabs(), selectedIds: this.chosenTabs, incognito: this.hubPrivate,
            dismiss: () => { this.choosingTabs = false; this.chosenTabs = []; },
            perform: (action: string, ids: number[]) => this.hubSelectionAction(action, ids) })
        } else {
          Button({ type: ButtonType.Normal }) {
            Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.onSelected)
          }.width(40).height(40).borderRadius(12).padding(0).backgroundColor(this.colors.selected)
            .accessibilityText('新建标签页').onClick(() => this.switchMode(this.hubPrivate))
          Blank()
          if (this.windowWidth >= 600) {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.phone_search')).width(24).height(24).fillColor(this.colors.ink).focusable(false)
            }.id('phoneHubSearchButton').width(44).height(48).padding(0).backgroundColor(Color.Transparent)
              .accessibilityText('搜索').onClick(() => this.setHubSearch(true))
          }
          if (!this.groupsPane) {
            PhoneActionButton({ source: $r('app.media.phone_more'), label: '标签页菜单', activate: () => this.openMenu() })
          }
          if (this.windowWidth >= 600) {
            PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭',
              activate: () => this.navigateBack() }).id('phoneHubCloseButton')
          }
        }
      }.width('100%').height(56).padding({ left: this.choosingTabs ? 0 : 16, right: 0 })
      if (!this.choosingTabs) {
        Stack({alignContent:Alignment.Start}) {
          Column().width(40).height(40).borderRadius(12).backgroundColor(this.colors.page)
            .translate({x:this.groupsPane ? (this.privateIds.length ? 80 : 40) : this.hubPrivate ? 40 : 0})
            .animation({curve:settingsPageSpring}).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          Row() {
            Button({ type: ButtonType.Normal }) {
              Text((this.regularTabs.length) > 99 ? ':D' :
                String(this.regularTabs.length)).fontWeight(FontWeight.Bold).fontSize(11)
                .textAlign(TextAlign.Center).fontColor(this.colors.ink)
                .border({ width: 2, radius: 4, color: this.colors.ink }).width(18).height(18)
            }.width(40).height(40).padding(0).borderRadius(12)
              .backgroundColor(Color.Transparent)
              .id('phoneRegularPane').accessibilityText('普通标签页').onClick(() => this.focusPane(false))
            if (this.privateIds.length > 0) {
              Button({ type: ButtonType.Normal }) { this.icon(() => $r('app.media.phone_menu_incognito'), 24) }
                .width(40).height(40).padding(0).borderRadius(12)
                .backgroundColor(Color.Transparent)
                .id('phonePrivatePane').accessibilityText('无痕标签页').onClick(() => this.focusPane(true))
            }
            Button({ type: ButtonType.Normal }) { this.icon(() => $r('app.media.phone_hub_groups'), 24) }
              .width(40).height(40).padding(0).borderRadius(12)
              .backgroundColor(Color.Transparent)
              .id('phoneGroupPane').accessibilityText('标签页组').onClick(() => this.focusPane(false, true))
          }
        }.height(48).padding(4).borderRadius(16).backgroundColor(this.colors.hubSwitch)
          .gesture(PanGesture({direction:PanDirection.Horizontal, distance:12})
            .onActionEnd((e: GestureEvent) => this.swipeHubHeader(e.offsetX)))
      }
      }.height(56 + this.topInset).width('100%').padding({top:this.topInset})
        .visibility(this.hubSearchOpen && !this.choosingTabs ? Visibility.None : Visibility.Visible)
        .backgroundColor(this.colors.toolbar)
        // Only a top toolbar can cross-fade into the hub header. On bottom
        // layouts a transparent header would reveal a second copy of the page.
        .opacity(this.hubFlying && this.flightTab && !this.flightPage.bottomControls &&
          (!this.hubSelection || this.hubSelection.id === this.activeId) ? this.hubOpacity : 1)
      if (!this.choosingTabs && (this.windowWidth < 600 || this.hubSearchOpen)) {
        Row() {
          if (this.hubSearchOpen) {
            PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回',
              activate: () => this.setHubSearch(false) })
          }
          TextInput({ text: this.tabQuery, placeholder: this.hubPrivate ? '搜索无痕式标签页' : '搜索标签页' }).fontSize(16)
            .id('phoneHubSearchInput').placeholderColor(this.colors.subtle).fontColor(this.colors.ink).height(40).layoutWeight(1)
            .borderRadius(20).padding({ left: 16, right: 16 }).backgroundColor(this.colors.field)
            .onFocus(() => { this.hubSearchFocused = true; })
            .onBlur(() => { this.hubSearchFocused = false; })
            .onChange((query: string) => { this.tabQuery = query; })
          if (this.hubSearchOpen && this.tabQuery) {
            PhoneActionButton({ source: $r('app.media.phone_close'), label: '清除搜索内容', activate: () => {
              this.tabQuery = '';
              this.getUIContext().getFocusController().requestFocus('phoneHubSearchInput');
            } })
          }
        }.width('100%').padding({ left: this.hubSearchOpen ? 4 : 16, right: 16,
          top: this.hubSearchOpen ? this.topInset + 4 : 8, bottom: this.hubSearchOpen ? 4 : 8 })
          .backgroundColor(this.colors.toolbar)
      }
      Stack({alignContent:Alignment.TopStart}) {
        if (this.groupsPane && !this.tabQuery.trim()) {
          Column() { this.hubGroupList() }
            .onAppear(() => { if (this.showSavedGroups()) { this.send('listSavedGroups'); } })
            .onDisAppear(() => { this.savedGroups = []; this.groupUpdates = []; })
            .width('100%').height('100%').backgroundColor(this.colors.toolbar).zIndex(1)
            .transition(TransitionEffect.translate({x:'100%'}))
        } else {
          Column() {
            PhonePaneMotion({route:this.hubPrivate ? 'hub/regular/private' : 'hub/regular'}) {
              this.hubList()
            }
          }.width('100%').height('100%').transition(TransitionEffect.translate({x:'-20%'}))
        }
      }.layoutWeight(1).width('100%').clip(true).backgroundColor(this.colors.toolbar)
    }.height('100%').width('100%').backgroundColor(this.colors.toolbar)
      .hitTestBehavior(this.tabSheet ? HitTestMode.Default : HitTestMode.Block)
      .accessibilityLevel(this.tabSheet ? 'auto' : 'no-hide-descendants')
      .opacity(this.largeScreen || this.hubFlying && this.flightTab ? 1 : this.hubOpacity)
      .translate({y: this.largeScreen ? (1 - this.hubOpacity) * this.windowHeight : 0})
  }

  private showSavedGroups(): boolean {
    return this.tabSheet && this.groupsPane && !this.hubPrivate && !this.tabQuery.trim() && !this.lockCoversTabs();
  }

  // Android's TabGroupListMediator orders open and closed groups together.
  // Local IDs and saved GUIDs are distinct even for identically named groups.
  private groupListRows(): GroupListEntry[] {
    const updates = new Map<string, GroupUpdate>();
    this.groupUpdates.forEach((item: GroupUpdate) => { updates.set(item.group, item); });
    const local = new Map<string, GroupListEntry>();
    for (const tab of this.hubTabs()) {
      if (!tab.group) { continue; }
      // Android's revisit list requires a sync identity. Local-only groups
      // still belong on the regular grid, including during session restore.
      const update = updates.get(tab.group);
      if (!update) { continue; }
      let row = local.get(tab.group);
      if (!row) {
        row = { local: tab, title: tab.groupName || update.title || '', guid: '', color: tab.groupColor ?? 0,
          count: 0, updated: update.updated, urls: [], revision: '', shared: tab.groupShared };
        local.set(tab.group, row);
      }
      row.count++;
      row.updated = Math.max(row.updated, tab.lastActive || 0);
      if (row.urls.length < 4) { row.urls.push(tab.url); }
    }
    const rows = Array.from(local.values());
    for (const saved of this.savedGroups) {
      rows.push({ title: saved.title, guid: saved.guid, count: saved.count, color: saved.color,
        updated: saved.updated, urls: saved.urls, revision: saved.revision, shared: saved.shared, closing: saved.closing });
    }
    rows.sort((a: GroupListEntry, b: GroupListEntry) => b.updated - a.updated);
    if (rows.length) {
      rows[0].first = true;
      rows[rows.length - 1].last = true;
    }
    return rows;
  }

  private currentSavedGroup(item: SavedPhoneGroup): boolean {
    return this.showSavedGroups() && !!item.guid && !!item.revision &&
      this.savedGroups.some((group: SavedPhoneGroup) => group.guid === item.guid && group.revision === item.revision);
  }

  private openGroupRow(row: GroupListEntry): void {
    if (!this.showSavedGroups()) { return; }
    if (row.local?.group) {
      const group = row.local.group;
      if (this.hubTabs().some((tab: PhoneTab) => tab.group === group)) {
        this.focusPane(false);
        this.groupOrigin = undefined;
        this.groupId = group;
      }
    } else if (this.currentSavedGroup(row)) {
      this.send('reopenSavedGroup', row.guid);
    }
  }

  private deleteSavedGroup(row: SavedPhoneGroup): void {
    if (!row.shared && this.currentSavedGroup(row)) {
      this.send('deleteSavedGroup', JSON.stringify({ guid: row.guid, revision: row.revision }));
    }
  }

  private deleteGroupRow(row: GroupListEntry): void {
    if (!this.showSavedGroups() || this.groupPrompt || row.shared || row.local?.groupShared) { return; }
    if (row.local) {
      this.promptGroup('delete', row.local, false);
    } else if (this.currentSavedGroup(row)) {
      if (this.preferenceEnabled('skipGroupDelete')) { this.deleteSavedGroup(row); return; }
      this.groupPrompt = { action: 'delete', saved: row, group: '', ids: [], name: row.title,
        color: row.color, priv: false, hint: false };
    }
  }

  @Builder
  hubGroupList() {
    if (!this.groupListRows().length) {
      PhonePageScroll({ alignment: Alignment.Center }) {
        Column() {
          Image(this.largeScreen ? $r('app.media.phone_empty_tablet_groups') : $r('app.media.phone_empty_groups'))
            .width(130).height(130).accessibilityLevel('no')
          Text($r('app.string.phone_hub_groups_empty_title')).fontSize(18).lineHeight('24fp')
            .fontWeight(FontWeight.Medium).textAlign(TextAlign.Center).fontColor(this.colors.subtle)
            .constraintSize({maxWidth:341}).margin({top:18})
          Text(this.account.tabGroupSyncActive ? $r('app.string.phone_hub_groups_empty_sync') :
            $r('app.string.phone_hub_groups_empty_local')).fontSize(14).lineHeight('20fp')
            .textAlign(TextAlign.Center).fontColor(this.colors.subtle)
            .constraintSize({maxWidth:341}).margin({top:8})
        }.width('100%').padding({left:16,right:16,bottom:this.bottomInset + 56})
      }
    } else {
      PhoneEdgeStretch({ scroller: this.groupsScroller }) {
        List({ scroller: this.groupsScroller, space: 2 }) {
          ForEach(this.groupListRows(), (row: GroupListEntry) => {
            ListItem() {
              Stack({ alignContent: Alignment.End }) {
                PhoneGroupListRow({ title: row.title, count: row.count, updated: row.updated, urls: row.urls,
                  color: row.color, dark: this.darkArtwork(), first: !!row.first, last: !!row.last,
                  icons: this.icons, fetchIcon: (url: string) => {
                    if (this.showSavedGroups()) { this.send('favicon', url); }
                  } })
                  .id(row.local ? 'phoneGroupRowOpen' : row.closing ? 'phoneGroupRowClosing' : 'phoneGroupRowSaved')
                  .onClick(() => this.openGroupRow(row))
                Button({ type: ButtonType.Circle }) {
                  Image($r('app.media.phone_more')).width(24).height(24).fillColor(this.colors.subtle)
                }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
                  .id('phoneGroupRowMenu')
                  .accessibilityText('“' + (row.title || row.count + ' 个标签页') + '”标签页分组选项')
                  .bindMenu([
                    { value: '打开', action: () => this.openGroupRow(row) },
                    { value: '删除', enabled: !row.shared, action: () => this.deleteGroupRow(row) }
                  ], menuBlurOptions(this.colors))
              }.width('100%')
            }
          }, (row: GroupListEntry) => (row.local ? 'local:' + row.local.group : 'saved:' + row.guid) +
            ':' + row.revision + ':' + row.updated + ':' + row.count + ':' + row.color + ':' + row.title +
            ':' + !!row.first + ':' + !!row.last + ':' + !!row.shared + ':' + !!row.closing)
        }.edgeEffect(EdgeEffect.None).width('100%').layoutWeight(1)
          .padding({ left: Math.max(16, (this.windowWidth - 600) / 2),
            right: Math.max(16, (this.windowWidth - 600) / 2), top: 24 })
          .contentEndOffset(this.bottomInset)
      }
    }
  }

  @Builder
  hubList() {
      if (this.tabQuery.trim() && !this.shownTabs().length) {
        Text($r('app.string.phone_hub_search_empty')).fontSize(16).fontColor(this.colors.subtle)
          .width('100%').textAlign(TextAlign.Center).margin({top:32})
      } else if (!this.hubPrivate && !this.tabQuery.trim() && this.hubTabs().length === 0) {
        PhoneEdgeStretch({}) {
          if (this.inactiveVisible()) {
            Column() {
              this.inactiveEntry()
            }.width('100%').padding({ left: 16, right: 16, top: 8 })
          }
          Column() {
            Image($r('app.media.phone_empty_tabs')).width(130).height(130).accessibilityLevel('no')
            Text($r('app.string.phone_hub_empty_title')).fontSize(20).textAlign(TextAlign.Center)
              .fontWeight(FontWeight.Medium).fontColor(this.colors.ink).margin({top:16})
            Text($r('app.string.phone_hub_empty_detail')).fontSize(14).textAlign(TextAlign.Center)
              .fontColor(this.colors.subtle).margin({top:8})
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
            .padding({left:16,right:16,bottom:this.bottomInset + 56})
        }
      } else {
      PhoneEdgeStretch({ scroller: this.hubScroller, blocked: () => this.draggedTileId >= 0 }) {
        Grid(this.hubScroller) {
          if (this.inactiveVisible()) {
            GridItem() {
              this.inactiveEntry()
            }.columnStart(0)
              .columnEnd(tabColumns(this.largeScreen, this.windowWidth).split(' ').length - 1)
              .selectable(false).draggable(false)
          }
          ForEach(this.shownTabs(), (tab: PhoneTab) => {
            GridItem() {
              Stack() {
                Stack() {
                  this.card(tab, this.hubPrivate, !!tab.group && !this.tabQuery.trim())
                }.width('100%')
                  .scale({ x: this.hoveredTileId === tab.id ? 0.8 : 1, y: this.hoveredTileId === tab.id ? 0.8 : 1 })
              }.width('100%').borderRadius(24)
                .backgroundColor(this.hoveredTileId === tab.id ? this.colors.folderTile : Color.Transparent)
                .translate(this.tileShift(tab))
                .opacity(this.heldTileId === tab.id && this.reorderTileIndex !== this.dragOrigin ? 0 : 1)
            }.onTouch((e: TouchEvent) => this.tileTouch(tab, e))
              .scale({x:this.heldTileId === tab.id && !this.groupId ? 0.8 : 1,
                y:this.heldTileId === tab.id && !this.groupId ? 0.8 : 1})
          }, (tab: PhoneTab) => String(this.hubPrivate) + ':' + tab.id + ':' + !!tab.pinned + ':' +
            !!this.tabQuery.trim() + ':' + tab.title + ':' + tab.url + ':' + (tab.group || '') + ':' + (tab.groupName || '') +
            ':' + (tab.groupColor ?? 0) + ':' + (tab.group ? this.hubTabs().filter((item: PhoneTab) =>
              item.group === tab.group).map((member: PhoneTab) => member.id).join(',') : ''))
        }.id('phoneTabGrid').edgeEffect(EdgeEffect.None).width('100%').layoutWeight(1).columnsTemplate(tabColumns(this.largeScreen, this.windowWidth)).columnsGap(16).rowsGap(16)
          .onAppear(() => {
            const active = this.hubTabs().find((tab: PhoneTab) => tab.id === this.hubActive());
            const index = this.shownTabs().findIndex((tab: PhoneTab) => tab.id === active?.id ||
              (!!active?.group && active.group === tab.group));
            if (index > 0) { this.hubScroller.scrollToIndex(index + this.inactiveOffset(), false, ScrollAlign.AUTO); }
          })
          // GridEventHub moves the target BEFORE onItemDragMove when enabled.
          // Keep its slot fixed until dropTile decides between merge and reorder.
          .editMode(!this.tabQuery && !this.choosingTabs && !this.selectingMembers).supportAnimation(false)
          .onItemDragStart((e: ItemDragInfo, index: number) => this.startTileDrag(index - this.inactiveOffset(), e))
          .onItemDragMove((e: ItemDragInfo) => this.hoverTile(e))
          .onItemDragLeave(() => this.hoverTile())
          .onItemDrop((e: ItemDragInfo, index: number, at: number, ok: boolean) =>
            this.dropTile(index - this.inactiveOffset(), at, ok, e))
          .onDisAppear(() => this.cancelTileTouch())
          .contentEndOffset(this.bottomInset)
          .padding({ left: 16, right: 16, top: 8, bottom: 16 })
      }
      }
  }

  private openClearBrowsingData(): void {
    this.menuOpen = false;
    this.clearPeriod = 6;
    this.quickDelete = true;
  }

  private advancedDeletion(period: number): void {
    this.quickDelete = false;
    this.clearPeriod = period;
    if (this.library === 'settings') { this.pushSetting('删除浏览数据'); return; }
    this.library = 'clearData';
  }

  private exitDeletion(): void {
    if (this.quickDelete) { this.quickDelete = false; this.requestDiscover(); }
    else if (this.library === 'settings' && this.currentSettingsPage() === '删除浏览数据') { this.settingsNav.pop(); }
    else { this.exitSecondary(); }
  }

  private exitSecondary(): void {
    const path = this.menuNav.getAllPathName() || [];
    this.library = path.length > 1 ? path[path.length - 2] : '';
  }

  private resolveClosure(tabs: ClosedHubTab[], undo: boolean): void {
    this.send(undo ? 'undoPhoneClose' : 'commitPhoneClose', JSON.stringify(tabs.map((tab: ClosedHubTab) => tab.id)));
  }

  private startSnackbarTimer(held: boolean = false): void {
    clearTimeout(this.snackbarTimer);
    const current = this.snackbars[0];
    if (!current || held) { return; }
    const duration = accessibility.isOpenAccessibilitySync() ? 30000 :
      current.source === 'fullscreen' ? 3800 : current.action ? 10000 : 3000;
    this.snackbarTimer = setTimeout(() => this.dismissSnackbar(current.id, false), duration);
  }

  private postSnackbar(source: SnackbarSource, message: ResourceStr, action?: Resource,
    finish?: (undo: boolean) => void): void {
    const bar: PhoneSnackbarItem = { id: ++this.nextSnackbar, source, message, action, finish };
    const pending = [bar, ...this.snackbars.filter((item: PhoneSnackbarItem) => item.source !== 'notice')];
    const oldest = pending.length > 10 ? pending.pop() : undefined;
    this.snackbars = pending;
    this.startSnackbarTimer();
    oldest?.finish?.(false);
  }

  private clearSnackbars(source?: SnackbarSource): void {
    const removed = this.snackbars.filter((item: PhoneSnackbarItem) => !source || item.source === source);
    if (!removed.length) { return; }
    const clearingCurrent = removed[0].id === this.snackbars[0].id;
    this.snackbars = source ? this.snackbars.filter((item: PhoneSnackbarItem) => item.source !== source) : [];
    if (clearingCurrent) { this.startSnackbarTimer(); }
    removed.forEach((item: PhoneSnackbarItem) => item.finish?.(false));
  }

  private dismissSnackbar(id: number, undo: boolean): void {
    const current = this.snackbars[0];
    if (!current || current.id !== id) { return; }
    this.snackbars = this.snackbars.slice(1);
    this.startSnackbarTimer();
    current.finish?.(undo);
  }

  // UndoBarContentFactory counts whole groups separately from loose tabs.
  private closureMessage(tabs: ClosedHubTab[]): ResourceStr {
    const groups = new Map<string, ClosedHubTab>();
    let loose = 0;
    let saved = true;
    for (const tab of tabs) {
      if (tab.group && tab.groupTitle !== undefined) {
        groups.set(tab.group, tab);
        if (!tab.saved) { saved = false; }
      } else { loose++; }
    }
    const first = tabs[0];
    if (!groups.size) {
      return tabs.length > 1 ? $r('app.string.phone_tabs_closed', tabs.length) :
        first.start ? $r('app.string.phone_new_tab_closed') : $r('app.string.phone_tab_closed', first.title);
    }
    if (groups.size === 1 && !loose) {
      const name = first.groupTitle || tabs.length + ' 个标签页';
      return saved ? $r('app.string.phone_group_closed_saved', name) : $r('app.string.phone_group_closed', name);
    }
    const text = groups.size + ' 个标签页分组' + (loose ? '和 ' + loose + ' 个标签页' : '');
    return saved ? $r('app.string.phone_groups_closed_saved', text) : $r('app.string.phone_groups_closed', text);
  }

  // UndoClosureSnapshot.withoutTabs: externally resolved members no longer
  // belong to the old undo timer, even if it is below a newer snackbar.
  private removeClosureIds(ids: number[]): void {
    const removed = new Set<number>(ids);
    const top = this.snackbars[0]?.id;
    const bars: PhoneSnackbarItem[] = [];
    for (const item of this.snackbars) {
      const tabs = this.closureTabs.get(item.id);
      if (!tabs || !tabs.some((tab: ClosedHubTab) => removed.has(tab.id))) { bars.push(item); continue; }
      this.closureTabs.delete(item.id);
      const remaining = tabs.filter((tab: ClosedHubTab) => !removed.has(tab.id));
      if (remaining.length) {
        const id = ++this.nextSnackbar;
        this.closureTabs.set(id, remaining);
        bars.push({ id, source: 'tabs', message: this.closureMessage(remaining),
          action: $r('app.string.phone_closure_undo'), finish: (undo: boolean) => this.finishClosure(id, undo) });
      }
    }
    this.snackbars = bars;
    if (top !== bars[0]?.id) { this.startSnackbarTimer(); }
  }

  private commitMemberClosures(ids: number[]): void {
    // Settle only earlier *individual* closures of the affected groups.
    const groups = new Set<string>();
    for (const tab of this.regularTabs) {
      if (tab.group && ids.includes(tab.id)) { groups.add(tab.group); }
    }
    const prior: ClosedHubTab[] = [];
    this.closureTabs.forEach((tabs: ClosedHubTab[]) => {
      tabs.forEach((tab: ClosedHubTab) => {
        if (tab.group && groups.has(tab.group) && tab.groupTitle === undefined) { prior.push(tab); }
      });
    });
    if (!prior.length) { return; }
    this.removeClosureIds(prior.map((tab: ClosedHubTab) => tab.id));
    this.resolveClosure(prior, false);
  }

  private finishClosure(id: number, undo: boolean): void {
    const tabs = this.closureTabs.get(id);
    if (!tabs) { return; }
    this.closureTabs.delete(id);
    if (undo && this.emptyRegularHub && this.tabSheet) { this.keepHubOnUndo = true; }
    this.resolveClosure(tabs, undo);
  }

  private showClosure(tabs: ClosedHubTab[]): void {
    if (!tabs.length) { return; }
    if (!this.pageVisible || (this.tabSheet ? this.hubPrivate : this.privateMode)) {
      this.resolveClosure(tabs, false);
      return;
    }
    const id = this.nextSnackbar + 1;
    this.closureTabs.set(id, tabs);
    this.postSnackbar('tabs', this.closureMessage(tabs), $r('app.string.phone_closure_undo'),
      (undo: boolean) => this.finishClosure(id, undo));
  }

  private groupHubSelection(request: GroupSelection, target?: string): void {
    if (!this.tabSheet || this.lockCoversTabs() || request.priv !== this.hubPrivate || !request.selectionGroups) { return; }
    const model = this.hubTabs();
    const items = model.filter((item: PhoneTab) => request.ids.includes(item.id));
    const expected = request.selectionGroups;
    if (!items.length || items.length !== request.ids.length || items.some((tab: PhoneTab, i: number) =>
      tab.id !== request.ids[i] || tab.groupShared || (tab.group || '') !== expected[i]) ||
      model.some((tab: PhoneTab) => !!tab.group && expected.includes(tab.group) && !request.ids.includes(tab.id)) ||
      (target && !model.some((tab: PhoneTab) => tab.group === target && !tab.groupShared))) { return; }
    const params: GroupParams = { ids: request.ids, selectionGroups: expected, group: target,
      color: target ? undefined : this.nextGroupColor(request.priv) };
    if (request.priv) { this.privateCommand('groupTabs', JSON.stringify(params)); }
    else { this.send('groupTabs', JSON.stringify(params)); }
  }

  private hubSelectionAction(action: string, ids: number[]): void {
    if (!this.choosingTabs || !this.tabSheet || this.groupId || this.lockCoversTabs()) { return; }
    if (action === 'toggleAll') { this.chosenTabs = ids; return; }
    const model = this.hubTabs();
    const members = model.filter((tab: PhoneTab) => ids.includes(tab.id));
    if (!members.length || members.length !== ids.length) { return; }
    if (action === 'share' || action === 'bookmark') {
      const pages = members.filter((tab: PhoneTab) => /^https?:\/\/[^/@?#]+(?:[/?#]|$)/i.test(tab.url));
      this.useSelectedPages(action, pages, false);
      return;
    }
    this.choosingTabs = false;
    this.chosenTabs = [];
    if (action === 'close') {
      this.hubCommand({ command: 'close', ids, wholeGroup: true });
    } else if (action === 'group' && !members.some((tab: PhoneTab) => !!tab.groupShared)) {
      const common = members.every((tab: PhoneTab) => tab.group === members[0].group) ? members[0].group : undefined;
      const request: GroupSelection = { ids, priv: this.hubPrivate, sourceGroup: common,
        selectionGroups: members.map((tab: PhoneTab) => tab.group || '') };
      if (model.some((tab: PhoneTab) => !!tab.group && tab.group !== common && !tab.groupShared)) {
        this.groupPicker = request;
      } else { this.groupHubSelection(request); }
    } else if ((action === 'pin' || action === 'unpin') && !this.hubPrivate &&
        members.every((tab: PhoneTab) => !tab.group && !!tab.pinned === (action === 'unpin'))) {
      if (action === 'unpin') { members.reverse(); }
      members.forEach((tab: PhoneTab) => this.sendTileCommand('tilePin', tab));
    }
  }

  private chooseTabs(): void {
    this.menuOpen = false;
    this.hubSearchRun++;
    this.hubSearchOpen = false;
    this.tabQuery = '';
    this.groupsPane = false;
    this.choosingTabs = true;
    this.chosenTabs = [];
  }

  private closeAllFromMenu(): void {
    this.menuOpen = false;
    this.getUIContext().showAlertDialog({
      title: this.hubPrivate ? '要关闭所有无痕式标签页吗？' : '关闭所有标签页？', message: '将关闭 ' + this.hubTabs().length + ' 个标签页。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '关闭所有标签页', action: () => {
        if (!this.hubPrivate) {
          this.commitMemberClosures(this.regularTabs.map((tab: PhoneTab) => tab.id));
          this.send('stagePhoneCloseAll');
        }
        else if (this.privateMode) { this.changeModel(false, 'tabs', true); }
        else { this.hubCommand({ command: 'close', ids: this.hubTabs().map((t: PhoneTab) => t.id) }); }
      } }
    });
  }

  private menuItemLabel(label: string): string {
    return this.hubPrivate && label === '关闭所有标签页' ? '关闭所有无痕模式标签页' : label;
  }

  @Builder
  menuItem(source: Resource, label: string, click: () => void, enabled: boolean = true,
    highlight: boolean = false) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 12 }) {
        if (label === '设为默认浏览器') { Image(source).width(24).height(24) }
        else { Image(source).width(24).height(24).fillColor(this.colors.menuIcon).focusable(false) }
        Text(this.menuItemLabel(label)).fontSize(16).fontWeight(FontWeight.Normal).fontColor(this.colors.ink)
          .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (label === '桌面版网站') {
          Checkbox().selectedColor(this.colors.accent).select(this.desktopSite).width(18).height(18).hitTestBehavior(HitTestMode.None)
        }
      }.width('100%')
    }.width('100%').height(48).borderRadius(0).padding({ left: 16, right: 16 })
      .backgroundColor(highlight ? this.colors.menuTool : Color.Transparent).enabled(enabled).opacity(enabled ? 1 : 0.38)
      .accessibilityText(this.menuItemLabel(label)).onClick(click)
  }


  @Builder
  menuDivider() {
    Divider().strokeWidth(1).color(this.colors.menuRule)
      .width('calc(100% - 32vp)').margin({ top: 5, bottom: 5 })
  }

  private openStripMenu(id: number, anchor: number, group: boolean): void {
    this.stripMenuId = -1;
    this.stripMenuGroup = '';
    if (id < 0 || this.lockCoversTabs() || this.tabSheet || this.editing || this.library) { return; }
    const tab = this.tabs.find((item: PhoneTab) => item.id === id);
    if (!tab || (group && !tab.group)) { return; }
    this.stripMenuAnchor = anchor;
    this.stripMenuPrivate = this.privateMode;
    this.stripMenuGroup = group && tab.group ? tab.group : '';
    this.stripMenuId = id;
  }

  private stripGroupAction(owner: PhoneTab, action: string, title?: string, color?: number): void {
    if (!owner.group || owner.group !== this.stripMenuGroup || this.stripMenuId !== owner.id ||
        this.stripMenuPrivate !== this.privateMode || this.lockCoversTabs() || this.tabSheet) { return; }
    const members = this.groupModel(this.privateMode).filter((item: PhoneTab) => item.group === owner.group);
    const tab = members.find((item: PhoneTab) => item.id === owner.id);
    if (!tab || (tab.groupShared && action !== 'close')) { return; }
    if (action === 'edit') {
      const value = title?.trim();
      const params: GroupParams = { group: tab.group, color,
        title: value === members.length + ' 个标签页' ? '' : value };
      if ((color === undefined || color === tab.groupColor) &&
          (params.title === undefined || params.title === (tab.groupName || ''))) { return; }
      this.pageCommand('nameGroup', JSON.stringify(params));
      return;
    }
    this.stripMenuId = -1;
    if (action === 'new') {
      const params: GroupParams = { group: tab.group };
      this.pageCommand('newInGroup', JSON.stringify(params));
    } else if (action === 'close') {
      const ids = members.map((item: PhoneTab) => item.id);
      if (this.privateMode) { ids.forEach((id: number) => this.closePrivatePage(id)); }
      else {
        if (this.closureTabs?.size) { this.commitMemberClosures(ids); }
        this.send('stagePhoneClose', JSON.stringify(ids));
      }
    } else if (action === 'ungroup' || action === 'delete') {
      this.promptGroup(action, tab, this.privateMode);
    }
  }

  @Builder
  stripGroupContextMenu(tab: PhoneTab) {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').accessibilityLevel('no').onClick(() => { this.stripMenuId = -1; })
      Scroll() {
        Column() {
          if (!tab.groupShared) {
            TextInput({ text: tab.groupName || '', placeholder: this.tabs.filter((item: PhoneTab) =>
              item.group === tab.group).length + ' 个标签页' }).id('phoneStripGroupName')
              .fontSize(16).height(44).width('calc(100% - 32vp)').backgroundColor(this.colors.field)
              .onChange((value: string) => { this.stripGroupName = value; })
              .onFocus(() => { this.stripGroupName = undefined; })
              .onBlur(() => {
                if (this.stripGroupName !== undefined) { this.stripGroupAction(tab, 'edit', this.stripGroupName); }
              })
            Row() {
              ForEach(COLOR_NAMES, (label: string, index: number) => {
                Button({ type: ButtonType.Circle }) {
                  Circle().width(22).height(22).fill(groupColorHex(index, this.darkArtwork()))
                    .stroke(index === (tab.groupColor ?? 0) ? this.colors.ink : Color.Transparent).strokeWidth(2)
                }.layoutWeight(1).height(40).padding(0).backgroundColor(Color.Transparent)
                  .accessibilityText(label).accessibilityChecked(index === (tab.groupColor ?? 0))
                  .onClick(() => this.stripGroupAction(tab, 'edit', undefined, index))
              }, (label: string) => label)
            }.width('100%').padding({ left: 8, right: 8 })
            this.menuDivider()
            this.menuItem($r('app.media.phone_menu_new_tab'), '在组内添加新标签页', () => this.stripGroupAction(tab, 'new'))
            this.menuItem($r('app.media.phone_tile_ungroup'), '取消分组', () => this.stripGroupAction(tab, 'ungroup'))
          }
          this.menuItem($r('app.media.phone_tile_close_group'), '关闭标签页组', () => this.stripGroupAction(tab, 'close'))
          if (!tab.groupShared && !this.privateMode) {
            this.menuItem($r('app.media.phone_history_delete'), '删除标签页组', () => this.stripGroupAction(tab, 'delete'))
          }
        }.width('100%').padding({ top: 12, bottom: 8 })
      }.id('phoneStripGroupMenu').width(Math.min(320, this.windowWidth - 16)).scrollBar(BarState.Auto)
        .constraintSize({ maxHeight: Math.max(0, this.windowHeight - this.toolbarTop() - 16 -
          Math.max(this.bottomInset, this.getUIContext().px2vp(this.keyboardHeight))) })
        .position({ x: Math.max(8, Math.min(this.windowWidth - 328, this.stripMenuAnchor - 160)), y: this.toolbarTop() + 4 })
        .backgroundColor(this.colors.menu).borderRadius(24).clip(true)
        .shadow({ radius: 6, color: '#30000000', offsetY: 2 }).transition(popupTransition('50%', '0%'))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }

  private stripMenuAction(id: number, action: string): void {
    if (this.stripMenuId !== id || this.stripMenuPrivate !== this.privateMode) { return; }
    this.stripMenuId = -1;
    const tab = this.tabs.find((item: PhoneTab) => item.id === id);
    if (!tab) { return; }
    if (action === 'share') { this.showSystemShare(tab.url, tab.title); }
    else if (action === 'close') { this.closeStripTab(id); }
    else if (action === 'new') { this.switchMode(this.privateMode); }
    else if (action === 'group') {
      if (tab.group && this.lastMemberAction('ungroup', id, this.privateMode)) { return; }
      this.pageCommand(tab.group ? 'ungroup' : 'groupTabs', tab.group ? String(id) : JSON.stringify([id]));
    }
  }

  // Keep the menu in the same touch window as the strip. A long press may
  // continue into a reorder without another pointer down.
  @Builder
  stripContextMenu(tab: PhoneTab) {
    Stack({alignContent:Alignment.TopStart}) {
      Column().width('100%').height('100%').accessibilityLevel('no')
        .onClick(() => { this.stripMenuId = -1; })
      Scroll() {
        Column() {
          this.menuItem($r('app.media.phone_menu_new_tab'), '打开新的标签页', () => this.stripMenuAction(tab.id, 'new'))
          this.menuItem($r('app.media.phone_menu_group'), tab.group ? '从标签页组中移除' : '添加到新标签页组',
            () => this.stripMenuAction(tab.id, 'group'))
          if (/^https?:\/\//i.test(tab.url)) {
            this.menuItem($r('app.media.phone_share'), '分享…', () => this.stripMenuAction(tab.id, 'share'))
          }
          this.menuDivider()
          this.menuItem($r('app.media.phone_close'), '关闭', () => this.stripMenuAction(tab.id, 'close'))
        }.width('100%').padding({top:8,bottom:8})
      }.id('phoneStripMenu').width(230).scrollBar(BarState.Auto)
        .constraintSize({maxHeight:'calc(100% - ' + (this.toolbarTop() + this.bottomInset + 16) + 'vp)'})
        .position({x:Math.max(8,Math.min(this.windowWidth - 238,this.stripMenuAnchor - 115)),y:this.toolbarTop() + 4})
        .backgroundColor(this.colors.menu).borderRadius(24).clip(true)
        .shadow({radius:6,color:'#30000000',offsetY:2}).transition(popupTransition('50%', '0%'))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }

  // Toolbar long presses adapted from HelloZeroNick's PR #17. Keep the
  // omnibox on its own text-anchored system context menu.
  private dismissToolbarPopup(): void {
    this.toolbarPopup = undefined;
  }

  private openToolbarMenu(kind: string, id: string): void {
    if (!this.tabCanReturnToTop() || this.finding || this.groupPicker ||
        this.groupPrompt || this.sitePromptId || (!this.privateMode && this.awaitingRestore)) { return; }
    const tab = this.groupModel(this.privateMode).find((item: PhoneTab) => item.id === this.activeId);
    if (!tab) { return; }
    const ui = this.getUIContext();
    try {
      const rect = ui.getComponentUtils().getRectangleById(id);
      if (rect.size.width <= 0 || rect.size.height <= 0) { return; }
      const left = ui.px2vp(rect.windowOffset.x);
      const right = ui.px2vp(rect.windowOffset.x + rect.size.width);
      const centerY = ui.px2vp(rect.windowOffset.y + rect.size.height / 2);
      const bottom = this.toolbarAtBottom();
      const edge = (bottom ? this.windowHeight - centerY : centerY) + 12;
      const width = Math.min(this.windowWidth - 16, kind === 'tabs' ? 240 : kind === 'address' ? 184 : 164);
      if (width <= 0 || edge < 0 || edge >= this.windowHeight) { return; }
      const anchor = kind === 'address' ? left : (left + right) / 2;
      const x = Math.max(8, Math.min(this.windowWidth - width - 8,
        kind === 'address' ? left - 16 : kind === 'home' ? left : right - width));
      const pivot = Math.max(0, Math.min(100, (anchor - x) * 100 / width)) + '%';
      this.toolbarPopup = { kind, id: tab.id, priv: this.privateMode, group: tab.group, x, edge, width, bottom, pivot };
      phoneHaptic();
    } catch (_) { /* The button was detached during a toolbar layout change. */ }
  }

  private toolbarGroupLabel(popup: ToolbarPopup): string {
    const model = this.groupModel(popup.priv);
    const tab = model.find((item: PhoneTab) => item.id === popup.id);
    if (!tab || tab.group !== popup.group || tab.pinned || tab.groupShared) { return ''; }
    if (!model.some((item: PhoneTab) => !!item.group && !item.groupShared && item.group !== tab.group)) {
      return '添加到新标签页组';
    }
    return tab.group ? '将标签页移至分组' : '向分组添加标签页';
  }

  private placeToolbarTab(request: GroupSelection, group?: string, confirmed: boolean = false): void {
    if (this.lockCoversTabs() || request.ids.length !== 1) { return; }
    if (request.fromGroupDialog) {
      if (!this.tabSheet || this.hubPrivate !== request.priv ||
          (this.groupId !== request.sourceGroup && (this.groupId || !this.tabQuery.trim()))) { return; }
    } else if (this.tabSheet || this.privateMode !== request.priv || this.activeId !== request.ids[0]) { return; }
    const model = this.groupModel(request.priv);
    const tab = model.find((item: PhoneTab) => item.id === request.ids[0]);
    if (!tab || tab.pinned || tab.groupShared || tab.group !== request.sourceGroup ||
        (group && (group === tab.group || !model.some((item: PhoneTab) => item.group === group && !item.groupShared)))) {
      return;
    }
    if (!tab.group) {
      this.addToGroup(request.ids, request.priv, group);
      return;
    }
    const params: GroupParams = { ids: request.ids, sourceGroup: tab.group, group, fromGroupDialog: request.fromGroupDialog,
      sourceCount: model.filter((item: PhoneTab) => item.group === tab.group).length,
      color: group ? undefined : this.nextGroupColor(request.priv) };
    if (params.sourceCount === 1 && !confirmed) {
      this.promptGroup('remove', tab, request.priv, params);
      return;
    }
    if (request.fromGroupDialog) { this.groupId = ''; }
    if (request.priv) { this.privateCommand('groupTabs', JSON.stringify(params)); }
    else { this.send('groupTabs', JSON.stringify(params)); }
  }

  private toolbarAction(popup: ToolbarPopup, action: string): void {
    if (!this.toolbarPopup || this.toolbarPopup.id !== popup.id || this.toolbarPopup.kind !== popup.kind ||
        this.toolbarPopup.priv !== popup.priv) { return; }
    this.dismissToolbarPopup();
    if (this.activeId !== popup.id || this.privateMode !== popup.priv || !this.tabCanReturnToTop()) { return; }
    if (action === 'home' || action === 'shortcut') {
      this.action('open', 'chrome://settings/');
      if (this.library !== 'settings') { return; }
      if (action === 'home') {
        this.homeDraft = this.customHome;
        this.homeInvalid = false;
        this.pushSetting('首页', false);
      } else {
        this.pushSetting('外观', false);
        this.pushSetting('工具栏中的快捷方式', false);
      }
    } else if (action === 'close') {
      this.closeStripTab(popup.id);
    } else if (action === 'new' || action === 'private') {
      this.switchMode(action === 'private');
    } else if (action === 'group' && this.toolbarGroupLabel(popup)) {
      const request: GroupSelection = { toolbar: true, ids: [popup.id], priv: popup.priv, sourceGroup: popup.group };
      if (this.groupModel(popup.priv).some((item: PhoneTab) => !!item.group && !item.groupShared && item.group !== popup.group)) {
        this.groupPicker = request;
      } else { this.placeToolbarTab(request); }
    }
  }

  private addressMenuAction(action: string): void {
    if (!this.toolbarPopup || this.toolbarPopup.kind !== 'address' ||
        this.toolbarPopup.id !== this.activeId || this.toolbarPopup.priv !== this.privateMode) { return; }
    this.dismissToolbarPopup();
    if (action === 'position') { this.bottomToolbar = !this.bottomToolbar; }
    else if (action === 'copy') { this.copyAddressLink(); }
  }

  @Builder
  menuText(label: string, click: () => void) {
    Button({ type: ButtonType.Normal }) {
      Text(label).fontSize(16).fontColor(this.colors.ink)
    }.height(48).width('100%').borderRadius(0).backgroundColor(Color.Transparent)
      .padding({ left: 16, right: 16 }).align(Alignment.Start).onClick(click)
  }

  @Builder
  toolbarPopupMenu(popup: ToolbarPopup) {
    Stack({ alignContent: popup.bottom ? Alignment.BottomStart : Alignment.TopStart }) {
      Column().width('100%').height('100%').accessibilityLevel('no').onClick(() => this.dismissToolbarPopup())
      Scroll() {
        Column() {
          if (popup.kind === 'home') {
            this.menuItem($r('app.media.phone_omnibox_edit'), '修改主页', () => this.toolbarAction(popup, 'home'))
          } else if (popup.kind === 'shortcut') {
            this.menuText('修改快捷方式', () => this.toolbarAction(popup, 'shortcut'))
          } else if (popup.kind === 'address') {
            if (!this.largeScreen) {
              this.menuText(this.bottomToolbar ? '将地址栏移到顶部' : '将地址栏移到底部',
                () => this.addressMenuAction('position'))
            }
            if (this.currentUrl) {
              this.menuText('复制链接', () => this.addressMenuAction('copy'))
            }
          } else {
            this.menuItem($r('app.media.phone_close'), '关闭标签页', () => this.toolbarAction(popup, 'close'))
            this.menuDivider()
            this.menuItem($r('app.media.phone_menu_new_tab'), '打开新的标签页', () => this.toolbarAction(popup, 'new'))
            this.menuItem($r('app.media.phone_menu_incognito'), '打开新的无痕式标签页', () => this.toolbarAction(popup, 'private'))
            if (this.toolbarGroupLabel(popup)) {
              this.menuItem($r('app.media.phone_menu_group'), this.toolbarGroupLabel(popup), () => this.toolbarAction(popup, 'group'))
            }
          }
        }.width('100%').padding({ top: popup.kind === 'tabs' ? 4 : 8, bottom: popup.kind === 'tabs' ? 4 : 8 })
      }.id('phoneToolbarPopupMenu').width(popup.width).scrollBar(BarState.Auto)
        .constraintSize({ maxHeight: Math.max(0, this.windowHeight - popup.edge - (popup.bottom ? this.topInset : this.bottomInset) - 8) })
        .margin({ left: popup.x, top: popup.bottom ? 0 : popup.edge, bottom: popup.bottom ? popup.edge : 0 })
        .backgroundColor(this.colors.menu).borderRadius(24).clip(true)
        .shadow({ radius: 6, color: '#30000000', offsetY: 2 }).transition(popupTransition(popup.pivot, popup.bottom ? '100%' : '0%'))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }

  @Builder
  menu() {
    Stack({ alignContent: (!this.tabSheet && this.toolbarAtBottom()) ? Alignment.BottomEnd : Alignment.TopEnd }) {
      Column().height('100%').width('100%').onClick(() => { this.menuOpen = false; })
        .accessibilityLevel('no')
      Scroll() {
        Column() {
          if (!this.tabSheet && !this.fullToolbar()) {
            Row() {
              PhoneActionButton({ source: $r('app.media.phone_back'), label: '后退', activate: () => this.action('back'), available: this.back, inMenu: true })
              PhoneActionButton({ source: $r('app.media.phone_forward'), label: '前进', activate: () => this.action('forward'), available: this.forward, inMenu: true })
              PhoneActionButton({ source: this.bookmarkIcon(), label: this.pageBookmarkId ? '编辑书签' : '添加书签', activate: () => this.action('bookmark'), available: this.canSharePage(), inMenu: true })
              PhoneActionButton({ source: $r('app.media.phone_download'), label: '下载网页',
                activate: () => this.downloadPage(), available: this.canDownloadPage(), inMenu: true,
                highlight: this.highlightDownload() })
              PhoneActionButton({ source: this.loading ? $r('app.media.phone_close') : $r('app.media.phone_refresh'), label: this.loading ? '停止加载' : '刷新', activate: () => this.action(this.loading ? 'stop' : 'reload'), inMenu: true })
            }.width('100%').height(64).padding(8)
          }
          this.menuItem($r('app.media.phone_menu_new_tab'), '打开新的标签页', () => this.switchMode(false))
          this.menuItem($r('app.media.phone_menu_incognito'), '打开新的无痕式标签页', () => this.switchMode(true))
          if (this.tabSheet) {
            this.menuItem($r('app.media.phone_menu_group'), '新建标签页组', () => this.hubCommand({ command: 'newGroup' }))
            this.menuItem($r('app.media.phone_close'), '关闭所有标签页', () => this.closeAllFromMenu(), this.hubTabs().length > 0)
            this.menuItem($r('app.media.phone_menu_select'), '选择标签页', () => this.chooseTabs(), this.hubTabs().length > 0)
            if (!this.hubPrivate) {
              this.menuItem($r('app.media.phone_inactive_tabs'), '闲置标签页设置', () => {
                this.menuOpen = false;
                this.inactiveScene = 'settings';
              })
            }
            this.menuItem($r('app.media.phone_history_delete'), '删除浏览数据', () => this.openClearBrowsingData())
          } else {
            if (this.tabs.some((tab: PhoneTab) => tab.id === this.activeId && !tab.group)) {
              this.menuItem($r('app.media.phone_menu_group'), '添加到新标签页组', () => this.action('groupTabs', JSON.stringify([this.activeId])))
            }
            this.menuDivider()
            if (!this.privateMode || this.largeScreen) {
              this.menuItem($r('app.media.phone_history'), '历史记录', () => this.openManager('chrome://history/'))
            }
            if (!this.privateMode) {
            this.menuItem($r('app.media.phone_history_delete'), '删除浏览数据', () => this.openClearBrowsingData())
            if (this.hasSiteControls()) {
              this.menuItem($r('app.media.phone_tune'), '网站控件', () => this.openSiteControls())
            }
            }
            this.menuDivider()
            if (this.fullToolbar() && this.canSharePage() && !this.tabletButtons().bookmark) {
              this.menuItem(this.bookmarkIcon(), this.pageBookmarkId ? '编辑书签' : '添加书签', () => this.action('bookmark'))
            }
            if (this.fullToolbar() && !this.privateMode && this.regularWebDocument) {
              this.menuItem($r('app.media.phone_download'), '下载网页', () => this.downloadPage(),
                this.canDownloadPage(), this.highlightDownload())
            }
            this.menuItem($r('app.media.phone_menu_downloads'), '下载内容', () => this.openManager('chrome://downloads/'))
            this.menuItem($r('app.media.phone_menu_bookmarks'), '书签', () => this.openManager('chrome://bookmarks/'))
            if (!this.privateMode) {
              this.menuItem($r('app.media.phone_menu_recent'), '最近打开的标签页', () => this.openExtra('最近打开的标签页'))
            }
            if (!this.nativeScene() && (this.currentUrl || this.canSharePage())) {
              this.menuDivider()
              if (this.canSharePage()) {
                this.menuItem($r('app.media.phone_share'), '分享…', () => { this.sharePage(); })
              }
              this.menuItem($r('app.media.phone_menu_find'), '在网页中查找', () => {
                this.menuOpen = false;
                this.finding = true;
              })
              if (/^https?:/.test(this.currentUrl)) {
                if (!this.privateMode) {
                  this.menuItem($r('app.media.phone_menu_translate'), '翻译…', () => { this.action('translate'); })
                  if (this.showZoom) {
                    this.menuItem($r('app.media.phone_menu_zoom'), '缩放', () => {
                      this.menuOpen = false; this.zoomOrigin = ''; this.zoomPanel = true;
                      this.send('phoneZoom', JSON.stringify({tab:this.activeId}));
                    })
                  }
                  this.menuItem($r('app.media.phone_reading_list'), '显示阅读模式', () => this.action('reader'))
                }
                this.menuItem($r('app.media.phone_menu_desktop'), '桌面版网站', () => this.action('desktopSite', String(!this.desktopSite)))
              }
            }
            this.menuDivider()
          }
          this.menuItem($r('app.media.phone_menu_settings'), '设置', () => this.action('open', 'chrome://settings/'))
          if (!this.tabSheet) {
            if (this.showStartPage && !this.privateMode) {
              this.menuItem($r('app.media.phone_menu_customize'), '自定义新标签页', () => this.openExtra('自定义新标签页'))
            }
            this.menuItem($r('app.media.phone_menu_help'), '帮助和反馈', () => this.openExtra('帮助和反馈'))
            if (!this.defaultBrowser) {
              this.menuDivider()
              this.menuItem($r('app.media.phone_chromium'), '设为默认浏览器', () => this.openDefaultSettings())
            }
          }
        }.width('100%').padding({ top: this.tabSheet || this.fullToolbar() ? 10 : 0, bottom: 10 })
      }.id('phoneAppMenu').scrollBar(BarState.Auto).width(this.tabSheet ? 200 : 270)
        // The popup's parent already excludes the navigation indicator. Use
        // the page height for the menu limit and the safe edge for its anchor.
        .constraintSize({ maxWidth: 'calc(100% - 32vp)',
          maxHeight: 'calc(100% + ' + this.bottomInset + 'vp - ' + ((this.tabSheet ? this.topInset : this.toolbarTop()) + 16) + 'vp)' })
        .borderRadius(24).clip(true).backgroundColor(this.colors.menu)
        .shadow({ radius: 6, color: '#30000000', offsetY: 2 }).margin({ top: (this.tabSheet ? this.topInset : this.toolbarTop()) + 6, right: 6, bottom: (!this.tabSheet && this.toolbarAtBottom()) ? 6 : 0 })
        .transition(menuTransition(!this.tabSheet && this.toolbarAtBottom()))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }

  private extraPage(): boolean {
    return this.library === '最近打开的标签页' || this.library === '帮助和反馈' || this.library === 'downloadSettings';
  }

  private openExtra(page: string): void {
    this.menuOpen = false;
    if (page === '自定义新标签页') {
      this.themePane = 'main';
      this.closingCustomization = false;
      this.customizingHome = true;
      return;
    }
    if (this.library === 'settings' && page === '帮助和反馈') { this.pushSetting(page); return; }
    if (page === '最近打开的标签页' && this.largeScreen && !this.privateMode) {
      this.openManager('chrome://recent-tabs/');
      return;
    }
    this.library = page;
    if (page === '最近打开的标签页') { this.loadRecentTabs(); }
  }

  private openDefaultSettings(): void {
    this.menuOpen = false;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    context.startAbility({bundleName: 'com.huawei.hmos.settings', abilityName: 'com.huawei.hmos.settings.MainAbility',
      uri: 'default_browser_settings'}).catch((e: BusinessError) => {
      this.showNotice('无法打开系统默认浏览器设置');
    });
  }

  private pageRule(key: string): SiteSetting | undefined {
    return this.pageRules.find((item: SiteSetting) => item.key === key);
  }

  private setPageRule(key: string, on: boolean): void {
    const rule = this.pageRule(key);
    if (!rule?.editable || rule.enabled === on) { return; }
    const change: Record<string, string | number> = {};
    change['origin'] = this.siteOrigin;
    change[key] = on ? (rule.ask ? 0 : 1) : 2;
    this.send('pageSettings', JSON.stringify(change));
  }

  private backgroundUri(): string {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    return fileUri.getUriFromPath(context.filesDir + '/' + this.backgroundName);
  }

  private async removeHomeBackground(name: string): Promise<void> {
    if (!/^phone-ntp-[0-9]+$/.test(name)) { return; }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try { await fileIo.unlink(context.filesDir + '/' + name); } catch {}
  }

  private async pickHomeBackground(): Promise<void> {
    const picker = new photoAccessHelper.PhotoViewPicker();
    let name = '';
    try {
      const result = await picker.select({MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE, maxSelectNumber: 1});
      if (!result.photoUris.length) { return; }
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      name = 'phone-ntp-' + Date.now();
      const input = await fileIo.open(result.photoUris[0], fileIo.OpenMode.READ_ONLY);
      try { await fileIo.copyFile(input.fd, context.filesDir + '/' + name); } finally { await fileIo.close(input); }
      const previous = this.backgroundName;
      this.clearBackdrop(true);
      this.colorName = '';
      this.nextColor = 0;
      this.backgroundName = name;
      this.ensureThemeColors();
      await this.removeHomeBackground(previous);
    } catch {
      if (name) {
        await this.removeHomeBackground(name);
        this.showNotice('无法设置背景图片');
      }
    }
  }

  private clearLocalImage(): void {
    const old = this.backgroundName;
    if (old) { this.backgroundName = ''; this.removeHomeBackground(old); }
  }

  private ntpSurface(): ResourceColor {
    return PALETTES.find((palette: Palette) => palette.name === this.colorName)?.surface || this.colors.ntp;
  }

  // Android keeps search and action pills light over a wallpaper, even in dark mode.
  private homeSearchInk(subtle: boolean = false): ResourceColor {
    if (this.backgroundName || this.homeTheme.url) { return subtle ? '#444746' : '#1F1F1F'; }
    return subtle ? this.colors.subtle : this.colors.ink;
  }

  private ntpAccent(): ResourceColor {
    if (this.backgroundName || this.homeTheme.url) { return Color.White; }
    return PALETTES.find((palette: Palette) => palette.name === this.colorName)?.accent || this.colors.search;
  }

  private applyPalette(name: string, daily: boolean): void {
    if (daily && !name) {
      const choices = PALETTES.filter((palette: Palette) => palette.name !== this.colorName);
      name = choices[Math.floor(Math.random() * choices.length)].name;
    }
    this.clearBackdrop();
    this.clearLocalImage();
    this.colorName = name;
    this.ensureThemeColors();
    this.nextColor = daily ? Date.now() + 86400000 : 0;
  }

  private refreshHomeTheme(): void {
    if (this.nextColor > 0 && Date.now() >= this.nextColor) { this.applyPalette('', true); }
    if (!this.savedBackdrop && !this.pendingDaily && Date.now() >= this.refreshRetryAfter) {
      this.passiveRefresh = true;
      this.pendingDaily = true;
      this.send('themeMigrate', String(++this.backdropRequest));
      return;
    }
    if (this.homeTheme.daily && this.homeTheme.collection && !this.pendingDaily &&
        Date.now() >= Math.max(this.homeTheme.refreshAfter || 0, this.refreshRetryAfter)) {
      this.themeRequest('themeRefresh', this.homeTheme.collection);
    }
  }

  private clearBackdrop(replacing: boolean = false): void {
    this.resetWallpaperColors(replacing);
    ++this.backdropRequest;
    this.pendingDaily = false;
    this.homeTheme = {};
    this.savedBackdrop = '{}';
    this.refreshRetryAfter = 0;
  }

  private themeRequest(cmd: string, value: string = ''): void {
    if (cmd === 'themeCatalog') { this.catalogLoading = this.themeCollections.length === 0; }
    if (cmd === 'themeImages') { this.imagesLoading = true; this.themeImages = []; }
    if (cmd === 'themeDaily' || cmd === 'themeRefresh') {
      this.passiveRefresh = cmd === 'themeRefresh';
      this.pendingDaily = true;
      const req: DailyThemeRequest = {id:++this.backdropRequest, collection:value,
        token:cmd === 'themeRefresh' ? this.homeTheme.token || '' : ''};
      this.send(cmd, JSON.stringify(req)); return;
    }
    if (cmd === 'themeChoose') {
      this.pendingDaily = false;
      const req: FixedThemeRequest = {id: ++this.backdropRequest, url: value};
      this.send(cmd, JSON.stringify(req)); return;
    }
    this.send(cmd, value);
  }

  private backInCustomization(): void {
    if (this.themePane === 'main') { this.closingCustomization = true; }
    else { this.themePane = themeParent(this.themePane); }
  }

  @Builder
  customizeSheet() {
    PhoneCustomization({
      pane: $themePane, google: this.homeProvider.google, selected: $selectedCollection, collections: this.themeCollections,
      closing: this.closingCustomization, topInset: this.topInset, bottomInset: this.bottomInset, largeScreen: this.largeScreen,
      images: this.themeImages, theme: this.homeTheme, pendingDaily: this.pendingDaily,
      busy: this.themePane === 'catalog' ? this.catalogLoading : this.imagesLoading,
      request: (cmd: string, value?: string) => this.themeRequest(cmd, value || ''),
      dismissed: (url: string) => {
        this.customizingHome = false;
        if (url) { this.action('new', url); }
        else { this.requestDiscover(); }
      },
      setColor: (name: string, daily: boolean) => this.applyPalette(name, daily),
      pickImage: () => { this.pickHomeBackground(); },
      reset: () => {
        this.clearLocalImage();
        this.colorName = '';
        this.nextColor = 0;
        this.clearBackdrop();
      }
    })
  }

  private openSiteControls(): void {
    this.menuOpen = false;
    this.sitePane = '';
    this.showSiteUrl = false;
    this.siteOrigin = '';
    this.pageRules = [];
    this.siteDetails = {};
    this.siteSheet = true;
    this.send('pageSettings');
  }

  @Builder
  siteInfoRow(icon: Resource, title: () => string, detail: () => string, next: string) {
    Row({space: 16}) {
      this.icon(() => icon, 24)
      Column({space: 2}) {
        Text(title()).fontSize(16).fontColor(this.colors.ink)
        if (detail()) { Text(detail()).fontSize(14).fontColor(this.colors.subtle) }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      this.icon(() => $r('app.media.phone_theme_chevron'), 20)
    }.width('100%').constraintSize({minHeight: 56}).padding({left:20,right:20})
      .accessibilityGroup(true).onClick(() => { this.sitePane = next; })
  }

  @Builder
  siteControls() {
    PhoneSheetPages({route:this.sitePane ? 'site/' + this.sitePane : 'site', page:this.sitePaneContent.bind(this),
      surface:this.colors.module})
  }

  @Builder
  sitePaneContent(pane: string) {
    Column() {
      Row({space: 8}) {
        if (pane !== 'site') { PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回', activate: () => { this.sitePane = ''; } }) }
        Text((pane !== 'site' ? pane : '') || (this.showSiteUrl ? this.currentUrl : this.siteOrigin.replace(/^https?:\/\//, '').replace(/\/$/, '')))
          .layoutWeight(1).fontSize(this.showSiteUrl && pane === 'site' ? 16 : 22).fontWeight(FontWeight.Medium)
          .fontColor(this.colors.ink).maxLines(this.showSiteUrl ? 4 : 1)
          .textOverflow({overflow: TextOverflow.Ellipsis}).onClick(() => { this.showSiteUrl = !this.showSiteUrl; })
        PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭网站控件', activate: () => { this.siteSheet = false; } })
      }.width('100%').constraintSize({minHeight:56}).padding({left:pane !== 'site' ? 4 : 20,right:4})
      if (pane === '权限') {
        Column() {
          PhonePageScroll({ fit: true }) {
            Column() {
              ForEach(this.pageRules.map((rule: SiteSetting) => rule.key), (key: string) => {
                PreferenceSwitch({ label: siteLabels.get(key) || key, rowStyle: 'site',
                  isOn: !!this.pageRule(key)?.enabled, available: !!this.pageRule(key)?.editable,
                  change: (on: boolean) => this.setPageRule(key, on) })
              }, (key: string) => key)
            }.width('100%')
          }
        }.width('100%').height(this.windowHeight / 2)
      } else if (pane === 'Cookie 和网站数据') {
        PreferenceSwitch({ label: '允许第三方 Cookie', rowStyle: 'site',
          isOn: !!this.siteDetails.thirdPartyCookies, available: !!this.siteDetails.canEditCookies,
          change: (on: boolean) => this.send('pageSettings', JSON.stringify({origin: this.siteOrigin, thirdPartyCookies: on})) })
        if (this.siteDetails.allowedSites !== undefined) {
          Text('允许的网站：' + this.siteDetails.allowedSites + '　已屏蔽的网站：' + (this.siteDetails.blockedSites || 0))
            .width('100%').padding(20).fontSize(14).fontColor(this.colors.subtle)
        }
      } else if (pane === '连接信息') {
        Text(this.siteDetails.secureConnection ? '与此网站的连接是安全的' : '与此网站的连接不安全')
          .fontColor(this.colors.ink).width('100%').padding(20)
      } else if (this.siteDetails.pageInfoOrigin) {
        this.siteInfoRow($r('app.media.phone_history_info'), () => this.siteDetails.secureConnection ? '连接是安全的' : '连接不安全', () => '', '连接信息')
        this.siteInfoRow($r('app.media.phone_tune'), () => 'Cookie 和网站数据', () => this.siteDetails.thirdPartyCookies ? '允许第三方 Cookie' : '已屏蔽第三方 Cookie', 'Cookie 和网站数据')
        this.siteInfoRow($r('app.media.phone_menu_settings'), () => '权限', () => '', '权限')
      }
    }.width('100%').padding({bottom:16}).backgroundColor(this.colors.module)
  }

  @Builder
  savedBookmarkSheet() {
    // Anchor the surface to the edge-to-edge page. Only the card contents
    // need clearance above the gesture indicator when the keyboard is down.
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        PhoneMessageBanner({ messageKey: this.savedBookmark.id || '', atBottom: true,
          dismiss: () => { this.bookmarkSheet = false; }, hold: (held: boolean) => this.holdBookmarkSheet(held) }) {
          Column() {
            this.savedBookmarkCard()
          }.width('100%').padding({ bottom: Math.max(0, this.bottomInset - this.getUIContext().px2vp(this.keyboardHeight)) })
            .backgroundColor(this.colors.bookmarkSurface).borderRadius({ topLeft: 28, topRight: 28 })
            .shadow(ShadowStyle.OUTER_DEFAULT_SM)
        }
      }.width(this.fullToolbar() ? 480 : this.windowWidth > 680 ? 600 : '100%')
        .margin({ bottom: this.getUIContext().px2vp(this.keyboardHeight) })
        .transition(TransitionEffect.translate({ y: '100%' }).animation({ curve: settingsPageSpring }))
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  savedBookmarkCard() {
    Row({space:12}) {
      Stack() {
        PhoneSiteIcon({url:this.savedBookmark.url || '',diameter:32,icons:this.icons,
          fetch:(url: string) => this.send('favicon',url)})
      }.width(75).height(75).borderRadius(12).backgroundColor(this.colors.tile)
      Column({space:3}) {
        Text(this.savedTitle).fontSize(16).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
          .fontWeight(FontWeight.Medium).fontColor(this.colors.ink)
        Text(this.savedLocation).fontSize(14).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
          .fontColor(this.colors.subtle)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Image($r('app.media.phone_theme_chevron')).width(24).height(24).fillColor(this.colors.subtle)
    }.id('phoneSavedBookmarkCard').width('100%').padding({left:16,right:16,top:18,bottom:16})
      .accessibilityGroup(true).accessibilityText(this.savedTitle + '，' + this.savedLocation + '，编辑书签')
      .onClick(() => this.editSavedBookmark(this.savedBookmark))
  }

  @Builder
  pageActionCard() {
    Row({space:12}) {
      if (this.downloadId) {
        PhoneDownloadFeedback({complete:true})
      } else if (this.downloadDetail) {
        PhoneDownloadFeedback()
      } else {
        Image($r('app.media.phone_download')).width(24).height(24).fillColor(this.colors.accent)
      }
      Column({space:2}) {
        Text(this.pageActionMessage).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.colors.ink)
        if (this.downloadDetail) {
          Text(this.downloadDetail).fontSize(14).fontColor(this.colors.subtle).maxLines(2)
            .textOverflow({overflow:TextOverflow.Ellipsis})
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Button(this.pageActionButton).id('phoneDownloadBannerAction').height(40).fontSize(14)
        .fontColor(this.colors.accent).backgroundColor(Color.Transparent).onClick(() => {
          const id = this.downloadId;
          this.dismissPageAction();
          if (id) { this.send('downloadOpen', id); }
          else { this.openManager('chrome://downloads/'); }
        })
    }.id('phoneDownloadBanner').width('100%').constraintSize({minHeight:72}).padding({left:16,right:8,top:8,bottom:8})
      .borderRadius(16).backgroundColor(this.colors.module).shadow(ShadowStyle.OUTER_DEFAULT_XS)
  }

  // Android's message_banner_view.xml uses the same 380 dp cap in both
  // orientations, with 12 dp on each side for the shadow. Limit the wrapper
  // so the swipe area follows the card, including after a fold or resize.
  @Styles
  topMessageBounds() {
    .width('calc(100% - 24vp)').constraintSize({maxWidth:380})
    .margin({top:this.topInset + this.visibleTop() + 8})
  }

  private topMessageTimeout(duration: number): number {
    if (!this.pageVisible || this.menuOpen || this.library || this.tabSheet || this.translationPicker) { return 0; }
    return accessibility.isOpenAccessibilitySync() ? 30000 : duration;
  }

  @Builder
  translationMessage() {
    Column() {
      PhoneMessageBanner({messageKey:this.activeId + '/' + this.translationDocument + '/' + this.translationPhase,
        timeoutMs:this.topMessageTimeout(10000), dismiss:() => {
          this.dismissedTranslations.set(this.activeId, this.translationDocument);
          this.translationPhase = '';
        }}) { this.translationCard() }
    }.topMessageBounds()
      .transition(TransitionEffect.asymmetric(barTransition(-18), TransitionEffect.IDENTITY))
  }

  @Builder
  translationCard() {
    Row({space:8}) {
      this.icon(() => $r('app.media.phone_menu_translate'), 24)
      Column({space:2}) {
        Text(this.translationPhase === 'error' ? '无法翻译此网页' : this.translationPhase === 'loading' ? '正在翻译…' :
          this.translationPhase === 'done' ? '网页已翻译' : this.translationPhase === 'original' ? '已显示原文' : '要翻译此网页吗？')
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.colors.ink)
        if (this.translationTo) {
          Text(this.translationFrom ? this.translationFrom + ' → ' + this.translationTo : this.translationTo)
            .fontSize(13).fontColor(this.colors.subtle).maxLines(2)
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.translationPhase !== 'loading') {
        Button(this.translationPhase === 'done' ? '撤消' : this.translationPhase === 'error' ? '重试' : '翻译')
          .height(38).fontSize(14).onClick(() => this.action('translate', this.translationPhase === 'done' ? 'original' : ''))
      }
      PhoneActionButton({ source: $r('app.media.phone_more'), label: '翻译选项', activate: () => {
        this.send('translationLanguages'); this.translationPicker = true;
      } })
    }.width('100%').constraintSize({minHeight:64}).padding({left:14,right:2,top:4,bottom:4})
      .borderRadius(16).backgroundColor(this.colors.module).shadow(ShadowStyle.OUTER_DEFAULT_XS)
  }

  @Builder
  translationOptions() {
    Column() {
      Row() {
        Text('翻译成其他语言').layoutWeight(1).fontSize(22).fontColor(this.colors.ink)
        PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭翻译选项', activate: () => { this.translationPicker = false; } })
      }.width('100%').padding({left:20,right:4}).height(56)
      PhoneEdgeStretch({ scroller: this.translationScroller }) {
        List({ scroller: this.translationScroller }) {
          ForEach(this.languages, (language: SearchEngine) => {
            ListItem() {
              Text(language.title).fontSize(16).fontColor(this.colors.ink).width('100%').height(48).padding({left:20})
                .onClick(() => { this.translationPicker = false; this.action('translate', language.id); })
            }
          }, (language: SearchEngine) => language.id)
        }.edgeEffect(EdgeEffect.None).width('100%').layoutWeight(1).contentEndOffset(this.bottomInset)
      }
    }.width('100%').height('100%')
  }

  private selectedSigninAccount(): PhoneSigninAccount {
    if (this.signinOrigin === 'welcome' && this.account.email) {
      return {key:this.account.email, email:this.account.email, name:this.account.name, given:this.account.name};
    }
    return this.account.accounts?.find((a:PhoneSigninAccount) => a.key === this.knownKey) ||
      { key:'', email:'' };
  }

  private openAccount(): void {
    this.send('account');
    if (!this.account.email && this.account.allowed) {
      this.signinOrigin = 'picker';
      this.choosingAccount = false;
      this.signinFailed = false;
      this.knownKey = this.account.accounts?.[0]?.key || '';
      this.signinSheet = true;
    } else {
      // From the browser, the outer settings page already animates into view.
      // From within Settings, let Navigation animate the account destination.
      const animateDestination = this.library === 'settings';
      if (this.library !== 'settings') { this.action('open', 'chrome://settings/'); }
      this.pushSetting(this.account.email ? '账号' : 'Google 服务', animateDestination);
    }
  }

  private signIn(): void {
    // The signed-in settings page can also request reauthentication.
    if (this.privateMode) { this.changeModel(false, 'page'); }
    this.library = ''; this.settingsNav.clear(false);
    this.send('accountSignin');
  }

  private beginSignin(key: string, terms: boolean = false): void {
    if (['starting','web','terms','finishing','history'].includes(this.signinStage)) { return; }
    if (!terms && this.signinOrigin === 'welcome') {
      this.firstRunSigninStarted = true;
      if (this.account.email) { this.updateSignin(); return; }
    }
    this.signinSourceLibrary = this.library;
    // First-run and the home account picker have no mounted Settings navigation.
    this.signinSourceSettings = this.library === 'settings' ? (this.settingsNav.getAllPathName() || []) : [];
    this.signinSourcePrivate = this.privateMode;
    this.signinExistingTabs = this.regularTabs.map((t:PhoneTab) => t.id);
    this.signinSourceTab = this.regularState?.tabs[this.regularState.active]?.id ?? -1;
    this.signinTab = -1;
    this.signinFailed = false;
    this.signinSheet = false;
    this.choosingAccount = false;
    if (this.privateMode) { this.changeModel(false, 'page'); }
    this.library = ''; this.settingsNav.clear(false); this.tabSheet = false;
    this.signinStage = terms ? 'terms' : 'starting';
    if (terms) { this.send('signinTerms'); }
    else {
      const req: PhoneSigninRequest = { firstRun:this.signinOrigin === 'welcome', key:key };
      this.send('phoneSignin', JSON.stringify(req));
    }
  }

  private leaveSigninTab(): void {
    if (this.signinTab >= 0) {
      if (this.signinTab === this.signinSourceTab) {
        // Chromium may have reused the new-tab page for Gaia.
        this.send('open', 'chrome://newtab/');
      } else {
        if (!this.signinExistingTabs.includes(this.signinTab)) { this.send('close', String(this.signinTab)); }
        if (this.signinSourceTab >= 0) { this.send('select', String(this.signinSourceTab)); }
      }
      this.signinTab = -1;
    }
  }

  private restoreSigninSource(): void {
    this.leaveSigninTab();
    if (this.signinSourcePrivate && !this.privateMode) { this.changeModel(true, 'page'); }
    this.library = this.signinSourceLibrary;
    if (this.library === 'settings') {
      this.settingsNav.clear(false);
      this.signinSourceSettings.forEach((name: string) => this.settingsNav.pushPathByName(name, undefined, false));
    }
  }

  private cancelSignin(): void {
    if (this.signinOrigin === 'welcome') { this.firstRunSigninStarted = false; }
    this.restoreSigninSource();
    this.signinStage = this.signinOrigin === 'welcome' ? 'welcome' : '';
    if (!this.signinStage) { this.signinSheet = true; }
  }

  private failSignin(): void {
    this.cancelSignin();
    this.signinFailed = true;
    this.choosingAccount = false;
    this.signinSheet = true;
  }

  private endSignin(): void {
    const firstRun = this.signinOrigin === 'welcome';
    if (firstRun) { this.welcomeDone = true; this.firstRunSigninStarted = false; }
    this.signinSheet = false;
    this.signinStage = '';
    this.signinOrigin = '';
    this.signinHistoryRevision = -1;
    this.acceptingHistory = false;
    this.signinFailed = false;
    if (firstRun) { this.maybeOfferNotifications(); }
  }

  private updateSignin(): void {
    const stage = this.signinStage;
    const offer = this.account.historyOffer;
    if (stage === 'history') {
      if (!this.account.email || this.account.revision !== this.signinHistoryRevision ||
          offer === 'skip' || (this.acceptingHistory && offer === 'selected')) { this.endSignin(); }
      return;
    }
    if (!this.account.email) { return; }
    if (stage === 'welcome' && !this.firstRunSigninStarted) { return; }
    if (stage !== 'welcome' && stage !== 'starting' && stage !== 'web' && stage !== 'finishing') { return; }
    if (stage !== 'finishing') {
      this.signinStage = 'finishing';
      if (stage !== 'welcome') { this.restoreSigninSource(); }
      this.signinHistoryRevision = this.account.revision;
    }
    if (offer === 'offer' || (offer === 'selected' && this.signinOrigin === 'welcome')) {
      this.signinStage = 'history';
    } else if (offer === 'skip' || offer === 'selected') { this.endSignin(); }
  }

  private acceptHistory(): void {
    if (this.account.historyOffer === 'selected') { this.endSignin(); return; }
    this.acceptingHistory = true;
    this.send('historySyncOptIn', String(this.signinHistoryRevision));
  }

  private canOfferNotifications(): boolean {
    return this.pageVisible && this.welcomeDone && !this.awaitingRestore && !this.notificationPromptHandled &&
      !this.signinStage && !this.signinSheet && !this.privateMode && !this.launchUri && !this.library &&
      !this.editing && !this.menuOpen && !this.tabSheet;
  }

  private async maybeOfferNotifications(): Promise<void> {
    if (!this.canOfferNotifications() || this.checkingNotifications || this.notificationDialog) { return; }
    this.checkingNotifications = true;
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      if (!this.canOfferNotifications()) { return; }
      if (enabled) { this.notificationPromptHandled = true; return; }
      this.notificationDialog = new CustomDialogController({
        builder: PhoneNotificationDialog({mode:this.themeMode(), colors:this.colors, answer:(allow:boolean) => this.finishNotificationPrompt(allow)}),
        autoCancel:true, alignment:DialogAlignment.Center, customStyle:true,
        cancel:() => this.finishNotificationPrompt(false)
      });
      this.notificationDialog.open();
    } catch (e) {
      this.notificationDialog = undefined;
      console.warn('Notification prompt unavailable: ' + (e as BusinessError).code);
    } finally {
      this.checkingNotifications = false;
    }
  }

  private async finishNotificationPrompt(allow: boolean): Promise<void> {
    this.notificationPromptHandled = true;
    this.notificationDialog = undefined;
    if (!allow) { return; }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await notificationManager.requestEnableNotification(context);
    } catch (e) {
      if ((e as BusinessError).code === 1600013) { return; }
      console.info('Notification permission request returned ' + (e as BusinessError).code);
    }
    try {
      if (await notificationManager.isNotificationEnabled()) { return; }
    } catch (e) {
      console.warn('Notification permission check failed: ' + (e as BusinessError).code);
    }
    this.getUIContext().showAlertDialog({
      message:$r('app.string.phone_notification_open_settings_message'),
      primaryButton:{value:$r('app.string.phone_notification_reject_button_text'), action:() => {}},
      secondaryButton:{value:$r('app.string.phone_notification_open_settings'), action:() => this.openNotificationSettings()}
    });
  }

  private googleLink(url: string): void {
    this.library = '';
    this.settingsNav.clear(false);
    this.openBrowserLink(url);
  }

  private updateSyncProblem(next: PhoneAccount): void {
    if (next.revision === this.account.revision && next.syncError === this.account.syncError &&
        next.email === this.account.email) { return; }
    this.syncProblem = next.email ? syncIssue(next.syncError || 0) : undefined;
    this.syncMessagePending = !!this.syncProblem && syncMessageDue(this.syncMessageTime, Date.now());
  }

  private resolveSyncProblem(fromBanner: boolean, request: SyncResolution): void {
    const issue = this.syncProblem;
    if (!issue || !this.account.email || request.revision !== this.account.revision ||
        request.error !== this.account.syncError) { return; }
    this.syncMessagePending = false;
    if (this.account.vaultRestartRequired && request.error >= 3 && request.error <= 6) {
      this.confirmVaultRestart(request);
      return;
    }
    if (issue.action === 'passphrase') {
      if (fromBanner) { this.openAccount(); }
      else { this.pushSetting('加密'); }
      return;
    }
    if (this.privateMode) { this.changeModel(false, 'page'); }
    if (issue.action === 'upgrade') {
      this.googleLink('https://github.com/nimmi114514/chromium-desktop-ohos/releases');
      return;
    }
    this.library = '';
    this.settingsNav.clear(false);
    this.send('resolveSyncError', JSON.stringify(request));
  }

  private confirmVaultRestart(request: SyncResolution): void {
    if (this.vaultPending) { return; }
    this.getUIContext().showAlertDialog({
      title: request.biometricUpgrade ? '启用生物验证' : request.passkeys ? '在此设备上解锁通行密钥' : '验证您的身份',
      message: 'Chromium 将保存普通标签页，并重新启动以单独打开 Google 验证页。无痕标签页会关闭，未提交的内容可能丢失。' +
        (request.biometricUpgrade ? '请按 Google 提示验证身份。验证完成后，请返回网站重新尝试。之后可使用指纹或人脸，Google PIN 仍可使用。' :
          request.passkeys ? '验证后，请返回原网站重新使用通行密钥。' : ''),
      primaryButton: {value: '取消', action: () => {}},
      secondaryButton: {value: '继续', action: () => {
        if (this.vaultPending || !this.pageVisible || this.account.revision !== request.revision ||
            !this.account.email || (request.passkeys ?
              (this.privateMode || this.account.passkeySync !== 'active') :
              this.account.syncError !== request.error)) { return; }
        this.vaultPending = request;
        this.vaultTimer = setTimeout(() => this.finishVaultPreparation(''), 10000);
        if (request.passkeys) {
          this.send('unlockPasskeys', request.revision.toString());
        } else {
          this.send('resolveSyncError', JSON.stringify(request));
        }
      }}
    });
  }

  private finishVaultPreparation(request: string): void {
    const pending = this.vaultPending;
    if (!pending) { return; }
    this.vaultPending = undefined;
    clearTimeout(this.vaultTimer);
    if (!this.pageVisible || this.account.revision !== pending.revision ||
        !this.account.email || (pending.passkeys ?
          (this.privateMode || this.account.passkeySync !== 'active') :
          this.account.syncError !== pending.error)) { return; }
    const action = pending.passkeys ? 'p' : pending.error.toString();
    if (!validVaultRequest(request) || !request.startsWith(action + ':')) {
      this.showNotice('无法准备身份验证，请稍后重试');
      return;
    }
    try {
      restartForVault(this.getUIContext().getHostContext() as common.UIAbilityContext,
        pending.biometricUpgrade && pending.passkeys ? 'b' + request.substring(1) : request);
    } catch {
      this.showNotice('无法打开身份验证，请稍后重试');
    }
  }

  private watchVaultPage(): void {
    clearTimeout(this.vaultTimer);
    this.vaultLate = false;
    this.vaultTimer = setTimeout(() => { this.vaultLate = true; }, 60000);
  }

  private retryVault(signIn: boolean): void {
    this.watchVaultPage();
    this.vaultPhase = 'loading';
    this.send(signIn ? 'vaultSignin' : 'vaultRetry');
  }

  private returnFromVault(): void {
    try {
      restartForVault(this.getUIContext().getHostContext() as common.UIAbilityContext, '');
    } catch {
      this.vaultReturnFailed = true;
    }
  }

  private setGoogleOption(key: string, enabled: boolean, service: boolean): void {
    const selection: SyncSelection = { revision: this.account.revision, type: key, enabled: enabled };
    this.send(service ? 'googlePreference' : 'accountSelect', JSON.stringify(selection));
  }

  @Builder
  accountAvatar(size: number, onToolbar: boolean = false) {
    if (this.account.portrait) {
      Image(this.account.portrait).width(size).height(size).borderRadius(size / 2).objectFit(ImageFit.Cover)
    } else {
      this.icon(() => $r('app.media.phone_account'), size, onToolbar)
    }
  }

  @Builder
  signinPicker() {
    PhoneSigninSheet({accounts:this.account.accounts || [], selected:this.selectedSigninAccount(),
      expanded:this.choosingAccount, failed:this.signinFailed, expand:() => {this.choosingAccount = true;},
      choose:(key:string) => {
        this.knownKey = key; this.choosingAccount = false;
        if (this.signinOrigin === 'welcome') { this.signinSheet = false; }
        else { this.beginSignin(key); }
      }, submit:(key:string) => this.beginSignin(key)})
  }

  @Builder
  googleSettingsEntry(service: boolean) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 16 }) {
        if (service) {
          Stack() {
            Circle().width(40).height(40).fill(this.colors.tile)
            this.icon(() => $r('app.media.phone_google_services'), 48)
          }.width(48).height(48)
        } else {
          this.accountAvatar(48)
        }
        Column({ space: 3 }) {
          Text(service ? 'Google 服务' : (this.account.name || this.account.email || '登录 Chromium'))
            .width('100%').fontSize(16).fontColor(this.colors.ink).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (!service) {
            Text(this.account.email || (this.account.allowed ? '在您的所有设备上使用书签、密码等数据' : '浏览器登录不可用'))
              .width('100%').fontSize(14).fontColor(this.colors.subtle).maxLines(2)
          }
        }.layoutWeight(1)
        if (!service && this.syncProblem) { this.syncErrorIcon($r('app.media.phone_account_error')) }
      }.width('100%')
    }.id(service ? 'phoneGoogleServices' : 'phoneAccountSettings').width('100%').height(service ? 68 : 80).padding({ left: 16, right: 16 })
      .backgroundColor(this.colors.module).borderRadius(4)
      .onClick(() => {
        if (!this.selectSettingsCategory()) { return; }
        if (service) {
          this.send('account');
          if (!splitSettings(this.windowWidth)) { this.pushSetting('Google 服务'); }
        }
        else { this.openAccount(); }
      })
  }

  @Builder
  servicesPage() {
    PhonePageScroll({ endInset: this.bottomInset }) {
      Column() {
        PreferenceGroup() {
          PreferenceSwitch({ label: '允许登录 Chromium', detail: this.account.email ? '如需关闭，请先退出 Chromium。' : (this.account.allowRestart ? '重启 Chromium 后生效' : ''),
            isOn: !!this.account.allowNext, available: !!this.account.allowEditable,
            change: (on: boolean) => this.setGoogleOption('allowSignin', on, true) })
          PreferenceSwitch({ label: '改善搜索和浏览体验', detail: '向 Google 发送您访问的网页的网址',
            isOn: !!this.account.improve, available: !!this.account.improveEditable,
            change: (on: boolean) => this.setGoogleOption('improve', on, true) })
          PreferenceSwitch({ label: '改善搜索建议', detail: '将您在地址栏中输入的内容发送给默认搜索引擎',
            isOn: !!this.account.suggest, available: !!this.account.suggestEditable,
            change: (on: boolean) => this.setGoogleOption('suggest', on, true) })
        }
      }.width('100%').padding({ top: 8, bottom: 16 })
    }
  }

  @Builder
  syncErrorIcon(source: Resource) {
    Image(source).width(24).height(24).fillColor(this.darkArtwork() ? '#F28B82' : '#D93025')
      .accessibilityText('账号需要处理')
  }

  @Builder
  syncErrorSurface(banner: boolean) {
    // Rebuild the text and its callback together when an error is replaced
    // without passing through NONE (for example, reauth followed by decryption).
    ForEach([{ revision: this.account.revision, error: this.account.syncError || 0 } as SyncResolution],
      (request: SyncResolution) => {
        if (this.syncProblem) {
          if (banner) { this.syncErrorBanner(this.syncProblem, request) }
          else { this.syncErrorCard(this.syncProblem, request) }
        }
      }, (request: SyncResolution) => request.revision + '/' + request.error)
  }

  @Builder
  syncErrorCard(issue: SyncIssue, request: SyncResolution) {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        this.syncErrorIcon($r('app.media.phone_account_error'))
        Text(issue.card).layoutWeight(1).fontSize(14).fontColor(this.colors.ink).margin({ top: 2 })
      }.width('100%').alignItems(VerticalAlign.Top)
      Button(issue.cardButton).id('phoneSyncErrorCardAction').fontSize(14)
        .backgroundColor(this.colors.accent).fontColor(this.colors.onSelected)
        .onClick(() => this.resolveSyncProblem(false, request))
    }.id('phoneSyncErrorCard').width('calc(100% - 32vp)').padding(16).margin({ top: 16 })
      .alignItems(HorizontalAlign.End).borderRadius(16).backgroundColor(this.colors.module)
  }

  @Builder
  syncErrorBanner(issue: SyncIssue, request: SyncResolution) {
    Column() {
      PhoneMessageBanner({ messageKey: 'sync-' + request.revision + '-' + request.error,
        timeoutMs: this.topMessageTimeout(10000), dismiss: () => { this.syncMessagePending = false; } }) {
        Row({ space: 12 }) {
          this.syncErrorIcon(request.error === 3 ? $r('app.media.phone_key_off') : $r('app.media.phone_sync_error'))
          Column({ space: 4 }) {
            Text(issue.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.colors.ink)
            Text(issue.message).fontSize(14).fontColor(this.colors.subtle)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Button(issue.button).id('phoneSyncErrorBannerAction').fontSize(14)
            .fontColor(this.colors.accent).backgroundColor(Color.Transparent)
            .onClick(() => this.resolveSyncProblem(true, request))
        }.id('phoneSyncErrorBanner').width('100%').constraintSize({ minHeight: 72 })
          .padding({ left: 16, right: 8, top: 12, bottom: 12 }).borderRadius(16)
          .backgroundColor(this.colors.module).shadow(ShadowStyle.OUTER_DEFAULT_XS)
      }
    }.topMessageBounds().align(Alignment.Top)
      .transition(TransitionEffect.asymmetric(barTransition(-18), TransitionEffect.IDENTITY))
      .onAppear(() => { this.syncMessageTime = Date.now(); })
  }

  @Builder
  accountPage() {
    PhonePageScroll({ endInset: this.bottomInset }) {
      Column() {
        this.accountAvatar(64)
        Text(this.account.name || this.account.email).fontSize(20).fontWeight(FontWeight.Medium)
          .fontColor(this.colors.ink).margin({ top: 8 }).maxLines(2).textAlign(TextAlign.Center)
        if (this.account.name) {
          Text(this.account.email).fontSize(14).fontColor(this.colors.subtle).margin({ top: 2 })
        }
        if (this.syncProblem) {
          this.syncErrorSurface(false)
        } else if (this.account.status !== 'active' || this.account.offerSync) {
          PreferenceGroup() {
            PreferenceRow({ label: syncStatus.get(this.account.status) || '同步', summary: this.account.status === 'reauth' ?
              '重新登录' : (this.account.offerSync ? '开启同步' : ''),
              open: () => {
                if (this.account.status === 'reauth' || this.account.offerSync) { this.signIn(); }
                else if (this.account.status === 'passphrase') { this.pushSetting('加密'); }
              } })
          }
        }
        if (this.account.types.length) {
          PreferenceHeading({ label: '保存在 Google 账号中的数据' })
          PreferenceGroup() {
            if (this.account.full) {
              PreferenceSwitch({ label: '同步所有内容', isOn: this.account.all,
                change: (on: boolean) => this.setGoogleOption('all', on, false) })
            }
            // ForEach retains the original item. Bind live values by key so a
            // sync acknowledgement animates the existing thumb instead of replacing it.
            ForEach(this.orderedSyncTypes().map((item: SyncTypeRow) => item.key), (key: string) => {
              PreferenceSwitch({ label: syncNames.get(key) || key,
                detail: key === 'passwords' && this.syncType(key)?.on ?
                  passkeySyncSummary(this.account.passkeySync, this.account.passkeyReady) : '',
                isOn: !!this.syncType(key)?.on, available: !!this.syncType(key)?.editable,
                change: (on: boolean) => this.setGoogleOption(key, on, false) })
            }, (key: string) => key)
          }
        }
        PreferenceHeading({ label: '高级设置' })
        PreferenceGroup() {
          PreferenceRow({ label: '个性化 Google 服务',
            open: () => { this.pushSetting('个性化 Google 服务'); } })
          PreferenceRow({ label: '加密',
            open: () => { this.pushSetting('加密'); } })
          PreferenceRow({ label: '查看保存在账号中的数据',
            open: () => this.googleLink('https://www.google.com/settings/chrome/sync') })
          PreferenceRow({ label: '管理您的 Google 账号',
            open: () => this.googleLink('https://myaccount.google.com/') })
          if (this.account.canSignout) {
            PreferenceRow({ label: '退出登录', open: () => this.confirmSignout(this.account.revision) })
          }
        }
      }.width('100%').padding({ top: 16, bottom: 24 })
    }
  }

  private confirmSignout(revision: number): void {
    this.getUIContext().showAlertDialog({
      title: '退出 Chromium？',
      message: this.account.email + '\n退出后将停止同步。如果有尚未同步的数据，这些数据可能会丢失。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '退出登录', action: () => {
        if (revision === this.account.revision && this.account.canSignout) {
          this.send('accountSignout', String(revision));
        }
      } }
    });
  }

  private clearPhrase(): void {
    this.phrase = ''; this.confirmPhrase = ''; this.phraseError = ''; this.creatingPhrase = false;
  }

  private submitPhrase(): void {
    if (!this.phrase) { return; }
    if (this.creatingPhrase && this.phrase !== this.confirmPhrase) {
      this.phraseError = '两次输入的密码短语不一致'; return;
    }
    const input: PhraseInput = { revision: this.account.revision, create: this.creatingPhrase, phrase: this.phrase };
    this.send('syncEncryption', JSON.stringify(input));
    this.phrase = ''; this.confirmPhrase = '';
  }

  @Builder
  encryptionPage() {
    PhonePageScroll({ endInset: this.bottomInset }) {
      Column({ space: 12 }) {
        Text(this.account.canDecrypt ? '输入同步密码短语' : (this.account.encryptionKnown ?
          (this.account.passphrase ? '已使用您的同步密码短语加密' : '通过 Google 账号加密同步数据') : '等待同步服务连接'))
          .width('calc(100% - 64vp)').fontSize(18).fontColor(this.colors.ink)
        if (this.account.canDecrypt || this.creatingPhrase) {
          Text(this.creatingPhrase ? '请记住此密码短语。在其他设备上读取同步数据时需要输入它，Google 无法帮您找回。' :
            '输入您为同步数据设置的密码短语。').width('calc(100% - 64vp)').fontSize(14).fontColor(this.colors.subtle)
          TextInput({ text: this.phrase, placeholder: '同步密码短语' }).type(InputType.Password).width('calc(100% - 32vp)')
            .enableAutoFill(false).onChange((v: string) => { this.phrase = v; this.phraseError = ''; })
          if (this.creatingPhrase) {
            TextInput({ text: this.confirmPhrase, placeholder: '确认密码短语' }).type(InputType.Password).width('calc(100% - 32vp)')
              .enableAutoFill(false).onChange((v: string) => { this.confirmPhrase = v; this.phraseError = ''; })
          }
          Button(this.creatingPhrase ? '使用此密码短语加密' : '解锁同步数据').enabled(!!this.phrase)
            .fontColor(this.colors.onSelected).backgroundColor(this.colors.accent).onClick(() => this.submitPhrase())
        } else if (this.account.canEncrypt) {
          PreferenceGroup() {
            PreferenceRow({ label: '使用您自己的同步密码短语',
              open: () => { this.creatingPhrase = true; this.phraseError = ''; } })
          }
        }
        if (this.phraseError) { Text(this.phraseError).fontSize(14).width('calc(100% - 64vp)').fontColor(this.colors.ink) }
      }.padding({ top: 16, bottom: 16 }).width('100%')
    }
  }

  private syncType(key: string): SyncTypeRow | undefined {
    return this.account.types.find((item: SyncTypeRow) => item.key === key);
  }

  private orderedSyncTypes(): SyncTypeRow[] {
    const order: string[] = ['typedUrls', 'tabs', 'savedTabGroups', 'bookmarks', 'extensions', 'readingList',
      'autofill', 'passwords', 'payments', 'preferences', 'themes', 'apps', 'productComparison', 'cookies'];
    return this.account.types.slice().sort((a: SyncTypeRow, b: SyncTypeRow) => order.indexOf(a.key) - order.indexOf(b.key));
  }

  // Selecting a different category on the left replaces the detail path. Links
  // inside a detail page still push onto the same stack, including after a fold.
  private selectSettingsCategory(fromSearch: boolean = false): boolean {
    if (!splitSettings(this.windowWidth)) { return true; }
    if (this.currentSettingsPage() !== '隐私指南' && this.consumeSettingsBack()) { return false; }
    if (this.searchingSettings && !fromSearch) { this.closeSettingsSearch(); }
    this.settingsNav.clear(false);
    return true;
  }

  private async answerGoogleVerification(request: GoogleVerification): Promise<void> {
    const tab = this.activeId;
    const current = (): boolean => this.pageVisible && !this.privateMode && this.activeId === tab;
    let response = '';
    try {
      response = await this.googleVerification.run(request, this.googleBiometrics, current);
    } catch {}
    this.send('phoneGpmReply', request.id + response);
  }

  private enableGoogleBiometrics(): void {
    if (!this.pageVisible || this.privateMode || !this.account.email ||
        this.account.passkeySync !== 'active' || !biometricAvailable()) {
      this.showNotice('请先开启通行密钥同步，并在系统设置中录入指纹或人脸');
      return;
    }
    if (this.account.vaultRestartRequired === false) {
      const revision = this.account.revision;
      this.getUIContext().showAlertDialog({
        title: '启用生物验证',
        message: '请按 Google 提示验证身份。之后可使用指纹或人脸，Google PIN 仍可使用。',
        primaryButton: { value: '取消', action: () => {} },
        secondaryButton: { value: '继续', action: () => {
          if (!this.pageVisible || this.privateMode || !this.account.email ||
              this.account.revision !== revision || this.account.passkeySync !== 'active' ||
              this.account.vaultRestartRequired !== false || !biometricAvailable()) { return; }
          this.googleBiometrics = true;
          this.library = '';
          this.settingsNav.clear(false);
          this.send('upgradePhoneBiometrics', revision.toString());
        } }
      });
      return;
    }
    this.googleBiometrics = true;
    this.confirmVaultRestart({revision: this.account.revision, error: 0, passkeys: true, biometricUpgrade: true});
  }

  private readPasskeySettings(choice: string = ''): void {
    if (this.passkeyPending || (choice === 'system' && this.passkeyPlatform !== 'ready') ||
        (choice === 'google' && !this.passkeyGoogle)) { return; }
    this.passkeyPending = true;
    this.send('phonePasskeySettings', choice);
  }

  private passkeyProviderLabel(): string {
    if (this.passkeyProvider === 'system') { return '鸿蒙系统通行密钥'; }
    if (this.passkeyProvider === 'google') { return 'Google 密码管理工具'; }
    if (this.passkeyProvider === 'ask') { return '每次询问'; }
    return '正在检查可用的保存位置…';
  }

  private passkeySystemDetail(): string {
    if (this.passkeyPlatform === 'deviceOnly') { return '设备支持通行密钥，但当前版本未获得网页通行密钥权限'; }
    if (this.passkeyPlatform === 'permission') { return '当前版本未获得鸿蒙网页通行密钥权限'; }
    if (this.passkeyPlatform === 'unavailable') { return '此设备暂时无法使用系统通行密钥'; }
    return this.passkeyPlatform === 'ready' ? '保存到鸿蒙系统，使用设备身份验证登录' : '正在检查设备…';
  }

  private passkeyGoogleDetail(): string {
    return this.passkeyGoogle ? '通过 Google 账号在设备间同步' :
      (!this.passkeyProvider ? '正在检查账号…' : !this.account.email ? '请先登录 Google 账号' :
        this.account.passkeySync === 'off' ? '请先开启“密码和通行密钥”同步' : '当前无法保存到 Google 账号');
  }

  private processSummary(): string {
    if (this.processLaunch === 'tablet') {
      return this.processMode === 'single' ? '平板默认开启，本次已回退到单进程' : '平板默认使用系统原生多进程';
    }
    let status = '';
    if (this.processMode === 'fork') {
      status = '正在使用实验性多进程';
    } else if (this.processMode === 'native') {
      status = '正在使用系统原生子进程';
    } else if (this.processMode === 'single') {
      status = this.processLaunch === 'on' ? '已回退到单进程' : '正在使用单进程';
    }
    if (this.multiprocess !== (this.processLaunch === 'on')) {
      status += this.multiprocess ? '\n重启 Chromium 后开启' : '\n重启 Chromium 后关闭';
    }
    return '可减少网页崩溃对其他标签页的影响，但可能占用更多内存。' + (status ? '\n' + status : '');
  }

  private changeMultiprocess(on: boolean): void {
    if (!this.developerEnabled || !this.processLaunch || this.processLaunch === 'tablet' || this.multiprocess === on) { return; }
    if (!on) {
      this.multiprocess = false;
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '开启多进程模式？',
      message: '开启后可能降低安全性。重启 Chromium 后生效。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '开启', action: () => {
        if (this.developerEnabled && this.currentSettingsPage() === DEVELOPER_OPTIONS) {
          this.multiprocess = true;
        }
      } }
    });
  }

  private changeSiteSearch(on: boolean): void {
    if (!this.developerEnabled || !this.siteSearchWritable || this.siteSearchConfigured === on) { return; }
    this.send('setSiteSearchEnabled', on ? 'on' : 'off');
  }

  private openPreference(name: string, match: string = ''): void {
    // Settings URLs and restored search results also enter through here.
    if (!this.developerEnabled && (name === DEVELOPER_OPTIONS || name === 'site/darkWeb')) { return; }
    if (name === '通行密钥' || name === '自动填充和密码') {
      this.readPasskeySettings();
    }
    if ((name === 'Google 密码管理工具' || name === '密码检查' || name === '通行密钥') &&
        this.settingsNav.getAllPathName().includes(name)) {
      this.settingsNav.popToName(name);
      return;
    }
    if (name === 'Google 密码管理工具') {
      this.passwordAuthEditable = false;
      this.send('account');
      this.send('phonePasswordAuth');
    }
    if (name === '首页') { this.homeDraft = this.customHome; this.homeInvalid = false; }
    if (name === '语言' || name === '添加语言') {
      this.send('phoneLanguages');
      this.searchingLanguage = false; this.languageQuery = '';
      if (name === '添加语言') { this.languagePickerMode = 'add'; }
    }
    if (name === '默认浏览器') { this.openDefaultSettings(); return; }
    if (name === '账号') { this.openAccount(); return; }
    if (name === '删除浏览数据') { this.advancedDeletion(6); return; }
    if (name === '通知') { this.openNotificationSettings(); return; }
    if (name === '网站设置' || name === DEVELOPER_OPTIONS) { this.send('siteSettings'); }
    if (name === '主题') { this.send('siteSettings'); }
    if (name === '缩放') {
      this.siteZooms = [];
      this.send('siteSettings', JSON.stringify({rulesFor:'zoom'}));
    }
    if (name === '所有网站' || name === '已存储的数据') { this.siteData = []; this.readSites(); }
    if (name === '隐私指南') { this.guideStep = 0; }
    if (name === '隐私与安全') {
      new DeviceUserAuthAdapter().checkScreenLockAvailable((ok:boolean) => { this.screenLockAvailable = ok; });
    }
    if (name === '第三方 Cookie' || name.startsWith('site/')) {
      this.rulesFor = name === '第三方 Cookie' ? 'cookies' : name.substring(5);
      this.siteRules = [];
      this.send('siteSettings', JSON.stringify({rulesFor:this.rulesFor}));
    }
    if (name === '搜索引擎' || name === DEVELOPER_OPTIONS) { this.send('engines'); }
    this.pushSetting(name, true, match);
  }

  private prefSummary(name: string): string {
    if (name.startsWith('site/')) { return this.siteStatus(name.substring(5)); }
    if (name === '通行密钥') { return this.passkeyProviderLabel(); }
    if (name === '搜索引擎') { return this.engine; }
    if (name === '已停用') { return this.inactiveDays ? '闲置 ' + this.inactiveDays + ' 天后' : '一律不'; }
    if (name === '首页') { return this.showHome ? '已启用' : '关闭'; }
    if (name === '工具栏中的快捷方式') { return this.shortcutEnabled ? this.shortcutAction : '关闭'; }
    if (name === '主题') { return this.browserColorScheme === 'dark' ? '深色' : this.browserColorScheme === 'light' ? '浅色' : '系统默认设置'; }
    if (name === '地址栏') { return this.bottomToolbar ? '底部' : '顶部'; }
    return '';
  }

  private settingsMatches(): SettingsGroup[] {
    const saved = this.privateMode ? '[]' : this.recentSettings;
    if (!this.settingsQuery.trim() && saved === '[]') { return []; }
    return searchSettings(this.settingsQuery, {
      developerEnabled: this.developerEnabled, siteSearchEnabled: this.siteSearchEnabled,
      showMultiprocess: this.processLaunch !== '',
      hasRecentEngines: !this.siteSearchEnabled && this.recentEngines().length > 0,
      largeScreen: this.largeScreen, showHome: this.showHome, signedIn: !!this.account.email,
      canSignout: !!this.account.canSignout, canEncrypt: !!this.account.canEncrypt, syncAll: this.account.full,
      syncTypes: this.orderedSyncTypes().map((item: SyncTypeRow) => syncNames.get(item.key) || item.key),
      languageEditable: this.languageEditable, hasTranslateTarget: !!this.translateTarget,
      passkeyCustom: this.passkeyCustom, googleVerification: this.passkeyGoogle ? this.googleUvState : '',
      protectionLevel: this.protectionLevel, privacy: this.privacy, preferences: this.preferences,
      systemPasskeyDetail: this.passkeySystemDetail(), googlePasskeyDetail: this.passkeyGoogleDetail(),
      biometrics: this.googleBiometricAvailable,
      sites: this.siteSettings, colorScheme: this.browserColorScheme,
      summary: (page: string) => this.prefSummary(page)
    }, saved);
  }

  private openSettingsSearch(): void {
    if (this.searchingSettings) { return; }
    this.settingsQuery = '';
    // Animate the same capsule and app bar bounds in both directions.
    this.getUIContext().animateTo({ curve: settingsPageSpring }, () => { this.searchingSettings = true; });
    // These conditional subpages otherwise only load after their first visit.
    this.send('phoneLanguages');
    this.readPasskeySettings();
  }

  private closeSettingsSearch(): void {
    if (!this.searchingSettings) { return; }
    this.getUIContext().getFocusController().clearFocus();
    this.getUIContext().animateTo({ curve: settingsPageSpring, onFinish: () => {
      // Don't flash the empty state on the way out or erase a re-opened query.
      if (!this.searchingSettings) { this.settingsQuery = ''; }
    } }, () => { this.searchingSettings = false; });
  }

  private openSettingsResult(page: string, title: string = ''): void {
    this.getUIContext().getFocusController().clearFocus();
    if (!this.selectSettingsCategory(true)) { return; }
    if (page === '帮助和反馈') { this.openExtra(page); return; }
    this.openPreference(page, title);
  }

  @Builder
  settingsSearchBox() {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 16 }) {
        Image($r('app.media.phone_search')).width(24).height(24).fillColor(this.colors.ink)
        Text('搜索设置').fontSize(16).fontColor(this.colors.ink).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
      }.width('100%')
    }.id('phoneSettingsSearchBox').height(48).width('100%').padding({ left: 16, right: 16 })
      .backgroundColor(Color.Transparent).accessibilityText('搜索设置').transition(fadeSurface())
      .onClick(() => this.openSettingsSearch())
  }

  @Builder
  settingsSearchInput() {
    Row() {
      PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回', activate: () => this.closeSettingsSearch() })
      TextInput({ text: this.settingsQuery, placeholder: '搜索设置' }).id('phoneSettingsSearch')
        .height(48).layoutWeight(1).backgroundColor(Color.Transparent).padding({ left: 8, right: 8 })
        .fontSize(16).fontColor(this.colors.ink).placeholderColor(this.colors.subtle)
        .enterKeyType(EnterKeyType.Search).enableAutoFill(false)
        .onChange((value: string) => { this.settingsQuery = value; })
        .onAppear(() => { this.getUIContext().getFocusController().requestFocus('phoneSettingsSearch'); })
      if (this.settingsQuery) {
        PhoneActionButton({ source: $r('app.media.phone_close'), label: '清空搜索查询', activate: () => {
          this.settingsQuery = '';
          this.getUIContext().getFocusController().requestFocus('phoneSettingsSearch');
        } })
      }
    }.height(48).width('100%').transition(fadeSurface())
  }

  @Builder
  preferencesList(items: () => string[], category: boolean = false) {
    PreferenceGroup() {
      ForEach(items(), (name: string) => {
        PreferenceRow({ label: name.startsWith('site/') ? siteLabels.get(name.substring(5)) || name : name,
          summary: this.prefSummary(name),
          open: () => {
            if (!category || this.selectSettingsCategory()) { this.openPreference(name); }
          } })
      }, (name: string) => name)
    }
  }

  private preferenceEnabled(key: string): boolean {
    return !!this.preferences.find((pref: SiteSetting) => pref.key === key)?.enabled;
  }

  private darkWebEditable(): boolean {
    return !!this.siteSettings.find((item: SiteSetting) => item.key === 'darkWeb')?.editable;
  }

  private darkWebEnabled(): boolean {
    return !!this.siteSettings.find((item: SiteSetting) => item.key === 'darkWeb')?.enabled;
  }

  private chooseTheme(value: string): void {
    if (!this.browserColorScheme || this.browserColorScheme === value) { return; }
    this.send('themeSetColorScheme', value);
    const item = this.siteSettings.find((pref: SiteSetting) => pref.key === 'darkWeb');
    if (!item?.editable) { return; }
    if (value === 'system') {
      if (item.enabled !== this.darkWebWanted) {
        this.send('siteSettings', JSON.stringify({ rulesFor: 'darkWeb', darkWeb: this.darkWebWanted }));
      }
    } else {
      if (item.enabled && !this.darkWebWanted) { this.darkWebWanted = true; }
      this.send('siteSettings', JSON.stringify({ rulesFor: 'darkWeb', darkWeb: false }));
    }
  }

  private changeDarkWeb(on: boolean): void {
    const item = this.siteSettings.find((pref: SiteSetting) => pref.key === 'darkWeb');
    if (!item?.editable || item.enabled === on) { return; }
    this.darkWebWanted = on;
    this.send('siteSettings', JSON.stringify({ rulesFor: 'darkWeb', darkWeb: on }));
  }

  // The engine applies the stored web-content setting whenever Chromium is
  // dark. Keep it cleared outside the System default theme so the preference
  // only takes effect there, and restore the remembered choice on return.
  private syncDarkWebMode(): void {
    if (!this.browserColorScheme || this.browserColorScheme === 'system') { return; }
    const item = this.siteSettings.find((pref: SiteSetting) => pref.key === 'darkWeb');
    if (!item?.editable || !item.enabled) { return; }
    if (!this.darkWebWanted) { this.darkWebWanted = true; }
    this.send('siteSettings', JSON.stringify({ rulesFor: 'darkWeb', darkWeb: false }));
  }

  private writePhoneSwitch(key: string, on: boolean): void {
    const pref = this.preferences.find((item: SiteSetting) => item.key === key);
    if (!pref?.editable || pref.enabled === on) { return; }
    pref.enabled = on;
    this.preferences = this.preferences.slice();
    const change: Record<string, boolean> = {};
    change[key] = on;
    this.send('phonePreferences', JSON.stringify(change));
  }

  @Builder
  nativeSwitch(key: string, label: string, detail: string = '') {
    // Keep the same switch mounted across the native acknowledgement.
    if (this.preferences.some((pref: SiteSetting) => pref.key === key)) {
      PreferenceSwitch({ label: label || (this.preferenceEnabled(key) ? '已启用' : '关闭'), detail: detail,
        isOn: this.preferenceEnabled(key),
        available: !!this.preferences.find((pref: SiteSetting) => pref.key === key)?.editable,
        change: (on: boolean) => this.writePhoneSwitch(key, on) })
    }
  }

  private openAppPermissions(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    context.startAbility({bundleName:'com.huawei.hmos.settings',abilityName:'com.huawei.hmos.settings.MainAbility',
      uri:'application_info_entry',parameters:{pushParams:context.abilityInfo.bundleName}})
      .catch(() => { this.showNotice('无法打开系统权限设置'); });
  }

  private openNotificationSettings(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    notificationManager.openNotificationSettings(context).catch(() => {
      this.showNotice('无法打开系统通知设置');
    });
  }

  private chooseProtection(level: number): void {
    if (!this.protectionEditable || level === this.protectionLevel) { return; }
    if (level !== 0) {
      this.send('phonePreferences', JSON.stringify({protectionLevel:level}));
      return;
    }
    this.getUIContext().showAlertDialog({
      title:'关闭安全浏览？', message:'如果您关闭安全浏览，Chromium 将无法在您访问危险网站前发出警告。',
      primaryButton:{value:'取消',action:() => {}},
      secondaryButton:{value:'关闭',action:() => this.send('phonePreferences', JSON.stringify({protectionLevel:0}))}
    });
  }

  @Builder
  settingsNote(text: string) {
    Text(text).width('100%').fontSize(14).lineHeight(20).fontColor(this.colors.subtle)
      .padding({left:32,right:24,top:12,bottom:12})
  }

  private recentEngines(): SearchEngine[] {
    return this.engines.filter((item: SearchEngine) => !!item.custom);
  }

  @Builder
  engineChoices(items: () => SearchEngine[]) {
    PreferenceGroup() {
      ForEach(items(), (item: SearchEngine) => {
        Row({space:16}) {
          if (item.google) {
            Image($r('app.media.phone_google_g')).width(24).height(24).accessibilityLevel('no')
          } else {
            PhoneSiteIcon({url:item.site || '',diameter:24,icons:this.icons,fetch:(url: string) => this.send('favicon', url)})
          }
          Column({space:3}) {
            Text(item.title).fontSize(16).width('100%').fontColor(this.colors.ink)
            if (item.keyword) { Text(item.keyword).fontSize(14).width('100%').fontColor(this.colors.subtle) }
          }.layoutWeight(1)
          Radio({value:item.id,group:'engine'}).checked(item.id === this.selectedEngineId)
            .radioStyle({checkedBackgroundColor:this.colors.accent})
            .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
        }.width('100%').constraintSize({minHeight:64}).padding({top:12,bottom:12,left:16,right:16})
          .backgroundColor(this.colors.module).borderRadius(4)
          .accessibilityGroup(true).focusable(true).accessibilityRole(AccessibilityRoleType.RADIO)
          .accessibilityText(item.title).accessibilityChecked(item.id === this.selectedEngineId)
          .onClick(() => { if (item.id !== this.selectedEngineId) { this.send('setEngine', item.id); } })
      }, (item: SearchEngine) => item.id + (item.id === this.selectedEngineId ? ':default' : ''))
    }
  }

  private commitHomepage(): boolean {
    const text = this.homeDraft.trim();
    if (text === this.customHome && !!text) { return true; }
    try {
      if (!text || /\s/.test(text)) { this.homeInvalid = true; return false; }
      const dest = new url.URL(/^[a-z][a-z\d+.-]*:/i.test(text) && !/^[\w.-]+:\d+(\/|$)/.test(text) ? text : 'https://' + text);
      if (!['http:', 'https:'].includes(dest.protocol) || !dest.hostname) { this.homeInvalid = true; return false; }
      this.customHome = dest.href;
      this.homeDraft = dest.href;
      this.homeInvalid = false;
      return true;
    } catch { this.homeInvalid = true; return false; }
  }

  @Builder
  homeSettings() {
    PreferenceGroup() {
      PreferenceSwitch({ label: this.showHome ? '已启用' : '关闭',
        isOn: this.showHome,
        change: (on: boolean) => { this.showHome = on; } })
    }
    if (this.showHome) {
      PreferenceHeading({ label: '打开此网页' })
      PreferenceRadio({ label: 'Chromium 首页', value: 'newtab', group: 'homepage',
        isSelected: !this.useCustomHome,
        choose: () => { this.useCustomHome = false; this.homeInvalid = false; } })
      Row({space:16}) {
        Radio({value:'custom',group:'homepage'}).checked(this.useCustomHome).accessibilityText('自定义网址')
          .radioStyle({checkedBackgroundColor:this.colors.accent})
          .onChange((on: boolean) => { if (on) { this.useCustomHome = true; } })
        TextInput({text:this.homeDraft,placeholder:'输入自定义网址'}).id('phoneCustomHomeUrl')
          .type(InputType.URL).enterKeyType(EnterKeyType.Done).layoutWeight(1)
          .onFocus(() => { this.useCustomHome = true; })
          .onChange((value: string) => { this.homeDraft = value; this.homeInvalid = false; })
          .onSubmit(() => { this.commitHomepage(); })
      }.width('100%').padding({left:20,right:20,top:8,bottom:8})
      if (this.homeInvalid) { this.settingsNote('请输入有效的网址') }
    }
  }

  private applySiteZoom(percent: number): void {
    if (!this.zoomPanel || !this.zoomOrigin || this.privateMode) { return; }
    this.send('phoneZoom', JSON.stringify({tab:this.activeId,origin:this.zoomOrigin,percent:percent}));
  }

  @Builder
  zoomControls() {
    Column({space:8}) {
      if (this.zoomOrigin) {
        Row({space:12}) {
          Text(this.siteZoom + '%').fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.colors.ink)
          Divider().vertical(true).height(20).color(this.colors.outline)
          Button('重置').fontSize(14).backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .padding({left:0,right:8}).onClick(() => this.applySiteZoom(0))
        }.padding({left:20,right:8}).borderRadius(24).backgroundColor(this.colors.field)
        Row() {
          Button('−').accessibilityText('缩小').fontSize(24).backgroundColor(Color.Transparent)
            .fontColor(this.colors.ink).enabled(this.siteZoom > 50)
            .onClick(() => this.applySiteZoom(Math.max(50,this.siteZoom - 10)))
          Slider({value:this.siteZoom,min:50,max:300,step:5}).layoutWeight(1)
            .accessibilityText('缩放').selectedColor(this.colors.accent)
            .onChange((value:number,mode:SliderChangeMode) => {
              this.siteZoom = Math.round(value);
              if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) { this.applySiteZoom(this.siteZoom); }
            })
          Button('+').accessibilityText('放大').fontSize(24).backgroundColor(Color.Transparent)
            .fontColor(this.colors.ink).enabled(this.siteZoom < 300)
            .onClick(() => this.applySiteZoom(Math.min(300,this.siteZoom + 10)))
        }.width('100%').constraintSize({maxWidth:WIDE_CONTENT_WIDTH})
      } else {
        LoadingProgress().width(32).height(32).color(this.colors.accent)
      }
    }.width('100%').padding({top:12,bottom:12 + this.bottomInset,left:12,right:12})
  }

  @Builder
  zoomSettings() {
    PreferenceHeading({ label: '默认缩放设置' })
    this.settingsNote('在您访问的所有网站上放大或缩小文字和图片')
    Row({space:8}) {
      Text('−').fontSize(20).accessibilityLevel('no').fontColor(this.colors.subtle)
      Slider({value:this.zoom,min:50,max:200,step:5}).layoutWeight(1)
        .accessibilityText('默认缩放设置').selectedColor(this.colors.accent)
        .onChange((value: number, mode: SliderChangeMode) => {
          this.zoom = Math.round(value);
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
            this.send('phonePreferences', JSON.stringify({zoom:this.zoom}));
          }
        })
      Text(this.zoom + '%').fontSize(14).fontColor(this.colors.ink)
    }.width('100%').padding({left:32,right:32}).height(56)
    PreferenceHeading({ label: '预览' })
    PreferenceGroup() {
      Column({space:6}) {
        Text('绿野仙踪').width('100%').fontSize(18 * this.zoom / 100).fontColor(this.colors.ink).fontWeight(FontWeight.Medium)
        Text('第 11 章：奥兹国神奇的翡翠城').width('100%').fontSize(16 * this.zoom / 100).fontColor(this.colors.ink)
        Text('尽管有绿色眼镜保护着眼睛，桃乐丝和她的朋友们在刚看到这座奇妙的城市时，还是被它耀眼的光芒照得眼花缭乱')
          .width('100%').fontSize(14 * this.zoom / 100).fontColor(this.colors.ink)
      }.width('100%').padding(16)
        .backgroundColor(this.colors.module).borderRadius(4)
      PreferenceSwitch({label:'显示缩放选项',detail:'在主菜单中显示缩放选项',isOn:this.showZoom,
        change:(on:boolean) => { this.showZoom = on; }})
    }
  }

  private isLanguagePicker(name: string): boolean {
    return name === '添加语言' || name === '选择语言';
  }

  private openLanguagePicker(mode: string): void {
    this.languagePickerMode = mode;
    this.searchingLanguage = false;
    this.languageQuery = '';
    this.openPreference('选择语言');
  }

  private changeLanguage(operation: string, id: string, destination: string = ''): void {
    this.send('phoneLanguages', JSON.stringify({ operation, id, destination }));
  }

  private moveLanguage(index: number, distance: number): void {
    const end = Math.max(0, Math.min(this.preferredLanguages.length - 1, index + distance));
    if (end !== index && this.preferredLanguages[end].editable) {
      this.changeLanguage('move', this.preferredLanguages[index].id, this.preferredLanguages[end].id);
    }
  }

  private languageChoices(): PhoneLanguage[] {
    const content = this.languagePickerMode === 'add';
    const excluded = content ? this.preferredLanguages : this.languagePickerMode === 'always' ?
      this.translateAlways : this.languagePickerMode === 'block' ? this.translateNever : [];
    const query = this.languageQuery.trim().toLocaleLowerCase();
    return (content ? this.availableLanguages : this.translateChoices).filter((item: PhoneLanguage) =>
      !excluded.some((row: PhoneLanguage) => row.id === item.id) &&
      ((this.languagePickerMode !== 'always' && this.languagePickerMode !== 'target') || item.id !== this.translateTarget) &&
      (item.title + ' ' + item.nativeName + ' ' + item.id).toLocaleLowerCase().includes(query))
      .sort((a: PhoneLanguage, b: PhoneLanguage) => a.title.localeCompare(b.title, 'zh-CN'));
  }

  private languageSummary(items: PhoneLanguage[]): string {
    return items.slice(0, 3).map((item: PhoneLanguage) => item.title).join('、');
  }

  @Builder
  languageText(title: string, subtitle: string) {
    Column({space: 2}) {
      Text(title).width('100%').fontSize(16).fontColor(this.colors.ink)
      if (subtitle && subtitle !== title) {
        Text(subtitle).width('100%').fontSize(14).fontColor(this.colors.subtle)
      }
    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
  }

  @Builder
  languageMenu(item: PhoneLanguage, index: number, mode: string) {
    Menu() {
      MenuItem({content:'移除'}).enabled(mode !== 'preferred' || this.preferredLanguages.length > 1)
        .onClick(() => this.changeLanguage(mode === 'preferred' ? 'remove' : mode === 'always' ? 'unalways' : 'unblock', item.id))
      if (mode === 'preferred' && index > 0 && this.preferredLanguages[index - 1].editable) {
        MenuItem({content:'移至顶部'}).onClick(() => this.changeLanguage('top', item.id))
        MenuItem({content:'上移'}).onClick(() => this.moveLanguage(index, -1))
      }
      if (mode === 'preferred' && index + 1 < this.preferredLanguages.length && this.preferredLanguages[index + 1].editable) {
        MenuItem({content:'下移'}).onClick(() => this.moveLanguage(index, 1))
      }
    }
  }

  @Builder
  languageRow(item: PhoneLanguage, index: number, mode: string) {
    Row() {
      if (mode === 'preferred' && this.preferredLanguages.length > 1 && item.editable) {
        Column({space: 3}) {
          Divider().width(18).strokeWidth(2).color(this.colors.subtle)
          Divider().width(18).strokeWidth(2).color(this.colors.subtle)
        }.width(36).height(48).justifyContent(FlexAlign.Center).margin({right:20})
          .accessibilityText('拖动以重新排序')
          .priorityGesture(PanGesture({direction:PanDirection.Vertical, distance:4})
            .onActionStart(() => { this.languageDrag = item.id; this.languageOffset = 0; })
            .onActionUpdate((event: GestureEvent) => { this.languageOffset = Math.max(-64 * index,
              Math.min(event.offsetY, 64 * (this.preferredLanguages.length - 1 - index))); })
            .onActionEnd(() => { this.moveLanguage(index, Math.round(this.languageOffset / 64));
              this.languageDrag = ''; this.languageOffset = 0; })
            .onActionCancel(() => { this.languageDrag = ''; this.languageOffset = 0; }))
      }
      this.languageText(item.title, item.nativeName)
      if (mode !== 'preferred' || item.editable) {
        Button({type:ButtonType.Circle}) { this.icon(() => $r('app.media.phone_more'), 24) }
          .padding(0).width(48).height(48).backgroundColor(Color.Transparent).accessibilityText(item.title + '的选项')
          .bindMenu(this.languageMenu(item, index, mode), menuBlurOptions(this.colors))
      }
    }.width('100%').height(64).padding({left:16,right:8}).backgroundColor(this.colors.module)
      .translate({y:this.languageDrag === item.id ? this.languageOffset : 0}).zIndex(this.languageDrag === item.id ? 1 : 0)
  }

  @Builder
  addLanguageRow(mode: string) {
    Row({space:24}) {
      Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.accent).accessibilityLevel('no')
      Text('添加语言').fontSize(16).fontColor(this.colors.ink)
    }.width('100%').height(56).padding({left:24}).accessibilityGroup(true)
      .accessibilityRole(AccessibilityRoleType.BUTTON).onClick(() => this.openLanguagePicker(mode))
  }

  @Builder
  languageSettings() {
    PreferenceHeading({ label: 'Chromium 的语言' })
    PreferenceGroup() {
      PreferenceValue({ label: '当前设备语言', detail: i18n.System.getDisplayLanguage(i18n.System.getSystemLanguage(), 'zh-CN', true) })
    }
    PreferenceHeading({ label: '首选语言' })
    this.settingsNote('让网站知道您所用的语言。它们将尽可能以这些语言显示内容。')
    Column() {
      ForEach(this.preferredLanguages, (item: PhoneLanguage, index: number) => {
        this.languageRow(item, index, 'preferred')
        Divider().strokeWidth(0.5).color(this.colors.menuRule)
      }, (item: PhoneLanguage, index: number) => item.id + ':' + index)
      if (this.languageEditable) { this.addLanguageRow('add') }
    }.width('calc(100% - 32vp)').borderRadius(16).clip(true).backgroundColor(this.colors.module)
    PreferenceHeading({ label: '翻译设置' })
    PreferenceGroup() {
      this.nativeSwitch('translate', '询问是否要在其他语言的网页上显示 Google 翻译')
    }
    if (this.translateTarget && this.preferences.some((pref: SiteSetting) => pref.key === 'translate' && pref.enabled)) {
      PreferenceHeading({ label: '高级' })
      PreferenceGroup() {
        PreferenceRow({ label: '翻译成所选语言', summary: this.translateChoices.find((item: PhoneLanguage) => item.id === this.translateTarget)?.title || this.translateTarget,
          open: () => this.openLanguagePicker('target') })
        PreferenceRow({ label: '自动翻译以下语言', summary: this.languageSummary(this.translateAlways),
          open: () => this.openPreference('自动翻译') })
        PreferenceRow({ label: '不询问是否翻译这些语言', summary: this.languageSummary(this.translateNever),
          open: () => this.openPreference('一律不翻译') })
      }
    }
  }

  @Builder
  translationList(mode: string) {
    Column() {
      ForEach(mode === 'always' ? this.translateAlways : this.translateNever, (item: PhoneLanguage, index: number) => {
        this.languageRow(item, index, mode)
        Divider().strokeWidth(0.5).color(this.colors.menuRule)
      }, (item: PhoneLanguage) => item.id)
      this.addLanguageRow(mode)
    }.width('calc(100% - 32vp)').borderRadius(16).clip(true).backgroundColor(this.colors.module)
  }

  @Builder
  languagePicker() {
    PhoneEdgeStretch({ scroller: this.languageScroller }) {
      List({ scroller: this.languageScroller }) {
        ForEach(this.languageChoices(), (item: PhoneLanguage) => {
          ListItem() {
            Row() { this.languageText(item.title, item.nativeName) }
              .width('100%').constraintSize({minHeight:64}).padding({left:16,right:16,top:8,bottom:8})
              .accessibilityGroup(true).onClick(() => {
                this.changeLanguage(this.languagePickerMode, item.id);
                this.searchingLanguage = false; this.languageQuery = ''; this.navigateBack();
              })
          }
        }, (item: PhoneLanguage) => item.id)
      }.edgeEffect(EdgeEffect.None).width('100%').layoutWeight(1).backgroundColor(this.colors.module)
        .contentEndOffset(this.bottomInset)
    }
  }

  private siteKeys(keys:string[]): string[] {
    return keys.filter((key:string) => this.siteSettings.some((item:SiteSetting) => item.key === key));
  }

  @Builder
  siteCategory(keys: string[]) {
    ForEach(this.siteKeys(keys), (key: string) => {
      PreferenceRow({ label: siteLabels.get(key) || key, summary: this.siteStatus(key),
        open:() => this.openPreference('site/' + key) })
    }, (key: string) => key + this.siteStatus(key))
  }

  private readSites(query: SiteQuery = {}): void {
    this.readingSites = query.precise === undefined || !this.siteData.some((site: SiteData) => site.host === this.siteHost);
    query.rulesFor = 'all';
    query.siteRequest = ++this.siteRequest;
    this.send('siteSettings', JSON.stringify(query));
  }

  private siteStatus(key: string): string {
    const item = this.siteSettings.find((rule: SiteSetting) => rule.key === key);
    return item ? siteSummary(item) : '';
  }

  private groupRules(): SiteRule[] {
    return this.siteRules.filter((rule:SiteRule) => accessGroupKey(rule) === this.accessGroup.key);
  }

  @Builder
  sitePreferences(category: string) {
    if (category) {
      if (this.siteSettings.some((item: SiteSetting) => item.key === category)) {
        PhoneSiteCategory({item:this.siteSettings.find((item: SiteSetting) => item.key === category)!,
          bottom:this.bottomInset,rules:this.rulesFor === category ? this.siteRules : [],
          showGroup:(group:SiteAccessGroup) => { this.accessGroup = group; this.openPreference('网站访问权限'); },
          added:this.siteAdded,change:(data:string) => this.send('siteSettings',data),
          permissions:() => this.openAppPermissions(),notifications:() => this.openNotificationSettings()})
      }
    } else {
      PhonePageScroll({endInset:this.bottomInset}) {
        Column() {
          PreferenceGroup() {
            PreferenceRow({label:'所有网站',open:() => this.openPreference('所有网站')})
          }
          PreferenceHeading({ label: '权限' })
          PreferenceGroup() {
            this.siteCategory(['location','camera','microphone','notifications','storageAccess','sensors','nfc',
              'usb','serial','hid','files','clipboard','bluetooth','scanning','vr','ar','hands','motion','windows',
              'autoPip','localNetwork','loopback','midi'])
          }
          PreferenceHeading({ label: '内容' })
          PreferenceGroup() {
            if (this.privacy.blockThirdParty !== undefined) {
              PreferenceRow({label:'第三方 Cookie',summary:this.privacy.blockThirdParty ? '已屏蔽第三方 Cookie' : '允许使用第三方 Cookie',
                open:() => this.openPreference('第三方 Cookie')})
            }
            this.siteCategory(['javascript','images','popups','sound','intrusive','protectedMedia','identity',
              'antiAbuse','siteData','desktop','backgroundSync','automaticDownloads','optimizer'])
            PreferenceRow({label:'缩放',open:() => this.openPreference('缩放')})
            PreferenceRow({label:'已存储的数据',open:() => this.openPreference('已存储的数据')})
            this.nativeSwitch('unusedPermissions','移除未使用的网站的权限','自动移除您最近未访问的网站的权限')
          }
        }.width('100%').padding({top:8,bottom:16})
      }
    }
  }

  @Builder
  preferenceDetail(name: string) {
    PhonePageScroll({ endInset: this.bottomInset, blocked: () => !!this.languageDrag }) {
      Column() {
        if (name === '自动填充和密码') {
          PreferenceGroup() {
            PreferenceRow({ label: 'Google 密码管理工具', summary: '密码 • 通行密钥',
              open: () => this.openPreference('Google 密码管理工具') })
            PreferenceRow({ label: '通行密钥', summary: this.passkeyProviderLabel(),
              open: () => this.openPreference('通行密钥') }).id('phonePasskeySettings')
            PreferenceRow({ label: '支付方式', summary: '信用卡和借记卡',
              open: () => this.openPreference('支付方式') })
            PreferenceRow({ label: '联系信息', summary: '地址',
              open: () => this.openPreference('联系信息') })
          }
        } else if (name === '通行密钥') {
          PreferenceHeading({ label: '新通行密钥的保存位置' })
          PreferenceRadio({ label: '鸿蒙系统通行密钥', value: 'system', group: 'passkey',
            detail: this.passkeySystemDetail(), isSelected: this.passkeyProvider === 'system',
            available: !this.passkeyPending && this.passkeyPlatform === 'ready',
            choose: () => this.readPasskeySettings('system') })
          PreferenceRadio({ label: 'Google 密码管理工具', value: 'google', group: 'passkey',
            detail: this.passkeyGoogleDetail(),
            isSelected: this.passkeyProvider === 'google', available: !this.passkeyPending && this.passkeyGoogle,
            choose: () => this.readPasskeySettings('google') })
          PreferenceRadio({ label: '每次询问', value: 'ask', group: 'passkey',
            detail: '创建时从可用的保存位置中选择', isSelected: this.passkeyProvider === 'ask',
            available: !this.passkeyPending, choose: () => this.readPasskeySettings('ask') })
          this.settingsNote('更改保存位置不会移动已有的通行密钥。登录时仍可使用其他可用来源的通行密钥。')
          if (this.passkeyCustom) {
            PreferenceGroup() {
              PreferenceRow({ label: '恢复默认保存位置', open: () => this.readPasskeySettings('reset') })
                .id('phoneResetPasskeyProvider')
            }
          }
          if (this.passkeyGoogle && this.googleUvState) {
            PreferenceHeading({ label: 'Google 密码管理工具' })
            if (this.googleUvState === 'pin') {
              PreferenceGroup() {
                PreferenceRow({ label: '启用生物验证',
                  summary: biometricDetail(this.googleBiometricAvailable, false),
                  open: () => this.enableGoogleBiometrics() }).id('phoneEnableGoogleBiometrics')
              }
            } else if (this.googleUvState === 'both') {
              PreferenceGroup() {
                PreferenceSwitch({ label: '优先使用生物验证', isOn: this.googleBiometrics,
                  detail: biometricDetail(this.googleBiometricAvailable, true),
                  change: (on: boolean) => { this.googleBiometrics = on; } }).id('phoneGoogleBiometrics')
              }
            } else {
              this.settingsNote(this.googleUvState === 'biometric' ? '使用设备上的指纹或人脸验证身份' :
                '首次使用时，Google 可能要求输入 PIN 码。')
            }
          }
          PreferenceHeading({ label: 'Google 账号' })
          PreferenceGroup() {
            PreferenceRow({ label: '密码和通行密钥', summary: passkeySyncSummary(this.account.passkeySync, this.account.passkeyReady),
              open: () => this.openAccount() }).id('phonePasskeySyncStatus')
          }
        } else if (name === 'Google 密码管理工具') {
          PreferenceGroup() {
            PreferenceRow({label:'密码检查',summary:'检查已保存的密码',open:() => this.openPreference('密码检查')})
            PreferenceRow({label:'通行密钥',
              summary:passkeySyncSummary(this.account.passkeySync, this.account.passkeyReady),
              open:() => this.openPreference('通行密钥') }).id('phonePasskeyFromGoogle')
          }
          PreferenceHeading({ label: '设置' })
          PreferenceGroup() {
            this.nativeSwitch('passwords', '提示保存密码')
            this.nativeSwitch('autoSignIn', '自动登录', '使用已保存的凭据自动登录网站')
            PreferenceSwitch({ label: '填充密码前验证身份',
              detail: this.passwordAuthAvailable ? '验证后填充浏览器保存的密码。密码保险箱由系统验证。' : '需要在系统中设置屏幕锁定',
              isOn: this.passwordAuthEnabled, available: this.passwordAuthEditable,
              change: (on: boolean) => {
                if (!this.passwordAuthEditable) { return; }
                this.passwordAuthEditable = false;
                this.send('phonePasswordAuth', on ? 'on' : 'off');
              } })
            PreferenceRow({ label: '管理 Google 账号中的密码', summary: 'passwords.google.com',
              open: () => this.googleLink('https://passwords.google.com/') })
          }
        } else if (name === '支付方式') {
          PreferenceGroup() {
            this.nativeSwitch('payments', '保存并填写付款方式')
            this.nativeSwitch('canMakePayment', '查询付款方式', '允许网站检查您是否已保存付款方式')
            PreferenceRow({label:'管理付款方式',summary:'payments.google.com',open:() => this.googleLink('https://payments.google.com/')})
          }
        } else if (name === '联系信息') {
          PreferenceGroup() {
            this.nativeSwitch('addresses', '保存并填写地址')
            PreferenceRow({label:'管理地址',summary:'Google 账号',open:() => this.googleLink('https://myaccount.google.com/addresses')})
          }
        } else if (name === '地址栏') {
          AddressBarPreview({ bottom:this.bottomToolbar, dark:this.darkArtwork() })
          this.settingsNote('您也可轻触并按住地址栏来更改其位置。')
          PreferenceRadio({ label: '顶部', value: 'top', group: 'address',
            isSelected: !this.bottomToolbar,
            choose: () => { this.bottomToolbar = false; } })
          PreferenceRadio({ label: '底部', value: 'bottom', group: 'address',
            isSelected: this.bottomToolbar,
            choose: () => { this.bottomToolbar = true; } })
        } else if (name === '外观') {
          this.preferencesList(() => ['主题', '工具栏中的快捷方式'])
        } else if (name === DEVELOPER_OPTIONS && this.developerEnabled) {
          PreferenceGroup() {
            PreferenceSwitch({ label: SITE_SEARCH_TOGGLE, isOn: this.siteSearchConfigured,
              available: this.siteSearchWritable,
              detail: this.siteSearchConfigured === this.siteSearchEnabled ?
                '允许添加自定义搜索引擎，并在地址栏使用快捷字词搜索网站' : '重启 Chromium 后生效',
              change: (on: boolean) => this.changeSiteSearch(on) })
            if (this.processLaunch === 'tablet') {
              PreferenceSwitch({ label: MULTIPROCESS_TOGGLE, isOn: this.processMode !== 'single',
                available: false, detail: this.processSummary() })
                .grayscale(1).opacity(0.6)
            } else if (this.processLaunch !== '') {
              PreferenceSwitch({ label: MULTIPROCESS_TOGGLE, isOn: this.multiprocess,
                detail: this.processSummary(), change: (on: boolean) => this.changeMultiprocess(on) })
            }
          }
        } else if (name === '工具栏中的快捷方式') {
          Image($r('app.media.phone_toolbar_shortcut_header')).width('100%').constraintSize({maxWidth:360})
            .height(120).objectFit(ImageFit.Contain).accessibilityLevel('no')
          PreferenceGroup() {
            PreferenceSwitch({ label: '工具栏中的快捷方式',
              isOn: this.shortcutEnabled,
              change: (on: boolean) => { this.shortcutEnabled = on; } })
          }
          ForEach(toolbarActions, (action: string) => {
            PreferenceRadio({ label: action, value: action, group: 'toolbarShortcut',
              isSelected: action === this.shortcutAction, available: this.shortcutEnabled,
              choose: () => { this.shortcutAction = action; } })
          })
        } else if (name === '主题') {
          if (this.browserColorScheme === 'system') {
            // Selected System default splits the three-row card and reveals
            // the web dark-theme checkbox on the page background.
            PreferenceGroup({ card: true }) {
              PreferenceRadio({ label: '系统默认设置', value: 'system', group: 'theme',
                isSelected: true, available: true,
                detail: '在设备开启深色主题时启用深色主题',
                choose: () => this.chooseTheme('system') })
            }
            if (this.siteSettings.some((item: SiteSetting) => item.key === 'darkWeb')) {
              PreferenceCheckbox({ label: DARK_WEB_SITES_LABEL,
                checked: this.darkWebEnabled(), available: this.darkWebEditable(),
                change: (on: boolean) => this.changeDarkWeb(on) })
            }
            PreferenceGroup({ card: true }) {
              PreferenceRadio({ label: '浅色', value: 'light', group: 'theme',
                isSelected: false, available: !!this.browserColorScheme,
                choose: () => this.chooseTheme('light') })
              PreferenceRadio({ label: '深色', value: 'dark', group: 'theme',
                isSelected: false, available: !!this.browserColorScheme,
                choose: () => this.chooseTheme('dark') })
            }
          } else {
            PreferenceGroup({ card: true }) {
              PreferenceRadio({ label: '系统默认设置', value: 'system', group: 'theme',
                isSelected: false, available: !!this.browserColorScheme,
                detail: '在设备开启深色主题时启用深色主题',
                choose: () => this.chooseTheme('system') })
              PreferenceRadio({ label: '浅色', value: 'light', group: 'theme',
                isSelected: this.browserColorScheme === 'light', available: !!this.browserColorScheme,
                choose: () => this.chooseTheme('light') })
              PreferenceRadio({ label: '深色', value: 'dark', group: 'theme',
                isSelected: this.browserColorScheme === 'dark', available: !!this.browserColorScheme,
                choose: () => this.chooseTheme('dark') })
            }
          }
        } else if (name === '无障碍') {
          this.zoomSettings()
          PreferenceHeading({ label: '网页内容' })
          PreferenceGroup() {
            this.nativeSwitch('forceZoom', '强制启用缩放', '取代网站不允许缩放的请求')
            this.nativeSwitch('caret', '使用光标浏览网页', '使用文本光标在网页中浏览')
          }
        } else if (name === '标签页和标签页分组') {
          PreferenceGroup() {
            PreferenceRow({ label: '移至“闲置”部分', summary: this.prefSummary('已停用'),
              open: () => this.openPreference('已停用') })
            this.nativeSwitch('autoOpenSyncedTabGroups', '自动打开其他设备的标签页分组')
            PreferenceRow({ label: '标签页组',
              open: () => {
                this.library = ''; this.showTabs(); this.groupsPane = true;
              } })
            PreferenceRow({ label: '最近打开的标签页',
              open: () => this.openExtra('最近打开的标签页') })
          }
        } else if (name === '语言') {
          this.languageSettings()
        } else if (name === '自动翻译' || name === '一律不翻译') {
          this.translationList(name === '自动翻译' ? 'always' : 'block')
        } else if (name === '下载内容') {
          PreferenceGroup() {
            PreferenceValue({ label: '下载内容保存位置', detail: this.downloadFolder || '下载' })
          }
        } else if (name === '首页') {
          this.homeSettings()
        } else if (name === '关于 Chromium') {
          PreferenceGroup() {
            PhoneAppVersion({ label: '应用版本', detail: VERSION_NAME, link: (url: string) => this.googleLink(url) })
            KernelVersion({ label: '内核版本', detail: 'Chromium 158.0.8116.0', developerEnabled: $developerEnabled })
            AboutPreference({ label: '操作系统', detail: deviceInfo.osFullName })
            AboutLink({ label: '项目地址', open: () => this.googleLink(projectUrl) })
            AboutLink({ label: '问题反馈', open: () => this.googleLink(projectUrl + '/issues') })
            AboutPreference({ label: '法律信息', detail: '开源许可和服务条款',
              open: () => this.openPreference('法律信息') })
          }
        } else if (name === '法律信息') {
          PreferenceGroup() {
            PreferenceRow({ label: '开源许可',
              open: () => this.googleLink('chrome://credits/') })
            PreferenceRow({ label: 'Google 服务条款',
              open: () => this.googleLink('https://policies.google.com/terms') })
            PreferenceRow({ label: 'Google 隐私权政策',
              open: () => this.googleLink('https://policies.google.com/privacy') })
          }
        }
      }.width('100%').padding({ top: 8, bottom: 16 })
    }
  }

  @Builder
  settingsDestination(name: string, param?: Object) {
    NavDestination() {
      if (name === '帮助和反馈' || name === '删除浏览数据') {
        Column() {
          if (name === '帮助和反馈') {
            PhoneHelp({bottomInset:Math.max(this.bottomInset, this.getUIContext().px2vp(this.keyboardHeight)), close:() => this.navigateBack(), link:(url: string) => this.googleLink(url)})
          } else { this.deletion(true) }
        }.width('100%').height('100%').padding({top:this.topInset})
          .backgroundColor(name === '帮助和反馈' ? this.colors.ntp : this.colors.bookmarkSurface)
      } else { this.settingsPage(name, (param as SettingsTarget)?.title || '') }
    }.hideTitleBar(true)
      .onBackPressed(() => {
        if (this.signinSheet || this.signinStage || this.library !== 'settings') { return this.onBackPress(); }
        return this.hideVisibleKeyboard() || this.consumeSettingsBack();
      })
  }

  private settingsListScroller(): Scroller {
    return splitSettings(this.windowWidth) ? this.settingsRailScroller : this.settingsScroller;
  }

  @Builder
  settingsNavigation() {
    Row() {
      if (splitSettings(this.windowWidth)) {
        Column() { this.settingsPage('') }.width(SETTINGS_HEADER_WIDTH).height('100%')
      }
      // The search pane lives in the same Navigation root through folds. On
      // wide windows this is the detail pane and the category rail stays put.
      Navigation(this.settingsNav) {
        this.settingsHome()
      }
        .mode(NavigationMode.Stack).hideTitleBar(true).hideToolBar(true)
        .navDestination(this.settingsDestination).layoutWeight(1).height('100%')
        .backgroundColor(this.colors.ntp)
    }.width('100%').height('100%').backgroundColor(this.colors.ntp)
  }

  @Builder
  settingsToolbar(name: string, initialDetail: boolean = false) {
    Row() {
      if (!initialDetail) {
        PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回', activate: () => {
          if (!name && splitSettings(this.windowWidth)) {
            if (this.searchingSettings) { this.navigateBack(); }
            else if (!this.consumeSettingsBack()) { this.settingsNav.clear(false); this.exitSecondary(); }
          } else { this.navigateBack(); }
        } })
      } else { Blank().width(16).flexGrow(0) }
      if (this.isLanguagePicker(name) && this.searchingLanguage) {
        TextInput({text: this.languageQuery, placeholder: '搜索语言'}).id('phoneLanguageSearch')
          .height(48).layoutWeight(1).backgroundColor(Color.Transparent).fontSize(18)
          .onChange((value: string) => { this.languageQuery = value; })
          .onAppear(() => { this.getUIContext().getFocusController().requestFocus('phoneLanguageSearch'); })
        if (this.languageQuery) {
          PhoneActionButton({ source: $r('app.media.phone_close'), label: '清除搜索内容', activate: () => { this.languageQuery = ''; } })
        }
      } else {
        Text(this.isLanguagePicker(name) ? '选择语言' : name === '网站详情' ? this.siteHost : name === '网站访问权限' ? this.accessGroup.name : ((name.startsWith('site/') ? siteLabels.get(name.substring(5)) : '') || name || '设置')).fontSize(22)
          .fontColor(this.colors.ink).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.isLanguagePicker(name)) {
          PhoneActionButton({ source: $r('app.media.phone_search'), label: '搜索语言', activate: () => { this.searchingLanguage = true; } })
        }
      }
      if (!this.isLanguagePicker(name) && !initialDetail && (name || !splitSettings(this.windowWidth))) {
        PhoneActionButton({ source: $r('app.media.phone_menu_help'), label: '帮助和反馈', activate: () => this.openExtra('帮助和反馈') })
      }
    }.width('100%').height(56 + (initialDetail ? 0 : this.topInset))
      .padding({ top: initialDetail ? 0 : this.topInset })
  }

  // SettingsActivity uses one surface behind the app bar and preferences.
  // SettingsSearchCoordinator tints both forms of the pill like a preference
  // container, below the single-column title or in the wide detail toolbar.
  @Builder
  settingsSearchHeader() {
    Stack({ alignContent: Alignment.Top }) {
      if (!this.searchingSettings && !splitSettings(this.windowWidth)) {
        Column() { this.settingsToolbar('') }.width('100%').transition(fadeSurface())
      }
      Row() {
        Stack() {
          if (this.searchingSettings) { this.settingsSearchInput() }
          else { this.settingsSearchBox() }
        }.layoutWeight(1).height(48).borderRadius(24).clip(true).backgroundColor(this.colors.module)
        if (splitSettings(this.windowWidth)) {
          PhoneActionButton({ source: $r('app.media.phone_menu_help'), label: '帮助和反馈',
            activate: () => this.openSettingsResult('帮助和反馈') })
        }
      }.width('100%').height(48).constraintSize({ maxWidth: WIDE_CONTENT_WIDTH })
        .padding({ left: 16, right: splitSettings(this.windowWidth) ? 0 : 16 })
        .translate({ y: this.topInset + 4 + (this.searchingSettings || splitSettings(this.windowWidth) ? 0 : 56) })
    }.width('100%').height(this.topInset + (this.searchingSettings || splitSettings(this.windowWidth) ? 56 : 120))
  }

  @Builder
  settingsHome() {
    Column() {
      this.settingsSearchHeader()
      Stack({ alignContent: Alignment.Top }) {
        // Leave the main list and its scroller mounted behind the sliding pane,
        // as SlidingPaneLayout does when opening a single-column search.
        Column() {
          if (splitSettings(this.windowWidth)) {
            this.settingsToolbar('Google 服务', true)
            this.settingsContent('Google 服务')
          } else {
            this.settingsContent('')
          }
        }.width('100%').height('100%')
          .accessibilityLevel(this.searchingSettings ? 'no-hide-descendants' : 'auto')
          .hitTestBehavior(this.searchingSettings ? HitTestMode.None : HitTestMode.Default)
        if (this.searchingSettings) {
          Column() {
            PhoneSettingsResults({ groups: this.settingsMatches(), query: this.settingsQuery,
              bottom: Math.max(this.bottomInset, this.getUIContext().px2vp(this.keyboardHeight)),
              topSpacing: this.windowHeight / 6,
              clearRecent: () => { this.recentSettings = '[]'; },
              open: (page: string, title: string) => {
                if (!this.privateMode) { this.recentSettings = rememberSetting(this.recentSettings, page, title); }
                this.openSettingsResult(page, title);
              }, help: () => this.openSettingsResult('帮助和反馈') })
          }.width('100%').height('100%').constraintSize({ maxWidth: WIDE_CONTENT_WIDTH })
            .backgroundColor(this.colors.ntp).transition(settingsSearchTransition(splitSettings(this.windowWidth)))
        }
      }.width('100%').layoutWeight(1).clip(true)
    }.width('100%').height('100%').backgroundColor(this.colors.ntp)
  }

  @Builder
  settingsContent(name: string, match: string = '') {
    Column() { this.settingsBody(name, match) }.layoutWeight(1).width('100%')
      .constraintSize({ maxWidth: WIDE_CONTENT_WIDTH }).clip(true)
  }

  @Builder
  settingsPage(name: string, match: string = '') {
    Column() {
      this.settingsToolbar(name)
      this.settingsContent(name, match)
    }.width('100%').height('100%').backgroundColor(this.colors.ntp)
  }

  @Builder
  settingsBody(name: string, match: string = '') {
      if (name === '已停用') {
        PhoneInactiveSettings({ days: this.inactiveDays, duplicates: this.archiveDuplicates(),
          autoClose: this.inactiveAutoClose, bottomInset: this.bottomInset,
          onSetting: (key: string, value: number) => this.inactiveSetting(key, value) })
      } else if (name === '账号') {
        this.accountPage()
      } else if (name === 'Google 服务') {
        this.servicesPage()
      } else if (name === '个性化 Google 服务') {
        PhonePageScroll({ endInset: this.bottomInset }) {
          PreferenceGroup() {
            PreferenceRow({ label: '网络与应用活动', summary: '管理您的 Google 活动记录',
              open: () => this.googleLink('https://myaccount.google.com/activitycontrols/search') })
          }
        }
      } else if (name === '加密') {
        this.encryptionPage()
      } else if (name === '安全检查' || name === '密码检查' || name === '已移除的权限') {
        PhoneSafety({page:name,bottom:this.bottomInset,level:this.protectionLevel,status:this.safety,available:this.safetyReady,
          request:(command:string) => this.send('phoneSafety',command),open:(dest:string) => this.openPreference(dest),
          link:(url:string) => this.googleLink(url)})
      } else if (privacyPages.includes(name)) {
        PhonePrivacy({page:name,match:match,step:$guideStep,bottom:this.bottomInset,info:this.privacy,prefs:this.preferences,
          level:this.protectionLevel,editable:this.protectionEditable,rules:this.rulesFor === 'cookies' ? this.siteRules : [],
          added:this.siteAdded,lockEnabled:this.privateLock,lockAvailable:this.screenLockAvailable,
          lock:(on:boolean) => this.authenticatePrivate(on),
          improve:!!this.account.improve,canImprove:!!this.account.improveEditable,hasAccount:!!this.account.email,
          history:!!this.account.types.find((row:SyncTypeRow) => row.key === 'typedUrls')?.on,
          canHistory:!!this.account.types.find((row:SyncTypeRow) => row.key === 'typedUrls')?.editable,
          google:(key:string,on:boolean) => this.setGoogleOption(key,on,key === 'improve'),
          change:(data:string) => this.send('phonePreferences',data),cookieRule:(data:string) => this.send('siteSettings',data),
          open:(dest:string) => this.openPreference(dest),link:(url:string) => this.googleLink(url),
          protection:(level:number) => this.chooseProtection(level),back:() => this.navigateBack()})
      } else if (name === '缩放') {
        PhoneZoomSites({items:this.siteZooms,bottom:this.bottomInset,open:() => this.openPreference('无障碍'),
          reset:(host:string) => this.send('siteSettings',JSON.stringify({rulesFor:'zoom',resetZoom:host}))})
      } else if (name === '所有网站' || name === '网站详情' || name === '已存储的数据') {
        PhoneSites({items:this.siteData,bottom:this.bottomInset,host:name === '网站详情' ? this.siteHost : '',
          storageOnly:name === '已存储的数据',busy:this.readingSites,select:(host:string) => { this.siteHost = host; this.openPreference('网站详情'); },
          clear:(host:string) => this.readSites({clearHost:host}),
          change:(rule:SiteRule,value:number,precise?:boolean) => this.readSites({
            category:rule.category,remove:rule.primary,secondary:rule.secondary,ruleValue:value,precise:precise}),
          resetHost:(host:string) => this.readSites({resetHost:host}),
          resetZoom:(host:string) => this.readSites({resetZoom:host})})
      } else if (name === '网站访问权限') {
        PhonePageScroll({endInset:this.bottomInset}) {
          Column() {
            if (this.rulesFor === 'storageAccess') {
              PreferenceHeading({ label: this.groupRules()[0]?.allowed ? '可以在您浏览以下网站时使用您的相关信息' : '已被禁止使用您在以下网站上的信息' })
            }
            PhoneRuleList({rules:this.groupRules(),inGroup:true,change:(rule:SiteRule,value:number) =>
              this.send('siteSettings',JSON.stringify({rulesFor:rule.category,remove:rule.primary,
                secondary:rule.secondary,ruleValue:value}))})
          }.width('100%').padding({top:8,bottom:16})
        }
      } else if (name === '网站设置' || name.startsWith('site/')) {
        this.sitePreferences(name.startsWith('site/') ? name.substring(5) : '')
      } else if (name === '搜索引擎' && this.siteSearchEnabled) {
        PhoneSiteSearch({ engines: this.engines, selected: this.selectedEngineId, bottom: this.bottomInset,
          result: this.engineResult, error: this.engineError, icons: this.icons,
          send: (action: string, value: string) => this.send(action, value) })
      } else if (name === '搜索引擎') {
        PhonePageScroll({ endInset: this.bottomInset }) {
          Column() {
            this.engineChoices(() => this.engines.filter((item: SearchEngine) => !item.custom))
            if (this.recentEngines().length) {
              PreferenceHeading({ label: '最近用过的搜索引擎' })
              this.engineChoices(() => this.recentEngines())
            }
          }.width('100%')
        }
      } else if (this.isLanguagePicker(name)) {
        this.languagePicker()
      } else if (name) {
        this.preferenceDetail(name)
      } else {
        PhonePageScroll({ scroller: this.settingsListScroller(), endInset: this.bottomInset }) {
          Column() {
            PreferenceHeading({ label: '我与 Google' })
            PreferenceGroup() {
              this.googleSettingsEntry(false)
              this.googleSettingsEntry(true)
            }
            PreferenceHeading({ label: '基本' })
            this.preferencesList(() => this.largeScreen ? basicSettings.filter((name: string) => name !== '地址栏') : basicSettings, true)
            PreferenceHeading({ label: '高级' })
            this.preferencesList(() => advancedSettings(this.developerEnabled), true)
          }.width('100%').padding({ bottom: 16 })
        }
      }
  }

  @Builder
  deletion(advanced: boolean) {
    PhoneDeletion({ advanced: advanced, initialPeriod: this.clearPeriod, bottomInset: this.bottomInset,
      signedIn: !!this.account.email, historySync: !!this.account.email && this.account.types.some((item: SyncTypeRow) => item.key === 'typedUrls' && item.on),
      preview: this.clearPreview, result: this.historyClearResult, busy: $deleting,
      cacheCleared: () => { this.recentSettings = '[]'; },
      close: () => this.exitDeletion(), more: (period: number) => this.advancedDeletion(period),
      link: (url: string) => { this.quickDelete = false; this.googleLink(url); },
      command: (action: string, value: string) => this.send(action, value) })
  }

  @Builder
  menuScene(scene: string) {
    if (scene === 'settings') { this.settingsNavigation() }
    else if (scene === 'downloadSettings') { this.settingsPage('下载内容') }
    else {
      Column() { this.secondaryContent(scene) }.width('100%').height('100%')
        .padding({top:['history','bookmarks','downloads'].includes(scene) ? 0 : this.topInset})
        .backgroundColor(this.secondarySurface(scene))
    }
  }

  @Builder
  menuDestination(scene: string) {
    NavDestination() { this.menuScene(scene) }.id('phoneSecondaryScene')
      .hideTitleBar(true).backgroundColor(this.secondarySurface(scene)).onBackPressed(() => this.onBackPress())
  }

  @Builder
  secondaryContent(scene: string, tabId: number = -1) {
      if (scene === '最近打开的标签页') {
        Column() {
          if (tabId < 0) {
            Row() {
              PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回', activate: () => this.exitSecondary() })
              Text('最近打开的标签页').fontSize(22).fontColor(this.colors.ink).layoutWeight(1)
            }.width('100%').height(56).padding({left: 4})
          }
          PhoneRecentTabs({ rows: this.recent, loading: this.recentPending, bottomInset: this.bottomInset,
            syncing: !!this.account.email && this.account.types.some((type: SyncTypeRow) => type.key === 'tabs' && type.on),
            icons: this.icons, fetch: (url: string) => this.send('favicon', url),
            history: () => this.openManager('chrome://history/'),
            account: () => this.openAccount(), restore: (row: LibraryRow) => {
              this.library = ''; this.action(row.group ? 'restoreForeignTab' : 'restoreTab', row.id);
            } })
        }.width('100%').height('100%').backgroundColor(this.colors.module)
      } else if (scene === 'privateHistory') {
        // HistoryManager.getIncognitoHistoryPlaceholderView never constructs a history list.
        Column() {
          Text('历史记录').fontSize(22).fontColor(this.colors.ink).width('100%').padding({left:16, right:16})
          Scroll() {
            Column({space:16}) {
              Image($r('app.media.phone_incognito_history')).width(164).height(88).accessibilityLevel('no')
              Text('在无痕模式下，系统不会保存您访问过的网站').fontSize(22).lineHeight(28)
                .fontColor(this.colors.ink).textAlign(TextAlign.Center)
              Text('若要删除您设备中的无痕浏览记录，请关闭所有无痕式标签页。').fontSize(14).lineHeight(20)
                .fontColor(this.colors.ink).textAlign(TextAlign.Center)
            }.width('100%').padding({left:24,right:24,bottom:this.bottomInset})
          }.width('100%').layoutWeight(1).align(Alignment.Top)
        }.width('100%').height('100%').backgroundColor(this.colors.page)
      } else if (scene === '帮助和反馈') {
        PhoneHelp({ bottomInset: Math.max(this.bottomInset, this.getUIContext().px2vp(this.keyboardHeight)), close: () => this.exitSecondary(), link: (url: string) => this.googleLink(url) })

      } else if (scene === 'clearData') {
        this.deletion(true)
      } else if (scene === 'downloads') {
        PhoneDownloads({topInset:tabId < 0 ? this.topInset : 0, inTab:tabId >= 0,
          bottomInset:this.bottomInset,reply:this.libraryReply,
          offerUndo:(message: Resource, finish: (undo: boolean) => void) =>
            this.postSnackbar('downloads', message, $r('app.string.phone_dl_undo'), finish),
          finishRemoval:() => this.clearSnackbars('downloads'),
          front:this.sceneInFront(scene, tabId) && this.pageVisible,backEvent:this.libraryBack,changeEvent:this.libraryChange,
          command:(name: string, value: string) => this.send(name,value),close:() => this.closeScene(tabId),
          settings:() => { this.send('phonePreferences'); this.library = 'downloadSettings'; },systemBack:() => this.onBackPress()})
      } else if (scene === 'history') {
        PhoneHistoryPage({
          onClear: () => this.advancedDeletion(6), systemBack:() => this.onBackPress(), isFront:() => this.sceneInFront(scene, tabId),
          topInset:tabId < 0 ? this.topInset : 0, inTab:tabId >= 0, reply: this.libraryReply, notice: this.historyNotice,
          changeEvent: this.libraryChange, backEvent: this.libraryBack, bottomInset: this.bottomInset,
          engine: this.engine, icons: this.icons,
          historySyncSelected: !!this.account.email && this.account.types.some((row: SyncTypeRow) => row.key === 'typedUrls' && row.on),
          offerSync: !!this.account.email && this.account.types.some((row: SyncTypeRow) => row.key === 'typedUrls' && !row.on && row.editable),
          onSync: () => this.openAccount(), onExit: () => this.closeScene(tabId),
          onOpen: (url: string, newTab: boolean) => { this.library = ''; this.action(newTab ? 'new' : 'open', url); },
          command: (action: string, value: string) => this.send(action, value)
        })
      } else if (scene) {
        PhoneLibrary({
          sideInset: tabId >= 0 && scene === 'bookmarks' ? nativePageInset(this.windowWidth, false) : 0,
          isFront:() => this.sceneInFront(scene, tabId), systemBack:() => this.onBackPress(),
          takeBookmarkToEdit: (): LibraryRow | undefined => {
            if (tabId >= 0) { return undefined; }
            const bookmark = this.bookmarkToEdit;
            this.bookmarkToEdit = undefined;
            return bookmark;
          },
          topInset:tabId < 0 ? this.topInset : 0, inTab:tabId >= 0, canSaveReading: !this.privateMode && /^https?:/.test(this.currentUrl),
          page:scene, bottomInset:this.bottomInset, icons:this.icons, reply:this.libraryReply, backEvent:this.libraryBack, changeEvent:this.libraryChange,
          onExit: () => this.closeScene(tabId),
          onOpen: (url: string) => { this.library = ''; this.openBrowserLink(url); },
          command: (action: string, value: string) => this.send(action, value)
        })
      }
  }

  @Builder
  nativePage(tab: PhoneTab, scene: string) {
    Column() {
      Column() {
        this.secondaryContent(scene, tab.id)
      }.width('100%').layoutWeight(1)
        .padding(scene === 'bookmarks' ? 0 : {left:nativePageInset(this.windowWidth, scene === '最近打开的标签页'),
          right:nativePageInset(this.windowWidth, scene === '最近打开的标签页')})
        .backgroundColor(scene === 'downloads' || scene === 'privateHistory' ? this.colors.page : this.secondarySurface(scene))
    }.id('phoneNativePage' + tab.id).width('100%').height('100%')
      .padding({top:this.toolbarTop() + (this.toolbarAtBottom() ? 0 : 56),
        bottom:this.visibleBottom()})
      .backgroundColor(this.browserSurface())
      .visibility(this.activeId === tab.id ? Visibility.Visible : Visibility.Hidden)
      .accessibilityLevel(this.activeId === tab.id ? 'auto' : 'no-hide-descendants')
      .onAppear(() => {
        if (scene === 'history') { this.send('account'); }
      })
  }

  @Builder
  paintPlayer(frame: StartupPaint) {
    Scroll(this.paintScroller) {
      Stack({ alignContent: Alignment.TopStart }) {
        ForEach(this.paintTiles, (tile: PaintTile) => {
          Image(tile.source).width(frame.width * this.paintZoom)
            .height(tile.height * frame.width * this.paintZoom)
            .position({ x:0, y:tile.top * frame.width * this.paintZoom })
            .objectFit(ImageFit.Fill).draggable(false).accessibilityLevel('no')
            .onComplete((event) => {
              if (event?.loadingStatus === 1 && tile.row === 0 && !this.paintVisible) {
                this.paintDecoded(frame);
                this.updatePaintTiles(frame);
              }
            })
            .onError(() => { this.paintTileFailed(frame, tile.row); })
        }, (tile: PaintTile) => frame.key + ':' + tile.row.toString())
      }.width(frame.width * this.paintZoom).height(frame.height * this.paintZoom)
    }.id('phonePaintPreview').width('100%').height('100%').clip(true)
      .scrollable(ScrollDirection.FREE).edgeEffect(EdgeEffect.None).scrollBar(BarState.Off)
      .initialOffset({xOffset:0, yOffset:frame.width * frame.offset})
      .onAreaChange((_: Area, area: Area) => {
        this.layoutPaint(frame, Number(area.width), Number(area.height));
      })
      .onDisAppear(() => { if (this.paint?.key === frame.key) { this.clearPaint(); } })
      // Fade one clipped image layer over the live surface. Applying alpha
      // independently to the tiles and an opaque backing causes a dark pulse.
      .renderGroup(true)
      .opacity(this.paintVisible ? this.paintOpacity : 0)
      .hitTestBehavior(this.paintVisible && !this.paintFading ? HitTestMode.Block : HitTestMode.None)
      .onTouch((event: TouchEvent) => {
        this.paintTouch = event.type !== TouchType.Up && event.type !== TouchType.Cancel;
        if (!this.paintTouch && this.paintReady) {
          this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => this.finishPaint()));
        }
      })
      .onDidScroll(() => { this.updatePaintTiles(frame); })
      .onScrollStart(() => { this.paintScrolling = true; })
      .onScrollStop(() => {
        if (frame.key !== this.paint?.key) { return; }
        this.paintScrolling = false;
        this.settledPaintPoint = this.paintPoint(frame, 0, 0);
        this.finishPaint();
      })
      .onClick((event: ClickEvent) => {
        if (!this.paintVisible || this.paint?.key !== frame.key || this.paintReady) { return; }
        this.send('paintLink', JSON.stringify(this.paintPoint(frame, event.x, event.y)));
      })
      .parallelGesture(PinchGesture()
        .onActionStart((event: GestureEvent) => {
          this.settledPaintPoint = undefined;
          this.paintPinch = this.paintPoint(frame, event.pinchCenterX, event.pinchCenterY);
        })
        .onActionUpdate((event: GestureEvent) => {
          const anchor = this.paintPinch;
          if (!anchor || anchor.key !== this.paint?.key) { return; }
          this.paintZoom = Math.max(1, Math.min(3, anchor.scale * event.scale));
          const width = frame.width * this.paintZoom;
          const x = anchor.x * width - event.pinchCenterX;
          const y = anchor.y * width - event.pinchCenterY;
          this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
            if (this.paint?.key === anchor.key) {
              this.paintScroller.scrollTo({xOffset:Math.max(0, x), yOffset:Math.max(0, y), animation:false});
              this.updatePaintTiles(frame);
            }
          }));
        })
        .onActionEnd(() => { this.paintPinch = undefined; this.finishPaint(); })
        .onActionCancel(() => { this.paintPinch = undefined; this.finishPaint(); }))
  }

  // A covered tab stays mounted while the overlay handles its own scrolling.
  private tabCanReturnToTop(allowSelection: boolean = false): boolean {
    return this.pageVisible && !this.pageFullscreen && !this.lockCoversTabs() &&
      !this.tabSheet && !this.hubFlying && !this.openingTab && !this.toolbarSwipePreview &&
      !this.library && !this.editing && !this.menuOpen && !this.toolbarPopup && this.stripMenuId < 0 &&
      !this.signinStage && !this.signinSheet && !this.customizingHome && !this.voiceRequest &&
      !this.siteSheet && !this.bookmarkSheet && !this.zoomPanel && !this.translationPicker &&
      !this.imagePreviewOpen && !this.imageFlightOpen && (allowSelection || !this.selectionMenu);
  }

  private regularPageCanReturnToTop(): boolean {
    // A floating selection belongs to the visible page and can scroll with it.
    const selection = this.selectionMenu;
    const allowSelection = !!selection && selection.tab === this.activeId && !selection.privateWidget;
    return !this.privateMode && this.activeId >= 0 && !this.awaitingRestore &&
      !this.restoringWebPage && !this.showStartPage && !this.nativeScene() &&
      !this.pdfPreview && this.tabCanReturnToTop(allowSelection) && !this.modalSitePrompt();
  }

  private returnWebPageToTop(): void {
    if (this.regularPageCanReturnToTop()) {
      this.revealControls();
      scrollWebToTop(this.nativeContext, this.windowId, this.activeId);
    }
  }

  @Builder
  tabSurfaces() {
    Stack() {
      if (this.useNodes) {
        WebNodeHandleWindow({ phoneUi: true,
          onPhoneStartup: (state: BrowserStartupState, retry: () => void) => this.updateStartup(state, retry) })
      } else {
        WebWindow({ phoneUi: true,
          onPhoneStartup: (state: BrowserStartupState, retry: () => void) => this.updateStartup(state, retry) })
      }
      if (this.regularPageCanReturnToTop()) {
        StatusBarBackToTop({ onBackToTop: () => this.returnWebPageToTop() })
      }
    }.width('100%').height('100%').accessibilityLevel(this.editing || this.tabSheet || this.showStartPage || this.nativeScene() ? 'no-hide-descendants' : 'auto')
    .hitTestBehavior(this.nativeScene() ? HitTestMode.None : HitTestMode.Default)
    .visibility(this.privateMode ? Visibility.Hidden : Visibility.Visible)
    if (this.privateWidget) {
      PhonePrivateSurface({ widget: this.privateWidget, useNodes: this.useNodes,
        active: this.privateMode && this.pageVisible && !this.privateLocked,
        onReady: (id: number) => this.startIncognitoBrowser(id) })
        .width('100%').height('100%')
        .visibility(this.privateMode && !this.privateLocked ? Visibility.Visible : Visibility.Hidden)
        .hitTestBehavior(this.nativeScene() || this.showStartPage ? HitTestMode.None : HitTestMode.Default)
        .accessibilityLevel(this.editing || this.tabSheet || this.showStartPage || this.nativeScene() ? 'no-hide-descendants' : 'auto')
    }
    ForEach(this.privateWidget || this.endingPrivateSession ? [] : this.privateIds, (id: number) => {
      Column() {
        Refresh({refreshing:this.privateRefreshId === id}) {
        Web({ src: 'about:blank', controller: this.privatePages.get(id)!.controller, incognitoMode: true })
          .backToTop(this.privateMode && this.activePrivate === id && !this.showStartPage &&
            !this.nativeScene() && this.tabCanReturnToTop())
          .javaScriptOnDocumentStart([{script: PRIVATE_LOGIN_SCRIPT, scriptRules: ['*']}])
          .javaScriptAccess(true).domStorageAccess(true).databaseAccess(true).fileAccess(false)
          .onTextSelectionChange((text: string) => {
            if (this.privateMode && this.activePrivate === id) { this.privateSelectionText = text; }
          })
          .enableAutoFill(false)
          .onContextMenuShow((event) => event ?
            this.privatePasswordContext(id, event) || this.privateLinkContext(id, event) : false)
          .onContextMenuHide(() => {
            if (this.activePrivate === id) {
              this.privateLinkAnswer?.('hidden');
              this.closePrivatePasswordMenu();
            }
          })
          .editMenuOptions(this.privateEditMenu(id))
          .onScroll((event) => { if (event) { this.privateScrolled(id, event.yOffset); } })
          .onTouch((event: TouchEvent) => {
            this.privateScrollTouch(id, event);
            if (event.type === TouchType.Up && this.activePrivate === id) { this.schedulePrivateFill(id); }
            if (event.type === TouchType.Down && event.touches.length && this.activePrivate === id) {
              this.closePrivatePasswordMenu();
              this.privateMore = undefined;
              this.privateSelectionX = event.touches[0].windowX;
              this.privateSelectionY = event.touches[0].windowY;
            }
          })
          .metaViewport(this.privateMode && this.activePrivate === id ? !this.desktopSite : !this.privatePages.get(id)?.desktop)
          .width('100%').height('100%')
          .nestedScroll({scrollForward:NestedScrollMode.SELF_FIRST,scrollBackward:NestedScrollMode.SELF_FIRST})
          .onControllerAttached(() => {
            const page = this.privatePages.get(id);
            if (page) { page.configureUserAgent(page.desktop); }
          })
          .onShowFileSelector((event) => {
            if (!event) { return false; }
            const selector = event.fileSelector;
            const mode = selector.getMode();
            if (mode !== FileSelectorMode.FileOpenMode && mode !== FileSelectorMode.FileOpenMultipleMode) { return false; }
            const media = uploadMediaTypes(selector.getAcceptType());
            if (!media.length) { return false; }
            const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
            const multiple = mode === FileSelectorMode.FileOpenMultipleMode;
            pickPhoneUpload(this.getUIContext(), context, media, multiple, selector.isCapture(), () => {
              const options = new picker.DocumentSelectOptions();
              options.maxSelectNumber = multiple ? 500 : 1;
              return new picker.DocumentViewPicker(context).select(options);
            }).then((selection) => event.result.handleFileList(selection.uris))
              .catch(() => event.result.handleFileList([]));
            return true;
          })
          .onLoadIntercept((event) => {
            if (event) { this.privatePages.get(id)?.observeNavigation(event.data); }
            return false;
          })
          .onFullScreenEnter((event) => {
            if (!this.privateMode || this.activePrivate !== id || this.tabSheet || this.library) {
              event.handler.exitFullScreen();
              return;
            }
            this.privateFullscreenTab = id;
            this.privateFullscreenHandler = event.handler;
            this.setPageFullscreen(true);
          })
          .onFullScreenExit(() => { this.endPrivateFullscreen(id); })
          .onDataResubmitted((event) => {
            if (event) { this.askPrivateRepost(id, event.handler); }
          })
          .onPageBegin((event) => {
            const page = this.privatePages.get(id);
            if (page) { page.controlsLocked = true; page.controlsError = false; }
            if (this.activePrivate === id) {
              if (this.privateMode) { this.resetControls(); }
              this.stopPrivateFill();
              this.clearPrivateSelection();
            }
            this.cancelPrivateRepost(id);
            if (event) { this.privateLocation(id, event.url); }
          })
          .onPageEnd((event) => {
            if (this.privateRefreshId === id) { this.privateRefreshId = -1; }
            const page = this.privatePages.get(id);
            if (page && page.controlsLocked && !page.controlsError) {
              page.controlsLocked = false;
              if (this.privateMode && this.activePrivate === id) { this.activeControlsChanged(); }
            }
            if (event) { this.privateLoaded(id, event.url); }
          })
          .onErrorReceive((event) => {
            if (event?.request.isMainFrame()) {
              const page = this.privatePages.get(id);
              if (page) { page.controlsLocked = true; page.controlsError = true; }
              if (this.privateMode && this.activePrivate === id) { this.resetControls(); }
              if (this.privateRefreshId === id) { this.privateRefreshId = -1; }
            }
          })
          .onNavigationEntryCommitted((entry) => {
            if (entry.isMainFrame) {
              if (!entry.isSameDocument) {
                const page = this.privatePages.get(id);
                if (page && !page.controlsError) { page.controlsLocked = false; }
                if (this.privateMode && this.activePrivate === id) { this.activeControlsChanged(); }
              }
              this.privateLocation(id, entry.url);
            }
          })
          .onTitleReceive((event) => {
            const page = this.privatePages.get(id);
            if (page && event?.title && page.url !== PRIVATE_START && !nativeTabScene(page.url, true)) {
              page.title = event.title; this.refreshPrivateTabs();
            }
          })
          .onProgressChange((event) => {
            const page = this.privatePages.get(id);
            if (page && event) {
              page.progress = event.newProgress < 100 ? event.newProgress / 100 : -1;
              if (this.privateMode && this.activePrivate === id) { this.loadProgress = page.progress; this.loading = page.progress >= 0; }
            }
          })
        }.width('100%').layoutWeight(1).pullToRefresh(!this.pageFullscreen).onRefreshing(() => {
          const page = this.privatePages.get(id);
          if (page?.attached && this.privateMode && this.activePrivate === id && !this.showStartPage) {
            phoneHaptic('light');
            this.privateRefreshId = id; page.controller.refresh();
          }
        })
      }.padding({ top: this.visibleTop(), bottom: this.visibleBottom() }).width('100%').height('100%')
        .onAppear(() => { this.mountedPrivatePages.add(id); })
        .onDisAppear(() => {
          if (this.privateRefreshId === id) { this.privateRefreshId = -1; }
          this.endPrivateFullscreen(id);
          this.cancelPrivateRepost(id);
          this.mountedPrivatePages.delete(id);
          this.finishPrivateSession();
        })
        .visibility(this.privateMode && this.activePrivate === id && !this.showStartPage && !this.nativeScene() ? Visibility.Visible : Visibility.Hidden)
    }, (id: number) => String(id))
  }

  private animatingBottomToolbar(): boolean {
    return this.hubFlying && !!this.flightTab && this.flightPage.bottomControls > 0;
  }

  @Builder
  browserScene() {
    Stack({ alignContent: Alignment.Top }) {
      Stack({ alignContent: Alignment.Top }) {
      Stack({ alignContent: Alignment.Top }) {
        Column() {
          Stack() {
            if (this.mountingEngine) { this.tabSurfaces() }
          }.id('phoneViewportHost').width('100%').layoutWeight(1)
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) { this.touchedSelectionId = this.selectionMenu?.id || 0; }
            })
            .onAreaChange((_previous: Area, area: Area) => this.updateWindowMetrics(area))
        }.width('100%').height('100%').padding({top:this.pageFullscreen ? 0 : this.topInset})
        ForEach(this.tabs.filter((tab: PhoneTab) => this.visitedManagers.has(tab.id) &&
          !!nativeTabScene(tab.url, this.privateMode)), (tab: PhoneTab) => {
          this.nativePage(tab, nativeTabScene(tab.url, this.privateMode))
        }, (tab: PhoneTab) => String(this.privateMode) + ':' + tab.id + ':' + tab.url)
        if (this.showStartPage) {
          Column() {
            if (this.privateMode) { this.privateStartPage() } else { this.startPage() }
          }.width('100%').height('100%').padding({ bottom: this.visibleBottom() })
        } else if (this.pdfPreview && !this.privateMode && !this.signinStage && !this.nativeScene()) {
          ForEach([this.pdfPreview], (source: string) => {
            Column() {
              PhonePdf({source:source, address:this.currentUrl, dark:this.darkArtwork(), retry:() => this.action('reload'),
                onReady:(document: string) => this.offerPdfHint(document), backToTop:this.tabCanReturnToTop(),
                onAction:(document: string, command: string, text: string) => {
                  if (this.privateMode || this.pdfPreview !== document || !this.tabCanReturnToTop() || !text.trim()) { return; }
                  if (command === 'share') { this.shareSelection(text); }
                  if (command === 'search') { this.send('searchSelection', text); }
                }})
            }.width('100%').height('100%').padding({
              top: this.toolbarTop() + (this.toolbarAtBottom() ? 0 : 56),
              bottom: this.visibleBottom()
            })
          }, (source: string) => this.activeId.toString() + ':' + source)
        } else if ((this.restoringWebPage || this.paintFading) && !this.privateMode && !this.signinStage &&
            !this.pageFullscreen && !this.nativeScene()) {
          Column() {
            Stack() {
              if (!this.paintVisible) {
                if (this.restoreImage()) {
                  this.cachedTabImage(this.restoreImage()!)
                } else {
                  LoadingProgress().width(32).height(32).color(this.colors.accent)
                }
              }
              if (this.paint) { this.paintPlayer(this.paint) }
            }.id('phoneRestorePreview').width('100%').layoutWeight(1).clip(true)
              .backgroundColor(this.paintFading ? Color.Transparent : this.colors.page)
              .accessibilityText('正在恢复标签页')
              // Never send a tap on a static preview to the page behind it.
              .hitTestBehavior(this.paintFading ? HitTestMode.None : HitTestMode.Default).onClick(() => {
                if (!this.paintVisible) {
                  if (this.paint) { this.clearPaint(); }
                  this.restoringWebPage = false;
                }
              })
          }.width('100%').height('100%').padding({
            top: this.toolbarTop() + (this.toolbarAtBottom() ? 0 : 56),
            bottom: this.visibleBottom()
          }).hitTestBehavior(this.paintFading ? HitTestMode.None : HitTestMode.Default)
        }
      }.id('phoneTabSurface').width('100%').height('100%')
        .translate({ x: this.toolbarDragX + this.tabEntryX, y: (this.toolbarAtBottom() ? -1 : 1) * this.toolbarDragY * 0.18 })
        .scale({ x: 1 - this.toolbarDragY / 1800, y: 1 - this.toolbarDragY / 1800 })
        .borderRadius(this.toolbarDragY * 0.16).clip(this.toolbarDragY > 0)
      this.toolbarSwipePlaceholder()
      if ((this.pullDistance > 0 || this.webRefreshing) && this.currentUrl && !this.showStartPage &&
          (!this.privateMode || this.privateWidget) && !this.editing && !this.tabSheet && !this.library && !this.pageFullscreen) {
        Row() {
          LoadingProgress().width(32).height(32)
        }.id('phonePullRefresh').height(44).width(44).justifyContent(FlexAlign.Center).borderRadius(22)
          .backgroundColor(this.colors.module).shadow(ShadowStyle.OUTER_DEFAULT_XS)
          .margin({top:this.toolbarTop() + (this.toolbarAtBottom() ? 0 : 56) +
            (this.webRefreshing ? 10 : Math.max(0, this.pullDistance / 2 - 22))})
          .opacity(this.webRefreshing ? 1 : Math.min(1, this.pullDistance / 64)).hitTestBehavior(HitTestMode.None)
          .transition(barTransition(-12)).accessibilityText(this.webRefreshing ? '正在刷新' :
            this.pullDistance >= 64 ? '松开刷新' : '下拉刷新')
      }
      if (this.toolbarDragY > 0 && !this.editing && !this.library && !this.tabSheet) {
        Stack({alignContent:this.toolbarAtBottom() ? Alignment.Bottom : Alignment.Top}) { this.toolbarDragHint() }
          .width('100%').height('100%').padding({top:this.toolbarTop() + 64,bottom:64 + this.bottomInset})
          .accessibilityLevel('no-hide-descendants').hitTestBehavior(HitTestMode.None)
      }
      if (!this.pageFullscreen) {
        if (this.signinStage === 'web' || this.signinStage === 'terms') {
          Column() {
            Row({space:12}) {
              PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭', activate: () => this.cancelSignin() })
              Text(this.currentUrl.startsWith('https://') ? this.host(this.currentUrl) : '')
                .maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).fontSize(16).fontColor(this.colors.ink)
            }.width('100%').height(56).padding({left:4,right:16})
          }.id('phoneSigninWebToolbar').width('100%').padding({top:this.topInset}).backgroundColor(this.colors.module)
        } else if (this.editing) {
          this.focusedAddress()
        } else if (this.finding) {
          Column() { this.findToolbar() }.width('100%').padding({top:this.toolbarTop()})
            .backgroundColor(this.colors.toolbar).transition(barTransition(-8))
        } else if (!this.animatingBottomToolbar()) {
          if (this.privateMode && !this.privateWidget) {
            Column().width(1).phoneBarExtent(this.controlsTarget).hitTestBehavior(HitTestMode.None)
              .onSizeChange((_, size) => this.applyControlsFrame(Number(size.height)))
          }
          Column() { this.browserToolbar() }.width('100%')
            .backgroundColor(this.toolbarSurface())
            .position(this.toolbarAtBottom() ? { left: 0, bottom: this.bottomInset } : { left: 0, top: this.toolbarTop() })
            .translate({ y: this.toolbarAtBottom() ? this.bottomControlsTranslation() :
              this.visibleTop() - this.topControlsHeight() })
            .visibility(this.visibleBar > 0 ? Visibility.Visible : Visibility.Hidden)
        }
        if (this.showGroupBar() && (!this.tabSheet || this.groupFromPage) && !this.library && !this.hubFlying) {
          Column() {
            PhoneGroupBar({ tabs: this.tabs, activeId: this.activeId, incognito: this.privateMode,
              icons: this.icons, fetch: (url: string) => { if (!this.privateMode) { this.send('favicon', url); } },
              onAction: (action: string, id: number) => this.groupBarAction(action, id) })
          }.width('100%').padding({ bottom: this.toolbarAtBottom() ? 0 : this.bottomInset })
            .backgroundColor(this.colors.toolbar)
            .position({ left: 0, bottom: this.toolbarAtBottom() ? 56 + this.bottomInset : 0 })
            .translate({ y: this.bottomControlsTranslation() })
            .visibility(this.visibleBar > 0 ? Visibility.Visible : Visibility.Hidden)
        }
        if (this.stripHeight() > 0) {
          Column() {
            PhoneTabStrip({ tabs: $tabs, selected: this.activeId,
              selectedIndex: this.tabs.findIndex((tab: PhoneTab) => tab.id === this.activeId),
              incognito: this.privateMode, hasPrivateTabs: this.privateIds.length > 0,
              icons: this.icons, fetchIcon: (url: string) => { if (!this.privateMode) { this.send('favicon', url); } },
              activate: (id: number) => this.action('select', String(id)),
              close: (id: number) => this.closeStripTab(id),
              collapsedGroups: $collapsedStripGroups, dark: this.darkArtwork(),
              tabMenu: (id: number, anchor: number) => this.openStripMenu(id, anchor, false),
              groupMenu: (id: number, anchor: number) => this.openStripMenu(id, anchor, true),
              moveTab: (from: number, to: number) => this.moveStripTab(from, to),
              addTab: () => this.switchMode(this.privateMode), toggleModel: () => this.changeModel(!this.privateMode, 'page') })
          }.width('100%').padding({top: this.topInset})
            .backgroundColor(this.colors.tabStrip)
            .translate({ y: this.visibleTop() - this.topControlsHeight() })
            .visibility(this.visibleBar > 0 ? Visibility.Visible : Visibility.Hidden)
        }
        if (!this.editing && !this.finding && !this.signinStage) {
          Column().width('100%').height(this.topInset).hitTestBehavior(HitTestMode.None)
            .backgroundColor(this.stripHeight() ? this.colors.tabStrip :
              this.toolbarAtBottom() ? this.browserSurface() : this.toolbarSurface())
          if (this.toolbarAtBottom() || this.showGroupBar()) {
            Column().width('100%').height(this.bottomInset).position({ left: 0, bottom: 0 })
              .translate({ y: this.bottomControlsTranslation() })
              .visibility(this.visibleBar > 0 ? Visibility.Visible : Visibility.Hidden)
              .backgroundColor(this.colors.toolbar).hitTestBehavior(HitTestMode.None)
          }
        }
        if (this.translationPhase && !this.passwordNotice && !this.pageActionMessage && this.currentUrl && !this.privateMode && !this.editing && !this.finding) { this.translationMessage() }
        if (this.showWebProgress() && !this.showStartPage && !this.editing && !this.tabSheet && !this.finding) {
          Progress({ value: this.loadProgress * 100,
            total: 100, type: ProgressType.Linear })
            .id('phoneLoadProgress').width('100%').height(2)
            .position({ x: 0, y: this.toolbarAtBottom() ? '100%' : this.topInset + this.visibleTop() })
            .translate({ y: this.toolbarAtBottom() ? -(this.visibleBottom() + 2) : 0 })
            .opacity(this.visibleBar / 56)
            .style({ strokeWidth: 2 }).color(this.colors.accent).backgroundColor(Color.Transparent)
            .hitTestBehavior(HitTestMode.None).accessibilityText('网页加载进度')
        }
      }
      if (this.openingTab) {
        PhoneForegroundTab({ page:this.openingTab, surface:this.privateMode ? this.colors.ntp : this.ntpSurface(),
          rtl:i18n.isRTL(i18n.System.getSystemLanguage()), ready:this.showStartPage,
          select:() => this.selectNewTab(), finish:() => { this.openingTab = undefined; } })
      }
      }.width('100%').height('100%').backgroundColor(this.browserSurface()).enabled(this.navigationReady() || this.awaitingRestore && this.showStartPage)
        .hitTestBehavior(this.library || this.tabSheet ? HitTestMode.None : HitTestMode.Default)
        .accessibilityLevel(this.library || this.tabSheet ? 'no-hide-descendants' : 'auto')
      if (this.tabSheet || this.hubFlying) {
        if (this.largeScreen && this.hubFlying) {
          Column().width('100%').height('100%').backgroundColor('#52000000')
            .opacity(this.hubOpacity).hitTestBehavior(HitTestMode.Block).accessibilityLevel('no')
        }
        if (!this.groupFromPage) { this.tabGrid() }
        if (this.groupId) { this.groupDialog() }
        if (this.inactiveScene && !this.hubPrivate) {
          PhoneInactiveTabs({ scene: $inactiveScene, tabs: this.inactiveTabs, backRequest: this.inactiveBack,
            thumbnailRatio: this.hubThumbnailRatio(),
            days: this.inactiveDays, duplicates: this.archiveDuplicates(), autoClose: this.inactiveAutoClose,
            notice: this.inactiveNotice, topInset: this.topInset, bottomInset: this.bottomInset,
            windowWidth: this.windowWidth, largeScreen: this.largeScreen, icons: this.icons,
            fetch: (url: string) => this.send('favicon', url),
            preview: (tab: PhoneTab) => this.cardPreview(tab),
            onAction: (action: string, ids: number[]) => this.inactiveAction(action, ids),
            onSetting: (key: string, value: number) => this.inactiveSetting(key, value) })
            .transition(settingsSearchTransition(this.largeScreen))
        }
        if (this.tileMenu) {
          PhoneTileMenu({ tab: this.tileMenu, groupToolbar: this.groupToolbarMenu,
            selecting: this.selectingMembers, selected: this.chosenTabs.length,
            allSelected: this.selectingMembers && this.dragTiles().every((item: PhoneTab) => this.chosenTabs.includes(item.id)),
            webSelected: this.selectingMembers && this.selectedWebMembers().length > 0,
            hasGroups: this.hubTabs().some((t: PhoneTab) => !!t.group && !t.groupShared && t.group !== this.tileMenu?.group),
            grouped: !!this.tileMenu.group && !this.groupId && !this.tabQuery.trim(),
            canSaveGroups: this.canSaveGroups, canSend: this.tileCanSend,
            incognito: this.hubPrivate, bookmarked: this.tileBookmarked, left: this.tileRect.x, top: this.tileRect.y,
            cardWidth: this.tileRect.width, cardHeight: this.tileRect.height, windowWidth: this.windowWidth,
            windowHeight: this.windowHeight, topInset: this.topInset, bottomInset: this.bottomInset,
            onAction: (action: string) => this.tileAction(action) })
        }
        if (this.targetTab && !this.hubPrivate) { this.tileDevicePicker() }
      }
      if (this.hubFlying && this.flightTab) {
        // Mirror Android's ShrinkExpandHubLayoutAnimatorProvider. The bar
        // stays on the window edge and scales independently of the page crop.
        if (this.flightPage.bottomControls > 0) {
          Stack({alignContent:Alignment.Top}) {
            Column().width('100%').height('100%').backgroundColor(this.colors.toolbar)
              .scale({ x: 1, y: 1 - this.hubOpacity, centerY: '100%' })
            // Keep the controls at their normal size. Never show the previous
            // tab's address while the new page is being selected.
            if (this.flightTab.id === this.activeId && this.toolbarAtBottom()) {
              Column() { this.browserToolbar() }.width('100%')
                .translate({ y: this.flightPage.bottomControls * this.hubOpacity })
                .opacity(1 - this.hubOpacity)
            }
          }.width('100%').height(this.flightPage.bottomControls).clip(true)
            .position({ left: 0, bottom: 0 })
            .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        }
        Stack({alignContent:Alignment.TopStart}) {
          Stack({alignContent:Alignment.TopStart}) {
            if (this.flightPreview) { this.cachedTabImage(this.flightPreview) }
            else if (this.hubImage && this.hubImageTab === this.flightTab.id &&
                this.hubImageUrl === (this.isStart(this.flightTab.url) ? '' : this.flightTab.url)) { this.tabMotionImage() }
            else { this.previewPlaceholder(this.flightTab) }
          }.width(this.flightPage.width).height(this.flightPage.height)
            .backgroundColor(this.isStart(this.flightTab.url) ? this.colors.ntp : this.colors.page)
            .constraintSize({minWidth:this.flightPage.width, minHeight:this.flightPage.height})
            .position({x:(this.hubBounds.width - this.flightImageWidth()) / 2, y:0})
            .scale({x:this.flightImageWidth() / this.flightPage.width, y:this.flightImageWidth() / this.flightPage.width,
              centerX:0, centerY:0})
        }.width(this.hubBounds.width).height(this.hubBounds.height)
          .position({x:0, y:0}).translate({x:this.hubBounds.x, y:this.hubBounds.y})
          .borderRadius({topLeft:12*this.hubCornerFraction, topRight:12*this.hubCornerFraction,
            bottomLeft:20*this.hubCornerFraction, bottomRight:20*this.hubCornerFraction}).clip(true)
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      }
      if (this.addingShortcut) { this.shortcutDialog() }
    }.id('phoneTabScene').width('100%').height('100%')
  }

  private selectionPlacement(model?: SiteDialogModel): SelectionMenuPlacement {
    const ui = this.getUIContext();
    const origin = this.pageFullscreen ? 0 : this.topInset;
    const top = origin + this.visibleTop();
    const bottom = this.windowHeight - Math.max(ui.px2vp(this.keyboardHeight),
      this.pageFullscreen ? 0 : Math.max(this.bottomInset, this.visibleBottom()));
    const menuHeight = Math.max(selectionButtonHeight, ui.px2vp(ui.fp2px(selectionButtonHeight))) +
      2 * selectionMenuPadding;
    // ArkWeb owns the first row. Its expanded menu only has a touch point.
    let start = this.privateSelectionY - selectionAnchorLineHeight / 2;
    let end = this.privateSelectionY + selectionAnchorLineHeight / 2;
    if (model) {
      const height = this.surfaceBounds ? ui.px2vp(this.surfaceBounds.height) : this.windowHeight - origin;
      start = origin + height * (model.anchorTop ?? 50) / 100;
      // Chromium already includes the selection handles in anchorBottom.
      end = origin + height * (model.anchorBottom ?? model.anchorTop ?? 50) / 100;
    }
    return selectionMenuPlacement(start, end, top, bottom, menuHeight);
  }

  private runSelectionAction(id: number, action: string, text: string): void {
    if (this.selectionMenu?.id !== id || this.selectionMenu.tab !== this.activeId) { return; }
    this.finishSiteDialog(id, 'dismiss');
    if (!text.trim()) { return; }
    if (action === 'search') { this.send('searchSelection', text); }
    else { this.shareSelection(text); }
  }

  private async shareSelection(text: string): Promise<void> {
    if (!text) { return; }
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const data = new systemShare.SharedData({ utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content: text });
      await new systemShare.ShareController(data).show(context, {});
    } catch {
      this.showNotice('无法打开系统分享');
    }
  }

  private editActions(model: SiteDialogModel): ExpandedMenuOptions[] {
    const entries: ExpandedMenuOptions[] = [];
    if (this.selectionExpanded) {
      const copy = model.actions?.find(action => action.operation === 'copy');
      if (copy) { entries.push({content: copy.label, action: () => this.finishSiteDialog(model.id, copy.key)}); }
      entries.push({content: '分享', action: () => this.runSelectionAction(model.id, 'share', model.selectedText || '')},
        {content: '搜索', action: () => this.runSelectionAction(model.id, 'search', model.selectedText || '')});
      return entries;
    }
    for (const action of model.actions || []) {
      if (!action.paste) {
        entries.push({content: action.label, action: () => this.finishSiteDialog(model.id, action.key)});
      }
    }
    if (model.selectedText) {
      entries.push({content: '更多', action: () => { this.selectionExpanded = true; }});
    }
    if (model.hasLoginForm) {
      entries.push({content: '自动填充', action: () => this.finishSiteDialog(model.id, 'vault')});
    }
    return entries;
  }

  @Builder
  selectionActions() {
    Column() {
      if (this.selectionMenu) {
        if (!this.selectionExpanded && this.selectionMenu.actions?.some((action: PhoneMenuAction) => !!action.paste)) {
          PasteButton({text: PasteDescription.PASTE})
            .onClick((_event: ClickEvent, result: PasteButtonOnClickResult) => {
              const action = this.selectionMenu?.actions?.find((a: PhoneMenuAction) => !!a.paste);
              if (action && this.selectionMenu && result === PasteButtonOnClickResult.SUCCESS) {
                this.finishSiteDialog(this.selectionMenu.id, action.key);
              }
            })
        }
        SelectionMenu({expandedMenuOptions: this.editActions(this.selectionMenu)})
      }
    }
  }

  private lockCoversTabs(): boolean {
    return this.privateLocked && this.privateIds.length > 0 && (this.tabSheet ? this.hubPrivate : this.privateMode);
  }

  private authenticatePrivate(enable?: boolean): void {
    if (this.authenticating || !this.pageVisible) { return; }
    const epoch = ++this.authEpoch;
    this.authenticating = true;
    const auth = new DeviceUserAuthAdapter();
    auth.checkBiometricAvailable((biometric:boolean,type:number) => {
      if (epoch !== this.authEpoch || !this.pageVisible) { return; }
      auth.startUserAuth(enable === undefined ? '解锁无痕模式' : '确认您的身份', (ok:boolean) => {
        if (epoch !== this.authEpoch) { return; }
        this.authenticating = false;
        if (!ok || !this.pageVisible) { return; }
        if (enable !== undefined) { this.privateLock = enable; }
        this.privateLocked = false;
        if (this.privateMode && this.privateWidget) {
          this.sendPrivate('phoneSurface', 'show');
          this.sendPrivate('state');
        }
      }, biometric, type);
    });
  }

  @Builder
  privateLockScreen() {
    Column({space:16}) {
      Image($r('app.media.phone_menu_incognito')).width(56).height(56).fillColor(Color.White)
      Text('已锁定无痕模式').fontSize(22).fontColor(Color.White)
      Button('解锁无痕模式').fontColor('#202124').backgroundColor('#A8C7FA')
        .onClick(() => this.authenticatePrivate())
      Button('查看其他标签页').backgroundColor(Color.Transparent).fontColor('#A8C7FA')
        .onClick(() => this.changeModel(false,'tabs'))
      Button('关闭所有无痕式标签页').backgroundColor(Color.Transparent).fontColor('#A8C7FA')
        .onClick(() => this.getUIContext().showAlertDialog({title:'关闭所有无痕式标签页？',message:'这些标签页将无法恢复。',
          primaryButton:{value:'取消',action:() => {}},
          secondaryButton:{value:'全部关闭',action:() => this.changeModel(false,'tabs',true)}}))
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor('#202124')
      .id('phonePrivateLocked')
  }

  private editPendingPassword(model: SiteDialogModel): void {
    if (this.passwordNotice?.id !== model.id || this.activeId !== model.tab) { return; }
    this.passwordNotice = undefined;
    this.siteDialogQueue.push(model);
    this.showNextSiteDialog();
  }

  @Builder
  passwordBanner(model: SiteDialogModel) {
    Column() {
      PhoneMessageBanner({ messageKey: 'password-' + model.id, timeoutMs: this.topMessageTimeout(20000),
        dismiss: () => this.finishSiteDialog(model.id, 'dismiss') }) {
        Row() {
          Image($r('app.media.phone_password_key')).width(24).height(24).margin({left:12,right:12})
            .fillColor(this.colors.accent).accessibilityLevel('no')
          Column({space:2}) {
            Text(model.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.colors.ink)
            Text((model.body || '').replace('{ACCOUNT}', this.account.email || 'Google 账号'))
              .fontSize(14).lineHeight(18).fontColor(this.colors.subtle).maxLines(2)
              .textOverflow({overflow:TextOverflow.Ellipsis})
          }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({top:10,bottom:10})
          if (!model.multiple) {
            if (model.update) {
              Button({type:ButtonType.Circle}) {
                Image($r('app.media.phone_settings')).width(22).height(22).fillColor(this.colors.subtle)
              }.width(44).height(44).backgroundColor(Color.Transparent).accessibilityText('修改密码')
                .onClick(() => this.editPendingPassword(model))
            } else {
              Button({type:ButtonType.Circle}) {
                Image($r('app.media.phone_settings')).width(22).height(22).fillColor(this.colors.subtle)
              }.id('phonePasswordOptions').width(44).height(44).backgroundColor(Color.Transparent)
                .accessibilityText('密码选项').bindMenu([
                  { value:'一律不保存', action:() => this.finishSiteDialog(model.id, 'never') },
                  { value:'修改密码', action:() => this.editPendingPassword(model) }
                ], menuBlurOptions(this.colors))
            }
            Divider().vertical(true).height(24).color(this.colors.outline)
          }
          Button(model.multiple ? '继续' : model.positive, { type:ButtonType.Normal })
            .id('phonePasswordConfirm').height(48).constraintSize({minWidth:64})
            .fontColor(this.colors.accent).fontSize(14).padding({left:10,right:10})
            .backgroundColor(Color.Transparent).onClick(() => {
              if (model.multiple) { this.editPendingPassword(model); }
              else { this.finishSiteDialog(model.id, 'allow'); }
            })
        }.id('phonePasswordNotice').width('100%').constraintSize({minHeight:72}).borderRadius(12)
          .backgroundColor(this.colors.module).shadow(ShadowStyle.OUTER_DEFAULT_XS)
      }
    }.topMessageBounds()
      .transition(TransitionEffect.asymmetric(barTransition(-18), TransitionEffect.IDENTITY))
  }

  @Builder
  fillingAccessory(model: SiteDialogModel) {
    Stack({ alignContent: Alignment.Bottom }) {
      Row({ space: 4 }) {
        Scroll() {
          Row({ space: 8 }) {
            if (model.hasLoginForm && !model.accounts?.length && !model.passkeys?.length) {
              Button({type:ButtonType.Capsule}) {
                Row({space:8}) {
                  Image($r('app.media.phone_password_key')).width(20).height(20).fillColor(this.colors.accent)
                  Text('选择密码…').fontSize(14).fontColor(this.colors.accent)
                }
              }.id('phoneChoosePasswordLabel').height(44).padding({left:14,right:16})
                .backgroundColor(this.colors.field).focusable(false).focusOnTouch(false)
                .onClick(() => this.acceptAccessory(model, 'choose'))
            }
            if (model.kind === 'generatePassword') {
              Button({ type: ButtonType.Capsule }) {
                Row({space:8}) {
                  Image($r('app.media.phone_password_key')).width(20).height(20).fillColor(this.colors.accent)
                  Text(model.title).fontSize(14).fontColor(this.colors.ink).maxLines(2)
                    .constraintSize({maxWidth:210}).textOverflow({overflow:TextOverflow.Ellipsis})
                }
              }.id('phoneGeneratePassword').height(48).padding({left:14,right:16})
                .border({width:1,color:this.colors.outline}).backgroundColor(this.colors.page)
                .focusable(false).focusOnTouch(false)
                .onClick(() => this.acceptAccessory(model, 'generate'))
            }
            ForEach(model.rows ?? [], (row: PhoneAutofillRow, index: number) => {
              Button({type:ButtonType.Capsule}) {
                Row({space:8}) {
                  if (row.kind === 'card' || row.kind === 'iban') {
                    Image($r('app.media.phone_autofill_card')).width(22).height(22).fillColor(this.colors.accent)
                  } else if (row.kind === 'generation') {
                    Image($r('app.media.phone_password_key')).width(20).height(20).fillColor(this.colors.accent)
                  } else if (row.kind === 'address') {
                    Image($r('app.media.phone_permission_location')).width(20).height(20).fillColor(this.colors.accent)
                  }
                  Column() {
                    Text(row.title).fontSize(14).lineHeight(18).fontColor(this.colors.ink).maxLines(1)
                      .constraintSize({ maxWidth: 204 }).textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (row.subtitle) {
                      Text(row.subtitle).fontSize(12).lineHeight(16).fontColor(this.colors.subtle).maxLines(1)
                        .constraintSize({ maxWidth: 204 }).textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }.alignItems(HorizontalAlign.Start)
                }
              }.id('phoneAutofillRow' + index).height(48).padding({left:14,right:16})
                .border({width:1,color:this.colors.outline}).backgroundColor(this.colors.page)
                .focusable(false).focusOnTouch(false)
                .onClick(() => this.autofillEvent(model, String(index)))
            }, (_row: PhoneAutofillRow, index: number) => model.id + ':form:' + index)
            ForEach(model.accounts ?? [], (name: string, index: number) => {
              Button({type:ButtonType.Capsule}) {
                Row({space:8}) {
                  Image($r('app.media.phone_password_key')).width(20).height(20).fillColor(this.colors.accent)
                  Column() {
                    Text(name).fontSize(14).lineHeight(18).fontColor(this.colors.ink).maxLines(1)
                      .constraintSize({maxWidth:170}).textOverflow({overflow:TextOverflow.Ellipsis})
                    Text('••••••••').fontSize(12).lineHeight(16).fontColor(this.colors.subtle)
                  }.alignItems(HorizontalAlign.Start)
                }
              }.id('phoneSavedLogin' + index).height(48).padding({left:14,right:16})
                .border({width:1,color:this.colors.outline}).backgroundColor(this.colors.page)
                .focusable(false).focusOnTouch(false)
                .onClick(() => this.acceptAccessory(model, String(index)))
            }, (_name: string, index: number) => model.id + ':' + index)
            ForEach(model.passkeys ?? [], (name: string, index: number) => {
              Button({type:ButtonType.Capsule}) {
                Row({space:8}) {
                  Image($r('app.media.phone_password_key')).width(20).height(20).fillColor(this.colors.accent)
                  Column() {
                    Text(name || $r('app.string.phone_passkey_another_device')).fontSize(14).lineHeight(18)
                      .fontColor(this.colors.ink).maxLines(name ? 1 : 2).constraintSize({maxWidth:178})
                      .textOverflow({overflow:TextOverflow.Ellipsis})
                    if (name) {
                      Text($r('app.string.phone_passkey')).fontSize(12).lineHeight(16).fontColor(this.colors.subtle)
                    }
                  }.alignItems(HorizontalAlign.Start)
                }
              }.id('phonePasskey' + index).height(48).padding({left:14,right:16})
                .border({width:1,color:this.colors.outline}).backgroundColor(this.colors.page)
                .focusable(false).focusOnTouch(false)
                .onClick(() => this.acceptAccessory(model, 'passkey:' + index))
            }, (_name: string, index: number) => model.id + ':key:' + index)
          }.padding({ left: 12, right: 4 })
        }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).layoutWeight(1).align(Alignment.Start)
        if (model.hasLoginForm && (model.accounts?.length || model.passkeys?.length)) {
          Button({type:ButtonType.Circle}) {
            Image($r('app.media.phone_password_key')).width(24).height(24).fillColor(this.colors.subtle)
          }.id('phoneChoosePassword').accessibilityText('选择密码').width(48).height(48)
            .backgroundColor(Color.Transparent).focusable(false).focusOnTouch(false)
            .onClick(() => this.acceptAccessory(model, 'choose'))
        }
        Button('×', { type: ButtonType.Circle }).width(44).height(44).fontSize(21)
          .id(model.kind === 'autofillBar' ? 'phoneAutofillDismiss' : 'phonePasswordDismiss')
          .accessibilityText(model.kind === 'autofillBar' ? '关闭填充建议' : '关闭密码建议')
          .fontColor(this.colors.subtle).backgroundColor(Color.Transparent)
          .focusable(false).focusOnTouch(false)
          .onClick(() => {
            if (model.privateLogin) { this.acceptAccessory(model, 'dismiss'); }
            else { this.finishSiteDialog(model.id, 'dismiss'); }
          })
      }.id(model.kind === 'autofillBar' ? 'phoneAutofillBar' : 'phonePasswordBar')
        .width('100%').height(64).backgroundColor(this.colors.page)
        .onVisibleAreaChange([0.01], (visible: boolean) => {
          if (visible && model.kind === 'autofillBar') { this.autofillEvent(model, 'visible'); }
        })
        .shadow(ShadowStyle.OUTER_DEFAULT_XS)
        .margin({ bottom: Math.max(this.getUIContext().px2vp(this.keyboardHeight),
          this.bottomInset + (this.toolbarAtBottom() ? 56 : 0)) })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  imagePreviewSheet() {
    if (this.imagePreview) {
      PhoneImagePreview({ request: this.imagePreview,
        launch: () => { this.openPreviewInChromium(); },
        dismiss: () => { this.imagePreviewOpen = false; } })
    }
  }

  @Builder
  imageFlightOverlay() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.imageFlightImage) {
        Image(this.imageFlightImage)
          .width(this.imageFlightBounds.width).height(this.imageFlightBounds.height)
          .position({ x: this.imageFlightBounds.x, y: this.imageFlightBounds.y })
          .objectFit(ImageFit.Fill).syncLoad(true)
          .borderRadius(this.imageFlightCorner).clip(true).opacity(this.imageFlightOpacity)
      }
    }.width('100%').height('100%').backgroundColor(Color.Transparent)
      .hitTestBehavior(HitTestMode.Block).accessibilityLevel('no')
  }

  @Builder
  quietRequest(request: SiteDialogModel) {
    Column() {
      PhoneMessageBanner({messageKey:'permission-' + request.id,timeoutMs:this.topMessageTimeout(10000),
        dismiss:() => this.finishSiteDialog(request.id, 'dismiss')}) {
        Row({space:12}) {
          Column({space:3}) {
            Text(request.title).width('100%').fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor(this.colors.ink).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
            Text(request.body).width('100%').fontSize(14).fontColor(this.colors.subtle).maxLines(2)
          }.layoutWeight(1)
          Button('查看').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .onClick(() => {
              if (this.sitePromptId !== request.id || this.siteDialogQueue[0]?.id !== request.id) { return; }
              this.quietPermission = undefined;
              this.sitePromptId = 0;
              this.siteDialogQueue[0].quiet = false;
              this.showNextSiteDialog();
            })
        }.width('100%').padding(16).borderRadius(20).backgroundColor(this.colors.module)
          .shadow(ShadowStyle.OUTER_DEFAULT_SM)
      }
    }.topMessageBounds().align(Alignment.Top)
  }

  @Builder
  browserContent() {
    Stack({ alignContent: Alignment.Top }) {
      Stack({ alignContent: Alignment.Top }) {
      Navigation(this.menuNav) { this.browserScene() }
        .mode(NavigationMode.Stack).hideTitleBar(true).hideToolBar(true)
        .navDestination(this.menuDestination).width('100%').height('100%')
      if (this.quietPermission && this.quietPermission.tab === this.activeId && this.privateMode === !!this.quietPermission.privateWidget &&
          !this.library && !this.tabSheet && !this.editing && !this.menuOpen && !this.pageFullscreen) {
        ForEach([this.quietPermission], (request:SiteDialogModel) => {
          this.quietRequest(request)
        }, (request:SiteDialogModel) => String(request.id))
      } else if (this.passwordNotice && this.passwordNotice.tab === this.activeId && !this.privateMode &&
          !this.library && !this.tabSheet && !this.editing && !this.menuOpen && !this.pageFullscreen) {
        ForEach([this.passwordNotice], (offer: SiteDialogModel) => {
          this.passwordBanner(offer)
        }, (offer: SiteDialogModel) => String(offer.id))
      } else if (this.pageActionMessage && !this.library && !this.tabSheet && !this.editing && !this.menuOpen) {
        Column() {
          PhoneMessageBanner({messageKey:String(this.feedbackSequence), timeoutMs:this.topMessageTimeout(6000),
            dismiss:() => this.dismissPageAction()}) { this.pageActionCard() }
        }.topMessageBounds()
          .align(Alignment.Top).transition(TransitionEffect.asymmetric(barTransition(-18), TransitionEffect.IDENTITY))
      }
      if (this.syncProblem && this.syncMessagePending && this.pageVisible && !this.privateMode &&
          !this.library && !this.tabSheet && !this.menuOpen && !this.editing && !this.finding &&
          !this.signinStage && !this.signinSheet && !this.notificationDialog && !this.customizingHome &&
          !this.pageFullscreen && !this.passwordNotice && !this.pageActionMessage && !this.translationPhase) {
        this.syncErrorSurface(true)
      }
      if (this.privateMode && this.privateMore && this.activePrivate === this.privateMore.tab &&
          !this.menuOpen && !this.library && !this.editing && !this.tabSheet) {
        PhoneNativeSelection({ model: this.privateMore, expanded: !this.privatePasswordMenu, copyWithText: true,
          answer: (key: string) => this.answerPrivateMenu(key),
          share: (text: string) => { this.clearPrivateSelection(); this.shareSelection(text); },
          search: (text: string) => this.searchPrivateSelection(this.activePrivate, text) })
          .width(24).position({x: Math.max(0, this.privateSelectionX - 12),
            y: this.selectionPlacement().center - selectionAnchorHeight / 2})
      }
      if (this.selectionMenu && !this.menuOpen && !this.library && !this.editing && !this.tabSheet) {
        if (deviceInfo.sdkApiVersion >= 23 && this.surfaceBounds) {
          ForEach([this.selectionMenu.id * 2 + (this.selectionExpanded ? 1 : 0)], (key: number) => {
            PhoneNativeSelection({ model: this.selectionMenu!, expanded: key % 2 === 1,
              expand: () => { this.selectionExpanded = true; },
              onReset: () => {
                const id = Math.floor(key / 2);
                if (this.selectionMenu?.id === id && this.touchedSelectionId !== id &&
                  this.selectionExpanded === (key % 2 === 1)) {
                  this.finishSiteDialog(id, 'clearSelection');
                }
              },
              answer: (choice: string) => this.finishSiteDialog(Math.floor(key / 2), choice),
              share: (text: string) => this.runSelectionAction(Math.floor(key / 2), 'share', text),
              search: (text: string) => this.runSelectionAction(Math.floor(key / 2), 'search', text) })
              .width(Math.max(8, this.getUIContext().px2vp(this.surfaceBounds!.width) * (this.selectionMenu!.anchorWidth || 0) / 100))
              .position({ x: Math.max(0, (this.selectionMenu!.anchorX || 0) - (this.selectionMenu!.anchorWidth || 0) / 2) + '%',
                y: this.selectionPlacement(this.selectionMenu).center - selectionAnchorHeight / 2 })
          }, (key: number) => key.toString())
        } else {
        Column().width(1).height(1).accessibilityLevel('no')
          .position({ x: (this.selectionMenu.anchorX ?? 50) + '%',
            y: this.selectionPlacement(this.selectionMenu).edge })
          .bindPopup(true, { builder: this.selectionActions, enableArrow: false, autoCancel: false,
            focusable: false, mask: false,
            placement: this.selectionPlacement(this.selectionMenu).below ? Placement.Bottom : Placement.Top,
            targetSpace: SELECTION_MENU_GAP })
        }
      }
      if (this.bookmarkSheet) { this.savedBookmarkSheet() }
      Column().width(0).height(0).accessibilityLevel('no').bindSheet($$this.zoomPanel, this.zoomControls(), {
        height: SheetSize.FIT_CONTENT, dragBar: false, showClose: false, backgroundColor: this.colors.module
      })
      Column().width(0).height(0).accessibilityLevel('no').bindSheet($$this.siteSheet, this.siteControls(), {
        height: SheetSize.FIT_CONTENT, dragBar: true, showClose: false, backgroundColor: this.colors.module,
        onWillDismiss: (event: DismissSheetAction) => {
          if (event.reason === DismissReason.PRESS_BACK && this.sitePane) { this.sitePane = ''; }
          else { event.dismiss(); }
        }
      })
      Column().width(0).height(0).accessibilityLevel('no').bindSheet($$this.translationPicker, this.translationOptions(), {
        height: SheetSize.LARGE, dragBar: true, showClose: false, backgroundColor: this.colors.module
      })
      Column().width(0).height(0).accessibilityLevel('no').bindSheet($$this.imagePreviewOpen, this.imagePreviewSheet(), {
        height: this.windowHeight * 4 / 5, dragBar: false, showClose: false, backgroundColor: this.colors.module,
        onDisappear: () => { if (!this.imageFlightOpen) { this.imagePreview = undefined; } }
      })
      }.width('100%').height('100%')
        .hitTestBehavior(this.lockCoversTabs() || this.signinCoversBrowser() || this.customizingHome ? HitTestMode.None : HitTestMode.Default)
        .accessibilityLevel(this.lockCoversTabs() || this.signinCoversBrowser() || this.customizingHome ? 'no-hide-descendants' : 'auto')
      // Share the browser's edge-to-edge layout, including the navigation indicator.
      if (this.customizingHome) { this.customizeSheet() }
      if (this.signinCoversBrowser()) {
        PhoneSigninPage({history:this.signinStage === 'history', ready:this.account.status !== 'loading',
          busy:this.signinStage === 'starting' || this.signinStage === 'finishing', allowed:this.account.allowed, signedIn:!!this.account.email,
          portrait:this.account.portrait || '', account:this.selectedSigninAccount(), topInset:this.topInset, bottomInset:this.bottomInset,
          choose:() => { this.choosingAccount = true; this.signinSheet = true; },
          primary:() => {
            if (this.signinStage === 'history') { this.acceptHistory(); }
            else if (!this.account.allowed) { this.endSignin(); }
            else { this.beginSignin(this.selectedSigninAccount().key); }
          }, secondary:() => this.endSignin(), terms:() => this.beginSignin('', true)})
      }
      if (this.keyboardHeight > 0 && this.privateBar && this.canFillPrivate(this.privateBar.tab)) {
        ForEach([this.privateBar], (offer: SiteDialogModel) => {
          this.fillingAccessory(offer)
        }, (offer: SiteDialogModel) => String(offer.id))
      }
      if (this.keyboardHeight > 0 && this.fillingBar && this.canOfferAccessory(this.fillingBar.tab)) {
        // ArkUI can retain the old event closures when a fresh offer replaces
        // the previous one in the same frame. Key buttons to the native request.
        ForEach([this.fillingBar], (offer: SiteDialogModel) => {
          this.fillingAccessory(offer)
        }, (offer: SiteDialogModel) => String(offer.id))
      }
      // The page extends below the navigation indicator. Keep the same
      // clearance as the old safe-area-sized container, including with the IME.
      ForEach(this.snackbars.slice(0, 1), (bar: PhoneSnackbarItem) => {
        if (bar.source === 'notice' || (bar.source === 'fullscreen' && this.pageFullscreen) ||
            (bar.source === 'downloads' &&
            (this.library === 'downloads' || !this.library && !this.tabSheet && this.nativeScene() === 'downloads')) ||
            (bar.source === 'tabs' && !this.library && !this.editing &&
              !(this.tabSheet ? this.hubPrivate : this.privateMode))) {
          PhoneSnackbar({ item: bar, wide: this.largeScreen,
            bottom: this.bottomInset + Math.max(this.getUIContext().px2vp(this.keyboardHeight), this.bottomInset +
              (!this.library && !this.tabSheet && !this.editing ?
                (this.groupBarHeight() + (this.toolbarAtBottom() ? 56 : 0)) * this.visibleBar / 56 : 0)),
            finish: (undo: boolean) => this.dismissSnackbar(bar.id, undo),
            hold: (held: boolean) => {
              if (this.snackbars[0]?.id === bar.id) { this.startSnackbarTimer(held); }
            } })
        }
      }, (bar: PhoneSnackbarItem) => String(bar.id))
      if (this.stripMenuId >= 0 && this.stripMenuPrivate === this.privateMode && this.stripHeight() > 0 &&
          !this.menuOpen && !this.tabSheet && !this.editing && !this.library) {
        ForEach(this.tabs.filter((tab: PhoneTab) => tab.id === this.stripMenuId), (tab: PhoneTab) => {
          if (this.stripMenuGroup && this.stripMenuGroup === tab.group) {
            this.stripGroupContextMenu(tab)
          } else if (!this.stripMenuGroup) { this.stripContextMenu(tab) }
        }, (tab: PhoneTab) => tab.id + ':' + tab.group + ':' + tab.groupColor + ':' + !!tab.groupShared)
      }
      if (this.toolbarPopup && this.toolbarPopup.id === this.activeId &&
          this.toolbarPopup.priv === this.privateMode && !this.lockCoversTabs()) {
        this.toolbarPopupMenu(this.toolbarPopup)
      }
      // Give the menu a separate target from the sign-in sheet. It must
      // cover the page and its embedded sheets without replacing the snackbar.
      Column().width(0).height(0).accessibilityLevel('no')
        .bindContentCover($$this.menuOpen, this.menu(), {
          backgroundColor: Color.Transparent, modalTransition: ModalTransition.NONE
        })
      Column().width(0).height(0).accessibilityLevel('no')
        .bindContentCover($$this.imageFlightOpen, this.imageFlightOverlay(), {
          backgroundColor: Color.Transparent, modalTransition: ModalTransition.NONE
        })
      if (this.voiceRequest) {
        PhoneVoiceSearch({ submit: (text: string) => this.submitVoiceSearch(text),
          cancel: () => { this.voiceRequest = undefined; } })
      }
      if (this.groupPicker && !this.lockCoversTabs()) {
        PhoneGroupPicker({ tabs: this.groupModel(this.groupPicker.priv), exclude: this.groupPicker.sourceGroup || '', dark: this.darkArtwork(),
          incognito: this.groupPicker.priv, icons: this.icons,
          fetchIcon: (url: string) => { if (this.groupPicker && !this.groupPicker.priv) { this.send('favicon', url); } },
          bottomInset: this.bottomInset, dismiss: () => { this.groupPicker = undefined; },
          select: (group?: string) => {
            const request = this.groupPicker;
            this.groupPicker = undefined;
            if (request?.toolbar || request?.fromGroupDialog) { this.placeToolbarTab(request, group); }
            else if (request?.selectionGroups) { this.groupHubSelection(request, group); }
            else if (request) { this.addToGroup(request.ids, request.priv, group); }
          } })
      }
      if (this.groupPrompt && !this.lockCoversTabs()) {
        PhoneGroupDialogs({ action: this.groupPrompt.action, count: this.groupPrompt.saved?.count ?? this.groupPrompt.ids.length,
          name: this.groupPrompt.name, color: this.groupPrompt.color, dark: this.darkArtwork(),
          incognito: this.groupPrompt.priv, showSyncHint: this.groupPrompt.hint,
          syncEmail: !this.groupPrompt.priv && this.account.tabGroupSyncActive ? this.account.email : '',
          windowHeight: this.windowHeight, keyboardHeight: this.getUIContext().px2vp(this.keyboardHeight),
          backRequest: this.groupBack, topInset: this.topInset,
          bottomInset: this.bottomInset, finish: (accepted: boolean, name: string, color: number, skip: boolean) =>
            this.finishGroupAction(accepted, name, color, skip) })
      }
      if (this.quickDelete) { this.deletion(false) }
      if (this.startupState !== BrowserStartupState.Ready && !this.privateMode) {
        BrowserStartupNotice({ state: this.startupState, retry: () => this.retryStartup?.() })
          .padding({ top: this.topInset, bottom: this.bottomInset })
      }
      if (this.launchVisible) {
        Stack({ alignContent: Alignment.Center }) {
          Image($r('app.media.phone_splash')).width('100%').height('100%')
            .objectFit(ImageFit.None).syncLoad(true).draggable(false)
            .transition(TransitionEffect.asymmetric(TransitionEffect.IDENTITY,
              TransitionEffect.scale({ x: 0.86, y: 0.86 })))
        }.width('100%').height('100%').backgroundColor($r('app.color.start_window_background'))
          .transition(TransitionEffect.asymmetric(TransitionEffect.IDENTITY, TransitionEffect.OPACITY))
          .hitTestBehavior(HitTestMode.Block).accessibilityLevel('no-hide-descendants')
      }
      if (this.lockCoversTabs()) { this.privateLockScreen() }
      if (this.needsWindowPrivacy() && !this.privacyProtected) {
        Stack({ alignContent: Alignment.Center }) {
          if (this.privacyFailed) {
            Column({ space: 12 }) {
              Text('无痕保护暂不可用').fontSize(20).fontWeight(FontWeight.Medium).fontColor(Color.White)
              Text('为保护隐私，已隐藏无痕内容').fontSize(14).fontColor('#B3FFFFFF')
              if (!this.privacyPending) { Button('重试').onClick(() => this.updateWindowPrivacy(true)) }
              Button('返回普通标签页').onClick(() => this.changeModel(false, 'page'))
            }.padding(24)
          }
        }
        .id('phonePrivacyShield')
        .width('100%').height('100%').backgroundColor(Color.Black).zIndex(100000)
        .hitTestBehavior(HitTestMode.Default)
      }
    }.width('100%').height(LayoutPolicy.matchParent)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .onAppear(() => this.observeInsets())
      .onAreaChange(() => this.observeInsets())
      .bindSheet($$this.signinSheet, this.signinPicker(), {
        height: SheetSize.FIT_CONTENT, dragBar: true, showClose: false, backgroundColor: this.colors.module,
        onWillDismiss:(event:DismissSheetAction) => {
          if (event.reason === DismissReason.PRESS_BACK && this.choosingAccount && this.signinOrigin !== 'welcome') {
            this.choosingAccount = false;
          } else { event.dismiss(); }
        }
      })
  }

  @Builder
  vaultPage() {
    Column() {
      Row({ space: 8 }) {
        Button('返回').id('phoneVaultBack').type(ButtonType.Capsule).backgroundColor(Color.Transparent)
          .fontColor(this.colors.accent).onClick(() => this.returnFromVault())
        Text('accounts.google.com').layoutWeight(1).fontSize(16).fontColor(this.colors.ink)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        // A slow verification must never push the focused PIN field under
        // the keyboard. Keep retry in the fixed-height toolbar.
        if (this.vaultLate && this.vaultPhase === 'ready') {
          Button('重试').id('phoneVaultRetry').type(ButtonType.Capsule).backgroundColor(Color.Transparent)
            .fontColor(this.colors.accent).onClick(() => this.retryVault(false))
        }
      }.width('100%').height(56)
      if (this.vaultReturnFailed) {
        Text('系统限制了连续重启，请稍等几秒后再点返回。').fontColor(this.colors.ink).padding(12)
      }
      Stack() {
        if (this.useNodes) {
          WebNodeHandleWindow({phoneUi: true})
        } else {
          WebWindow({phoneUi: true})
        }
        if (this.vaultPhase !== 'ready') {
          Column({ space: 16 }) {
            if (this.vaultPhase === 'done') {
              Text(this.vaultRequest.startsWith('b:') ? '已启用生物验证' : this.vaultRequest.startsWith('p:') ? '通行密钥已解锁，请返回原网站重试' :
                this.vaultRequest.startsWith('3:') ? '密码同步已恢复' : '身份验证已完成')
                .id('phoneVaultDone').fontSize(20).fontColor(this.colors.ink)
            } else if (this.vaultPhase === 'signin') {
              Text('请在 Google 网页上重新登录当前账号，然后完成身份验证。').id('phoneVaultSignin')
                .fontSize(16).fontColor(this.colors.ink).textAlign(TextAlign.Center)
              Button('登录 Google').id('phoneVaultSigninButton').onClick(() => this.retryVault(true))
            } else if (this.vaultPhase === 'failed' || this.vaultLate) {
              Text('无法打开 Google 验证页，请检查网络连接后重试。').id('phoneVaultFailed')
                .fontSize(16).fontColor(this.colors.ink).textAlign(TextAlign.Center)
              Button('重试').onClick(() => this.retryVault(false))
            } else {
              LoadingProgress().height(36).width(36).color(this.colors.accent)
              Text('正在打开 Google 验证页…').id('phoneVaultLoading').fontSize(16).fontColor(this.colors.ink)
            }
            if (this.vaultPhase === 'done') {
              Button('返回 Chromium').onClick(() => this.returnFromVault())
            }
          }.width('100%').height('100%').padding(24).justifyContent(FlexAlign.Center)
            .backgroundColor(this.colors.module).hitTestBehavior(HitTestMode.Block)
        }
      }.id('phoneVaultPage').width('100%').layoutWeight(1).clip(true)
        .onAreaChange((_previous: Area, area: Area) => this.updateWindowMetrics(area))
    }.padding({top: this.topInset, bottom: this.bottomInset}).width('100%').height(LayoutPolicy.matchParent)
      .backgroundColor(this.colors.module)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
  }

  build() {
    WithTheme({ colorMode: this.themeMode(), theme: this.colors.arkTheme }) {
      if (this.vaultRequest) { this.vaultPage() }
      else { this.browserContent() }
    }
  }
}
