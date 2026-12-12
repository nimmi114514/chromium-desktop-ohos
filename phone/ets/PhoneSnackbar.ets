import { ComponentContent, LevelOrder } from '@kit.ArkUI';
import { PhoneMessageBanner, barTransition } from './PhoneMotion';

export type SnackbarSource = 'notice' | 'tabs' | 'downloads';
export interface PhoneSnackbarItem {
  id: number;
  source: SnackbarSource;
  message: ResourceStr;
  action?: Resource;
  finish?: (undo: boolean) => void;
}

interface SnackbarLayout {
  item: PhoneSnackbarItem;
  bottom: number;
  wide: boolean;
  mode: ThemeColorMode;
  finish: (undo: boolean) => void;
  hold: (held: boolean) => void;
}

@Builder
function snackbarContent(layout: SnackbarLayout) {
  WithTheme({ colorMode: layout.mode }) {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        PhoneMessageBanner({ messageKey: String(layout.item.id), horizontalOnly: true,
          dismiss: () => layout.finish(false), hold: layout.hold }) {
          Row() {
            Text(layout.item.message).fontSize(14).lineHeight(20).fontColor($r('app.color.phone_ink'))
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              .margin({ left: 24, right: layout.item.action ? 0 : 24, top: 14, bottom: 14 })
            if (layout.item.action) {
              Button(layout.item.action, { type: ButtonType.Capsule })
                .id(layout.item.source === 'tabs' ? 'phoneUndoTabClose' : 'downloadUndo')
                .height(48).padding({ left: 24, right: 24 }).fontSize(14).fontWeight(FontWeight.Medium)
                .backgroundColor(Color.Transparent).fontColor($r('app.color.phone_accent'))
                .onClick(() => layout.finish(true))
            }
          }.id(layout.item.source === 'tabs' ? 'phoneTabClosureBar' : 'phoneSnackbar')
            .width('100%').constraintSize({ minHeight: 48 }).borderRadius(16)
            .backgroundColor($r('app.color.phone_snackbar_surface')).shadow(ShadowStyle.OUTER_DEFAULT_XS)
            .onClick(() => layout.hold(false))
        }
      }.width(layout.wide ? 'calc(100% - 48vp)' : 'calc(100% - 32vp)').constraintSize({ maxWidth: 480 })
        .margin({ bottom: layout.bottom + 8 }).transition(barTransition(48))
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }
}

// Place the bar in the window overlay so feedback from a settings sheet stays
// above that sheet. Only the bar itself participates in hit testing.
@Component
export struct PhoneSnackbarOverlay {
  item: PhoneSnackbarItem = { id: 0, source: 'notice', message: '' };
  @Prop @Watch('updateLayout') bottom: number = 0;
  @Prop @Watch('updateLayout') wide: boolean = false;
  @Prop @Watch('updateLayout') mode: ThemeColorMode = ThemeColorMode.SYSTEM;
  finish: (undo: boolean) => void = () => {};
  hold: (held: boolean) => void = () => {};
  private content?: ComponentContent<SnackbarLayout>;

  private layout(): SnackbarLayout {
    return { item: this.item, bottom: this.bottom, wide: this.wide, mode: this.mode,
      finish: this.finish, hold: this.hold };
  }

  aboutToAppear(): void {
    const ui = this.getUIContext();
    this.content = new ComponentContent(ui, wrapBuilder(snackbarContent), this.layout());
    ui.getOverlayManager().addComponentContentWithOrder(this.content, LevelOrder.clamp(this.item.source === 'notice' ? 1 : 0));
  }

  private updateLayout(): void { this.content?.update(this.layout()); }

  aboutToDisappear(): void {
    if (this.content) {
      this.getUIContext().getOverlayManager().removeComponentContent(this.content);
      this.content.dispose();
      this.content = undefined;
    }
  }

  build() { Blank().width(0).height(0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no') }
}
