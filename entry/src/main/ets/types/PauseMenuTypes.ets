/**
 * 暂停菜单类型定义
 *
 * 定义暂停菜单所需的枚举和接口，包括菜单选项和菜单配置。
 *
 * Requirements: 5.2
 */

/** 暂停菜单选项枚举 */
export enum PauseMenuOption {
  RESUME = 'resume',
  SAVE_STATE = 'save_state',
  LOAD_STATE = 'load_state',
  CHEATS = 'cheats',
  VIEW_ACHIEVEMENTS = 'view_achievements',
  SETTINGS = 'settings',
  RESET = 'reset',
  EXIT = 'exit'
}

/** 暂停菜单配置 */
export interface PauseMenuConfig {
  options: PauseMenuOption[]
}
