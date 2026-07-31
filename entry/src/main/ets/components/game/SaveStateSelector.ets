/**
 * SaveStateSelector - 存档槽位选择器组件
 *
 * 允许用户选择具体的存档槽位进行保存或加载。
 * 使用 Stack 叠加层实现半透明背景弹窗（与 PauseMenu 一致）。
 * 显示 100 个槽位（0-99），已有存档显示时间戳，空槽位显示"空"标识。
 * 支持主题颜色适配。
 *
 * Requirements: 6.1, 6.2, 6.3, 6.4, 6.5
 */

import { SaveStateSlot } from '../../types/SaveStateTypes'
import { NDSThemeColors } from '../../types/ThemeTypes';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { fileUri } from '@kit.CoreFileKit';
import {
  DIALOG_BORDER_RADIUS,
  DIALOG_PADDING,
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC
} from '../../types/UIConstants';

import { I18n } from '../../utils/I18nManager';

/**
 * 将文件绝对路径转换为 Image 组件可用的 file:// URI
 * Download 目录路径需要 file://docs 前缀，沙箱路径使用 fileUri.getUriFromPath()
 */
function toImageUri(path: string): string {
  if (!path) return '';
  try {
    if (path.startsWith('/storage/Users/')) {
      return 'file://docs' + path;
    }
    return fileUri.getUriFromPath(path);
  } catch (_e) {
    return path;
  }
}

/** 格式化时间戳为可读日期时间字符串 */
function formatTimestamp(timestamp: number): string {
  const date = new Date(timestamp)
  const year = date.getFullYear()
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  const hours = String(date.getHours()).padStart(2, '0')
  const minutes = String(date.getMinutes()).padStart(2, '0')
  const seconds = String(date.getSeconds()).padStart(2, '0')
  return `${year}-${month}-${day} ${hours}:${minutes}:${seconds}`
}

@Component
export struct SaveStateSelector {
  @Prop mode: string = 'save'
  @Prop slots: SaveStateSlot[] = []
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };
  onSlotSelected: (slot: SaveStateSlot) => void = () => {}
  onDismiss: () => void = () => {}

  /** 根据主题颜色生成对话框背景色 */
  private getDialogBgColor(): string {
    return '#E6' + this.themeColors.gradientEnd.slice(1); // E6 = 90% 不透明度
  }

  /** 根据主题颜色生成列表项背景色 */
  private getListItemBgColor(): string {
    return '#40' + this.themeColors.primary.slice(1); // 40 = 25% 不透明度
  }

  build() {
    Stack() {
      // 半透明背景遮罩，点击触发 onDismiss
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.BACK);
          this.onDismiss()
        })
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))

      // 居中卡片
      Column() {
        // 标题：根据 mode 显示
        Text(this.mode === 'save' ? I18n.t('save_state') : I18n.t('load_state'))
          .fontSize(FONT_SIZE_DIALOG_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)
          .margin({ bottom: 16 })

        // 槽位列表
        List() {
          ForEach(this.slots, (slot: SaveStateSlot) => {
            ListItem() {
              Row() {
                // 截图缩略图 (如果有)
                if (slot.exists && slot.screenshotPath !== undefined && slot.screenshotPath !== '') {
                  Image(toImageUri(slot.screenshotPath))
                    .width(80)
                    .height(30)
                    .objectFit(ImageFit.Contain)
                    .margin({ right: 12 })
                }

                Column() {
                  Text(I18n.tf1('slot_fmt', 'index', slot.index))
                    .fontSize(FONT_SIZE_SETTING_TITLE)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(TEXT_PRIMARY)

                  if (slot.exists && slot.timestamp !== undefined) {
                    Text(formatTimestamp(slot.timestamp))
                      .fontSize(FONT_SIZE_SETTING_DESC)
                      .fontColor(TEXT_SECONDARY)
                      .margin({ top: 2 })
                  } else {
                    Text(I18n.t('empty'))
                      .fontSize(FONT_SIZE_SETTING_DESC)
                      .fontColor(TEXT_DISABLED)
                      .margin({ top: 2 })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .height(56)
              .padding({ left: 12, right: 12 })
              .backgroundColor(this.getListItemBgColor())
              .onFocus(() => {
                SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
              })
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
                this.onSlotSelected(slot)
              })
            }
            .margin({ bottom: 6 })
          })
        }
        .width('100%')
        .divider({ strokeWidth: 0 })
        .scrollBar(BarState.Off)
      }
      .width(320)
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
