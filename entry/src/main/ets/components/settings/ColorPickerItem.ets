/**
 * melonDS HarmonyOS Port - 颜色选择设置项组件
 *
 * 可复用的颜色选择类型设置项组件，支持预定义颜色列表选择。
 * 使用弹窗方式展示颜色选择网格。
 *
 * Requirements: 15.8 (Color picker type with color selection dialog)
 */

import { ColorOption } from '../../types/SettingsTypes';
import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_WARNING,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  FONT_SIZE_BODY,
  TITLE_BAR_BUTTON_BG,
  DIALOG_CLOSE_BUTTON_SIZE, DIALOG_CLOSE_BUTTON_HEIGHT, DIALOG_CLOSE_BUTTON_RADIUS,
  OPACITY_DISABLED,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
} from '../../types/UIConstants';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';

/**
 * 颜色选择设置项组件
 */
@Component
export struct ColorPickerItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前选中的颜色索引 */
  @Prop selectedColorIndex: number = 0;
  /** 可选颜色列表 */
  @Prop colors: ColorOption[] = [];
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
  /** 选择回调（返回选中的颜色索引） */
  onSelect: (colorIndex: number) => void = () => {};

  /** 控制弹窗显示 */
  @State private showDialog: boolean = false;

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

        // 显示当前选中的颜色名称
        if (this.colors.length > 0) {
          Text(this.getSelectedColorName())
            .fontSize(FONT_SIZE_MIN)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 4 })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // 显示当前选中的颜色预览
      Circle()
        .width(24)
        .height(24)
        .fill(this.getSelectedColor())
        .stroke('rgba(255, 255, 255, 0.3)')
        .strokeWidth(1)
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
        this.showDialog = true;
      }
    })
    .bindSheet($$this.showDialog, this.ColorPickerDialog(), {
      height: SheetSize.FIT_CONTENT,
      showClose: false,
      backgroundColor: Color.Transparent,
      onDisappear: () => {
        this.showDialog = false;
      }
    })
  }

  /**
   * 颜色选择弹窗内容
   */
  @Builder
  private ColorPickerDialog() {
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

      // 颜色网格 (4列)
      Grid() {
        ForEach(this.colors, (color: ColorOption) => {
          GridItem() {
            Column() {
              Stack() {
                Circle()
                  .width(40)
                  .height(40)
                  .fill(color.color)
                  .stroke(this.selectedColorIndex === color.index ?
                    '#4A8080' :
                    'rgba(255, 255, 255, 0.3)')
                  .strokeWidth(this.selectedColorIndex === color.index ? 3 : 1)

                if (this.selectedColorIndex === color.index) {
                  SymbolGlyph($r('sys.symbol.checkmark'))
                    .fontSize(FONT_SIZE_SETTING_TITLE)
                    .fontColor([Color.White])
                }
              }

              Text(color.name)
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_SECONDARY)
                .margin({ top: 4 })
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding(8)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.SELECT);
              this.onSelect(color.index);
              this.showDialog = false;
            })
          }
        })
      }
      .columnsTemplate('1fr 1fr 1fr 1fr')
      .rowsGap(8)
      .columnsGap(8)
      .padding(16)
      .width('100%')
    }
    .width('100%')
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
   * 获取当前选中的颜色值
   */
  private getSelectedColor(): string {
    const color = this.colors.find(c => c.index === this.selectedColorIndex);
    return color?.color ?? '#808080';
  }

  /**
   * 获取当前选中的颜色名称
   */
  private getSelectedColorName(): string {
    const color = this.colors.find(c => c.index === this.selectedColorIndex);
    return color?.name ?? '';
  }
}
