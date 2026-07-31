/**
 * melonDS HarmonyOS Port - 按钮设置项组件
 *
 * 可复用的按钮类型设置项组件，支持标题、描述和点击操作。
 * 支持可选的 leading icon（CupertinoIcons 字体图标）。
 *
 * Requirements: 15.5 (Button type with clickable row component)
 */

import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  OPACITY_DISABLED
} from '../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';

/**
 * 按钮设置项组件
 */
@Component
export struct ButtonSettingItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 按钮文本（可选，显示在右侧） */
  @Prop buttonText: string = '';
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否显示箭头图标 */
  @Prop showArrow: boolean = true;
  /** Leading icon 字符（CupertinoIcons 字体，可选） */
  @Prop leadingIcon: string = '';
  /** Leading icon 颜色（默认白色） */
  @Prop leadingIconColor: string = '#FFFFFF';
  /** 点击回调 */
  onItemClick: () => void = () => {};

  @Styles
  pressedStyle(): void {
    .opacity(0.7)
  }

  @Styles
  normalStyle(): void {
    .opacity(1.0)
  }

  build() {
    Row() {
      if (this.leadingIcon.length > 0) {
        Text(this.leadingIcon)
          .fontFamily('CupertinoIcons')
          .fontSize(22)
          .fontColor(this.disabled ? TEXT_DISABLED : this.leadingIconColor)
          .margin({ right: 14 })
          .textAlign(TextAlign.Center)
          .width(24)
      }

      Column() {
        Text(this.title)
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor(this.disabled ? TEXT_DISABLED : TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')

        if (this.description.length > 0) {
          Text(this.description)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 4 })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.buttonText.length > 0) {
        Text(this.buttonText)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .margin({ right: 8 })
      }

      if (this.showArrow) {
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor([TEXT_SECONDARY])
      }
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: SETTING_ITEM_PADDING.top,
      bottom: SETTING_ITEM_PADDING.bottom
    })
    .backgroundColor(SETTING_ITEM_BG)
    .opacity(this.disabled ? OPACITY_DISABLED : 1.0)
    .enabled(!this.disabled)
    .stateStyles({
      pressed: this.pressedStyle,
      normal: this.normalStyle,
    })
    .onFocus(() => {
      SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
    })
    .onClick(() => {
      if (!this.disabled) {
        SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
        this.onItemClick();
      }
    })
  }
}
