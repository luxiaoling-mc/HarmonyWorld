/**
 * melonDS HarmonyOS Port - 文件选择设置项组件
 *
 * 可复用的文件选择类型设置项组件，支持指定文件类型过滤。
 * 使用 @ohos.file.picker 实现文件选择功能。
 *
 * Requirements: 15.7 (File picker type with file picker integration)
 */

import { picker } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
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
  OPACITY_DISABLED
} from '../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';

/**
 * 文件选择设置项组件
 */
@Component
export struct FilePickerItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前选中的文件路径 */
  @Prop currentFile: string = '';
  /** 允许的文件后缀名列表（如 ['.jpg', '.png']） */
  @Prop fileSuffixes: string[] = [];
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 选择回调（返回选中的文件路径） */
  onSelect: (path: string) => void = () => {};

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

        // 显示当前选中的文件
        if (this.currentFile.length > 0) {
          Text(this.getFileName(this.currentFile))
            .fontSize(FONT_SIZE_MIN)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 4 })
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.doc'))
        .fontSize(20)
        .fontColor(this.disabled ? [TEXT_DISABLED] : [TEXT_PRIMARY])
        .margin({ left: 12 })

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(FONT_SIZE_SETTING_TITLE)
        .fontColor([TEXT_SECONDARY])
        .margin({ left: 4 })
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
        this.openFilePicker();
      }
    })
  }

  /**
   * 打开文件选择器
   */
  private openFilePicker(): void {
    try {
      const documentPicker = new picker.DocumentViewPicker();
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.selectMode = picker.DocumentSelectMode.FILE;

      // 设置文件类型过滤
      if (this.fileSuffixes.length > 0) {
        options.fileSuffixFilters = this.fileSuffixes;
      }

      documentPicker.select(options).then((result: string[]) => {
        if (result && result.length > 0) {
          this.onSelect(result[0]);
        }
      }).catch((err: BusinessError) => {
        console.error(`FilePickerItem: Failed to select file, code: ${err.code}, message: ${err.message}`);
      });
    } catch (error) {
      const err = error as BusinessError;
      console.error(`FilePickerItem: Error opening picker, code: ${err.code}, message: ${err.message}`);
    }
  }

  /**
   * 从路径中提取文件名
   */
  private getFileName(path: string): string {
    if (!path) {
      return '';
    }
    const parts = path.split('/');
    return parts[parts.length - 1] || path;
  }
}
