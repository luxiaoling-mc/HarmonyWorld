/**
 * RewindSelector - 倒带快照选择器组件
 *
 * 对齐 Android RewindSaveStateAdapter + EmulatorActivity.openRewindWindow()
 * 显示可用的倒带快照列表，用户选择后恢复到对应时间点。
 * 使用水平滚动列表展示截图缩略图和时间标签。
 *
 * Requirements: 对齐 Android 倒带 UI
 */

import { RewindState } from '../../types/MelonDSNative';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { image } from '@kit.ImageKit';
import {
  DIALOG_BORDER_RADIUS,
  DIALOG_PADDING,
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_SETTING_DESC
} from '../../types/UIConstants';

import { I18n } from '../../utils/I18nManager';

/**
 * 格式化时间差为可读字符串
 * 对齐 Android RewindWindow.getDeltaFromEmulationTimeToRewindState
 */
function formatTimeDelta(deltaMs: number): string {
  const totalSeconds = Math.floor(deltaMs / 1000);
  if (totalSeconds < 60) {
    return I18n.tf1('seconds_ago_fmt', 'seconds', totalSeconds);
  }
  const minutes = Math.floor(totalSeconds / 60);
  const seconds = totalSeconds % 60;
  return I18n.tf2('minutes_seconds_ago_fmt', 'm', minutes, 's', seconds);
}

@Component
export struct RewindSelector {
  @Prop states: RewindState[] = [];
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };
  onStateSelected: (index: number) => void = () => {};
  onDismiss: () => void = () => {};

  // 截图 PixelMap 缓存
  @State private pixelMaps: Map<number, image.PixelMap> = new Map();

  private getDialogBgColor(): string {
    return '#E6' + this.themeColors.gradientEnd.slice(1);
  }

  private getListItemBgColor(): string {
    return '#40' + this.themeColors.primary.slice(1);
  }

  aboutToAppear(): void {
    // 将 ArrayBuffer 截图数据转换为 PixelMap
    for (const state of this.states) {
      if (state.screenshot && state.screenshot.byteLength > 0) {
        this.createPixelMapFromBuffer(state.index, state.screenshot);
      }
    }
  }

  aboutToDisappear(): void {
    // 释放 PixelMap 资源
    for (const pm of this.pixelMaps.values()) {
      pm.release();
    }
    this.pixelMaps.clear();
  }

  /**
   * 从 RGBA ArrayBuffer 创建 PixelMap
   * 截图格式: 256x384 BGRA (上屏256x192 + 下屏256x192)
   * 只取上屏部分作为缩略图
   */
  private createPixelMapFromBuffer(index: number, buffer: ArrayBuffer): void {
    try {
      // 只取上屏 (256x192) 作为缩略图
      const topScreenSize = 256 * 192 * 4;
      const topBuffer = buffer.slice(0, topScreenSize);

      const opts: image.InitializationOptions = {
        size: { width: 256, height: 192 },
        pixelFormat: image.PixelMapFormat.BGRA_8888,
        alphaType: image.AlphaType.OPAQUE
      };

      image.createPixelMap(topBuffer, opts).then((pixelMap: image.PixelMap) => {
        this.pixelMaps.set(index, pixelMap);
        // 触发 UI 刷新
        this.pixelMaps = new Map(this.pixelMaps);
      }).catch(() => {
        // 忽略创建失败
      });
    } catch (_e) {
      // 忽略
    }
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

      // 居中卡片
      Column() {
        // 标题
        Text(I18n.t('rewind'))
          .fontSize(FONT_SIZE_DIALOG_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)
          .margin({ bottom: 12 })

        if (this.states.length === 0) {
          Text(I18n.t('no_rewind_states'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 16, bottom: 16 })
        } else {
          Text(I18n.t('select_rewind_point'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .margin({ bottom: 12 })

          // 水平滚动的快照列表
          List() {
            ForEach(this.states, (state: RewindState) => {
              ListItem() {
                Column() {
                  // 截图缩略图
                  if (this.pixelMaps.has(state.index)) {
                    Image(this.pixelMaps.get(state.index))
                      .width(128)
                      .height(96)
                      .objectFit(ImageFit.Contain)
                      .borderRadius(4)
                  } else {
                    // 无截图时显示占位
                    Column() {
                      Text('🎮')
                        .fontSize(24)
                    }
                    .width(128)
                    .height(96)
                    .justifyContent(FlexAlign.Center)
                    .backgroundColor('#20FFFFFF')
                    .borderRadius(4)
                  }

                  // 时间标签
                  Text(formatTimeDelta(state.timeDelta))
                    .fontSize(FONT_SIZE_SETTING_DESC)
                    .fontColor(TEXT_PRIMARY)
                    .fontWeight(FontWeight.Medium)
                    .margin({ top: 6 })
                }
                .padding(8)
                .backgroundColor(this.getListItemBgColor())
                .borderRadius(8)
                .onClick(() => {
                  SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
                  this.onStateSelected(state.index);
                })
              }
              .margin({ right: 8 })
            })
          }
          .listDirection(Axis.Horizontal)
          .width('100%')
          .height(160)
          .scrollBar(BarState.Off)
        }
      }
      .width('90%')
      .constraintSize({ maxWidth: 500 })
      .padding(DIALOG_PADDING)
      .backgroundColor(this.getDialogBgColor())
      .borderRadius(DIALOG_BORDER_RADIUS)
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
