import { AppTheme } from '../common/AppTheme';

@Component
// Shared state-aware HDS title bar is reused by root, secondary and protected ArkWeb destinations.
// code-linter-disable-next-line @performance/avoid-overusing-custom-component-check
export struct AppTopNavigation {
  @Prop title: string = '';
  @Prop status: string = '';
  @Prop widthVp: number = 360;
  @Prop statusBarHeightVp: number = 0;
  @Prop busy: boolean = false;
  @Prop actionLabel: string = '';
  @Prop actionAccessibilityText: string = '';
  @Prop secondaryActionLabel: string = '';
  @Prop secondaryActionAccessibilityText: string = '';
  @Prop showBack: boolean = false;
  action: () => void = () => {};
  secondaryAction: () => void = () => {};
  backAction: () => void = () => {};

  build() {
    Row() {
      if (this.showBack) {
        Button('返回').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
          .height(AppTheme.TOUCH_TARGET)
          .margin({ right: $r('sys.float.padding_level2') })
          .onClick(() => this.backAction())
          .accessibilityText('返回课表')
      }
      Column({ space: $r('sys.float.padding_level1') }) {
        Text(this.title)
          .fontSize(this.widthVp >= 840 ? $r('sys.float.Title_L') : $r('sys.float.Title_M'))
          .fontWeight(FontWeight.Bold)
          .fontColor($r('sys.color.font_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.status.length > 0) {
          Text(this.status)
            .fontSize($r('sys.float.Caption_M'))
            .fontColor($r('sys.color.font_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.secondaryActionLabel.length > 0) {
        Button(this.secondaryActionLabel).type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
          .height(AppTheme.TOUCH_TARGET)
          .margin({ right: $r('sys.float.padding_level2') })
          .onClick(() => this.secondaryAction())
          .accessibilityText(this.secondaryActionAccessibilityText.length > 0 ?
            this.secondaryActionAccessibilityText : this.secondaryActionLabel)
      }
      if (this.busy) {
        LoadingProgress()
          .width(28)
          .height(28)
          .color($r('sys.color.icon_emphasize'))
          .accessibilityText('正在处理')
      } else if (this.actionLabel.length > 0) {
        Button(this.actionLabel).type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
          .height(AppTheme.TOUCH_TARGET)
          .onClick(() => this.action())
          .accessibilityText(this.actionAccessibilityText.length > 0 ?
            this.actionAccessibilityText : this.actionLabel)
      }
    }
    .width('100%')
    .height(AppTheme.TOP_NAVIGATION_HEIGHT)
    .padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp) })
    .margin({ top: Math.max(0, this.statusBarHeightVp) })
    .accessibilityGroup(true)
  }
}
