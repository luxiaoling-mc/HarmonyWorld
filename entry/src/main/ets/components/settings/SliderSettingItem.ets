/**
 * melonDS HarmonyOS Port - 滑块设置项组件
 *
 * 可复用的滑块类型设置项组件，支持标题、描述、范围设置和值格式化。
 *
 * Requirements: 15.3 (Slider type with slider component and value display)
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

/**
 * 滑块设置项组件
 */
@Component
export struct SliderSettingItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前值 */
  @Prop value: number = 0;
  /** 最小值 */
  @Prop min: number = 0;
  /** 最大值 */
  @Prop max: number = 100;
  /** 步进值 */
  @Prop step: number = 1;
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 值格式化函数 */
  formatValue: (value: number) => string = (value: number) => value.toString();
  /** 值变化回调 */
  onChange: (value: number) => void = () => {};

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

        Text(this.formatValue(this.value))
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .fontWeight(FontWeight.Medium)
          .margin({ left: 12 })
      }
      .width('100%')

      Slider({
        value: this.value,
        min: this.min,
        max: this.max,
        step: this.step,
        style: SliderStyle.OutSet
      })
        .blockColor($r('sys.color.ohos_id_color_activated'))
        .trackColor('rgba(255, 255, 255, 0.3)')
        .selectedColor($r('sys.color.ohos_id_color_activated'))
        .showSteps(false)
        .showTips(false)
        .enabled(!this.disabled)
        .margin({ top: 8 })
        .onChange((value: number, mode: SliderChangeMode) => {
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Moving) {
            this.onChange(Math.round(value / this.step) * this.step);
          }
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
