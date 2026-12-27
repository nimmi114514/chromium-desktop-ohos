import type { PhoneTab } from './PhoneTabStrip';
import { PhoneColors, menuBlurOptions } from './PhoneThemeColors';
import { settingsPageSpring } from './PhoneMotion';

interface HubSelectionState {
  cards: number[];
  count: number;
  members: number[];
  web: boolean;
  canGroup: boolean;
  otherGroups: boolean;
  canPin: boolean;
  unpin: boolean;
}

// TabListEditorManager uses one representative per group. Selection and
// "select all" count cards, while actions receive tabs in model order.
function selectionState(tabs: PhoneTab[], ids: number[], saved: boolean): HubSelectionState {
  const selected = new Set<number>(ids);
  const groups = new Map<string, number>();
  const cards: number[] = [];
  const members: number[] = [];
  let count = 0;
  let pinned = 0;
  let web = false;
  let shared = false;
  let grouped = false;
  let common = '';
  for (const tab of tabs) {
    const key = tab.group || '';
    const first = !key || !groups.has(key);
    if (first) {
      cards.push(tab.id);
      if (key) { groups.set(key, tab.id); }
    }
    if (!selected.has(key ? groups.get(key)! : tab.id)) { continue; }
    if (first) {
      common = count === 0 ? key : '';
      count++;
    }
    members.push(tab.id);
    if (tab.pinned) { pinned++; }
    if (key) { grouped = true; }
    if (tab.groupShared) { shared = true; }
    if (/^https?:\/\/[^/@?#]+(?:[/?#]|$)/i.test(tab.url)) { web = true; }
  }
  return {
    cards, count, members, web,
    canGroup: count > 0 && !shared,
    otherGroups: saved || groups.size > (common ? 1 : 0),
    canPin: count > 0 && !grouped && (pinned === 0 || pinned === count),
    unpin: count > 0 && !grouped && pinned === count
  };
}

function selectionTitle(count: number): string {
  return count > 0 ? '已选择 ' + count + ' 项' : '选择内容';
}

function selectionTargets(state: HubSelectionState, action: string): number[] | undefined {
  if (action === 'toggleAll') { return state.count === state.cards.length ? [] : state.cards; }
  if (!state.count) { return undefined; }
  if (action === 'close' || (action === 'group' && state.canGroup) ||
    ((action === 'bookmark' || action === 'share') && state.web) ||
    (state.canPin && action === (state.unpin ? 'unpin' : 'pin'))) {
    return state.members;
  }
  return undefined;
}

@Component
export struct PhoneHubSelection {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop tabs: PhoneTab[];
  @Prop selectedIds: number[];
  @Prop hasSavedGroups: boolean = false;
  @Prop incognito: boolean = false;
  dismiss: () => void = () => {};
  perform: (action: string, ids: number[]) => void = () => {};

  private model(): HubSelectionState {
    return selectionState(this.tabs, this.selectedIds, this.hasSavedGroups);
  }

  private dispatch(action: string): void {
    // Recheck availability when the menu closes, in case the model changed.
    const targets = selectionTargets(this.model(), action);
    if (targets) { this.perform(action, targets); }
  }

  private items(): MenuElement[] {
    const state = this.model();
    const items: MenuElement[] = [
      { value: state.count === state.cards.length ? '取消全选' : '全选',
        icon: $r('app.media.phone_menu_select'), enabled: state.cards.length > 0, action: () => this.dispatch('toggleAll') },
      { value: '关闭标签页', icon: $r('app.media.phone_close'), enabled: state.count > 0,
        action: () => this.dispatch('close') },
      { value: state.otherGroups ? '向分组中添加标签页' : '添加到新标签页组',
        icon: $r('app.media.phone_menu_group'), enabled: state.canGroup, action: () => this.dispatch('group') },
      { value: '为所选标签页添加书签', icon: $r('app.media.phone_menu_star'), enabled: state.web,
        action: () => this.dispatch('bookmark') },
      { value: '分享标签页', icon: $r('app.media.phone_tile_share'), enabled: state.web,
        action: () => this.dispatch('share') }
    ];
    if (!this.incognito) {
      items.push({ value: state.unpin ? '取消固定标签页' : '固定标签页',
        icon: state.unpin ? $r('app.media.phone_tile_unpin') : $r('app.media.phone_tile_pin'),
        enabled: state.canPin, action: () => this.dispatch(state.unpin ? 'unpin' : 'pin') });
    }
    return items;
  }

  build() {
    Row() {
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_back')).width(24).height(24).fillColor(this.colors.ink)
      }.id('phoneHubSelectionBack').width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText('隐藏多选模式').onClick(() => this.dismiss())
      Text(selectionTitle(this.model().count)).layoutWeight(1).margin({ left: 8 }).fontColor(this.colors.ink)
        .fontSize(16).fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_more')).width(24).height(24).fillColor(this.colors.ink)
      }.id('phoneHubSelectionMore').width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText('更多选项').bindMenu(this.items(), menuBlurOptions(this.colors))
    }.width('100%').height(56)
  }
}

@Component
export struct PhoneHubSelectionMark {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop checked: boolean;

  build() {
    Stack() {
      Checkbox().select(this.checked).width(20).height(20).margin(0).selectedColor(this.colors.accent)
        .unselectedColor(this.colors.subtle).focusable(false).accessibilityLevel('no')
        .animation({ curve: settingsPageSpring })
    }.width(32).height(32).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }
}
