/**
 * melonDS HarmonyOS Port - 布局配置管理器
 *
 * 移植自 Android DefaultLayoutProvider + LayoutConfiguration 持久化逻辑:
 * - 生成默认竖屏/横屏布局 (对齐 Android DefaultLayoutProvider.kt)
 * - 管理布局配置的 CRUD 和持久化
 * - 提供运行时布局查询
 *
 * 参考: app/src/main/java/me/magnum/melonds/impl/layout/DefaultLayoutProvider.kt
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { I18n } from './I18nManager';
import {
  LayoutComponent, LayoutConfiguration, LayoutType, LayoutOrientation,
  PositionedLayoutComponent, LayoutRect,
  UILayoutVariant, UILayout, Orientation, variantToKey, keyToVariant,
  SerializedLayoutConfig, serializeLayout, deserializeLayout,
  THEME_COLOR_BG_URI,
} from '../types/LayoutTypes';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_LayoutConfigManager';

/** NDS 屏幕宽高比 256:192 = 4:3 */
const NDS_ASPECT = 256 / 192;

/** 竖屏模式下上下屏之间的默认间距 (vp)，与 GameView.screenGap 保持一致 */
const DEFAULT_SCREEN_GAP = 8;

/** 持久化 key */
const PREFS_NAME = 'melonds_layouts_v2';
const KEY_LAYOUTS = 'layout_configs';
const KEY_DEFAULT_ID = 'default_layout_id';

/** 默认布局 ID */
const BUILTIN_DEFAULT_ID = '__builtin_default__';

export class LayoutConfigManager {
  private static instance: LayoutConfigManager | null = null;
  private dataPreferences: preferences.Preferences | null = null;
  private layouts: LayoutConfiguration[] = [];
  private defaultLayoutId: string = BUILTIN_DEFAULT_ID;
  private initialized: boolean = false;

  static getInstance(): LayoutConfigManager {
    if (!LayoutConfigManager.instance) {
      LayoutConfigManager.instance = new LayoutConfigManager();
    }
    return LayoutConfigManager.instance;
  }

  async init(context: common.UIAbilityContext): Promise<void> {
    if (this.initialized) return;
    try {
      this.dataPreferences = await preferences.getPreferences(context, PREFS_NAME);
      await this.load();
      this.initialized = true;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Init failed: %{public}s', (err as Error).message);
    }
  }

  isInitialized(): boolean {
    return this.initialized;
  }

  /** 获取 Preferences 实例 (供背景管理等外部模块使用) */
  getPreferences(): preferences.Preferences | null {
    return this.dataPreferences;
  }

  // ============================================================================
  // 默认布局生成 (对齐 Android DefaultLayoutProvider)
  // ============================================================================

  /**
   * 生成默认竖屏布局
   * 对齐 Android buildDefaultPortraitLayout:
   *   - 双屏上下排列，宽度撑满
   *   - L/R + 动作按钮行在两屏分界线 (y = screenH)
   *   - DPad/ABXY 贴底部
   *   - SELECT/START 底部居中
   */
  buildDefaultPortraitLayout(width: number, height: number): PositionedLayoutComponent[] {
    const large = 140;
    const lr = 50;
    const small = 40;
    const sp = 4;
    const gap = DEFAULT_SCREEN_GAP;

    let screenW = width;
    let screenH = Math.round(width / NDS_ASPECT);
    let screenMargin = 0;
    const availableH = height - gap;
    if (screenH * 2 > availableH) {
      screenW = Math.round(availableH / 2 * NDS_ASPECT);
      screenH = Math.round(availableH / 2);
      screenMargin = Math.round((width - screenW) / 2);
    }

    const topScreen: LayoutRect = { x: screenMargin, y: 0, width: screenW, height: screenH };
    const bottomScreen: LayoutRect = { x: screenMargin, y: screenH + gap, width: screenW, height: screenH };
    // 对齐 VirtualButtonLayer.getPortraitControlMetrics():
    // 默认 actionRowY 在上屏底边 (两屏分界线，不包含 gap)
    let actionRowY = screenH;
    // 当屏幕比例较窄时，actionRow 可能与底部按钮重叠；与游戏内一致：上移到 safeTop(=0)
    const dpadAbxyY = height - large;
    const minSpacing = 48;
    if (actionRowY + small + minSpacing > dpadAbxyY) {
      actionRowY = 0;
    }

    return [
      { rect: topScreen, component: LayoutComponent.TOP_SCREEN },
      { rect: bottomScreen, component: LayoutComponent.BOTTOM_SCREEN },
      { rect: { x: 0, y: height - large, width: large, height: large }, component: LayoutComponent.DPAD },
      { rect: { x: width - large, y: height - large, width: large, height: large }, component: LayoutComponent.BUTTONS },
      { rect: { x: 0, y: actionRowY, width: lr, height: lr }, component: LayoutComponent.BUTTON_L },
      { rect: { x: width - lr, y: actionRowY, width: lr, height: lr }, component: LayoutComponent.BUTTON_R },
      { rect: { x: Math.round(width / 2 - small - sp / 2), y: height - small, width: small, height: small }, component: LayoutComponent.BUTTON_SELECT },
      { rect: { x: Math.round(width / 2 + sp / 2), y: height - small, width: small, height: small }, component: LayoutComponent.BUTTON_START },
      // 动作按钮行: L | 快速读档 | 暂停 | 快进 | 更多 | R
      { rect: { x: Math.round(width / 2 - small * 2 - sp * 1.5), y: actionRowY, width: small, height: small }, component: LayoutComponent.BUTTON_QUICK_LOAD },
      { rect: { x: Math.round(width / 2 - small - sp / 2), y: actionRowY, width: small, height: small }, component: LayoutComponent.BUTTON_PAUSE },
      { rect: { x: Math.round(width / 2 + sp / 2), y: actionRowY, width: small, height: small }, component: LayoutComponent.BUTTON_FAST_FORWARD_TOGGLE },
      { rect: { x: Math.round(width / 2 + small + sp * 1.5), y: actionRowY, width: small, height: small }, component: LayoutComponent.BUTTON_MORE },
    ];
  }

  /**
   * 生成默认横屏布局
   * 对齐 Android buildDefaultLandscapeLayout:
   *   - 上屏 66% 宽度，下屏 34% 宽度
   *   - L/R 在顶部两角，动作按钮居中顶部
   *   - DPad/ABXY 在底部两角，SELECT/START 底部居中
   */
  buildDefaultLandscapeLayout(width: number, height: number): PositionedLayoutComponent[] {
    const large = 140;
    const lr = 50;
    const small = 40;
    const sp = 4;

    let topScreenW = Math.round(width * 0.66);
    let topScreenH = Math.round(topScreenW / NDS_ASPECT);
    if (topScreenH > height) {
      topScreenW = Math.round(height * NDS_ASPECT);
      topScreenH = height;
    }

    // 防御：在安全区过窄/数据异常时，避免 topScreenW 超出 width 导致 bottomScreenW 为负数
    topScreenW = Math.max(0, Math.min(topScreenW, width));
    topScreenH = Math.max(0, Math.min(topScreenH, height));

    const bottomScreenW = Math.max(0, width - topScreenW);
    const bottomScreenH = Math.max(0, Math.round(bottomScreenW / NDS_ASPECT));

    return [
      { rect: { x: 0, y: 0, width: topScreenW, height: topScreenH }, component: LayoutComponent.TOP_SCREEN },
      { rect: { x: topScreenW, y: 0, width: bottomScreenW, height: bottomScreenH }, component: LayoutComponent.BOTTOM_SCREEN },
      { rect: { x: 0, y: height - large, width: large, height: large }, component: LayoutComponent.DPAD },
      { rect: { x: width - large, y: height - large, width: large, height: large }, component: LayoutComponent.BUTTONS },
      { rect: { x: 0, y: 0, width: lr, height: lr }, component: LayoutComponent.BUTTON_L },
      { rect: { x: width - lr, y: 0, width: lr, height: lr }, component: LayoutComponent.BUTTON_R },
      { rect: { x: Math.round((width - sp) / 2 - small), y: height - small, width: small, height: small }, component: LayoutComponent.BUTTON_SELECT },
      { rect: { x: Math.round((width + sp) / 2), y: height - small, width: small, height: small }, component: LayoutComponent.BUTTON_START },
      // 动作按钮行: L | 快速读档 | 暂停 | 快进 | 更多 | R
      { rect: { x: Math.round(width / 2 - small * 2 - sp * 1.5), y: 0, width: small, height: small }, component: LayoutComponent.BUTTON_QUICK_LOAD },
      { rect: { x: Math.round(width / 2 - small - sp / 2), y: 0, width: small, height: small }, component: LayoutComponent.BUTTON_PAUSE },
      { rect: { x: Math.round(width / 2 + sp / 2), y: 0, width: small, height: small }, component: LayoutComponent.BUTTON_FAST_FORWARD_TOGGLE },
      { rect: { x: Math.round(width / 2 + small + sp * 1.5), y: 0, width: small, height: small }, component: LayoutComponent.BUTTON_MORE },
    ];
  }

  // ============================================================================
  // 变体布局匹配 (对齐 Android UILayoutProvider.getOptimalLayoutForVariant)
  // ============================================================================

  /**
   * 获取最优布局 (对齐 Android UILayoutProvider.getOptimalLayoutForVariant)
   * 匹配链: 精确匹配 → 同方向回退 → 生成默认布局
   */
  getOptimalLayoutForVariant(config: LayoutConfiguration, variant: UILayoutVariant): PositionedLayoutComponent[] {
    const key = variantToKey(variant);

    // 1. 精确匹配
    if (config.layoutVariants[key]) {
      return config.layoutVariants[key].components;
    }

    // 2. 同方向回退 (对齐 Android findSimilarLayoutVariant: 匹配 orientation + uiSize)
    const similar = this.findSimilarLayoutVariant(config, variant);
    if (similar) {
      return similar;
    }

    // 3. 生成默认布局
    if (variant.orientation === Orientation.LANDSCAPE) {
      return this.buildDefaultLandscapeLayout(variant.width, variant.height);
    } else {
      return this.buildDefaultPortraitLayout(variant.width, variant.height);
    }
  }

  /**
   * 查找相似变体 (对齐 Android UILayoutProvider.findSimilarLayoutVariant — 简化版)
   * 优先: 同方向+同尺寸 → 同方向任意尺寸 → null
   */
  private findSimilarLayoutVariant(config: LayoutConfiguration, variant: UILayoutVariant): PositionedLayoutComponent[] | null {
    const keys = Object.keys(config.layoutVariants);
    let sameOrientationMatch: UILayout | null = null;

    for (const k of keys) {
      const v = keyToVariant(k);
      if (!v) continue;
      if (v.orientation === variant.orientation) {
        // 同方向+同尺寸 (精确匹配已在上面处理，这里是不同 key 但相同尺寸的情况)
        if (v.width === variant.width && v.height === variant.height) {
          return config.layoutVariants[k].components;
        }
        // 同方向任意尺寸 (取第一个匹配)
        if (!sameOrientationMatch) {
          sameOrientationMatch = config.layoutVariants[k];
        }
      }
    }

    return sameOrientationMatch ? sameOrientationMatch.components : null;
  }

  /**
   * 构建当前屏幕的 UILayoutVariant
   */
  static buildVariant(width: number, height: number): UILayoutVariant {
    return {
      width: width,
      height: height,
      orientation: width > height ? Orientation.LANDSCAPE : Orientation.PORTRAIT,
    };
  }

  /**
   * 检查布局配置是否有指定方向的已保存变体
   * 用于 GameView 判断是否应使用内置布局而非生成默认布局
   */
  hasVariantForOrientation(config: LayoutConfiguration, orientation: Orientation): boolean {
    const keys = Object.keys(config.layoutVariants);
    for (const k of keys) {
      const v = keyToVariant(k);
      if (v && v.orientation === orientation) return true;
    }
    return false;
  }

  // ============================================================================
  // CRUD 操作
  // ============================================================================

  getLayouts(): LayoutConfiguration[] {
    return this.layouts;
  }

  getDefaultLayoutId(): string {
    return this.defaultLayoutId;
  }

  getLayoutById(id: string): LayoutConfiguration | undefined {
    if (id === BUILTIN_DEFAULT_ID) {
      return this.createBuiltinDefault(0, 0);
    }
    return this.layouts.find((l: LayoutConfiguration) => l.id === id);
  }

  /** 获取当前全局默认布局，如果没有则返回内置默认 */
  getDefaultLayout(viewportW: number, viewportH: number): LayoutConfiguration {
    if (this.defaultLayoutId === BUILTIN_DEFAULT_ID) {
      return this.createBuiltinDefault(viewportW, viewportH);
    }
    const found = this.layouts.find((l: LayoutConfiguration) => l.id === this.defaultLayoutId);
    if (found) {
      return found;
    }
    return this.createBuiltinDefault(viewportW, viewportH);
  }

  private createBuiltinDefault(w: number, h: number): LayoutConfiguration {
    const now = Date.now();
    return {
      id: BUILTIN_DEFAULT_ID,
      name: I18n.t('default_layout_name'),
      type: LayoutType.DEFAULT,
      orientation: LayoutOrientation.FOLLOW_SYSTEM,
      useCustomOpacity: false,
      opacity: 50,
      layoutVariants: {},
      backgroundUri: THEME_COLOR_BG_URI,
      createdAt: now,
      updatedAt: now,
    };
  }

  private generateId(): string {
    return `layout_${Date.now()}_${Math.random().toString(36).substring(2, 9)}`;
  }

  async createLayout(name: string, viewportW: number, viewportH: number): Promise<LayoutConfiguration> {
    const now = Date.now();
    const config: LayoutConfiguration = {
      id: this.generateId(),
      name: name,
      type: LayoutType.CUSTOM,
      orientation: LayoutOrientation.FOLLOW_SYSTEM,
      useCustomOpacity: false,
      opacity: 50,
      layoutVariants: {},
      createdAt: now,
      updatedAt: now,
    };

    this.layouts.push(config);
    if (this.layouts.length === 1) {
      this.defaultLayoutId = config.id;
    }
    await this.save();
    return config;
  }

  async updateLayout(config: LayoutConfiguration): Promise<void> {
    const idx = this.layouts.findIndex((l: LayoutConfiguration) => l.id === config.id);
    if (idx >= 0) {
      config.updatedAt = Date.now();
      this.layouts[idx] = config;
      await this.save();
    }
  }

  async deleteLayout(id: string): Promise<void> {
    this.layouts = this.layouts.filter((l: LayoutConfiguration) => l.id !== id);
    if (this.defaultLayoutId === id) {
      this.defaultLayoutId = this.layouts.length > 0 ? this.layouts[0].id : BUILTIN_DEFAULT_ID;
    }
    await this.save();
  }

  async setDefaultLayoutId(id: string): Promise<void> {
    this.defaultLayoutId = id;
    await this.save();
  }

  async renameLayout(id: string, newName: string): Promise<void> {
    const layout = this.layouts.find((l: LayoutConfiguration) => l.id === id);
    if (layout) {
      layout.name = newName;
      layout.updatedAt = Date.now();
      await this.save();
    }
  }

  // ============================================================================
  // 持久化
  // ============================================================================

  private async load(): Promise<void> {
    if (!this.dataPreferences) return;
    try {
      const json = await this.dataPreferences.get(KEY_LAYOUTS, '[]') as string;
      const parsed = JSON.parse(json) as SerializedLayoutConfig[];
      this.layouts = parsed.map(deserializeLayout);
      this.defaultLayoutId = await this.dataPreferences.get(KEY_DEFAULT_ID, BUILTIN_DEFAULT_ID) as string;
      hilog.info(DOMAIN, TAG, 'Loaded %{public}d layouts', this.layouts.length);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Load failed: %{public}s', (err as Error).message);
      this.layouts = [];
    }
  }

  private async save(): Promise<void> {
    if (!this.dataPreferences) return;
    try {
      const serialized = this.layouts.map(serializeLayout);
      await this.dataPreferences.put(KEY_LAYOUTS, JSON.stringify(serialized));
      await this.dataPreferences.put(KEY_DEFAULT_ID, this.defaultLayoutId);
      await this.dataPreferences.flush();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Save failed: %{public}s', (err as Error).message);
    }
  }
}
