/**
 * melonDS HarmonyOS Port - 设置选项常量定义
 *
 * 本文件定义所有下拉选择器的选项常量。
 *
 * Requirements: 15.2 (Select type with dropdown component)
 */

import { SelectOption, ColorOption } from './SettingsTypes';
import { I18n } from '../utils/I18nManager';

// ============================================================================
// 通用设置选项（动态生成，支持 i18n）
// ============================================================================

export function getThemeOptions(): SelectOption[] {
  return [
    { value: 'light', label: I18n.t('opt_light') },
    { value: 'dark', label: I18n.t('opt_dark') },
    { value: 'system', label: I18n.t('opt_system') }
  ];
}

export function getDefaultTabOptions(): SelectOption[] {
  return [
    { value: 0, label: I18n.t('opt_recent_games') },
    { value: 1, label: I18n.t('opt_all_games') }
  ];
}

export function getGameListLayoutOptions(): SelectOption[] {
  return [
    { value: 'list', label: I18n.t('opt_list') },
    { value: 'grid', label: I18n.t('opt_grid') }
  ];
}

export function getFastForwardSpeedOptions(): SelectOption[] {
  return [
    { value: -1, label: I18n.t('opt_unlimited') },
    { value: 1.5, label: '1.5x' },
    { value: 2, label: '2x' },
    { value: 3, label: '3x' },
    { value: 4, label: '4x' },
    { value: 8, label: '8x' }
  ];
}

/** @deprecated Use getThemeOptions() */
export const THEME_OPTIONS: SelectOption[] = [
  { value: 'light', label: '浅色' },
  { value: 'dark', label: '深色' },
  { value: 'system', label: '跟随系统' }
];

/** @deprecated Use getDefaultTabOptions() */
export const DEFAULT_TAB_OPTIONS: SelectOption[] = [
  { value: 0, label: '最近的游戏' },
  { value: 1, label: '所有游戏' }
];

/** @deprecated Use getGameListLayoutOptions() */
export const GAME_LIST_LAYOUT_OPTIONS: SelectOption[] = [
  { value: 'list', label: '列表' },
  { value: 'grid', label: '网格' }
];

/** @deprecated Use getFastForwardSpeedOptions() */
export const FAST_FORWARD_SPEED_OPTIONS: SelectOption[] = [
  { value: -1, label: '无限制' },
  { value: 1.5, label: '1.5x' },
  { value: 2, label: '2x' },
  { value: 3, label: '3x' },
  { value: 4, label: '4x' },
  { value: 8, label: '8x' }
];

// ============================================================================
// ROM设置选项
// ============================================================================

/**
 * ROM图标过滤选项
 * 控制游戏列表中 ROM 图标的缩放算法
 * - none: 最近邻插值，保持像素风格的锐利边缘
 * - linear: 双线性插值，低质量平滑
 * - cubic: 三次插值，最高质量平滑（可能影响渲染速度）
 * Requirements: 2.3
 */
export const ROM_ICON_FILTERING_OPTIONS: SelectOption[] = [
  { value: 'none', label: '无' },
  { value: 'linear', label: '线性' },
  { value: 'cubic', label: '三次' }
];

export function getRomIconFilteringOptions(): SelectOption[] {
  return [
    { value: 'none', label: I18n.t('opt_none') },
    { value: 'linear', label: I18n.t('opt_linear') },
    { value: 'cubic', label: I18n.t('opt_cubic') }
  ];
}

/**
 * ROM缓存大小选项 (128MB * 2^n)
 * Requirements: 2.4
 */
export const ROM_CACHE_SIZE_OPTIONS: SelectOption[] = [
  { value: 0, label: '128 MB' },
  { value: 1, label: '256 MB' },
  { value: 2, label: '512 MB' },
  { value: 3, label: '1 GB' },
  { value: 4, label: '2 GB' },
  { value: 5, label: '4 GB' },
  { value: 6, label: '8 GB' }
];

// ============================================================================
// 存档设置选项
// ============================================================================

/**
 * 即时存档槽位数量选项
 */
export const SAVE_STATE_SLOT_COUNT_OPTIONS: SelectOption[] = [
  { value: 10, label: '10' },
  { value: 20, label: '20' },
  { value: 50, label: '50' },
  { value: 100, label: '100' }
];

// ============================================================================
// 固件设置选项
// ============================================================================

/**
 * 固件语言选项
 * Requirements: 5.3
 */
export const FIRMWARE_LANGUAGE_OPTIONS: SelectOption[] = [
  { value: 0, label: '日语' },
  { value: 1, label: '英语' },
  { value: 2, label: '法语' },
  { value: 3, label: '德语' },
  { value: 4, label: '意大利语' },
  { value: 5, label: '西班牙语' }
];

export function getFirmwareLanguageOptions(): SelectOption[] {
  return [
    { value: 0, label: I18n.t('opt_japanese') },
    { value: 1, label: I18n.t('opt_english') },
    { value: 2, label: I18n.t('opt_french') },
    { value: 3, label: I18n.t('opt_german') },
    { value: 4, label: I18n.t('opt_italian') },
    { value: 5, label: I18n.t('opt_spanish') }
  ];
}

/**
 * DS固件颜色选项 (16色)
 * Requirements: 5.4
 */
export const FIRMWARE_COLOR_OPTIONS: ColorOption[] = [
  { index: 0, color: '#828282', name: '灰色' },
  { index: 1, color: '#A52A2A', name: '棕色' },
  { index: 2, color: '#FF0000', name: '红色' },
  { index: 3, color: '#FF69B4', name: '粉色' },
  { index: 4, color: '#FFA500', name: '橙色' },
  { index: 5, color: '#FFFF00', name: '黄色' },
  { index: 6, color: '#90EE90', name: '浅绿' },
  { index: 7, color: '#008000', name: '绿色' },
  { index: 8, color: '#00008B', name: '深蓝' },
  { index: 9, color: '#ADD8E6', name: '浅蓝' },
  { index: 10, color: '#00BFFF', name: '天蓝' },
  { index: 11, color: '#0000FF', name: '蓝色' },
  { index: 12, color: '#191970', name: '午夜蓝' },
  { index: 13, color: '#800080', name: '紫色' },
  { index: 14, color: '#EE82EE', name: '紫罗兰' },
  { index: 15, color: '#FF00FF', name: '品红' }
];

const COLOR_KEYS: string[] = [
  'color_gray', 'color_brown', 'color_red', 'color_pink',
  'color_orange', 'color_yellow', 'color_light_green', 'color_green',
  'color_dark_blue', 'color_light_blue', 'color_sky_blue', 'color_blue',
  'color_midnight', 'color_purple', 'color_violet', 'color_magenta'
];

export function getFirmwareColorOptions(): ColorOption[] {
  return FIRMWARE_COLOR_OPTIONS.map((c: ColorOption): ColorOption => {
    const opt: ColorOption = { index: c.index, color: c.color, name: I18n.t(COLOR_KEYS[c.index]) };
    return opt;
  });
}

// ============================================================================
// 自定义BIOS设置选项
// ============================================================================

/**
 * 控制台类型选项
 * Requirements: 6.4
 */
export const CONSOLE_TYPE_OPTIONS: SelectOption[] = [
  { value: 'ds', label: 'DS' },
  { value: 'dsi', label: 'DSi (Experimental)' }
];

// ============================================================================
// 视频设置选项
// ============================================================================

/**
 * 渲染器选项
 * Requirements: 7.1
 */
export const VIDEO_RENDERER_OPTIONS: SelectOption[] = [
  { value: 'software', label: '软件渲染' },
  { value: 'opengl', label: 'OpenGL' }
];

export function getVideoRendererOptions(): SelectOption[] {
  return [
    { value: 'software', label: I18n.t('opt_software') },
    { value: 'opengl', label: 'OpenGL' }
  ];
}

/**
 * 内部分辨率选项
 * Requirements: 7.3
 */
export const VIDEO_RESOLUTION_OPTIONS: SelectOption[] = [
  { value: 1, label: '1x (256x192)' },
  { value: 2, label: '2x (512x384)' },
  { value: 3, label: '3x (768x576)' },
  { value: 4, label: '4x (1024x768)' },
  { value: 5, label: '5x (1280x960)' },
  { value: 6, label: '6x (1536x1152)' },
  { value: 7, label: '7x (1792x1344)' },
  { value: 8, label: '8x (2048x1536)' }
];

/**
 * 滤镜选项
 * Requirements: 7.6
 */
export const VIDEO_FILTERING_OPTIONS: SelectOption[] = [
  { value: 'none', label: '无' },
  { value: 'linear', label: '线性' },
  { value: '2xbr', label: '2xBR' },
  { value: 'hq2x', label: 'HQ2X' },
  { value: 'hq4x', label: 'HQ4X' },
  { value: 'quilez', label: 'Quilez' },
  { value: 'lcd', label: 'LCD' }
];

export function getVideoFilteringOptions(): SelectOption[] {
  return [
    { value: 'none', label: I18n.t('opt_none') },
    { value: 'linear', label: I18n.t('opt_linear') },
    { value: '2xbr', label: '2xBR' },
    { value: 'hq2x', label: 'HQ2X' },
    { value: 'hq4x', label: 'HQ4X' },
    { value: 'quilez', label: 'Quilez' },
    { value: 'lcd', label: 'LCD' }
  ];
}

/**
 * FPS计数器位置选项
 * Requirements: 7.7
 */
export const FPS_COUNTER_POSITION_OPTIONS: SelectOption[] = [
  { value: 'hidden', label: '隐藏' },
  { value: 'top_left', label: '左上' },
  { value: 'top_center', label: '上中' },
  { value: 'top_right', label: '右上' },
  { value: 'bottom_left', label: '左下' },
  { value: 'bottom_center', label: '下中' },
  { value: 'bottom_right', label: '右下' }
];

export function getFpsCounterPositionOptions(): SelectOption[] {
  return [
    { value: 'hidden', label: I18n.t('opt_hidden') },
    { value: 'top_left', label: I18n.t('opt_top_left') },
    { value: 'top_center', label: I18n.t('opt_top_center') },
    { value: 'top_right', label: I18n.t('opt_top_right') },
    { value: 'bottom_left', label: I18n.t('opt_bottom_left') },
    { value: 'bottom_center', label: I18n.t('opt_bottom_center') },
    { value: 'bottom_right', label: I18n.t('opt_bottom_right') }
  ];
}

/**
 * DSi相机源选项
 * Requirements: 7.8
 */
export const DSI_CAMERA_SOURCE_OPTIONS: SelectOption[] = [
  { value: 'black', label: '黑屏' },
  { value: 'physical_cameras', label: '物理相机' },
  { value: 'static_image', label: '静态图片' }
];

export function getDsiCameraSourceOptions(): SelectOption[] {
  return [
    { value: 'black', label: I18n.t('opt_black_screen') },
    { value: 'physical_cameras', label: I18n.t('opt_physical_camera') },
    { value: 'static_image', label: I18n.t('opt_static_image') }
  ];
}

// ============================================================================
// 音频设置选项
// ============================================================================

/**
 * 音频插值选项（音频质量）
 * 控制 NDS SPU 采样点之间的平滑算法，影响音频输出质量
 * Requirements: 8.3
 */
export const AUDIO_INTERPOLATION_OPTIONS: SelectOption[] = [
  { value: 'none', label: '原始（经典）' },
  { value: 'linear', label: '平滑（线性）' },
  { value: 'cosine', label: '平滑（余弦）' },
  { value: 'cubic', label: '高质量（三次）' }
];

export function getAudioInterpolationOptions(): SelectOption[] {
  return [
    { value: 'none', label: I18n.t('opt_original') },
    { value: 'linear', label: I18n.t('opt_smooth_linear') },
    { value: 'cosine', label: I18n.t('opt_smooth_cosine') },
    { value: 'cubic', label: I18n.t('opt_hq_cubic') }
  ];
}

/**
 * 音频比特率选项
 * Requirements: 8.4
 */
export const AUDIO_BITRATE_OPTIONS: SelectOption[] = [
  { value: 'auto', label: '自动' },
  { value: 'bit10', label: '10-bit' },
  { value: 'bit16', label: '16-bit' }
];

export function getAudioBitrateOptions(): SelectOption[] {
  return [
    { value: 'auto', label: I18n.t('opt_auto') },
    { value: 'bit10', label: '10-bit' },
    { value: 'bit16', label: '16-bit' }
  ];
}

/**
 * 音频延迟选项
 * Requirements: 8.7
 */
export const AUDIO_LATENCY_OPTIONS: SelectOption[] = [
  { value: 'low', label: '低' },
  { value: 'medium', label: '中' },
  { value: 'high', label: '高' }
];

export function getAudioLatencyOptions(): SelectOption[] {
  return [
    { value: 'low', label: I18n.t('opt_low') },
    { value: 'medium', label: I18n.t('opt_medium') },
    { value: 'high', label: I18n.t('opt_high') }
  ];
}

/**
 * 麦克风源选项
 * Requirements: 8.8
 */
export const MIC_SOURCE_OPTIONS: SelectOption[] = [
  { value: 'none', label: '无' },
  { value: 'blow', label: '吹气模拟' },
  { value: 'device', label: '设备麦克风' }
];

export function getMicSourceOptions(): SelectOption[] {
  return [
    { value: 'none', label: I18n.t('opt_none') },
    { value: 'blow', label: I18n.t('opt_blow') },
    { value: 'device', label: I18n.t('opt_device_mic') }
  ];
}

// ============================================================================
// 输入设置选项
// ============================================================================

/**
 * 触屏按键行为选项
 * Requirements: 9.3
 */
export const SOFT_INPUT_BEHAVIOUR_OPTIONS: SelectOption[] = [
  { value: 'always_visible', label: '始终显示' },
  { value: 'hide_system_buttons_when_controller_connected', label: '连接手柄时隐藏系统按钮' },
  { value: 'hide_assigned_when_controller_connected', label: '连接手柄时隐藏已映射按钮' },
  { value: 'always_invisible', label: '始终隐藏' }
];

export function getSoftInputBehaviourOptions(): SelectOption[] {
  return [
    { value: 'always_visible', label: I18n.t('opt_always_visible') },
    { value: 'hide_system_buttons_when_controller_connected', label: I18n.t('opt_hide_sys_btn') },
    { value: 'hide_assigned_when_controller_connected', label: I18n.t('opt_hide_mapped') },
    { value: 'always_invisible', label: I18n.t('opt_always_hidden') }
  ];
}

/** 语言选项 */
export function getLanguageOptions(): SelectOption[] {
  return [
    { value: 'zh', label: I18n.t('lang_zh') },
    { value: 'en', label: I18n.t('lang_en') }
  ];
}

// ============================================================================
// 辅助函数
// ============================================================================

/**
 * 根据值查找选项索引
 * @param options 选项数组
 * @param value 要查找的值
 * @returns 选项索引，如果未找到则返回 -1
 */
export function findOptionIndex(options: SelectOption[], value: string | number): number {
  return options.findIndex(option => option.value === value);
}

/**
 * 根据索引获取选项值
 * @param options 选项数组
 * @param index 选项索引
 * @returns 选项值，如果索引无效则返回 undefined
 */
export function getOptionValue(options: SelectOption[], index: number): string | number | undefined {
  if (index >= 0 && index < options.length) {
    return options[index].value;
  }
  return undefined;
}

/**
 * 根据值获取选项标签
 * @param options 选项数组
 * @param value 选项值
 * @returns 选项标签，如果未找到则返回空字符串
 */
export function getOptionLabel(options: SelectOption[], value: string | number): string {
  const option = options.find(opt => opt.value === value);
  return option?.label ?? '';
}

/**
 * 根据索引获取颜色选项
 * @param index 颜色索引
 * @returns 颜色选项，如果索引无效则返回 undefined
 */
export function getColorOption(index: number): ColorOption | undefined {
  return FIRMWARE_COLOR_OPTIONS.find(color => color.index === index);
}

/**
 * 将ROM缓存大小索引转换为字节数
 * @param index 缓存大小索引 (0-6)
 * @returns 字节数
 */
export function romCacheSizeToBytes(index: number): number {
  // 128MB * 2^index
  return 128 * 1024 * 1024 * Math.pow(2, index);
}

/**
 * 格式化字节数为可读字符串
 * @param bytes 字节数
 * @returns 格式化后的字符串
 */
export function formatBytes(bytes: number): string {
  if (bytes < 1024) {
    return `${bytes} B`;
  } else if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)} KB`;
  } else if (bytes < 1024 * 1024 * 1024) {
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  } else {
    return `${(bytes / (1024 * 1024 * 1024)).toFixed(1)} GB`;
  }
}
