/**
 * melonDS HarmonyOS Port - 开关设置项组件
 *
 * 可复用的开关类型设置项组件，支持标题、描述、禁用状态和重启提示。
 *
 * Requirements: 15.1 (Toggle type with switch component)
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
  OPACITY_DISABLED
} from '../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';

/**
 * 开关设置项组件
 */
@Component
export struct ToggleSettingItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 开关状态 */
  @Prop isOn: boolean = false;
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 开关状态变化回调 */
  onToggle: (value: boolean) => void = () => {};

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
        }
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

      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .selectedColor($r('sys.color.ohos_id_color_activated'))
        .enabled(!this.disabled)
        .onChange((isOn: boolean) => {
          SoundEffectManager.getInstance().play(isOn ? SoundEffect.TOGGLE_ON : SoundEffect.TOGGLE_OFF);
          this.onToggle(isOn);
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
    .opacity(this.disabled ? OPACITY_DISABLED : 1.0)
    .stateStyles({
      pressed: this.pressedStyle,
      normal: this.normalStyle,
    })
    .onFocus(() => {
      SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
    })
  }
}
