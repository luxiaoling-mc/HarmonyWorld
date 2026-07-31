/**
 * 统一确认弹窗组件 — NDS 系统弹窗风格
 *
 * 模拟 NDS/DSi 系统对话框的视觉特征：
 * - 顶部窄标题条（深色渐变，模拟 DS 窗口标题栏）
 * - 双线边框（外框 + 内框，DS UI 经典特征）
 * - DS 风格圆角按钮（带明显边框和立体感）
 * - 整体圆角卡片 + 主题渐变背景
 *
 * 支持两种模式：
 * - 单按钮模式: 标题 + 消息 + 确认按钮
 * - 双按钮模式: 标题 + 消息 + 取消/确认按钮
 */

import { NDSThemeColors } from '../types/ThemeTypes';
import { CupertinoIcons } from '../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../utils/SoundEffectManager';
import { darken, lighten, hexToRgba } from './game/NdsCartridgeItem';
import {
  DIALOG_WIDTH_PERCENT,
  DIALOG_BORDER_RADIUS,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DANGER,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_BODY,
  FONT_SIZE_SETTING_DESC,
  BUTTON_HEIGHT_MD,
  ICON_SIZE_DIALOG_TITLE,
  ICON_SIZE_DIALOG_BUTTON,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../types/UIConstants';
import { I18n } from '../utils/I18nManager';

@CustomDialog
export struct ConfirmDialog {
  controller: CustomDialogController;

  /** 主题色 */
  themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };

  /** 弹窗标题 */
  title: string = '';
  /** 弹窗消息内容 */
  message: string = '';
  /** 标题图标 (CupertinoIcons 字符，可选) */
  titleIcon: string = '';
  /** 标题图标颜色 (默认 TEXT_DANGER) */
  titleIconColor: string = TEXT_DANGER;
  /** 取消按钮文字 (为空则不显示取消按钮) */
  cancelText: string = '';
  /** 确认按钮文字 */
  confirmText: string = '';
  /** 确认按钮文字颜色 */
  confirmTextColor: string = TEXT_PRIMARY;
  /** 确认按钮图标 */
  confirmIcon: string = '';
  /** 确认按钮图标颜色 */
  confirmIconColor: string = TEXT_PRIMARY;
  /** 取消回调 */
  onCancel: () => void = () => {};
  /** 确认回调 */
  onConfirm: () => void = () => {};

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  build() {
    // 外框（DS 双线边框 — 外层）
    Column() {
      // 内框（DS 双线边框 — 内层）
      Column() {
        // ====== DS 风格标题条 ======
        Row() {
          if (this.titleIcon) {
            Text(this.titleIcon)
              .fontFamily('CupertinoIcons')
              .fontSize(ICON_SIZE_DIALOG_TITLE - 4)
              .fontColor(this.titleIconColor)
          }

          Text(this.title)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: this.titleIcon ? 8 : 0 })
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .height(36)
        .padding({ left: 14, right: 14 })
        .alignItems(VerticalAlign.Center)
        .linearGradient({
          angle: 180,
          colors: [
            [this.hexToNumber(darken(this.themeColors.gradientEnd, 0.15)), 0.0],
            [this.hexToNumber(darken(this.themeColors.gradientEnd, 0.3)), 1.0]
          ]
        })
        // 标题条底部分隔线
        .border({
          width: { bottom: 1 },
          color: { bottom: hexToRgba(lighten(this.themeColors.primary, 0.15), 0.3) }
        })

        // ====== 消息内容区 ======
        Column() {
          Text(this.message)
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .textAlign(TextAlign.Start)
            .width('100%')
            .lineHeight(22)
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 16 })

        // ====== DS 风格按钮区 ======
        Row() {
          if (this.cancelText) {
            // 取消按钮 — DS 风格
            Row() {
              Text(CupertinoIcons.back)
                .fontFamily('CupertinoIcons')
                .fontSize(ICON_SIZE_DIALOG_BUTTON - 2)
                .fontColor(TEXT_PRIMARY)
                .width(20)
                .textAlign(TextAlign.Center)

              Text(this.cancelText)
                .fontSize(FONT_SIZE_SETTING_DESC)
                .fontWeight(FontWeight.Medium)
                .fontColor(TEXT_PRIMARY)
                .margin({ left: 4 })
            }
            .height(BUTTON_HEIGHT_MD - 4)
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(0, 0, 0, 0.2)')
            // DS 按钮立体感：顶部高光 + 底部阴影
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              this.onCancel();
              this.controller.close();
            })

            Blank().width(10)

            // 确认按钮 — DS 风格
            Row() {
              if (this.confirmIcon) {
                Text(this.confirmIcon)
                  .fontFamily('CupertinoIcons')
                  .fontSize(ICON_SIZE_DIALOG_BUTTON - 2)
                  .fontColor(this.confirmIconColor)
                  .width(20)
                  .textAlign(TextAlign.Center)
              }

              Text(this.confirmText)
                .fontSize(FONT_SIZE_SETTING_DESC)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.confirmTextColor)
                .margin({ left: this.confirmIcon ? 4 : 0 })
            }
            .height(BUTTON_HEIGHT_MD - 4)
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(0, 0, 0, 0.2)')
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              this.onConfirm();
              this.controller.close();
            })
          } else {
            // 单按钮模式
            Row() {
              Text(this.confirmText)
                .fontSize(FONT_SIZE_SETTING_DESC)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.confirmTextColor)
            }
            .height(BUTTON_HEIGHT_MD - 4)
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(0, 0, 0, 0.2)')
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              this.onConfirm();
              this.controller.close();
            })
          }
        }
        .width('100%')
        .padding({ left: 14, right: 14, bottom: 14 })
      }
      .width('100%')
      .borderRadius(DIALOG_BORDER_RADIUS - 3)
      .clip(true)
      .linearGradient({
        angle: 180,
        colors: [
          [this.hexToNumber(this.themeColors.gradientStart), 0.0],
          [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
          [this.hexToNumber(this.themeColors.accent), 1.0]
        ]
      })
      // 内框边线
      .border({
        width: 1,
        color: hexToRgba(lighten(this.themeColors.primary, 0.2), 0.25)
      })
    }
    .width(DIALOG_WIDTH_PERCENT)
    .constraintSize({ maxWidth: 420 })
    .padding(3)
    .borderRadius(DIALOG_BORDER_RADIUS)
    .clip(true)
    // 外框背景（深色，形成双线效果）
    .backgroundColor(darken(this.themeColors.gradientEnd, 0.3))
    // 外框边线
    .border({
      width: 1,
      color: {
        top: hexToRgba(lighten(this.themeColors.primary, 0.15), 0.3),
        bottom: hexToRgba(darken(this.themeColors.gradientEnd, 0.4), 0.5),
        left: hexToRgba(lighten(this.themeColors.primary, 0.1), 0.2),
        right: hexToRgba(darken(this.themeColors.gradientEnd, 0.3), 0.4)
      }
    })
    .shadow({
      radius: 12,
      color: 'rgba(0, 0, 0, 0.4)',
      offsetX: 0,
      offsetY: 4
    })
  }
}

/** ConfirmDialog 的参数接口 */
export interface ConfirmDialogOptions {
  themeColors: NDSThemeColors;
  title: string;
  message: string;
  titleIcon?: string;
  titleIconColor?: string;
  cancelText?: string;
  confirmText?: string;
  confirmTextColor?: string;
  confirmIcon?: string;
  confirmIconColor?: string;
  onCancel?: () => void;
  onConfirm?: () => void;
}
