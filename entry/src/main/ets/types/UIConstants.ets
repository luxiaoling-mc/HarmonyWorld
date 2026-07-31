/**
 * melonDS HarmonyOS Port - UI 设计规范常量
 *
 * 本文件定义统一的 UI 设计规范常量，确保整个应用的视觉一致性。
 * 参考 iOS Human Interface Guidelines 设计规范。
 */

// ============================================================================
// 边距接口定义
// ============================================================================

/** 边距配置接口 */
export interface PaddingConfig {
  left: number;
  right: number;
  top: number;
  bottom: number;
}

// ============================================================================
// 尺寸常量
// ============================================================================

/** 标题栏返回按钮尺寸（宽） */
export const TITLE_BAR_BUTTON_SIZE: number = 38;

/** 标题栏返回按钮高度 */
export const TITLE_BAR_BUTTON_HEIGHT: number = 34;

/** 标题栏返回按钮圆角（DSi 触摸按钮风格） */
export const TITLE_BAR_BUTTON_RADIUS: number = 2;

/** 标题栏高度 (padding top + bottom + content) */
export const TITLE_BAR_HEIGHT: number = 64;

/** 设置项最小高度 */
export const SETTING_ITEM_MIN_HEIGHT: number = 48;

// ============================================================================
// 边距常量
// ============================================================================

/** 标题栏内边距 */
export const TITLE_BAR_PADDING: PaddingConfig = {
  left: 16,
  right: 16,
  top: 12,
  bottom: 12
};

/** 设置项内边距 */
export const SETTING_ITEM_PADDING: PaddingConfig = {
  left: 16,
  right: 16,
  top: 12,
  bottom: 12
};

/** 分组标题内边距 */
export const SECTION_HEADER_PADDING: PaddingConfig = {
  left: 16,
  right: 16,
  top: 16,
  bottom: 8
};

/** 对话框内边距 */
export const DIALOG_PADDING: number = 24;

/** 对话框宽度百分比 */
export const DIALOG_WIDTH_PERCENT: string = '85%';

// ============================================================================
// 圆角常量
// ============================================================================

/** 对话框/卡片圆角 */
export const DIALOG_BORDER_RADIUS: number = 16;

/** 按钮圆角 */
export const BUTTON_BORDER_RADIUS: number = 12;

/** 输入框圆角 */
export const INPUT_BORDER_RADIUS: number = 8;

/** 列表项圆角 */
export const LIST_ITEM_BORDER_RADIUS: number = 12;

// ============================================================================
// 颜色常量
// ============================================================================

/** 标题栏按钮背景色 */
export const TITLE_BAR_BUTTON_BG: string = 'rgba(255, 255, 255, 0.12)';

/** DSi 对话框关闭按钮尺寸（宽） */
export const DIALOG_CLOSE_BUTTON_SIZE: number = 32;

/** DSi 对话框关闭按钮高度 */
export const DIALOG_CLOSE_BUTTON_HEIGHT: number = 28;

/** DSi 对话框关闭按钮圆角 */
export const DIALOG_CLOSE_BUTTON_RADIUS: number = 6;

/** DSi 内联小按钮尺寸（列表内的 add/delete 等） */
export const DSI_INLINE_BUTTON_SIZE: number = 36;

/** DSi 内联小按钮高度 */
export const DSI_INLINE_BUTTON_HEIGHT: number = 32;

/** DSi 内联小按钮圆角 */
export const DSI_INLINE_BUTTON_RADIUS: number = 6;

/** 设置项背景色 */
export const SETTING_ITEM_BG: string = 'rgba(255, 255, 255, 0.15)';

/** 对话框背景色 */
export const DIALOG_BG: string = 'rgba(40, 40, 50, 0.95)';

/** 遮罩层背景色 */
export const OVERLAY_BG: string = 'rgba(0, 0, 0, 0.6)';

/** 主文字颜色 */
export const TEXT_PRIMARY: string = '#FFFFFF';

/** 次要文字颜色 */
export const TEXT_SECONDARY: string = 'rgba(255, 255, 255, 0.7)';

/** 禁用状态文字颜色 */
export const TEXT_DISABLED: string = 'rgba(255, 255, 255, 0.5)';

/** 错误文字颜色 */
export const TEXT_ERROR: string = '#FF4444';

/** 警告文字颜色 */
export const TEXT_WARNING: string = '#FFD700';

/** 成功文字颜色 */
export const TEXT_SUCCESS: string = '#4CAF50';

/** 危险操作文字颜色 (退出、删除等) */
export const TEXT_DANGER: string = '#FF6B6B';

// ============================================================================
// 字体大小常量
// ============================================================================

/** 页面标题字体大小 */
export const FONT_SIZE_PAGE_TITLE: number = 20;

/** 对话框标题字体大小 */
export const FONT_SIZE_DIALOG_TITLE: number = 20;

/** 设置项标题字体大小 */
export const FONT_SIZE_SETTING_TITLE: number = 16;

/** 设置项描述字体大小 */
export const FONT_SIZE_SETTING_DESC: number = 14;

/** 分组标题字体大小 */
export const FONT_SIZE_SECTION_HEADER: number = 14;

/** 按钮文字字体大小 */
export const FONT_SIZE_BUTTON: number = 16;

/** 小字体大小 */
export const FONT_SIZE_MIN: number = 13;
// 正文字体大小
export const FONT_SIZE_BODY: number = 16;

// ============================================================================
// 图标尺寸常量
// ============================================================================

/** 对话框标题行图标尺寸 (标题旁的 leading icon) */
export const ICON_SIZE_DIALOG_TITLE: number = 24;

/** 对话框操作按钮图标尺寸 (按钮内的 icon) */
export const ICON_SIZE_DIALOG_BUTTON: number = 20;

// ============================================================================
// 动画常量
// ============================================================================

/** 默认动画时长 (毫秒) */
export const ANIMATION_DURATION_DEFAULT: number = 300;

/** 快速动画时长 (毫秒) */
export const ANIMATION_DURATION_FAST: number = 150;

/** 慢速动画时长 (毫秒) */
export const ANIMATION_DURATION_SLOW: number = 500;

// ============================================================================
// 透明度常量
// ============================================================================

/** 禁用状态透明度 */
export const OPACITY_DISABLED: number = 0.6;

/** 按钮默认透明度 */
export const OPACITY_BUTTON_DEFAULT: number = 0.7;

// ============================================================================
// 响应式布局常量
// ============================================================================

/** 宽屏分栏断点 (vp)，屏幕宽度 >= 此值时启用宽屏布局（两列网格等） */
export const WIDE_SCREEN_BREAKPOINT: number = 640;

// ============================================================================
// 按钮规范常量
// ============================================================================

/** 按钮高度 - 小 (工具栏小按钮: 打开目录、排序) */
export const BUTTON_HEIGHT_SM: number = 32;

/** 按钮高度 - 中 (标题栏返回、对话框确认/取消、登录) */
export const BUTTON_HEIGHT_MD: number = 40;

/** 按钮高度 - 大 (底部主操作按钮、暂停菜单项) */
export const BUTTON_HEIGHT_LG: number = 48;

/** 按钮圆角 - 小 (对话框内并排按钮) */
export const BUTTON_RADIUS_SM: number = 8;

/** 按钮圆角 - 胶囊形 (强调按钮: 登录、播放) */
export const BUTTON_RADIUS_PILL: number = 20;

/** 按钮背景色 - 主要 (底部操作按钮) */
export const BUTTON_BG_PRIMARY: string = 'rgba(255, 255, 255, 0.25)';

/** 按钮背景色 - 次要 (工具按钮, 同 SETTING_ITEM_BG) */
export const BUTTON_BG_SECONDARY: string = 'rgba(255, 255, 255, 0.15)';

/** 按钮背景色 - 对话框内 */
export const BUTTON_BG_DIALOG: string = 'rgba(0, 0, 0, 0.25)';

/** 幽灵按钮边框色 */
export const BUTTON_GHOST_BORDER: string = 'rgba(255, 255, 255, 0.3)';

// ============================================================================
// DSi 立体感按钮边框常量（统一全局按钮 3D 边框风格）
// 模拟 DSi 触摸屏按钮：顶部/左侧高光 + 底部/右侧阴影
// ============================================================================

/** DSi 按钮边框 — 顶部高光 */
export const DSI_BORDER_TOP: string = 'rgba(255, 255, 255, 0.12)';

/** DSi 按钮边框 — 底部阴影 */
export const DSI_BORDER_BOTTOM: string = 'rgba(0, 0, 0, 0.18)';

/** DSi 按钮边框 — 左侧高光（较弱） */
export const DSI_BORDER_LEFT: string = 'rgba(255, 255, 255, 0.06)';

/** DSi 按钮边框 — 右侧阴影（较弱） */
export const DSI_BORDER_RIGHT: string = 'rgba(0, 0, 0, 0.1)';

/** DSi 按钮统一圆角 */
export const DSI_BUTTON_RADIUS: number = 2;

/** 按钮图标尺寸 - 小 (Small 按钮内) */
export const BUTTON_ICON_SM: number = 16;

/** 按钮图标尺寸 - 中 (Medium/Large 按钮内, 同 ICON_SIZE_DIALOG_BUTTON) */
export const BUTTON_ICON_MD: number = 20;

// ============================================================================
// 输入框规范常量
// ============================================================================

/** 输入框标准高度 */
export const INPUT_HEIGHT: number = 44;

/** 输入框背景色 - 对话框内 */
export const INPUT_BG_DIALOG: string = 'rgba(0, 0, 0, 0.25)';

/** 输入框背景色 - 内联/设置页内 */
export const INPUT_BG_INLINE: string = 'rgba(255, 255, 255, 0.1)';

/** 输入框标准字体大小 (同 FONT_SIZE_SETTING_TITLE) */
export const INPUT_FONT_SIZE: number = 16;

/** 输入框标准水平内边距 */
export const INPUT_PADDING_H: number = 12;
