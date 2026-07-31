/**
 * melonDS HarmonyOS Port - 下拉选择设置项组件
 *
 * 可复用的下拉选择类型设置项组件，支持标题、描述、选项列表和禁用状态。
 *
 * Requirements: 15.2 (Select type with dropdown component)
 */

import { SelectOption as SettingsSelectOption } from '../../types/SettingsTypes';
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
 * 下拉选择设置项组件
 */
@Component
export struct SelectSettingItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 选项列表 */
  @Prop options: SettingsSelectOption[] = [];
  /** 当前选中的索引 */
  @Prop selectedIndex: number = 0;
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 选择变化回调 */
  onSelect: (index: number, value: string | number) => void = () => {};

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

      Select(this.buildSelectOptions())
        .selected(this.selectedIndex)
        .value(this.getSelectedLabel())
        .font({ size: FONT_SIZE_SETTING_DESC })
        .fontColor(TEXT_PRIMARY)
        .selectedOptionFont({ size: FONT_SIZE_SETTING_DESC })
        .optionFont({ size: FONT_SIZE_SETTING_DESC })
        .enabled(!this.disabled)
        .onSelect((index: number) => {
          if (index >= 0 && index < this.options.length) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.onSelect(index, this.options[index].value);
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
    .opacity(this.disabled ? OPACITY_DISABLED : 1.0)
    .stateStyles({
      pressed: this.pressedStyle,
      normal: this.normalStyle,
    })
    .onFocus(() => {
      SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
    })
  }

  /**
   * 构建 Select 组件所需的选项数组
   */
  private buildSelectOptions(): SelectOption[] {
    const result: SelectOption[] = []
    for (let i = 0; i < this.options.length; i++) {
      const opt: SelectOption = { value: this.options[i].label }
      result.push(opt)
    }
    return result
  }

  /**
   * 获取当前选中项的标签
   */
  private getSelectedLabel(): string {
    if (this.selectedIndex >= 0 && this.selectedIndex < this.options.length) {
      return this.options[this.selectedIndex].label;
    }
    return '';
  }
}
