import { menuBlurOptions, PhoneColors } from './PhoneThemeColors';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';

export interface DiscoverCard {
  title: string;
  displayUrl?: string;
  url: string;
  source: string;
  publisher?: string;
  icon?: string;
  published?: string;
  photo?: string;
}

@Component
struct DiscoverStory {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop card: DiscoverCard;
  @Prop positionIndex: number = 0;
  @Prop compact: boolean = false;
  @Prop separator: boolean = false;
  @State private failedPhoto: boolean = false;
  @State private failedIcon: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};
  open: (url: string, newTab: boolean) => void = () => {};
  share: (card: DiscoverCard) => void = () => {};
  manage: () => void = () => {};
  refresh: () => void = () => {};

  @Builder
  storyMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.ntp_discover_new_tab') }).onClick(() => this.open(this.card.url, true))
      MenuItem({ content: $r('app.string.ntp_discover_share') }).onClick(() => this.share(this.card))
      MenuItem({ content: $r('app.string.ntp_discover_refresh') }).onClick(() => this.refresh())
      MenuItem({ content: $r('app.string.ntp_discover_open') }).onClick(() => this.open('https://www.google.com/', false))
      MenuItem({ content: $r('app.string.ntp_custom_manage_feed') }).onClick(() => this.manage())
    }
  }

  @Builder
  byline() {
    Row() {
      Row({ space: 8 }) {
        if (this.card.icon && !this.failedIcon) {
          Image(this.card.icon).id('phoneDiscoverIcon' + this.positionIndex)
            .width(16).height(16).objectFit(ImageFit.Contain).borderRadius(8)
            .accessibilityLevel('no').onError(() => { this.failedIcon = true; })
        } else {
          PhoneSiteIcon({ url: this.card.url, diameter: 16, icons: this.icons, fetch: this.fetchIcon })
        }
        Text(this.card.publisher || this.card.source.replace(/^www\./i, ''))
          .fontSize(12).lineHeight(16).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor(this.colors.subtle).flexShrink(1)
        if (this.card.published) {
          Text('· ' + this.card.published).fontSize(12).lineHeight(16).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '50%' })
            .fontColor(this.colors.subtle)
        }
      }.height('100%').layoutWeight(1).padding({ left: 16 }).accessibilityGroup(true)
        .onClick(() => this.open(this.card.url, false))
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_share')).width(18).height(18).fillColor(this.colors.subtle)
      }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText($r('app.string.ntp_discover_share')).onClick(() => this.share(this.card))
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_more')).width(18).height(18).fillColor(this.colors.subtle)
      }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText($r('app.string.ntp_discover_more')).bindMenu(this.storyMenu(), menuBlurOptions(this.colors))
    }.width('100%').height(48)
  }

  build() {
    Column() {
      if (this.separator) {
        Divider().width('100%').strokeWidth(1).color(this.colors.subtle).opacity(0.2)
      }
      Column({ space: 12 }) {
        if (!this.compact && this.card.photo && !this.failedPhoto) {
          Image(this.card.photo).id('phoneDiscoverPhoto' + this.positionIndex)
            .width('100%').aspectRatio(16 / 9).objectFit(ImageFit.Cover).borderRadius(16)
            .backgroundColor(this.colors.tile).accessibilityLevel('no')
            .onError(() => { this.failedPhoto = true; })
        }
        Row({ space: 16 }) {
          Text(this.card.title || this.card.displayUrl || this.card.source)
            .layoutWeight(1).fontSize(this.card.title ? 20 : 16).lineHeight(24).fontWeight(FontWeight.Normal)
            .fontColor(this.colors.ink).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.compact && this.card.photo && !this.failedPhoto) {
            Image(this.card.photo).id('phoneDiscoverPhoto' + this.positionIndex)
              .width(104).height(72).objectFit(ImageFit.Cover)
              .borderRadius(16).backgroundColor(this.colors.tile).accessibilityLevel('no')
              .onError(() => { this.failedPhoto = true; })
          }
        }.alignItems(VerticalAlign.Top).width('100%')
      }.id((this.card.title ? 'phoneDiscoverHeadline' : 'phoneDiscoverLink') + this.positionIndex)
        .width('100%').padding({ left: 16, right: 16, top: 16 })
        .accessibilityGroup(true).onClick(() => this.open(this.card.url, false))
        .bindContextMenu(this.storyMenu(), ResponseType.LongPress,
          { backgroundBlurStyle: BlurStyle.COMPONENT_ULTRA_THICK,
            backgroundEffect: { radius: 60, saturation: 1, brightness: 1, color: this.colors.menuTint },
            colorMode: AnchoredColorMode.FOLLOW_TARGET,
            hapticFeedbackMode: HapticFeedbackMode.ENABLED })
      this.byline()
    }.width('100%')
  }
}

@Component
export struct PhoneDiscover {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop cards: DiscoverCard[] = [];
  @Prop twoColumns: boolean = false;
  @Prop status: string = '';
  @Prop loading: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};
  open: (url: string, newTab: boolean) => void = () => {};
  share: (card: DiscoverCard) => void = () => {};
  refresh: () => void = () => {};
  manage: () => void = () => {};

  private statusHint(): Resource {
    switch (this.status) {
      case 'empty': return $r('app.string.ntp_discover_empty_hint');
      case 'denied': return $r('app.string.ntp_discover_denied');
      case 'unavailable': return $r('app.string.ntp_discover_unavailable');
      case 'account': return $r('app.string.ntp_discover_account');
      case 'format': return $r('app.string.ntp_discover_format');
      case 'throttled': return $r('app.string.ntp_discover_throttled');
      default: return $r('app.string.ntp_discover_retry');
    }
  }

  @Builder
  emptyMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.ntp_discover_refresh') }).onClick(() => this.refresh())
      MenuItem({ content: $r('app.string.ntp_discover_open') }).onClick(() => this.open('https://www.google.com/', false))
      MenuItem({ content: $r('app.string.ntp_custom_manage_feed') }).onClick(() => this.manage())
    }
  }

  @Builder
  stories(lane: number, lanes: number) {
    ForEach(this.cards.filter((_card: DiscoverCard, i: number) => i % lanes === lane),
      (card: DiscoverCard, index: number) => {
        // The leading story uses a trailing thumbnail even in a two-column
        // feed. The other lane starts with a full-width, inset photo.
        DiscoverStory({ card: card, positionIndex: index * lanes + lane,
          compact: index === 0 && lane === 0, separator: index > 0,
          icons: this.icons, fetchIcon: this.fetchIcon, open: this.open, share: this.share,
          refresh: this.refresh, manage: this.manage })
      }, (card: DiscoverCard, index: number) => index.toString() + JSON.stringify(card))
  }

  build() {
    Column() {
      if (this.cards.length) {
        if (this.twoColumns && this.cards.length > 1) {
          Row({space:4}) {
            Column() { this.stories(0, 2) }.layoutWeight(1)
            Column() { this.stories(1, 2) }.layoutWeight(1)
          }.width('100%').alignItems(VerticalAlign.Top)
        } else {
          this.stories(0, 1)
        }
      } else if (this.loading) {
        Row() {
          LoadingProgress().width(24).height(24).color(this.colors.accent)
            .accessibilityText($r('app.string.ntp_discover_loading'))
        }.width('100%').height(48).justifyContent(FlexAlign.Center)
      } else {
        // Mirrors Android's no_content_v2.xml.
        Column({ space: 8 }) {
          Text(this.status === 'empty' ? $r('app.string.ntp_discover_empty') :
            $r('app.string.ntp_discover_failed')).width('100%').fontSize(16).lineHeight(24)
            .fontColor(this.colors.ink)
          Text(this.statusHint()).width('100%').fontSize(14).lineHeight(20)
            .fontColor(this.colors.subtle)
        }.width('100%').padding(16).accessibilityGroup(true).bindMenu(this.emptyMenu(), menuBlurOptions(this.colors))
      }
    }.id('phoneDiscover').width('100%').margin({ top: 16 }).borderRadius(24).clip(true)
      .backgroundColor(this.colors.module)
  }
}
