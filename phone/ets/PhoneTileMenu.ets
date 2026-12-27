import { groupColorHex } from './PhoneGroupDialogs';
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
  @Prop hasGroups: boolean = false;
  @Prop incognito: boolean;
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
    if (this.grouped || this.groupToolbar) {
      const groupItems: TileAction[] = [];
      if (this.groupToolbar && !this.tab.groupShared) {
        groupItems.push({ action: 'selectGroup', label: '选择标签页', icon: $r('app.media.phone_menu_select') });
        groupItems.push({ action: 'rename', label: '修改组名称', icon: $r('app.media.phone_omnibox_edit') });
        groupItems.push({ action: 'color', label: '修改分组颜色', icon: $r('app.media.phone_theme_colors') });
      }
      groupItems.push({ action: 'close', label: '关闭标签页组', icon: $r('app.media.phone_tile_close_group') });
      if (!this.groupToolbar && !this.tab.groupShared) {
        groupItems.push({ action: 'rename', label: '重命名', icon: $r('app.media.phone_omnibox_edit') });
        groupItems.push({ action: 'ungroup', label: '取消分组', icon: $r('app.media.phone_tile_ungroup') });
      }
      if (!this.incognito && !this.tab.groupShared) {
        groupItems.push({ action: 'delete', label: '删除标签页组', icon: $r('app.media.phone_history_delete') });
      }
      return groupItems;
    }
    const items: TileAction[] = [];
    const web = /^https?:\/\//i.test(this.tab.url);
    if (this.tab.group && !this.tab.groupShared) {
      items.push({ action: 'ungroup', label: '从分组中移除标签页', icon: $r('app.media.phone_tile_ungroup') });
    } else if (!this.tab.group && !this.tab.pinned) {
      items.push({ action: 'group', label: this.hasGroups ? '向分组添加标签页' : '添加到新标签页组',
        icon: $r('app.media.phone_menu_group') });
    }
    if (web) {
      items.push({ action: 'bookmark', label: this.bookmarked ? '编辑书签' : '添加到书签',
        icon: this.bookmarked ? $r('app.media.phone_menu_star_filled') : $r('app.media.phone_menu_star') });
      items.push({ action: 'share', label: '分享', icon: $r('app.media.phone_tile_share') });
      if (!this.incognito) {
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
    if (!this.tab.group) {
      items.push({ action: 'select', label: '选择标签页', icon: $r('app.media.phone_omnibox_edit') });
    }
    items.push({ action: 'close', label: '关闭标签页', icon: $r('app.media.phone_close') });
    return items;
  }

  private menuWidth(): number {
    return Math.max(1, Math.min(this.windowWidth, this.grouped || !!this.tab.group ? 225 : 250) - SHADOW * 2);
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

// TabGroupListBottomSheetMediator puts the create action above eligible groups.
@Component
export struct PhoneGroupPicker {
  @Prop exclude: string = '';
  @Consume('phoneColors') colors: PhoneColors;
  @Prop tabs: PhoneTab[];
  @Prop bottomInset: number;
  @Prop dark: boolean;
  select: (group?: string) => void = () => {};
  dismiss: () => void = () => {};

  private groups(): PhoneTab[] {
    const seen = new Set<string>();
    return this.tabs.filter((tab: PhoneTab) => {
      if (!tab.group || tab.group === this.exclude || tab.groupShared || seen.has(tab.group)) { return false; }
      seen.add(tab.group);
      return true;
    });
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => this.dismiss()).accessibilityLevel('no').transition(fadeSurface())
      Column() {
        Column().width(32).height(4).borderRadius(2).backgroundColor(this.colors.outline).margin(12)
        .gesture(PanGesture({ direction: PanDirection.Down }).onActionEnd((e: GestureEvent) => {
          if (e.offsetY > 60) { this.dismiss(); }
        }))
        Text('选择标签页分组').fontSize(20).fontColor(this.colors.ink).margin({ bottom: 12 })
        Scroll() {
          Column() {
            Button({ type: ButtonType.Normal }) {
              Row({ space: 16 }) {
                Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.accent)
                Text('新标签页分组').fontSize(16).fontColor(this.colors.accent)
              }.width('100%').padding({ left: 20, right: 20 })
            }.width('100%').height(56).backgroundColor(Color.Transparent).onClick(() => this.select())
            ForEach(this.groups(), (tab: PhoneTab) => {
              Button({ type: ButtonType.Normal }) {
                Row({ space: 16 }) {
                  Stack() {
                    Circle().width(16).height(16).fill(groupColorHex(tab.groupColor ?? 0, this.dark))
                  }.width(24).height(24)
                  Column({ space: 3 }) {
                    Text(tab.groupName || this.tabs.filter((t: PhoneTab) => t.group === tab.group).length + ' 个标签页')
                      .width('100%').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .fontSize(16).fontColor(this.colors.ink)
                    if (tab.groupName) {
                      Text(this.tabs.filter((t: PhoneTab) => t.group === tab.group).length + ' 个标签页')
                        .width('100%').fontSize(14).fontColor(this.colors.subtle)
                    }
                  }.layoutWeight(1)
                }.width('100%').padding({ left: 20, right: 20 })
              }.width('100%').height(64).backgroundColor(Color.Transparent).onClick(() => this.select(tab.group))
            }, (tab: PhoneTab) => tab.group + ':' + tab.groupName + ':' + tab.groupColor)
          }.width('100%')
        }.flexShrink(1).width('100%')
      }.width('100%').constraintSize({ maxHeight: '82%', maxWidth: 640 })
        .padding({ bottom: this.bottomInset + 8 }).borderRadius({ topLeft: 28, topRight: 28 })
        .backgroundColor(this.colors.menu).clip(true)
        .transition(TransitionEffect.translate({ y: '100%' }).animation({curve:settingsPageSpring}))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }
}
