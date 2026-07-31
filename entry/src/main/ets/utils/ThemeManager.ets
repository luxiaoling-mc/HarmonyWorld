/**
 * melonDS HarmonyOS Port - 主题管理器
 *
 * 负责管理 NDS 主题的加载、切换和持久化。
 * 使用单例模式确保全局唯一实例。
 * 注：已移除系统深色/浅色模式支持，使用统一的沉浸式主题配色。
 *
 * Requirements: 2.2, 2.5, 2.6, 2.7, 4.1, 4.2, 8.1, 8.2, 8.3, 8.4, 8.5
 */
import { common } from '@kit.AbilityKit';
import {
  NDSTheme,
  NDSThemeColors,
  NDSThemeId,
  NDS_THEMES
} from '../types/ThemeTypes';
import { SettingsManager } from './SettingsManager';

const TAG = '[ThemeManager]';

/** 主题持久化存储键名 */
const THEME_STORAGE_KEY = 'nds_theme';

/** 有效的主题 ID 集合，用于验证 */
const VALID_THEME_IDS: Set<string> = new Set([
  NDSThemeId.PLATINUM_SILVER,
  NDSThemeId.GRAPHITE_BLACK,
  NDSThemeId.TURQUOISE_BLUE,
  NDSThemeId.CANDY_PINK,
  NDSThemeId.RED
]);

/**
 * 主题管理器类
 * 实现单例模式，负责 NDS 主题的管理
 */
export class ThemeManager {
  private static instance: ThemeManager | null = null;
  private currentThemeId: NDSThemeId = NDSThemeId.PLATINUM_SILVER;
  private context: common.UIAbilityContext | null = null;
  private initialized: boolean = false;
  private listeners: Set<(theme: NDSTheme) => void> = new Set();

  /**
   * 私有构造函数，防止外部实例化
   */
  private constructor() {}

  /**
   * 获取单例实例
   * @returns ThemeManager 实例
   */
  public static getInstance(): ThemeManager {
    if (!ThemeManager.instance) {
      ThemeManager.instance = new ThemeManager();
    }
    return ThemeManager.instance;
  }

  /**
   * 初始化主题管理器
   * @param context UIAbilityContext 上下文
   * @returns Promise<void>
   *
   * Requirements: 2.6, 8.2, 8.4
   */
  public async init(context: common.UIAbilityContext): Promise<void> {
    if (this.initialized) {
      console.info(`${TAG} Already initialized`);
      return;
    }

    this.context = context;

    try {
      // 确保 SettingsManager 已初始化
      // 这是主题持久化正常工作的前提条件
      const settingsManager = SettingsManager.getInstance();
      if (!settingsManager.isInitialized()) {
        await settingsManager.initialize(context);
        console.info(`${TAG} SettingsManager initialized`);
      }

      // 从 SettingsManager 加载持久化的主题
      // Requirements: 8.2
      const savedThemeId = await settingsManager.get<string>(THEME_STORAGE_KEY, NDSThemeId.PLATINUM_SILVER);

      // 验证保存的主题 ID 是否有效
      // Requirements: 8.4 - 处理损坏的数据，回退到默认主题
      if (this.isValidThemeId(savedThemeId)) {
        this.currentThemeId = savedThemeId as NDSThemeId;
        console.info(`${TAG} Loaded saved theme: ${this.currentThemeId}`);
      } else {
        console.warn(`${TAG} Invalid saved theme '${savedThemeId}', using default`);
        this.currentThemeId = NDSThemeId.PLATINUM_SILVER;
        // 修复损坏的数据
        await settingsManager.set(THEME_STORAGE_KEY, NDSThemeId.PLATINUM_SILVER);
      }

      this.initialized = true;
      console.info(`${TAG} Initialized with theme: ${this.currentThemeId}`);
    } catch (err) {
      console.error(`${TAG} Initialize failed: ${(err as Error).message}`);
      // 使用默认值继续
      // Requirements: 2.7 - 如果没有主题偏好，使用 Platinum Silver 作为默认主题
      this.currentThemeId = NDSThemeId.PLATINUM_SILVER;
      this.initialized = true;
    }
  }

  /**
   * 验证主题 ID 是否有效
   * @param themeId 主题 ID
   * @returns 是否有效
   */
  private isValidThemeId(themeId: string): boolean {
    return VALID_THEME_IDS.has(themeId);
  }

  /**
   * 检查是否已初始化
   * @returns 是否已初始化
   */
  public isInitialized(): boolean {
    return this.initialized;
  }

  /**
   * 获取当前主题
   * @returns 当前 NDSTheme 对象
   *
   * Requirements: 2.2
   */
  public getCurrentTheme(): NDSTheme {
    const theme = NDS_THEMES.find(t => t.id === this.currentThemeId);
    if (theme) {
      return theme;
    }

    // 如果找不到当前主题，返回默认主题
    console.warn(`${TAG} Theme '${this.currentThemeId}' not found, using default`);
    const defaultTheme = NDS_THEMES.find(t => t.id === NDSThemeId.PLATINUM_SILVER);
    if (defaultTheme) {
      return defaultTheme;
    }

    // 兜底返回第一个主题
    return NDS_THEMES[0];
  }

  /**
   * 获取当前主题颜色
   * 注：已移除深色/浅色模式区分，统一使用 lightColors
   * @returns 当前 NDSThemeColors 对象
   */
  public getCurrentColors(): NDSThemeColors {
    const theme = this.getCurrentTheme();
    return theme.lightColors;
  }

  /**
   * 获取当前主题 ID
   * @returns 当前主题 ID
   */
  public getCurrentThemeId(): NDSThemeId {
    return this.currentThemeId;
  }

  /**
   * 获取所有可用主题
   * @returns 所有 NDSTheme 数组
   */
  public getAllThemes(): NDSTheme[] {
    return [...NDS_THEMES];
  }

  // ============================================================================
  // 主题切换和持久化方法
  // Requirements: 2.2, 2.5, 8.1, 8.3, 8.5
  // ============================================================================

  /**
   * 设置主题
   * @param themeId 主题 ID
   *
   * Requirements: 2.2, 2.5, 8.1, 8.5
   */
  public async setTheme(themeId: NDSThemeId): Promise<void> {
    // 验证主题 ID 是否有效
    if (!this.isValidThemeId(themeId)) {
      console.error(`${TAG} Invalid theme ID: ${themeId}`);
      return;
    }

    // 如果主题没有变化，不做任何操作
    if (this.currentThemeId === themeId) {
      console.info(`${TAG} Theme already set to: ${themeId}`);
      return;
    }

    // 更新当前主题 ID
    this.currentThemeId = themeId;
    console.info(`${TAG} Theme changed to: ${themeId}`);

    // 持久化到 SettingsManager
    // Requirements: 8.1, 8.5 - 使用 SettingsManager.set('nds_theme', themeId) 保存
    // 序列化格式: 'platinum_silver', 'graphite_black', 'turquoise_blue', 'candy_pink', 'red'
    try {
      const settingsManager = SettingsManager.getInstance();
      await settingsManager.set(THEME_STORAGE_KEY, themeId);
      console.info(`${TAG} Theme persisted: ${themeId}`);
    } catch (err) {
      console.error(`${TAG} Failed to persist theme: ${(err as Error).message}`);
      // 即使持久化失败，主题仍然在内存中生效
    }

    // 通知所有监听器
    this.notifyListeners();
  }

  /**
   * 通知所有主题变更监听器
   * 私有方法，在主题变更时调用
   */
  private notifyListeners(): void {
    const currentTheme = this.getCurrentTheme();
    const listenerCount = this.listeners.size;

    if (listenerCount === 0) {
      console.info(`${TAG} No listeners to notify`);
      return;
    }

    console.info(`${TAG} Notifying ${listenerCount} listener(s)`);

    this.listeners.forEach((listener) => {
      try {
        listener(currentTheme);
      } catch (err) {
        console.error(`${TAG} Listener callback failed: ${(err as Error).message}`);
      }
    });
  }

  /**
   * 添加主题变更监听器
   * @param listener 监听器回调函数
   */
  public addListener(listener: (theme: NDSTheme) => void): void {
    this.listeners.add(listener);
    console.info(`${TAG} Listener added, total: ${this.listeners.size}`);
  }

  /**
   * 移除主题变更监听器
   * @param listener 监听器回调函数
   */
  public removeListener(listener: (theme: NDSTheme) => void): void {
    const removed = this.listeners.delete(listener);
    if (removed) {
      console.info(`${TAG} Listener removed, total: ${this.listeners.size}`);
    }
  }
}
