/**
 * melonDS HarmonyOS Port - 目录选择设置项组件
 *
 * 可复用的目录选择类型设置项组件，支持单选和多选目录。
 * 使用 @ohos.file.picker 实现目录选择功能。
 *
 * 鸿蒙 DocumentSelectMode.FOLDER 仅在 2in1 设备上生效，手机上无效果
 * （官方文档："该参数在2in1设备中可正常使用，在其他设备中无效果"）。
 * 因此采用 FILE 模式：让用户选择目标目录中的任意文件，
 * 再从文件路径中提取其所在目录。
 *
 * Requirements: 15.6 (Directory picker type with file picker integration)
 */

import { picker, fileUri, fileShare } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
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
 * 目录选择设置项组件
 */
@Component
export struct DirectoryPickerItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前选中的路径（单选时使用） */
  @Prop currentPath: string = '';
  /** 当前选中的路径列表（多选时使用） */
  @Prop currentPaths: string[] = [];
  /** 是否支持多选 */
  @Prop multiSelect: boolean = false;
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 选择回调（返回选中的路径数组） */
  onSelect: (paths: string[]) => void = () => {};
