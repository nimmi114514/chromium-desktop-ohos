import { PhoneColors } from './PhoneThemeColors';
import { PhoneMessageBanner, barTransition } from './PhoneMotion';

export type SnackbarSource = 'notice' | 'tabs' | 'downloads' | 'fullscreen';
export interface PhoneSnackbarItem {
  id: number;
  source: SnackbarSource;
  message: ResourceStr;
  action?: Resource;
  finish?: (undo: boolean) => void;
}

// This is part of the browser page, below menus and dialogs. Only the
// banner itself should participate in hit testing, not its alignment box.
@Component
export struct PhoneSnackbar {
  @Consume('phoneColors') colors: PhoneColors;
  item: PhoneSnackbarItem = { id: 0, source: 'notice', message: '' };
  @Prop bottom: number = 0;
  @Prop wide: boolean = false;
  finish: (undo: boolean) => void = () => {};
  hold: (held: boolean) => void = () => {};

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        PhoneMessageBanner({ messageKey: String(this.item.id), horizontalOnly: true,
          dismiss: () => this.finish(false), hold: this.hold }) {
          Row() {
            Text(this.item.message).fontSize(14).lineHeight(20).fontColor(this.colors.ink)
              .maxLines(this.item.source === 'fullscreen' ? 5 : 2)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              .margin({ left: 24, right: this.item.action ? 0 : 24, top: 14, bottom: 14 })
            if (this.item.action) {
              Button(this.item.action, { type: ButtonType.Capsule })
                .id(this.item.source === 'tabs' ? 'phoneUndoTabClose' : 'downloadUndo')
                .height(48).padding({ left: 24, right: 24 }).fontSize(14).fontWeight(FontWeight.Medium)
                .backgroundColor(Color.Transparent).fontColor(this.colors.accent)
                .onClick(() => this.finish(true))
            }
          }.id(this.item.source === 'tabs' ? 'phoneTabClosureBar' : 'phoneSnackbar')
            .width('100%').constraintSize({ minHeight: 48 }).borderRadius(16)
            .backgroundColor(this.colors.snackbarSurface).shadow(ShadowStyle.OUTER_DEFAULT_XS)
            .onClick(() => this.hold(false))
        }
      }.width(this.wide ? 'calc(100% - 48vp)' : 'calc(100% - 32vp)').constraintSize({ maxWidth: 480 })
        .margin({ bottom: this.bottom + 8 }).transition(barTransition(48))
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }
}
