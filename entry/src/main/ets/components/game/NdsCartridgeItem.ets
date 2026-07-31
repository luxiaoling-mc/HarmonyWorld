/**
 * NDS 卡带风格游戏列表项组件
 *
 * 模拟真实 NDS/DSi 掌机的卡槽效果，适配系统主题色：
 * - 列表模式：卡带横向插入卡槽，露出标签区域
 * - 网格模式：卡带正面视图，经典 NDS 卡带外形（带缺角、标签贴纸、金手指触点）
 *
 * 主题适配策略：
 * - 所有主题相关颜色由父组件预计算后通过 @Prop 传入，确保实时响应主题切换
 * - 金手指触点：保持金色不变（物理特征，不随主题变化）
 */

import { image } from '@kit.ImageKit';
import { GameInfo } from '../../utils/GameManager';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { getRegionInfo } from '../../utils/RomParser';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import {
  FONT_SIZE_BODY,
  FONT_SIZE_MIN,
  FONT_SIZE_SETTING_DESC,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

// ============================================================================
// 金手指触点色（物理特征，不随主题变化）
// ============================================================================
const CONTACT_PIN_COLOR: string = '#B8860B';

// ============================================================================
// 主题色工具函数（导出供父组件使用）
// ============================================================================

/**
 * 将 hex 颜色混合黑色，生成更深的变体
 * @param hex 原始 hex 颜色 (如 '#5A6570')
 * @param factor 加深系数 0~1，0=原色，1=纯黑
 */
export function darken(hex: string, factor: number): string {
  const h = hex.startsWith('#') ? hex.slice(1) : hex;
  const r = Math.round(parseInt(h.substring(0, 2), 16) * (1 - factor));
  const g = Math.round(parseInt(h.substring(2, 4), 16) * (1 - factor));
  const b = Math.round(parseInt(h.substring(4, 6), 16) * (1 - factor));
  return `#${r.toString(16).padStart(2, '0')}${g.toString(16).padStart(2, '0')}${b.toString(16).padStart(2, '0')}`;
}

/**
 * 将 hex 颜色混合白色，生成更亮的变体
 * @param hex 原始 hex 颜色
 * @param factor 提亮系数 0~1，0=原色，1=纯白
 */
export function lighten(hex: string, factor: number): string {
  const h = hex.startsWith('#') ? hex.slice(1) : hex;
  const r = Math.round(parseInt(h.substring(0, 2), 16) + (255 - parseInt(h.substring(0, 2), 16)) * factor);
  const g = Math.round(parseInt(h.substring(2, 4), 16) + (255 - parseInt(h.substring(2, 4), 16)) * factor);
  const b = Math.round(parseInt(h.substring(4, 6), 16) + (255 - parseInt(h.substring(4, 6), 16)) * factor);
  return `#${r.toString(16).padStart(2, '0')}${g.toString(16).padStart(2, '0')}${b.toString(16).padStart(2, '0')}`;
}

/**
 * 将 hex 颜色转为带透明度的 rgba
 */
export function hexToRgba(hex: string, alpha: number): string {
  const h = hex.startsWith('#') ? hex.slice(1) : hex;
  const r = parseInt(h.substring(0, 2), 16);
  const g = parseInt(h.substring(2, 4), 16);
  const b = parseInt(h.substring(4, 6), 16);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

/**
 * 根据主题色和游戏类型，预计算卡带所需的全部颜色
 *
 * 配色策略：
 * - 卡带外壳：用 primary 轻微 darken(10%)，保留主题色调辨识度
 * - 卡槽凹槽：用 gradientEnd darken(20%)，比外壳深一档即可
 * - 高光边：用 gradientStart 较高透明度(25%)，浅色主题下更明显
 * - 阴影边：用 gradientEnd darken(25%) 半透明
 * - 触点区域：用 gradientEnd darken(15%)
 */
export function computeCartridgeColors(themeColors: NDSThemeColors, isDsiWare: boolean): CartridgeColors {
  const shellBase = isDsiWare ? themeColors.accent : themeColors.primary;
  return {
    shellColor: darken(shellBase, 0.10),
    slotBg: darken(themeColors.gradientEnd, 0.20),
    highlight: hexToRgba(lighten(themeColors.gradientStart, 0.15), 0.25),
    shadowEdge: hexToRgba(darken(themeColors.gradientEnd, 0.25), 0.45),
    borderRight: hexToRgba(darken(themeColors.gradientEnd, 0.15), 0.30),
    contactArea: darken(themeColors.gradientEnd, 0.15),
    accentColor: themeColors.accent,
    accentBg: hexToRgba(themeColors.accent, 0.15),
    accentBgStrong: hexToRgba(themeColors.accent, 0.25),
  };
}

/** 卡带预计算颜色接口 */
export interface CartridgeColors {
  shellColor: string;
  slotBg: string;
  highlight: string;
  shadowEdge: string;
  borderRight: string;
  contactArea: string;
  accentColor: string;
  accentBg: string;
  accentBgStrong: string;
}


// ============================================================================
// 列表模式卡带组件
// ============================================================================

@Component
export struct NdsCartridgeListItem {
  game: GameInfo = {} as GameInfo;
  gameIcon: image.PixelMap | undefined = undefined;
  displayName: string = '';
  iconInterpolation: ImageInterpolation = ImageInterpolation.Low;
  showDelete: boolean = false;
  showConfig: boolean = false;
  onDelete: (() => void) | undefined = undefined;
  onConfig: (() => void) | undefined = undefined;

  // 主题色 — 全部用 @Prop 接收，确保父组件 @State 变化时实时刷新
  @Prop shellColor: string = '#2e353a';
  @Prop slotBg: string = '#1f2327';
  @Prop highlight: string = 'rgba(107, 117, 128, 0.18)';
  @Prop shadowEdge: string = 'rgba(24, 28, 31, 0.5)';
  @Prop borderRight: string = 'rgba(30, 35, 39, 0.35)';
  @Prop accentColor: string = '#8A9AA8';
  @Prop accentBg: string = 'rgba(138, 154, 168, 0.15)';

  build() {
    // 整体：卡槽凹槽 + 卡带
    Column() {
      // 卡带主体 — 模拟从卡槽中露出的部分
      Row() {
        // 左侧：卡带缺角装饰 + 触点暗示
        Column() {
          // 顶部小缺角（NDS 卡带特征）
          Row()
            .width(6)
            .height(6)
            .backgroundColor(this.slotBg)
            .borderRadius({ topRight: 3 })

          // 金手指触点条纹（竖向排列的小金色条）
          Column() {
            ForEach([0, 1, 2, 3, 4], (_: number) => {
              Row()
                .width(4)
                .height(3)
                .backgroundColor(CONTACT_PIN_COLOR)
                .borderRadius(1)
                .margin({ top: 2 })
            })
          }
          .margin({ top: 4 })
        }
        .width(14)
        .height('100%')
        .justifyContent(FlexAlign.Start)
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 4 })

        // 卡带标签区域（主内容）
        Row() {
          // 游戏图标 — 模拟标签上的封面图
          Stack() {
            if (this.gameIcon) {
              Image(this.gameIcon)
                .width(48)
                .height(48)
                .objectFit(ImageFit.Cover)
                .interpolation(this.iconInterpolation)
                .borderRadius(4)
            } else {
              Column() {
                Text(CupertinoIcons.game_controller)
                  .fontFamily('CupertinoIcons')
                  .fontSize(24)
                  .fontColor('rgba(255, 255, 255, 0.5)')
              }
              .width(48)
              .height(48)
              .backgroundColor('rgba(0, 0, 0, 0.25)')
              .justifyContent(FlexAlign.Center)
              .borderRadius(4)
            }

            // 标签贴纸边框效果
            Row()
              .width(48)
              .height(48)
              .borderRadius(4)
              .borderWidth(1)
              .borderColor('rgba(255, 255, 255, 0.08)')
          }
          .margin({ left: 6 })

          // 游戏信息
          Column() {
            // 游戏名称
            Text(this.displayName)
              .fontSize(FONT_SIZE_SETTING_DESC)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            // 游戏 ID + 开发商
            Row() {
              // 国旗
              Text(this.game.region ? getRegionInfo(this.game.region).flag : '🌐')
                .fontSize(12)

              if (this.game.gameCode) {
                Text(this.game.gameCode)
                  .fontSize(11)
                  .fontColor('rgba(255, 255, 255, 0.6)')
                  .fontFamily('monospace')
                  .margin({ left: 4 })
              }

              if (this.game.developer) {
                Text('·')
                  .fontSize(11)
                  .fontColor('rgba(255, 255, 255, 0.4)')
                  .margin({ left: 4, right: 4 })
                Text(this.game.developer)
                  .fontSize(11)
                  .fontColor('rgba(255, 255, 255, 0.5)')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
            }
            .margin({ top: 3 })

            // DSiWare 标识 — 使用主题 accent 色
            if (this.game.isDsiWareTitle) {
              Text('DSiWare')
                .fontSize(9)
                .fontColor(this.accentColor)
                .fontWeight(FontWeight.Bold)
                .margin({ top: 2 })
                .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                .backgroundColor(this.accentBg)
                .borderRadius(3)
            }
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: 10 })

          // 操作按钮区
          if (this.showDelete && this.onDelete) {
            Button({ type: ButtonType.Normal }) {
              Text(CupertinoIcons.xmark)
                .fontFamily('CupertinoIcons')
                .fontSize(12)
                .fontColor('rgba(255, 255, 255, 0.7)')
            }
            .width(26)
            .height(26)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.1)')
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              if (this.onDelete) {
                this.onDelete();
              }
            })
          }

          if (this.showConfig && this.onConfig) {
            Button({ type: ButtonType.Normal }) {
              Text(CupertinoIcons.settings)
                .fontFamily('CupertinoIcons')
                .fontSize(16)
                .fontColor('rgba(255, 255, 255, 0.6)')
            }
            .width(32)
            .height(32)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.08)')
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .margin({ left: 4 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              if (this.onConfig) {
                this.onConfig();
              }
            })
          }
        }
        .layoutWeight(1)
        .height('100%')
        .padding({ left: 2, right: 10 })
        .alignItems(VerticalAlign.Center)

        // 右侧：卡带边缘装饰
        Column()
          .width(3)
          .height('100%')
          .linearGradient({
            angle: 0,
            colors: [
              [0x00000033, 0.0],
              [0x00000000, 0.5],
              [0x00000033, 1.0]
            ]
          })
      }
      .width('100%')
      .height(68)
      .backgroundColor(this.shellColor)
      .borderRadius(6)
      // 卡带外壳的立体感：顶部高光 + 底部阴影
      .border({
        width: { top: 1, bottom: 1, left: 1, right: 1 },
        color: {
          top: this.highlight,
          bottom: this.shadowEdge,
          left: this.highlight,
          right: this.borderRight
        }
      })
      // 卡带阴影 — 模拟插入卡槽的深度
      .shadow({
        radius: 4,
        color: 'rgba(0, 0, 0, 0.3)',
        offsetX: 0,
        offsetY: 2
      })
    }
    .width('100%')
    .padding({ left: 4, right: 4, top: 2, bottom: 2 })
    // 卡槽凹槽背景
    .backgroundColor(this.slotBg)
    .borderRadius(8)
    .transition(
      TransitionEffect.OPACITY
        .combine(TransitionEffect.translate({ x: -20 }))
        .animation({ duration: 300, curve: Curve.EaseOut })
    )
  }
}


// ============================================================================
// 网格模式卡带组件 — 正面视图
// ============================================================================

@Component
export struct NdsCartridgeGridItem {
  game: GameInfo = {} as GameInfo;
  gameIcon: image.PixelMap | undefined = undefined;
  displayName: string = '';
  iconInterpolation: ImageInterpolation = ImageInterpolation.Low;

  // 主题色 — 全部用 @Prop 接收，确保父组件 @State 变化时实时刷新
  @Prop shellColor: string = '#2e353a';
  @Prop slotBg: string = '#1f2327';
  @Prop highlight: string = 'rgba(107, 117, 128, 0.18)';
  @Prop shadowEdge: string = 'rgba(24, 28, 31, 0.5)';
  @Prop borderRight: string = 'rgba(30, 35, 39, 0.35)';
  @Prop contactArea: string = '#1e2327';
  @Prop accentColor: string = '#8A9AA8';
  @Prop accentBgStrong: string = 'rgba(138, 154, 168, 0.25)';

  build() {
    // 卡带正面视图
    Column() {
      // 卡带顶部 — 带缺角的卡带轮廓
      Stack() {
        // 卡带外壳主体
        Column() {
          // 标签贴纸区域（封面图）
          Stack() {
            if (this.gameIcon) {
              Image(this.gameIcon)
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Cover)
                .interpolation(this.iconInterpolation)
            } else {
              Column() {
                Text(CupertinoIcons.game_controller)
                  .fontFamily('CupertinoIcons')
                  .fontSize(32)
                  .fontColor('rgba(255, 255, 255, 0.4)')
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .backgroundColor('rgba(0, 0, 0, 0.2)')
            }

            // 标签贴纸边框
            Column()
              .width('100%')
              .height('100%')
              .borderWidth(1)
              .borderColor('rgba(255, 255, 255, 0.06)')
              .borderRadius(3)
          }
          .width('80%')
          .height(72)
          .borderRadius(3)
          .clip(true)
          .margin({ top: 8 })

          // 游戏名称（标签下方印刷文字）
          Text(this.displayName)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('rgba(255, 255, 255, 0.85)')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .width('85%')
            .margin({ top: 4 })

          // 游戏 ID（小字）
          Row() {
            Text(this.game.region ? getRegionInfo(this.game.region).flag : '🌐')
              .fontSize(10)

            if (this.game.gameCode) {
              Text(this.game.gameCode)
                .fontSize(9)
                .fontColor('rgba(255, 255, 255, 0.5)')
                .fontFamily('monospace')
                .margin({ left: 3 })
            }
          }
          .margin({ top: 2 })
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Center)
        .justifyContent(FlexAlign.Start)

        // 左上角缺角装饰（NDS 卡带防反插特征）
        Row()
          .width(10)
          .height(10)
          .backgroundColor(this.slotBg)
          .borderRadius({ bottomRight: 5 })
          .position({ x: 0, y: 0 })

        // DSiWare 角标 — 使用主题 accent 色
        if (this.game.isDsiWareTitle) {
          Text('DSi')
            .fontSize(8)
            .fontColor(this.accentColor)
            .fontWeight(FontWeight.Bold)
            .padding({ left: 3, right: 3, top: 1, bottom: 1 })
            .backgroundColor(this.accentBgStrong)
            .borderRadius(3)
            .position({ x: 12, y: 2 })
        }
      }
      .width('100%')
      .layoutWeight(1)

      // 卡带底部 — 金手指触点区域
      Row() {
        // 触点条纹
        ForEach([0, 1, 2, 3, 4, 5, 6, 7], (_: number) => {
          Column()
            .width(6)
            .height(4)
            .backgroundColor(CONTACT_PIN_COLOR)
            .borderRadius({ topLeft: 1, topRight: 1 })
            .margin({ left: 2, right: 2 })
        })
      }
      .width('100%')
      .height(10)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.contactArea)
      .borderRadius({ bottomLeft: 6, bottomRight: 6 })
    }
    .width(108)
    .height(148)
    .backgroundColor(this.shellColor)
    .borderRadius(6)
    // 卡带立体感
    .border({
      width: { top: 1, bottom: 1, left: 1, right: 1 },
      color: {
        top: this.highlight,
        bottom: this.shadowEdge,
        left: this.highlight,
        right: this.borderRight
      }
    })
    .shadow({
      radius: 6,
      color: 'rgba(0, 0, 0, 0.35)',
      offsetX: 1,
      offsetY: 3
    })
    .transition(
      TransitionEffect.OPACITY
        .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 }))
        .animation({ duration: 300, curve: Curve.EaseOut })
    )
  }
}
