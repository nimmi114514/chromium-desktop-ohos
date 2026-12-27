import { PhoneGroupListRow } from './PhoneGroupListRow';
import { SiteIcons } from './PhoneSiteIcon';
import { popupTransition, fadeSurface, settingsPageSpring } from './PhoneMotion';
import { PhoneColors } from './PhoneThemeColors';
import type { PhoneTab } from './PhoneTabStrip';

interface TileAction {
  action: string;
  label: string;
  icon: Resource;
}

// TabGridContextMenuCoordinator, TabListGroupMenuCoordinator and
// tab_switcher_action_menu_layout. The Android popup bounds include a 6dp
// shadow on each side. ArkUI draws its shadow outside the measured box.
const SHADOW = 6;
const ROW_HEIGHT = 48;
const VERTICAL_PADDING = 4;

@Component
export struct PhoneTileMenu {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop tab: PhoneTab;
  @Prop grouped: boolean;
  @Prop groupToolbar: boolean = false;
  @Prop selecting: boolean = false;
  @Prop selected: number = 0;
  @Prop allSelected: boolean = false;
  @Prop webSelected: boolean = false;
  @Prop hasGroups: boolean = false;
  @Prop incognito: boolean;
  @Prop canSaveGroups: boolean = false;
  @Prop canSend: boolean = false;
  @Prop bookmarked: boolean = false;
  @Prop left: number;
  @Prop top: number;
  @Prop cardWidth: number;
  @Prop cardHeight: number;
  @Prop windowWidth: number;
  @Prop windowHeight: number;
  @Prop topInset: number;
  @Prop bottomInset: number;
  onAction: (action: string) => void = () => {};

  private actions(): TileAction[] {
    if (this.groupToolbar && this.selecting && !this.tab?.groupShared) {
      const selection: TileAction[] = [
        { action: 'toggleAll', label: this.allSelected ? '取消全选' : '全选', icon: $r('app.media.phone_menu_select') },
        { action: 'close', label: '关闭标签页', icon: $r('app.media.phone_close') },
        { action: 'ungroup', label: '从分组中移除标签页', icon: $r('app.media.phone_tile_ungroup') },
        { action: 'bookmark', label: '为所选标签页添加书签', icon: $r('app.media.phone_menu_star') },
        { action: 'share', label: '分享标签页', icon: $r('app.media.phone_tile_share') }
      ];
      return selection;
    }
    if (this.grouped || this.groupToolbar) {
      const groupItems: TileAction[] = [];
      if (this.groupToolbar && !this.tab.groupShared) {
        groupItems.push({ action: 'selectGroup', label: '选择标签页', icon: $r('app.media.phone_menu_select') });
        groupItems.push({ action: 'rename', label: '修改组名称', icon: $r('app.media.phone_omnibox_edit') });
        groupItems.push({ action: 'color', label: '修改分组颜色', icon: $r('app.media.phone_theme_colors') });
      }
      // The group card uses the short menu strings. The group dialog toolbar
      // spells out that the command applies to the whole group.
      groupItems.push({ action: 'close', label: this.groupToolbar ? '关闭标签页组' : '关闭',
        icon: $r('app.media.phone_tile_close_group') });
      if (!this.groupToolbar && !this.tab.groupShared) {
        groupItems.push({ action: 'rename', label: '重命名', icon: $r('app.media.phone_omnibox_edit') });
        groupItems.push({ action: 'ungroup', label: '取消分组', icon: $r('app.media.phone_tile_ungroup') });
      }
      if (!this.incognito && !this.tab.groupShared && this.canSaveGroups) {
        groupItems.push({ action: 'delete', label: this.groupToolbar ? '删除标签页组' : '删除',
          icon: $r('app.media.phone_history_delete') });
      }
      return groupItems;
    }
    const items: TileAction[] = [];
    const web = /^https?:\/\//i.test(this.tab.url);
    if (!this.tab.groupShared && !this.tab.pinned) {
      const label = !this.hasGroups ? '添加到新标签页组' : this.tab.group ? '将标签页移至分组' : '向分组添加标签页';
      items.push({ action: 'group', label: label, icon: $r('app.media.phone_menu_group') });
    }
    if (web) {
      items.push({ action: 'bookmark', label: this.bookmarked ? '编辑书签' : '添加到书签',
        icon: this.bookmarked ? $r('app.media.phone_menu_star_filled') : $r('app.media.phone_menu_star') });
      items.push({ action: 'share', label: '分享', icon: $r('app.media.phone_tile_share') });
      if (!this.incognito && this.canSend) {
        items.push({ action: 'send', label: '发送到设备', icon: $r('app.media.phone_tile_send') });
      }
    }
    if (!this.incognito && !this.tab.group) {
      items.push({ action: 'pin', label: this.tab.pinned ? '取消固定标签页' : '固定标签页',
        icon: this.tab.pinned ? $r('app.media.phone_tile_unpin') : $r('app.media.phone_tile_pin') });
    }
    if (web && !this.incognito) {
      items.push({ action: 'mute', label: this.tab.muted ? '将单个网站取消静音' : '将单个网站静音',
        icon: this.tab.muted ? $r('app.media.phone_tile_unmute') : $r('app.media.phone_tile_mute') });
    }
    if (!this.tab.groupShared) {
      items.push({ action: 'select', label: '选择标签页', icon: $r('app.media.phone_omnibox_edit') });
    }
    items.push({ action: 'close', label: '关闭标签页', icon: $r('app.media.phone_close') });
    return items;
  }

  private available(action: string): boolean {
    if (!this.selecting || this.tab?.groupShared || action === 'toggleAll') { return true; }
    return action === 'bookmark' || action === 'share' ? this.webSelected : this.selected > 0;
  }

  private menuWidth(): number {
    // TabGridContextMenuCoordinator switches width for *all* cards once
    // the model has groups. TabGridDialogMenuCoordinator uses menu_width.
    const hasOpenGroup = this.grouped || !!this.tab.group || this.hasGroups;
    const width = this.groupToolbar ? 258 : hasOpenGroup ? 225 : 250;
    return Math.max(1, Math.min(this.windowWidth, width) - SHADOW * 2);
  }

  private alignEnd(): boolean {
    return this.left + this.menuWidth() + SHADOW > this.windowWidth;
  }

  private menuX(): number {
    const x = this.alignEnd() ? this.left + this.cardWidth - this.menuWidth() : this.left;
    return Math.max(SHADOW, Math.min(x, this.windowWidth - this.menuWidth() - SHADOW));
  }

  private availableAbove(): number {
    return Math.max(0, this.top - this.topInset - 3 * SHADOW);
  }

  private availableBelow(): number {
    return Math.max(0, this.windowHeight - this.bottomInset - this.top - this.cardHeight - 3 * SHADOW);
  }

  private preferredHeight(): number {
    return this.actions().length * ROW_HEIGHT + VERTICAL_PADDING * 2;
  }

  private above(): boolean {
    return this.availableBelow() < this.preferredHeight() && this.availableAbove() > this.availableBelow();
  }

  private menuHeight(): number {
    const space = Math.max(this.availableAbove(), this.availableBelow());
    const viewport = Math.max(1, this.windowHeight - this.bottomInset - this.topInset - 2 * SHADOW);
    // When a landscape tile fills the viewport, allow overlap instead of
    // collapsing the menu to a single clipped scroll row.
    return Math.min(this.preferredHeight(), viewport, space < ROW_HEIGHT * 3 ? viewport : space);
  }

  private menuY(): number {
    const height = this.menuHeight();
    const y = this.above() ? this.top - SHADOW * 2 - height : this.top + this.cardHeight + SHADOW * 2;
    return Math.max(this.topInset + SHADOW, Math.min(y, this.windowHeight - this.bottomInset - SHADOW - height));
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').accessibilityLevel('no')
        .onClick(() => this.onAction('dismiss'))
      Scroll() {
        Column() {
          ForEach(this.actions(), (item: TileAction) => {
            Button({ type: ButtonType.Normal }) {
              Row({ space: 16 }) {
                Image(item.icon).width(24).height(24).fillColor(this.colors.menuIcon).focusable(false)
                Text(item.label).fontSize(16).fontWeight(FontWeight.Normal).fontColor(this.colors.ink)
                  .layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              }.width('100%')
            }.id('phoneTileAction_' + item.action).width('100%').constraintSize({ minHeight: ROW_HEIGHT })
              .padding({ left: 16, right: 16, top: 8, bottom: 8 }).borderRadius(0)
              .backgroundColor(Color.Transparent).accessibilityText(item.label)
              .enabled(this.available(item.action)).opacity(this.available(item.action) ? 1 : 0.38)
              .onClick(() => this.onAction(item.action))
          }, (item: TileAction) => item.action + item.label)
        }.width('100%').padding({ top: VERTICAL_PADDING, bottom: VERTICAL_PADDING })
      }.id('phoneTileMenu').width(this.menuWidth()).height(this.menuHeight())
        .align(Alignment.Top).edgeEffect(EdgeEffect.None).scrollBar(BarState.Auto)
        .position({ x: this.menuX(), y: this.menuY() }).backgroundColor(this.colors.menu)
        .borderRadius(24).clip(true).shadow({ radius: SHADOW, color: '#30000000', offsetY: 2 })
        .transition(popupTransition(this.alignEnd() ? '100%' : '0%', this.above() ? '100%' : '0%'))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }
}

interface GroupDestination {
  group: string;
  title: string;
  color: number;
  count: number;
  updated: number;
  urls: string[];
}

// TabGroupListBottomSheetMediator puts the create action above eligible groups.
@Component
export struct PhoneGroupPicker {
  @Prop exclude: string = '';
  @Consume('phoneColors') colors: PhoneColors;
  @Prop tabs: PhoneTab[];
  @Prop bottomInset: number;
  @Prop dark: boolean;
  @Prop incognito: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};
  private privateIcons: SiteIcons = new SiteIcons();
  select: (group?: string) => void = () => {};
  dismiss: () => void = () => {};

  private groups(): GroupDestination[] {
    // GroupWindowChecker orders open groups by the newest member timestamp.
    // Remote-only targets are disabled by default in Android 158.
    const groups = new Map<string, GroupDestination>();
    for (const tab of this.tabs) {
      if (!tab.group || tab.group === this.exclude || tab.groupShared) { continue; }
      let group = groups.get(tab.group);
      if (!group) {
        group = { group: tab.group, title: tab.groupName || '', color: tab.groupColor ?? 0,
          count: 0, updated: 0, urls: [] };
        groups.set(tab.group, group);
      }
      group.count++;
      group.updated = Math.max(group.updated, tab.lastActive ?? 0);
      if (group.urls.length < 4) { group.urls.push(tab.url); }
    }
    return Array.from(groups.values()).sort((a: GroupDestination, b: GroupDestination) => b.updated - a.updated);
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => this.dismiss()).accessibilityLevel('no').transition(fadeSurface())
      Column() {
        Column().width(32).height(4).borderRadius(2).backgroundColor(this.colors.outline).margin({ top: 12 })
        .gesture(PanGesture({ direction: PanDirection.Down }).onActionEnd((e: GestureEvent) => {
          if (e.offsetY > 60) { this.dismiss(); }
        }))
        Text('选择标签页分组').width('100%').fontSize(18).lineHeight(24).fontWeight(FontWeight.Medium)
          .fontColor(this.colors.ink).padding({ left: 24, right: 24 }).margin({ top: 14, bottom: 8 })
        Scroll() {
          Column() {
            Button({ type: ButtonType.Normal }) {
              Row({ space: 16 }) {
                Stack() {
                  Image($r('app.media.phone_add')).width(30).height(30).fillColor(this.colors.menuIcon)
                }.width(80).height(44).borderRadius(16).backgroundColor(this.colors.menuTool)
                Text('新标签页分组').fontSize(16).fontColor(this.colors.ink).layoutWeight(1)
              }.width('100%').padding({ left: 16, right: 16 })
            }.width('100%').height(60).padding(0).borderRadius(0)
              .backgroundColor(Color.Transparent).onClick(() => this.select())
            ForEach(this.groups(), (row: GroupDestination) => {
              Button({ type: ButtonType.Normal }) {
                PhoneGroupListRow({ picker: true, first: false, last: false, title: row.title, color: row.color,
                  dark: this.dark, count: row.count, updated: row.updated, urls: row.urls,
                  icons: this.incognito ? this.privateIcons : this.icons,
                  fetchIcon: (url: string) => { if (!this.incognito) { this.fetchIcon(url); } } })
              }.width('100%').height(96).padding(0).borderRadius(0).backgroundColor(Color.Transparent)
                .onClick(() => this.select(row.group))
            }, (row: GroupDestination) => JSON.stringify(row))
          }.width('100%')
        }.flexShrink(1).width('100%')
      }.width('100%').constraintSize({ maxHeight: '82%', maxWidth: 640 })
        .padding({ bottom: this.bottomInset + 8 }).borderRadius({ topLeft: 28, topRight: 28 })
        .backgroundColor(this.colors.menu).clip(true)
        .transition(TransitionEffect.translate({ y: '100%' }).animation({curve:settingsPageSpring}))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }
}
