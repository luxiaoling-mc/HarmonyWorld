/**
 * SaveStateDetailDialog - 存档详情弹窗
 *
 * 点击存档列表封面图后弹出，参考 ppsspp 排版布局：
 * - 顶部：标题行（槽位编号 + 时间 + 大小信息）
 * - 中间：预览大图
 * - 底部：四个操作按钮（保存存档、载入存档、删除存档、返回）
 *   横屏时一排两个按钮，分两行显示
 *
 * 按钮样式与暂停菜单保持一致（背景色 rgba(0,0,0,0.25)、无圆角）
 * 时间/大小信息格式与暂停菜单保持一致
 */

import { SaveStateSlot } from '../../types/SaveStateTypes';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { fileUri } from '@kit.CoreFileKit';
import {
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_DANGER,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_BODY,
  FONT_SIZE_MIN,
  WIDE_SCREEN_BREAKPOINT,
  ICON_SIZE_DIALOG_BUTTON,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

/** 将文件绝对路径转换为 Image 组件可用的 file:// URI */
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

/** 格式化时间戳（与 PauseMenu 一致） */
function formatTimestamp(timestamp: number): string {
  const date = new Date(timestamp);
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  const hours = String(date.getHours()).padStart(2, '0');
  const minutes = String(date.getMinutes()).padStart(2, '0');
  return `${year}-${month}-${day} ${hours}:${minutes}`;
}

/** 格式化文件大小（与 PauseMenu 一致） */
function formatFileSize(bytes: number): string {
  if (bytes >= 1024 * 1024) {
    return `${Math.floor(bytes / (1024 * 1024))}MB`;
  } else if (bytes >= 1024) {
    return `${Math.floor(bytes / 1024)}KB`;
  }
  return `${bytes}B`;
}

@Component
export struct SaveStateDetailDialog {
  @Prop slot: SaveStateSlot = { index: 0, exists: false };
  @Prop screenWidth: number = 0;
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };

  onSave: (slot: SaveStateSlot) => void = () => {};
  onLoad: (slot: SaveStateSlot) => void = () => {};
  onDelete: (slot: SaveStateSlot) => void = () => {};
  onDismiss: () => void = () => {};

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  private isWideScreen(): boolean {
    return this.screenWidth >= WIDE_SCREEN_BREAKPOINT;
  }

  build() {
    Stack() {
      // 半透明遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.BACK);
          this.onDismiss();
        })
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))

      // 弹窗卡片
      Column() {
        // ---- 顶部标题区域 ----
        Column() {
          Text(I18n.tf1('slot_fmt', 'index', this.slot.index))
            .fontSize(FONT_SIZE_DIALOG_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)

          // 时间 + 大小信息，格式与 PauseMenu 一致: "2025-01-01 12:00（1MB）"
          if (this.slot.exists && this.slot.timestamp !== undefined) {
            Text(formatTimestamp(this.slot.timestamp) +
              ((this.slot.fileSize !== undefined && this.slot.fileSize > 0)
                ? `（${formatFileSize(this.slot.fileSize)}）` : ''))
              .fontSize(FONT_SIZE_MIN)
              .fontColor(TEXT_SECONDARY)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.None })
              .margin({ top: 4 })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 20, bottom: 12 })

        // ---- 中间预览大图 ----
        if (this.slot.exists && this.slot.screenshotPath !== undefined
          && this.slot.screenshotPath !== '') {
          Image(toImageUri(this.slot.screenshotPath))
            .width('100%')
            .aspectRatio(8 / 3)
            .objectFit(ImageFit.Contain)
            .backgroundColor('rgba(0, 0, 0, 0.3)')
        } else {
          // 空槽位占位
          Column() {
            Text(CupertinoIcons.doc)
              .fontFamily('CupertinoIcons')
              .fontSize(48)
              .fontColor(TEXT_DISABLED)
            Text(I18n.t('no_preview'))
              .fontSize(FONT_SIZE_MIN)
              .fontColor(TEXT_DISABLED)
              .margin({ top: 8 })
          }
          .width('100%')
          .aspectRatio(8 / 3)
          .backgroundColor('rgba(0, 0, 0, 0.2)')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        }

        // ---- 底部按钮区域 ----
        if (this.isWideScreen()) {
          this.buildWideButtons()
        } else {
          this.buildNarrowButtons()
        }
      }
      .width('85%')
      .constraintSize({ maxWidth: 420 })
      .padding({ left: 16, right: 16, bottom: 8 })
      .borderRadius(16)
      .clip(true)
      .linearGradient({
        angle: 180,
        colors: [
          [this.hexToNumber(this.themeColors.gradientStart), 0.0],
          [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
          [this.hexToNumber(this.themeColors.accent), 1.0]
        ]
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

  // 横屏：一排两个按钮，分两行
  @Builder
  buildWideButtons() {
    Column() {
      Row() {
        this.buildButton(I18n.t('save_state'), CupertinoIcons.square_and_arrow_down,
          TEXT_PRIMARY, () => this.onSave(this.slot))
        this.buildButton(I18n.t('load_state'), CupertinoIcons.square_and_arrow_up,
          this.slot.exists ? TEXT_PRIMARY : TEXT_DISABLED,
          () => { if (this.slot.exists) this.onLoad(this.slot) })
      }
      .width('100%')

      Row() {
        this.buildButton(I18n.t('delete_state'), CupertinoIcons.trash,
          this.slot.exists ? TEXT_DANGER : TEXT_DISABLED,
          () => { if (this.slot.exists) this.onDelete(this.slot) })
        this.buildButton(I18n.t('back'), CupertinoIcons.back,
          TEXT_PRIMARY, () => this.onDismiss())
      }
      .width('100%')
    }
    .width('100%')
    .margin({ top: 12 })
  }

  // 竖屏：一列四个按钮
  @Builder
  buildNarrowButtons() {
    Column() {
      this.buildFullWidthButton(I18n.t('save_state'), CupertinoIcons.square_and_arrow_down,
        TEXT_PRIMARY, () => this.onSave(this.slot))

      if (this.slot.exists) {
        this.buildFullWidthButton(I18n.t('load_state'), CupertinoIcons.square_and_arrow_up,
          TEXT_PRIMARY, () => this.onLoad(this.slot))
      }

      if (this.slot.exists) {
        this.buildFullWidthButton(I18n.t('delete_state'), CupertinoIcons.trash,
          TEXT_DANGER, () => this.onDelete(this.slot))
      }

      this.buildFullWidthButton(I18n.t('back'), CupertinoIcons.back,
        TEXT_PRIMARY, () => this.onDismiss())
    }
    .width('100%')
    .margin({ top: 12 })
  }

  // 横屏按钮：各占一半宽度，与暂停菜单按钮样式一致
  @Builder
  buildButton(label: string, icon: string, textColor: string, action: () => void) {
    Row() {
      Text(icon)
        .fontFamily('CupertinoIcons')
        .fontSize(ICON_SIZE_DIALOG_BUTTON)
        .fontColor(textColor)
        .width(32)
        .textAlign(TextAlign.Center)

      Text(label)
        .fontSize(FONT_SIZE_BODY)
        .fontWeight(FontWeight.Medium)
        .fontColor(textColor)
        .margin({ left: 10 })
    }
    .layoutWeight(1)
    .height(48)
    .padding({ left: 8, right: 12 })
    .backgroundColor('rgba(0, 0, 0, 0.25)')
    .borderRadius(DSI_BUTTON_RADIUS)
    .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
    .margin({ bottom: 3, right: 3 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
      action();
    })
  }

  // 竖屏按钮：全宽，与暂停菜单按钮样式一致
  @Builder
  buildFullWidthButton(label: string, icon: string, textColor: string, action: () => void) {
    Row() {
      Text(icon)
        .fontFamily('CupertinoIcons')
        .fontSize(ICON_SIZE_DIALOG_BUTTON)
        .fontColor(textColor)
        .width(32)
        .textAlign(TextAlign.Center)

      Text(label)
        .fontSize(FONT_SIZE_BODY)
        .fontWeight(FontWeight.Medium)
        .fontColor(textColor)
        .margin({ left: 10 })
    }
    .width('100%')
    .height(48)
    .padding({ left: 8, right: 12 })
    .backgroundColor('rgba(0, 0, 0, 0.25)')
    .borderRadius(DSI_BUTTON_RADIUS)
    .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
    .margin({ bottom: 3 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
      action();
    })
  }
}
