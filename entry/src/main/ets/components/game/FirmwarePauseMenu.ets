/**
 * FirmwarePauseMenu - 固件模式暂停菜单（NDS 系统菜单风格）
 *
 * 对齐 Android FirmwarePauseMenuOption: 仅提供 SETTINGS / RESET / EXIT 三个选项。
 * 固件模式下不支持存档管理、金手指、成就等 ROM 专属功能。
 *
 * 视觉风格与 PauseMenu 保持一致：
 * - DS 双线边框（外框 + 内框）
 * - DS 系统菜单风格标题条
 * - DS 风格圆角按钮（带立体感边框）
 */

import { PauseMenuOption } from '../../types/PauseMenuTypes';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { darken, lighten, hexToRgba } from './NdsCartridgeItem';
import { I18n } from '../../utils/I18nManager';
import {
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_DANGER,
  FONT_SIZE_BUTTON,
  ICON_SIZE_DIALOG_BUTTON,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
  DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

/** 菜单项配置 */
interface FirmwareMenuItem {
  option: PauseMenuOption;
  label: string;
  icon: string;
}

/** 固件模式菜单项 — 对齐 Android FirmwarePauseMenuOption: SETTINGS, RESET, EXIT */
function getFirmwareMenuItems(): FirmwareMenuItem[] {
  return [
    { option: PauseMenuOption.RESUME, label: I18n.t('resume_short'), icon: CupertinoIcons.play },
    { option: PauseMenuOption.SETTINGS, label: I18n.t('settings'), icon: CupertinoIcons.settings },
    { option: PauseMenuOption.RESET, label: I18n.t('reset'), icon: CupertinoIcons.refresh },
    { option: PauseMenuOption.EXIT, label: I18n.t('exit'), icon: CupertinoIcons.xmark },
  ];
}

@Component
export struct FirmwarePauseMenu {
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };

  onOptionSelected: (option: PauseMenuOption) => void = () => {};
  onDismiss: () => void = () => {};

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  build() {
    Stack() {
      // 半透明背景遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.BACK);
          this.onDismiss();
        })
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))

      // DS 双线边框 — 外框
      Column() {
        Column() {
          // 菜单选项 — DS 风格按钮（ppsspp 风格间距）
          ForEach(getFirmwareMenuItems(), (item: FirmwareMenuItem) => {
            Row() {
              Text(item.icon)
                .fontFamily('CupertinoIcons')
                .fontSize(ICON_SIZE_DIALOG_BUTTON)
                .fontColor(item.option === PauseMenuOption.EXIT ? TEXT_DANGER : TEXT_PRIMARY)
                .width(32)
                .textAlign(TextAlign.Center)

              Text(item.label)
                .fontSize(FONT_SIZE_BUTTON)
                .fontWeight(FontWeight.Medium)
                .fontColor(item.option === PauseMenuOption.EXIT ? TEXT_DANGER : TEXT_PRIMARY)
                .margin({ left: 8 })
            }
            .width('100%')
            .height(42)
            .padding({ left: 8, right: 12 })
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(0, 0, 0, 0.2)')
            // DS 按钮立体感
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .margin(item.option === PauseMenuOption.RESUME
              ? { bottom: 16 }
              : (item.option === PauseMenuOption.EXIT
                ? { top: 12 }
                : { bottom: 4 }))
            .alignItems(VerticalAlign.Center)
            .onFocus(() => {
              SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
            })
            .onClick(() => {
              if (item.option === PauseMenuOption.EXIT || item.option === PauseMenuOption.RESUME) {
                SoundEffectManager.getInstance().play(SoundEffect.BACK);
              } else if (item.option === PauseMenuOption.SETTINGS) {
                SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              } else {
                SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              }
              this.onOptionSelected(item.option);
            })
          })
        }
        .width('100%')
        .padding({ top: 16, bottom: 14, left: 14, right: 10 })
        .borderRadius(14)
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
          color: hexToRgba(lighten(this.themeColors.primary, 0.2), 0.2)
        })
      }
      .width('70%')
      .constraintSize({ maxWidth: 300 })
      .padding(3)
      .borderRadius(16)
      .clip(true)
      .backgroundColor(darken(this.themeColors.gradientEnd, 0.25))
      // 外框边线
      .border({
        width: 1,
        color: {
          top: hexToRgba(lighten(this.themeColors.primary, 0.15), 0.25),
          bottom: hexToRgba(darken(this.themeColors.gradientEnd, 0.35), 0.4),
          left: hexToRgba(lighten(this.themeColors.primary, 0.1), 0.15),
          right: hexToRgba(darken(this.themeColors.gradientEnd, 0.3), 0.3)
        }
      })
      .shadow({
        radius: 16,
        color: 'rgba(0, 0, 0, 0.5)',
        offsetX: 0,
        offsetY: 4
      })
      .transition(
        TransitionEffect.OPACITY
          .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 }))
          .animation({ duration: 250, curve: Curve.EaseOut })
      )
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Default)
  }
}
