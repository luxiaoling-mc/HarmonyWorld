/**
 * melonDS HarmonyOS Port - 设置类型定义
 *
 * 本文件定义设置系统的核心类型，包括设置值类型、设置项类型、设置分类等。
 *
 * Requirements: 15.1-15.13
 */

// ============================================================================
// 基础类型定义
// ============================================================================

/**
 * 设置值类型
 * 支持布尔值、数字、字符串和字符串数组
 */
export type SettingValue = boolean | number | string | string[];

/**
 * 设置项类型枚举
 */
export enum SettingType {
  /** 布尔类型 (开关) */
  BOOLEAN = 'boolean',
  /** 数字类型 (滑块、选择器索引) */
  NUMBER = 'number',
  /** 字符串类型 (文本输入、选择器值) */
  STRING = 'string',
  /** 数组类型 (多选目录等) */
  ARRAY = 'array'
}

/**
 * 设置分类枚举
 */
export enum SettingsCategory {
  /** 通用设置 */
  GENERAL = 'general',
  /** ROM设置 */
  ROMS = 'roms',
  /** 存档设置 */
  SAVE_FILES = 'save_files',
  /** 系统设置 */
  SYSTEM = 'system',
  /** 固件设置 */
  FIRMWARE = 'firmware',
  /** 自定义BIOS设置 */
  CUSTOM_BIOS = 'custom_bios',
  /** 视频设置 */
  VIDEO = 'video',
  /** 音频设置 */
  AUDIO = 'audio',
  /** 输入设置 */
  INPUT = 'input',
  /** RetroAchievements设置 */
  RETRO_ACHIEVEMENTS = 'retro_achievements',
  /** 金手指设置 */
  CHEATS = 'cheats'
}

// ============================================================================
// 设置项定义接口
// ============================================================================

/**
 * 设置项定义接口
 */
export interface SettingDefinition {
  /** 设置键名 */
  key: string;
  /** 设置类型 */
  type: SettingType;
  /** 默认值 */
  defaultValue: SettingValue;
  /** 所属分类 */
  category: SettingsCategory;
  /** 是否需要重启生效 */
  requiresRestart?: boolean;
  /** 依赖的父设置键名 */
  dependsOn?: string;
  /** 值验证函数 */
  validator?: (value: SettingValue) => boolean;
}

/**
 * 下拉选项接口
 */
export interface SelectOption {
  /** 选项值 */
  value: string | number;
  /** 显示标签 */
  label: string;
}

/**
 * 颜色选项接口
 */
export interface ColorOption {
  /** 颜色索引 */
  index: number;
  /** 颜色值 (十六进制) */
  color: string;
  /** 颜色名称 */
  name: string;
}

/**
 * 设置分类信息接口
 */
export interface SettingsCategoryInfo {
  /** 分类键名 */
  key: string;
  /** 显示标题 */
  title: string;
  /** 图标资源 */
  icon: Resource;
  /** 路由路径 */
  route: string;
}

// ============================================================================
// 设置存储相关
// ============================================================================

/**
 * 设置存储模式名称
 */
export const PREFERENCES_NAME: string = 'melonds_settings';

/**
 * Schema版本键名
 */
export const SCHEMA_VERSION_KEY: string = '_schema_version';

/**
 * 当前Schema版本
 */
export const CURRENT_SCHEMA_VERSION: number = 1;

/**
 * 设置Schema接口
 */
export interface SettingsSchema {
  /** Schema版本 */
  version: number;
  /** 设置定义映射 */
  settings: Record<string, SettingDefinition>;
}

// ============================================================================
// 完整设置定义表
// ============================================================================

/**
 * 所有设置项的定义
 */
export const SETTINGS_DEFINITIONS: Record<string, SettingDefinition> = {
  // === 通用设置 ===
  'theme': {
    key: 'theme',
    type: SettingType.STRING,
    defaultValue: 'system',
    category: SettingsCategory.GENERAL
  },
  'nds_theme': {
    key: 'nds_theme',
    type: SettingType.STRING,
    defaultValue: 'platinum_silver',
    category: SettingsCategory.GENERAL
  },
  'fast_forward_speed': {
    key: 'fast_forward_speed',
    type: SettingType.NUMBER,
    defaultValue: -1,
    category: SettingsCategory.GENERAL
  },
  'enable_rewind': {
    key: 'enable_rewind',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.GENERAL
  },
  'rewind_period': {
    key: 'rewind_period',
    type: SettingType.NUMBER,
    defaultValue: 10,
    category: SettingsCategory.GENERAL,
    dependsOn: 'enable_rewind'
  },
  'rewind_window': {
    key: 'rewind_window',
    type: SettingType.NUMBER,
    defaultValue: 60,
    category: SettingsCategory.GENERAL,
    dependsOn: 'enable_rewind'
  },
  'enable_sustained_performance': {
    key: 'enable_sustained_performance',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.GENERAL
  },

  // === ROM设置 ===
  'rom_search_dirs': {
    key: 'rom_search_dirs',
    type: SettingType.ARRAY,
    defaultValue: [],
    category: SettingsCategory.ROMS
  },
  'rom_icon_filtering': {
    key: 'rom_icon_filtering',
    type: SettingType.STRING,
    defaultValue: 'linear',
    category: SettingsCategory.ROMS
  },
  'rom_cache_max_size': {
    key: 'rom_cache_max_size',
    type: SettingType.NUMBER,
    defaultValue: 3,
    category: SettingsCategory.ROMS
  },

  // === 存档设置 ===
  'use_rom_dir': {
    key: 'use_rom_dir',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.SAVE_FILES
  },
  'sram_dir': {
    key: 'sram_dir',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.SAVE_FILES,
    dependsOn: 'use_rom_dir'
  },
  'save_state_location': {
    key: 'save_state_location',
    type: SettingType.STRING,
    defaultValue: 'save_dir',
    category: SettingsCategory.SAVE_FILES
  },
  'custom_save_state_dir': {
    key: 'custom_save_state_dir',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.SAVE_FILES,
    dependsOn: 'save_state_location'
  },

  // === 系统设置 ===
  'enable_jit': {
    key: 'enable_jit',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.SYSTEM,
    requiresRestart: true
  },

  // === 固件设置 ===
  'firmware_nickname': {
    key: 'firmware_nickname',
    type: SettingType.STRING,
    defaultValue: 'Player',
    category: SettingsCategory.FIRMWARE
  },
  'firmware_message': {
    key: 'firmware_message',
    type: SettingType.STRING,
    defaultValue: 'Hello!',
    category: SettingsCategory.FIRMWARE
  },
  'firmware_language': {
    key: 'firmware_language',
    type: SettingType.NUMBER,
    defaultValue: 1,
    category: SettingsCategory.FIRMWARE
  },
  'firmware_colour': {
    key: 'firmware_colour',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.FIRMWARE
  },
  'firmware_birthday_month': {
    key: 'firmware_birthday_month',
    type: SettingType.NUMBER,
    defaultValue: 1,
    category: SettingsCategory.FIRMWARE
  },
  'firmware_birthday_day': {
    key: 'firmware_birthday_day',
    type: SettingType.NUMBER,
    defaultValue: 1,
    category: SettingsCategory.FIRMWARE
  },
  'internal_randomize_mac': {
    key: 'internal_randomize_mac',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.FIRMWARE
  },
  'internal_mac_address': {
    key: 'internal_mac_address',
    type: SettingType.STRING,
    defaultValue: '00:09:BF:00:00:00',
    category: SettingsCategory.FIRMWARE,
    dependsOn: 'internal_randomize_mac'
  },

  // === 自定义BIOS设置 ===
  'use_custom_bios': {
    key: 'use_custom_bios',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.CUSTOM_BIOS
  },
  'show_bios': {
    key: 'show_bios',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.CUSTOM_BIOS,
    dependsOn: 'use_custom_bios'
  },
  'console_type': {
    key: 'console_type',
    type: SettingType.STRING,
    defaultValue: 'ds',
    category: SettingsCategory.CUSTOM_BIOS
  },
  'bios_dir': {
    key: 'bios_dir',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.CUSTOM_BIOS
  },
  'dsi_bios_dir': {
    key: 'dsi_bios_dir',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.CUSTOM_BIOS
  },
  'custom_randomize_mac': {
    key: 'custom_randomize_mac',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.CUSTOM_BIOS
  },

  // === 视频设置 ===
  'video_renderer': {
    key: 'video_renderer',
    type: SettingType.STRING,
    defaultValue: 'opengl',
    category: SettingsCategory.VIDEO,
    requiresRestart: true
  },
  'video_internal_resolution': {
    key: 'video_internal_resolution',
    type: SettingType.NUMBER,
    defaultValue: 1,
    category: SettingsCategory.VIDEO
  },
  'enable_threaded_rendering': {
    key: 'enable_threaded_rendering',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.VIDEO,
    requiresRestart: true
  },
  'video_filtering': {
    key: 'video_filtering',
    type: SettingType.STRING,
    defaultValue: 'none',
    category: SettingsCategory.VIDEO
  },
  'fps_counter_position': {
    key: 'fps_counter_position',
    type: SettingType.STRING,
    defaultValue: 'hidden',
    category: SettingsCategory.VIDEO
  },
  'dsi_camera_source': {
    key: 'dsi_camera_source',
    type: SettingType.STRING,
    defaultValue: 'physical_cameras',
    category: SettingsCategory.VIDEO
  },
  'dsi_camera_image': {
    key: 'dsi_camera_image',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.VIDEO,
    dependsOn: 'dsi_camera_source'
  },

  // === 音频设置 ===
  'sound_enabled': {
    key: 'sound_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.AUDIO
  },
  'audio_interpolation': {
    key: 'audio_interpolation',
    type: SettingType.STRING,
    defaultValue: 'cosine',
    category: SettingsCategory.AUDIO,
    dependsOn: 'sound_enabled'
  },
  'audio_bitrate': {
    key: 'audio_bitrate',
    type: SettingType.STRING,
    defaultValue: 'auto',
    category: SettingsCategory.AUDIO,
    dependsOn: 'sound_enabled'
  },
  'volume': {
    key: 'volume',
    type: SettingType.NUMBER,
    defaultValue: 256,
    category: SettingsCategory.AUDIO,
    dependsOn: 'sound_enabled'
  },
  'audio_latency': {
    key: 'audio_latency',
    type: SettingType.STRING,
    defaultValue: 'medium',
    category: SettingsCategory.AUDIO,
    dependsOn: 'sound_enabled'
  },
  'mic_source': {
    key: 'mic_source',
    type: SettingType.STRING,
    defaultValue: 'blow',
    category: SettingsCategory.AUDIO
  },
  'sfx_enabled': {
    key: 'sfx_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.AUDIO
  },
  'sfx_volume': {
    key: 'sfx_volume',
    type: SettingType.NUMBER,
    defaultValue: 30,
    category: SettingsCategory.AUDIO,
    dependsOn: 'sfx_enabled'
  },
  'bgm_enabled': {
    key: 'bgm_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.AUDIO
  },
  'bgm_volume': {
    key: 'bgm_volume',
    type: SettingType.NUMBER,
    defaultValue: 5,
    category: SettingsCategory.AUDIO,
    dependsOn: 'bgm_enabled'
  },

  // === 输入设置 ===
  'soft_input_behaviour': {
    key: 'soft_input_behaviour',
    type: SettingType.STRING,
    defaultValue: 'hide_system_buttons_when_controller_connected',
    category: SettingsCategory.INPUT
  },
  'input_haptic_enabled': {
    key: 'input_haptic_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.INPUT
  },
  'input_haptic_strength': {
    key: 'input_haptic_strength',
    type: SettingType.NUMBER,
    defaultValue: 70,
    category: SettingsCategory.INPUT,
    dependsOn: 'input_haptic_enabled'
  },
  'input_opacity': {
    key: 'input_opacity',
    type: SettingType.NUMBER,
    defaultValue: 50,
    category: SettingsCategory.INPUT
  },

  // === 按键映射设置 ===
  'key_mapping_a': {
    key: 'key_mapping_a',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_b': {
    key: 'key_mapping_b',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_x': {
    key: 'key_mapping_x',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_y': {
    key: 'key_mapping_y',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_l': {
    key: 'key_mapping_l',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_r': {
    key: 'key_mapping_r',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_start': {
    key: 'key_mapping_start',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_select': {
    key: 'key_mapping_select',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_dpad_up': {
    key: 'key_mapping_dpad_up',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_dpad_down': {
    key: 'key_mapping_dpad_down',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_dpad_left': {
    key: 'key_mapping_dpad_left',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_dpad_right': {
    key: 'key_mapping_dpad_right',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },

  // === 模拟控制按键映射设置 ===
  'key_mapping_toggle_lid': {
    key: 'key_mapping_toggle_lid',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_pause': {
    key: 'key_mapping_pause',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_fast_forward': {
    key: 'key_mapping_fast_forward',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_toggle_microphone': {
    key: 'key_mapping_toggle_microphone',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_reset': {
    key: 'key_mapping_reset',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_swap_screens': {
    key: 'key_mapping_swap_screens',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_quick_save': {
    key: 'key_mapping_quick_save',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_quick_load': {
    key: 'key_mapping_quick_load',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_rewind': {
    key: 'key_mapping_rewind',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },
  'key_mapping_toggle_soft_input': {
    key: 'key_mapping_toggle_soft_input',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.INPUT
  },

  // === 摇杆映射设置 ===
  'stick_left_enabled': {
    key: 'stick_left_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.INPUT
  },
  'stick_right_enabled': {
    key: 'stick_right_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.INPUT
  },
  'stick_dead_zone': {
    key: 'stick_dead_zone',
    type: SettingType.NUMBER,
    defaultValue: 50,
    category: SettingsCategory.INPUT
  },

  // === 映射自定义设置 ===
  'mapping_custom_json': {
    key: 'mapping_custom_json',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.INPUT
  },

  // === RetroAchievements设置 ===
  'ra_username': {
    key: 'ra_username',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.RETRO_ACHIEVEMENTS
  },
  'ra_token': {
    key: 'ra_token',
    type: SettingType.STRING,
    defaultValue: '',
    category: SettingsCategory.RETRO_ACHIEVEMENTS
  },
  'ra_hardcore_enabled': {
    key: 'ra_hardcore_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.RETRO_ACHIEVEMENTS,
    dependsOn: 'ra_username'
  },
  'ra_rich_presence': {
    key: 'ra_rich_presence',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.RETRO_ACHIEVEMENTS,
    dependsOn: 'ra_username'
  },
  'ra_challenge_indicators': {
    key: 'ra_challenge_indicators',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.RETRO_ACHIEVEMENTS,
    dependsOn: 'ra_username'
  },
  'ra_progress_indicators': {
    key: 'ra_progress_indicators',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.RETRO_ACHIEVEMENTS,
    dependsOn: 'ra_username'
  },
  'ra_leaderboard_indicators': {
    key: 'ra_leaderboard_indicators',
    type: SettingType.BOOLEAN,
    defaultValue: true,
    category: SettingsCategory.RETRO_ACHIEVEMENTS,
    dependsOn: 'ra_username'
  },

  // === 金手指设置 ===
  'cheats_enabled': {
    key: 'cheats_enabled',
    type: SettingType.BOOLEAN,
    defaultValue: false,
    category: SettingsCategory.CHEATS
  },
  'cheats_list': {
    key: 'cheats_list',
    type: SettingType.STRING,
    defaultValue: '[]',
    category: SettingsCategory.CHEATS
  },

  // === 界面布局设置 ===
  'game_list_layout': {
    key: 'game_list_layout',
    type: SettingType.STRING,
    defaultValue: 'list',
    category: SettingsCategory.GENERAL
  },

  // === 首页默认选项卡 ===
  'default_tab': {
    key: 'default_tab',
    type: SettingType.NUMBER,
    defaultValue: 0,
    category: SettingsCategory.GENERAL
  },

  // === 语言设置 ===
  'app_language': {
    key: 'app_language',
    type: SettingType.STRING,
    defaultValue: 'zh',
    category: SettingsCategory.GENERAL
  },

  // === 即时存档槽位数量 ===
  'save_state_slot_count': {
    key: 'save_state_slot_count',
    type: SettingType.NUMBER,
    defaultValue: 10,
    category: SettingsCategory.SAVE_FILES
  }
};

// ============================================================================
// 辅助函数
// ============================================================================

/**
 * 获取设置的默认值
 * @param key 设置键名
 * @returns 默认值，如果键不存在则返回 undefined
 */
export function getDefaultValue(key: string): SettingValue | undefined {
  const definition = SETTINGS_DEFINITIONS[key];
  return definition?.defaultValue;
}

/**
 * 获取设置的定义
 * @param key 设置键名
 * @returns 设置定义，如果键不存在则返回 undefined
 */
export function getSettingDefinition(key: string): SettingDefinition | undefined {
  return SETTINGS_DEFINITIONS[key];
}

/**
 * 检查设置是否需要重启
 * @param key 设置键名
 * @returns 是否需要重启
 */
export function requiresRestart(key: string): boolean {
  const definition = SETTINGS_DEFINITIONS[key];
  return definition?.requiresRestart ?? false;
}

/**
 * 获取设置的依赖键
 * @param key 设置键名
 * @returns 依赖的父设置键名，如果没有依赖则返回 undefined
 */
export function getDependsOn(key: string): string | undefined {
  const definition = SETTINGS_DEFINITIONS[key];
  return definition?.dependsOn;
}

/**
 * 获取指定分类的所有设置键
 * @param category 设置分类
 * @returns 该分类下的所有设置键数组
 */
export function getSettingsByCategory(category: SettingsCategory): string[] {
  const keys: string[] = []
  const allKeys = Object.keys(SETTINGS_DEFINITIONS)
  allKeys.forEach((key: string) => {
    const def = SETTINGS_DEFINITIONS[key]
    if (def !== undefined && def.category === category) {
      keys.push(key)
    }
  })
  return keys
}
