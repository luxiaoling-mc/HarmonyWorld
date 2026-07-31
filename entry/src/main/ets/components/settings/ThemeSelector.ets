/**
 * melonDS HarmonyOS Port - 主题选择器组件
 *
 * 每个主题卡片渲染为一台迷你 NDS/DSi 掌机正面视图：
 * - 上下双屏（显示主题渐变色）
 * - 中间铰链区域
 * - 底部按键区域暗示（十字键 + ABXY）
 * - 外壳颜色 = 主题色
 * - 选中态：屏幕点亮 + 电源指示灯亮起
 * - 未选中态：屏幕暗淡
 *
 * Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6
 */

import {
  NDSTheme,
  NDSThemeId,
  NDS_THEMES,
  getThemeDisplayName
} from '../../types/ThemeTypes';
import { ThemeManager } from '../../utils/ThemeManager';
import {
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  FONT_SIZE_MIN
} from '../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { darken, lighten, hexToRgba } from '../game/NdsCartridgeItem';

// ============================================================================
// 掌机尺寸常量（模拟 DS Lite 比例，屏幕严格 4:3）
// 真实 DS Lite 下半部分：D-pad | 屏幕 | ABXY 水平排列
// ============================================================================

/** 掌机总宽度 */
const CONSOLE_WIDTH: number = 68;
/** 屏幕宽度（较小，为两侧按键留空间） */
const SCREEN_WIDTH: number = 32;
/** 屏幕高度 = 宽度 * 3/4（严格 4:3） */
const SCREEN_HEIGHT: number = 24;
/** 上下盖统一高度（确保可以合起来） */
const HALF_HEIGHT: number = 42;
/** 铰链高度 */
const HINGE_HEIGHT: number = 3;
/** 外壳圆角 */
const SHELL_RADIUS: number = 6;
/** 屏幕圆角 */
const SCREEN_RADIUS: number = 2;
/** 按键元素尺寸 */
const BUTTON_SIZE: number = 12;

/**
 * 主题选择器组件
 * 每个主题渲染为一台迷你 DS 掌机
 */
@Component
export struct ThemeSelector {
  /** 当前选中的主题 ID */
  @Link selectedThemeId: string;
  /** 主题变更回调 */
  onThemeChange?: (themeId: NDSThemeId) => void;

  /** 所有可用主题 */
  private themes: NDSTheme[] = ThemeManager.getInstance().getAllThemes();

  /**
   * 判断主题是否为深色系（primary 亮度低于阈值）
   */
  private isThemeDark(theme: NDSTheme): boolean {
    const hex = theme.lightColors.primary.startsWith('#') ? theme.lightColors.primary.slice(1) : theme.lightColors.primary;
    const r = parseInt(hex.substring(0, 2), 16);
    const g = parseInt(hex.substring(2, 4), 16);
    const b = parseInt(hex.substring(4, 6), 16);
    // 相对亮度，阈值 60 大约对应 #3C3C3C
    return (r * 0.299 + g * 0.587 + b * 0.114) < 60;
  }

  /**
   * 获取屏幕底色 — 深色主题用浅灰底色以形成对比
   */
  private getScreenBgColor(theme: NDSTheme): string {
    return this.isThemeDark(theme) ? 'rgba(255, 255, 255, 0.15)' : 'rgba(0, 0, 0, 0.7)';
  }

  /**
   * 获取按键颜色 — 确保在所有主题壳体上都清晰可见
   */
  private getButtonColor(theme: NDSTheme): string {
    if (this.isThemeDark(theme)) {
      return hexToRgba(lighten(theme.lightColors.primary, 0.5), 0.8);
    }
    return hexToRgba(darken(theme.lightColors.primary, 0.4), 0.85);
  }

  build() {
    Column() {
      Scroll() {
        Row({ space: 14 }) {
          ForEach(this.themes, (theme: NDSTheme) => {
            this.ConsoleCard(theme)
          }, (theme: NDSTheme) => theme.id)
        }
        .padding({ left: 16, right: 16 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .padding({ top: 8, bottom: 12 })
    }
    .width('100%')
    .backgroundColor(SETTING_ITEM_BG)
  }

  /**
   * 构建迷你 DS 掌机卡片
   */
  @Builder
  ConsoleCard(theme: NDSTheme) {
    Column({ space: 6 }) {
      // 掌机主体
      Column() {
        // ====== 上盖（上半壳体 + 上屏） ======
        Column() {
          // 上屏
          Stack() {
            // 屏幕背景（主题渐变）
            Column()
              .width('100%')
              .height('100%')
              .linearGradient({
                direction: GradientDirection.Bottom,
                colors: [
                  [theme.lightColors.gradientStart, 0.0],
                  [theme.lightColors.gradientEnd, 1.0]
                ]
              })
              .borderRadius(SCREEN_RADIUS)
              .opacity(this.selectedThemeId === theme.id ? 1.0 : 0.4)
              .animation({ duration: 250, curve: Curve.EaseOut })

            // 屏幕反光效果（柔和高光，避免折痕感）
            Column()
              .width('100%')
              .height('100%')
              .linearGradient({
                direction: GradientDirection.Bottom,
                colors: [
                  ['rgba(255, 255, 255, 0.15)', 0.0],
                  ['rgba(255, 255, 255, 0.03)', 0.35],
                  ['rgba(255, 255, 255, 0)', 0.5]
                ]
              })
              .borderRadius(SCREEN_RADIUS)
              .opacity(this.selectedThemeId === theme.id ? 1.0 : 0.3)

            // 屏幕边框（内凹效果）
            Column()
              .width('100%')
              .height('100%')
              .borderRadius(SCREEN_RADIUS)
              .border({
                width: 0.5,
                color: 'rgba(0, 0, 0, 0.25)'
              })
          }
          .width(SCREEN_WIDTH)
          .height(SCREEN_HEIGHT)
          .backgroundColor(this.getScreenBgColor(theme))
          .borderRadius(SCREEN_RADIUS)
        }
        .width(CONSOLE_WIDTH)
        .height(HALF_HEIGHT)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(darken(theme.lightColors.primary, 0.05))
        .borderRadius({ topLeft: SHELL_RADIUS, topRight: SHELL_RADIUS })
        // 上盖立体感：顶部高光
        .border({
          width: { top: 1, left: 1, right: 1, bottom: 0 },
          color: {
            top: hexToRgba(lighten(theme.lightColors.primary, 0.2), 0.5),
            left: hexToRgba(lighten(theme.lightColors.primary, 0.15), 0.3),
            right: hexToRgba(darken(theme.lightColors.primary, 0.15), 0.3),
            bottom: 'transparent'
          }
        })

        // ====== 铰链 ======
        Row() {
          // 左铰链轴
          Column()
            .width(8)
            .height(HINGE_HEIGHT)
            .backgroundColor(darken(theme.lightColors.primary, 0.25))
            .borderRadius(1)

          // 中间间隙
          Column()
            .layoutWeight(1)
            .height(HINGE_HEIGHT)
            .backgroundColor(darken(theme.lightColors.primary, 0.3))

          // 右铰链轴
          Column()
            .width(8)
            .height(HINGE_HEIGHT)
            .backgroundColor(darken(theme.lightColors.primary, 0.25))
            .borderRadius(1)
        }
        .width(CONSOLE_WIDTH)
        .height(HINGE_HEIGHT)

        // ====== 下盖（下半壳体：D-pad | 下屏 | ABXY 水平排列） ======
        Column() {
          // 主内容行：D-pad、屏幕、ABXY 水平排列
          Row() {
            // 左侧：十字键
            Stack() {
              // 横条
              Column()
                .width(9)
                .height(3)
                .backgroundColor(this.getButtonColor(theme))
                .borderRadius(1)
              // 竖条
              Column()
                .width(3)
                .height(9)
                .backgroundColor(this.getButtonColor(theme))
                .borderRadius(1)
            }
            .width(BUTTON_SIZE)
            .height(BUTTON_SIZE)

            // 中间：下屏
            Stack() {
              Column()
                .width('100%')
                .height('100%')
                .linearGradient({
                  direction: GradientDirection.Bottom,
                  colors: [
                    [theme.lightColors.gradientStart, 0.0],
                    [theme.lightColors.primary, 1.0]
                  ]
                })
                .borderRadius(SCREEN_RADIUS)
                .opacity(this.selectedThemeId === theme.id ? 1.0 : 0.4)
                .animation({ duration: 250, curve: Curve.EaseOut })

              // 屏幕边框
              Column()
                .width('100%')
                .height('100%')
                .borderRadius(SCREEN_RADIUS)
                .border({
                  width: 0.5,
                  color: 'rgba(0, 0, 0, 0.25)'
                })
            }
            .width(SCREEN_WIDTH)
            .height(SCREEN_HEIGHT)
            .backgroundColor(this.getScreenBgColor(theme))
            .borderRadius(SCREEN_RADIUS)
            .margin({ left: 2, right: 2 })

            // 右侧：ABXY 按钮（菱形排列）
            Stack() {
              // 上 (X)
              Circle()
                .width(3)
                .height(3)
                .fill(this.getButtonColor(theme))
                .position({ x: 4.5, y: 0 })
              // 下 (B)
              Circle()
                .width(3)
                .height(3)
                .fill(this.getButtonColor(theme))
                .position({ x: 4.5, y: 9 })
              // 左 (Y)
              Circle()
                .width(3)
                .height(3)
                .fill(this.getButtonColor(theme))
                .position({ x: 0, y: 4.5 })
              // 右 (A)
              Circle()
                .width(3)
                .height(3)
                .fill(this.getButtonColor(theme))
                .position({ x: 9, y: 4.5 })
            }
            .width(BUTTON_SIZE)
            .height(BUTTON_SIZE)
          }
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
          .width(CONSOLE_WIDTH)
        }
        .width(CONSOLE_WIDTH)
        .height(HALF_HEIGHT)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(darken(theme.lightColors.primary, 0.05))
        .borderRadius({ bottomLeft: SHELL_RADIUS, bottomRight: SHELL_RADIUS })
        // 下盖立体感
        .border({
          width: { top: 0, left: 1, right: 1, bottom: 1 },
          color: {
            top: 'transparent',
            left: hexToRgba(lighten(theme.lightColors.primary, 0.15), 0.3),
            right: hexToRgba(darken(theme.lightColors.primary, 0.15), 0.3),
            bottom: hexToRgba(darken(theme.lightColors.primary, 0.2), 0.4)
          }
        })
      }
      .width(CONSOLE_WIDTH)
      // 整机阴影
      .shadow({
        radius: this.selectedThemeId === theme.id ? 8 : 4,
        color: this.selectedThemeId === theme.id
          ? hexToRgba(theme.lightColors.accent, 0.4)
          : 'rgba(0, 0, 0, 0.3)',
        offsetX: 0,
        offsetY: 2
      })
      .animation({ duration: 250, curve: Curve.EaseOut })

      // 电源指示灯（选中时亮绿色）
      Row() {
        Circle()
          .width(6)
          .height(6)
          .fill(this.selectedThemeId === theme.id ? '#4ADE80' : 'rgba(255, 255, 255, 0.2)')
          .animation({ duration: 300, curve: Curve.EaseOut })

        // 主题名称
        Text(getThemeDisplayName(theme))
          .fontSize(FONT_SIZE_MIN)
          .fontColor(this.selectedThemeId === theme.id ? TEXT_PRIMARY : TEXT_SECONDARY)
          .fontWeight(this.selectedThemeId === theme.id ? FontWeight.Medium : FontWeight.Normal)
          .textAlign(TextAlign.Center)
          .maxLines(1)
          .margin({ left: 4 })
      }
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
    }
    .width(CONSOLE_WIDTH)
    .onClick(() => {
      if (this.selectedThemeId !== theme.id) {
        SoundEffectManager.getInstance().play(SoundEffect.SELECT);
        this.selectedThemeId = theme.id;
        if (this.onThemeChange) {
          this.onThemeChange(theme.id as NDSThemeId);
        }
      }
    })
  }
}
