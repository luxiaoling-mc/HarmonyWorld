/**
 * melonDS HarmonyOS Port - NDS 主题类型定义
 *
 * 本文件定义 NDS 沉浸式主题系统的核心类型，包括主题颜色配置、主题接口、主题 ID 枚举和波浪动画配置。
 *
 * Requirements: 2.1, 2.3, 3.1-3.7
 */

import { I18n } from '../utils/I18nManager';

// ============================================================================
// 主题颜色接口
// ============================================================================

/**
 * NDS 主题颜色配置接口
 * 定义单个主题的颜色方案
 */
export interface NDSThemeColors {
  /** 主色调 */
  primary: string;
  /** 渐变起始色 */
  gradientStart: string;
  /** 渐变结束色 */
  gradientEnd: string;
  /** 强调色 */
  accent: string;
}

// ============================================================================
// 主题配置接口
// ============================================================================

/**
 * NDS 主题配置接口
 * 定义完整的主题配置，包含浅色和深色模式的颜色变体
 */
export interface NDSTheme {
  /** 主题 ID */
  id: string;
  /** 主题名称（中文） */
  name: string;
  /** 浅色模式颜色 */
  lightColors: NDSThemeColors;
  /** 深色模式颜色 */
  darkColors: NDSThemeColors;
}

// ============================================================================
// 主题 ID 枚举
// ============================================================================

/**
 * 主题 ID 枚举
 * 定义五种 NDS 配色主题的唯一标识符
 */
export enum NDSThemeId {
  /** 铂银 */
  PLATINUM_SILVER = 'platinum_silver',
  /** 墨黑 */
  GRAPHITE_BLACK = 'graphite_black',
  /** 海蓝 */
  TURQUOISE_BLUE = 'turquoise_blue',
  /** 甜蜜粉红 */
  CANDY_PINK = 'candy_pink',
  /** 红 */
  RED = 'red'
}

// ============================================================================
// 波浪动画配置
// ============================================================================

/**
 * 波浪动画配置接口
 * 参考 PPSSPP 的 WaveAnimation 实现，简化配置参数
 */
export interface WaveConfig {
  /** 动画速度（PPSSPP 默认为 1.0） */
  speed: number;
}

/**
 * 默认波浪配置
 * 参考 PPSSPP 的默认值
 */
export const DEFAULT_WAVE_CONFIG: WaveConfig = {
  speed: 1.0
};

// ============================================================================
// 主题数据常量
// ============================================================================

/**
 * 预定义的五种 NDS 主题
 * 每个主题使用统一的颜色配置（不再区分深色/浅色模式）
 * 配色参考 PPSSPP 的设计理念：使用柔和、低饱和度的深色背景
 * 确保白色文字在背景上有足够对比度，同时视觉上协调舒适
 *
 * Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6
 */
export const NDS_THEMES: NDSTheme[] = [
  {
    id: NDSThemeId.PLATINUM_SILVER,
    name: 'theme_platinum_silver',
    // 银色主题 - 冷灰色调，类似金属质感
    lightColors: {
      primary: '#5A6570',
      gradientStart: '#6B7580',
      gradientEnd: '#3D454D',
      accent: '#8A9AA8'
    },
    darkColors: {
      primary: '#5A6570',
      gradientStart: '#6B7580',
      gradientEnd: '#3D454D',
      accent: '#8A9AA8'
    }
  },
  {
    id: NDSThemeId.GRAPHITE_BLACK,
    name: 'theme_graphite_black',
    // 黑色主题 - 纯粹的深黑渐变
    lightColors: {
      primary: '#1E1E1E',
      gradientStart: '#2D2D2D',
      gradientEnd: '#121212',
      accent: '#404040'
    },
    darkColors: {
      primary: '#1E1E1E',
      gradientStart: '#2D2D2D',
      gradientEnd: '#121212',
      accent: '#404040'
    }
  },
  {
    id: NDSThemeId.TURQUOISE_BLUE,
    name: 'theme_turquoise_blue',
    // 海蓝主题 - 低饱和度的深青蓝色，沉稳而不刺眼
    lightColors: {
      primary: '#2D5A5A',
      gradientStart: '#3A6B6B',
      gradientEnd: '#1E4040',
      accent: '#4A8080'
    },
    darkColors: {
      primary: '#2D5A5A',
      gradientStart: '#3A6B6B',
      gradientEnd: '#1E4040',
      accent: '#4A8080'
    }
  },
  {
    id: NDSThemeId.CANDY_PINK,
    name: 'theme_candy_pink',
    // 粉红主题 - 参考 iPod 项目的粉色设备配色
    // iPod: pinkDeviceFrameGradientColor1: #FFD2EE, pinkDeviceFrameGradientColor2: #D10072
    lightColors: {
      primary: '#D10072',
      gradientStart: '#FFD2EE',
      gradientEnd: '#D10072',
      accent: '#E20079'
    },
    darkColors: {
      primary: '#D10072',
      gradientStart: '#FFD2EE',
      gradientEnd: '#D10072',
      accent: '#E20079'
    }
  },
  {
    id: NDSThemeId.RED,
    name: 'theme_red',
    // 红色主题 - 参考 iPod 项目的红色设备配色
    // iPod: redDeviceFrameGradientColor1: #E74954, redDeviceFrameGradientColor2: #7C0015
    lightColors: {
      primary: '#7C0015',
      gradientStart: '#E74954',
      gradientEnd: '#7C0015',
      accent: '#FF5F6D'
    },
    darkColors: {
      primary: '#7C0015',
      gradientStart: '#E74954',
      gradientEnd: '#7C0015',
      accent: '#FF5F6D'
    }
  }
];

/**
 * 获取主题的本地化显示名称
 * name 字段存储的是 i18n key，通过此函数获取翻译后的名称
 */
export function getThemeDisplayName(theme: NDSTheme): string {
  return I18n.t(theme.name);
}
