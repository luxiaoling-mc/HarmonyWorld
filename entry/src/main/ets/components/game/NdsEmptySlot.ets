/**
 * NDS 空卡槽组件
 *
 * 模拟真实 NDS/DSi 掌机的空卡槽效果，用于游戏列表为空时的占位展示。
 * 视觉参考：DS Lite 背面卡槽口 — 深色凹槽 + 弹簧触点 + "请插入卡带" 提示
 *
 * 支持两种模式：
 * - recent: 最近游戏为空（提示插入卡带）
 * - allGames: 所有游戏为空（提示放入 ROM 文件）
 */

import { darken, lighten, hexToRgba } from './NdsCartridgeItem';
import { NDSThemeColors } from '../../types/ThemeTypes';
import {
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  FONT_SIZE_BODY,
  FONT_SIZE_MIN,
  FONT_SIZE_SETTING_DESC,
} from '../../types/UIConstants';

// 卡槽尺寸常量
const SLOT_WIDTH: number = 160;
const SLOT_HEIGHT: number = 100;
const SLOT_INNER_WIDTH: number = 120;
const SLOT_INNER_HEIGHT: number = 60;
const CONTACT_PIN_COLOR: string = '#B8860B';

@Component
export struct NdsEmptySlot {
  /** 提示文字 */
  @Prop title: string = '';
  /** 副标题 */
  @Prop subtitle: string = '';
  /** 主题色 */
  @Prop themeColors: NDSThemeColors = {
    primary: '#5A6570',
    gradientStart: '#6B7580',
    gradientEnd: '#3D454D',
    accent: '#8A9AA8'
  };

  build() {
    Column({ space: 12 }) {
      // 卡槽外壳
      Column() {
        // 卡槽凹槽区域
        Stack() {
          // 凹槽底部（深色）
          Column()
            .width(SLOT_INNER_WIDTH)
            .height(SLOT_INNER_HEIGHT)
            .backgroundColor(darken(this.themeColors.gradientEnd, 0.35))
            .borderRadius(4)
            // 内凹阴影效果
            .border({
              width: { top: 2, left: 1, right: 1, bottom: 1 },
              color: {
                top: darken(this.themeColors.gradientEnd, 0.5),
                left: darken(this.themeColors.gradientEnd, 0.4),
                right: hexToRgba(lighten(this.themeColors.gradientEnd, 0.1), 0.3),
                bottom: hexToRgba(lighten(this.themeColors.gradientEnd, 0.1), 0.3)
              }
            })

          // 卡槽内部 — 弹簧触点排列
          Column() {
            // 顶部触点引导槽
            Row()
              .width(80)
              .height(2)
              .backgroundColor(darken(this.themeColors.gradientEnd, 0.45))
              .borderRadius(1)
              .margin({ bottom: 6 })

            // 金手指触点（两排）
            Row({ space: 4 }) {
              ForEach([0, 1, 2, 3, 4, 5, 6, 7], (_: number) => {
                Column()
                  .width(5)
                  .height(8)
                  .backgroundColor(CONTACT_PIN_COLOR)
                  .borderRadius({ topLeft: 1, topRight: 1 })
                  .opacity(0.6)
              })
            }
            .justifyContent(FlexAlign.Center)

            // 底部弹簧暗示
            Row({ space: 8 }) {
              ForEach([0, 1, 2], (_: number) => {
                Column()
                  .width(12)
                  .height(3)
                  .backgroundColor(hexToRgba(darken(this.themeColors.gradientEnd, 0.3), 0.5))
                  .borderRadius(1)
              })
            }
            .justifyContent(FlexAlign.Center)
            .margin({ top: 6 })
          }
          .width(SLOT_INNER_WIDTH)
          .height(SLOT_INNER_HEIGHT)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)

          // 左上角防反插缺口
          Row()
            .width(10)
            .height(10)
            .backgroundColor(darken(this.themeColors.primary, 0.1))
            .borderRadius({ bottomRight: 5 })
            .position({ x: 0, y: 0 })
        }
        .width(SLOT_INNER_WIDTH)
        .height(SLOT_INNER_HEIGHT)
        .margin({ top: 16 })

        // 卡槽标签文字（模拟 DS 卡槽旁的 "SLOT-1" 印刷）
        Text('SLOT-1')
          .fontSize(8)
          .fontColor(hexToRgba(lighten(this.themeColors.primary, 0.2), 0.4))
          .fontFamily('monospace')
          .fontWeight(FontWeight.Bold)
          .letterSpacing(2)
          .margin({ top: 6, bottom: 8 })
      }
      .width(SLOT_WIDTH)
      .height(SLOT_HEIGHT)
      .backgroundColor(darken(this.themeColors.primary, 0.1))
      .borderRadius(8)
      .alignItems(HorizontalAlign.Center)
      // 外壳立体感
      .border({
        width: { top: 1, bottom: 1, left: 1, right: 1 },
        color: {
          top: hexToRgba(lighten(this.themeColors.primary, 0.15), 0.3),
          bottom: hexToRgba(darken(this.themeColors.primary, 0.2), 0.4),
          left: hexToRgba(lighten(this.themeColors.primary, 0.1), 0.2),
          right: hexToRgba(darken(this.themeColors.primary, 0.15), 0.3)
        }
      })
      .shadow({
        radius: 6,
        color: 'rgba(0, 0, 0, 0.3)',
        offsetX: 0,
        offsetY: 3
      })

      // 提示文字
      Text(this.title)
        .fontSize(FONT_SIZE_BODY)
        .fontColor(TEXT_PRIMARY)
        .fontWeight(FontWeight.Medium)
        .opacity(0.8)

      if (this.subtitle.length > 0) {
        Text(this.subtitle)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .textAlign(TextAlign.Center)
          .constraintSize({ maxWidth: 240 })
      }
    }
    .alignItems(HorizontalAlign.Center)
  }
}
