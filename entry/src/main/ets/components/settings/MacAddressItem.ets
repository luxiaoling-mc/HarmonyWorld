/**
 * melonDS HarmonyOS Port - MAC地址输入设置项组件
 *
 * 可复用的MAC地址输入类型设置项组件，支持格式验证。
 * MAC地址格式: XX:XX:XX:XX:XX:XX (X为十六进制字符)
 *
 * Requirements: 15.10 (MAC address input type with format validation)
 */

import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_WARNING,
  TEXT_ERROR,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  FONT_SIZE_BODY,
  INPUT_BORDER_RADIUS,
  INPUT_HEIGHT,
  INPUT_BG_INLINE,
  INPUT_FONT_SIZE,
  INPUT_PADDING_H,
  DIALOG_PADDING,
  TITLE_BAR_BUTTON_BG,
  DIALOG_CLOSE_BUTTON_SIZE, DIALOG_CLOSE_BUTTON_HEIGHT, DIALOG_CLOSE_BUTTON_RADIUS,
  OPACITY_DISABLED,
  BUTTON_HEIGHT_SM,
  BUTTON_HEIGHT_MD,
  BUTTON_BORDER_RADIUS,
  BUTTON_RADIUS_SM,
  BUTTON_BG_DIALOG,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';

import { I18n } from '../../utils/I18nManager';

/**
 * MAC地址输入设置项组件
 */
@Component
export struct MacAddressItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前MAC地址值 */
  @Prop value: string = '00:00:00:00:00:00';
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 主题颜色 */
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };
  /** 值变化回调 */
  onChange: (value: string) => void = () => {};

  /** 控制弹窗显示 */
  @State private showDialog: boolean = false;
  /** 临时输入值 */
  @State private tempValue: string = '';
  /** 验证错误信息 */
  @State private errorMessage: string = '';

  /** MAC地址正则表达式 */
  private readonly macRegex: RegExp = /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/;

  aboutToAppear(): void {
    this.tempValue = this.value;
  }

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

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

      // 显示当前MAC地址
      Text(this.value)
        .fontSize(FONT_SIZE_SETTING_DESC)
        .fontColor(TEXT_SECONDARY)
        .fontFamily('monospace')
        .margin({ left: 12 })

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(FONT_SIZE_SETTING_TITLE)
        .fontColor([TEXT_SECONDARY])
        .margin({ left: 8 })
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
        this.tempValue = this.value;
        this.errorMessage = '';
        this.showDialog = true;
      }
    })
    .bindSheet($$this.showDialog, this.MacAddressDialog(), {
      height: SheetSize.FIT_CONTENT,
      showClose: false,
      backgroundColor: Color.Transparent,
      onDisappear: () => {
        this.showDialog = false;
      }
    })
  }

  /**
   * MAC地址输入弹窗内容
   */
  @Builder
  private MacAddressDialog() {
    Column() {
      // 标题行
      Row() {
        Text(this.title)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)

        Blank()

        Button({ type: ButtonType.Normal }) {
          Text(CupertinoIcons.xmark)
            .fontFamily('CupertinoIcons')
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
        }
        .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
        .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
        .backgroundColor(TITLE_BAR_BUTTON_BG)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.showDialog = false;
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 20, bottom: 8 })

      // 格式提示
      Text(I18n.t('mac_format_hint'))
        .fontSize(FONT_SIZE_MIN)
        .fontColor(TEXT_SECONDARY)
        .width('100%')
        .padding({ left: 16, right: 16, top: 16 })

      // MAC地址输入框
      TextInput({ text: this.tempValue, placeholder: '00:00:00:00:00:00' })
        .fontSize(INPUT_FONT_SIZE)
        .fontColor(TEXT_PRIMARY)
        .fontFamily('monospace')
        .placeholderColor(TEXT_DISABLED)
        .placeholderFont({ size: INPUT_FONT_SIZE })
        .maxLength(17)
        .margin({ left: 16, right: 16, top: 12 })
        .width('calc(100% - 32vp)')
        .height(INPUT_HEIGHT)
        .backgroundColor(INPUT_BG_INLINE)
        .borderRadius(INPUT_BORDER_RADIUS)
        .padding({ left: INPUT_PADDING_H, right: INPUT_PADDING_H })
        .onChange((value: string) => {
          this.tempValue = value.toUpperCase();
          this.validateMacAddress();
        })

      // 错误信息
      if (this.errorMessage.length > 0) {
        Text(this.errorMessage)
          .fontSize(FONT_SIZE_MIN)
          .fontColor(TEXT_ERROR)
          .width('100%')
          .padding({ left: 16, right: 16, top: 8 })
      }

      // 快捷操作按钮
      Row() {
        Button(I18n.t('random_generate'))
          .type(ButtonType.Normal)
          .height(BUTTON_HEIGHT_SM)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .backgroundColor(BUTTON_BG_DIALOG)
          .fontColor(TEXT_PRIMARY)
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.tempValue = this.generateRandomMac();
            this.validateMacAddress();
          })

        Button(I18n.t('reset_to_default'))
          .type(ButtonType.Normal)
          .height(BUTTON_HEIGHT_SM)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .backgroundColor(BUTTON_BG_DIALOG)
          .fontColor(TEXT_PRIMARY)
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .margin({ left: 12 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.tempValue = '00:09:BF:00:00:00';
            this.validateMacAddress();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16 })
      .justifyContent(FlexAlign.Start)

      // 确认按钮
      Row() {
        Text(I18n.t('confirm'))
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.errorMessage.length === 0 ? TEXT_PRIMARY : TEXT_DISABLED)
      }
      .width('90%')
      .height(BUTTON_HEIGHT_MD)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(BUTTON_BG_DIALOG)
      .borderRadius(DSI_BUTTON_RADIUS)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .margin({ top: 24, bottom: 16 })
      .onClick(() => {
        if (this.validateMacAddress()) {
          SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
          this.onChange(this.tempValue);
          this.showDialog = false;
        }
      })
    }
    .width('100%')
    .padding({ bottom: DIALOG_PADDING })
    .linearGradient({
      angle: 180,
      colors: [
        [this.hexToNumber(this.themeColors.gradientStart), 0.0],
        [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
        [this.hexToNumber(this.themeColors.accent), 1.0]
      ]
    })
  }

  /**
   * 验证MAC地址格式
   * @returns 是否有效
   */
  private validateMacAddress(): boolean {
    if (!this.tempValue) {
      this.errorMessage = I18n.t('mac_empty');
      return false;
    }

    if (!this.macRegex.test(this.tempValue)) {
      this.errorMessage = I18n.t('mac_invalid');
      return false;
    }

    this.errorMessage = '';
    return true;
  }

  /**
   * 生成随机MAC地址
   * 使用 Nintendo DS 的 OUI 前缀 (00:09:BF)
   */
  private generateRandomMac(): string {
    const hexChars = '0123456789ABCDEF';
    let mac = '00:09:BF';

    for (let i = 0; i < 3; i++) {
      mac += ':';
      mac += hexChars.charAt(Math.floor(Math.random() * 16));
      mac += hexChars.charAt(Math.floor(Math.random() * 16));
    }

    return mac;
  }
}
