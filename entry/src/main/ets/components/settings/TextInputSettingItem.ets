/**
 * melonDS HarmonyOS Port - 文本输入设置项组件
 *
 * 可复用的文本输入类型设置项组件，支持标题、描述、占位符和最大长度限制。
 *
 * Requirements: 15.4 (Text input type with text field component)
 */

import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_WARNING,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  INPUT_BORDER_RADIUS,
  INPUT_HEIGHT,
  INPUT_BG_INLINE,
  INPUT_FONT_SIZE,
  INPUT_PADDING_H,
  OPACITY_DISABLED
} from '../../types/UIConstants';

/**
 * 文本输入设置项组件
 */
@Component
export struct TextInputSettingItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前值 */
  @Prop value: string = '';
  /** 占位符文本 */
  @Prop placeholder: string = '';
  /** 最大输入长度 */
  @Prop maxLength: number = 100;
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 值变化回调 */
  onChange: (value: string) => void = () => {};

  @Styles
  pressedStyle(): void {
    .opacity(0.7)
  }

  @Styles
  normalStyle(): void {
    .opacity(1.0)
  }

  build() {
    Column() {
      Row() {
        Text(this.title)
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor(this.disabled ? TEXT_DISABLED : TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)

        if (this.requiresRestart) {
          Text('*')
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_WARNING)
            .margin({ left: 4 })
        }

        Blank()

        Text(`${this.value.length}/${this.maxLength}`)
          .fontSize(FONT_SIZE_MIN)
          .fontColor(TEXT_SECONDARY)
      }
      .width('100%')

      if (this.description.length > 0) {
        Text(this.description)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .margin({ top: 4 })
          .width('100%')
      }

      TextInput({ text: this.value, placeholder: this.placeholder })
        .fontSize(INPUT_FONT_SIZE)
        .fontColor(TEXT_PRIMARY)
        .placeholderColor(TEXT_DISABLED)
        .placeholderFont({ size: INPUT_FONT_SIZE })
        .maxLength(this.maxLength)
        .enabled(!this.disabled)
        .margin({ top: 8 })
        .width('100%')
        .height(INPUT_HEIGHT)
        .backgroundColor(INPUT_BG_INLINE)
        .borderRadius(INPUT_BORDER_RADIUS)
        .padding({ left: INPUT_PADDING_H, right: INPUT_PADDING_H })
        .onChange((value: string) => {
          this.onChange(value);
        })
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: SETTING_ITEM_PADDING.top,
      bottom: SETTING_ITEM_PADDING.bottom
    })
    .backgroundColor(SETTING_ITEM_BG)
    .alignItems(HorizontalAlign.Start)
    .opacity(this.disabled ? OPACITY_DISABLED : 1.0)
    .stateStyles({
      pressed: this.pressedStyle,
      normal: this.normalStyle,
    })
  }
}
