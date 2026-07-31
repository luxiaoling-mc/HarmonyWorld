/**
 * melonDS HarmonyOS Port - 布局管理设置页面
 *
 * 严格移植 Android 版 melonDS 的布局管理功能:
 * - 布局列表: 默认布局 + 自定义布局，RadioButton 选择，+ 创建，MoreVert 编辑/删除
 * - 布局编辑器: 全屏黑色背景，组件拖拽，底部控制栏(添加组件+菜单)，缩放控制面板
 * - 属性对话框: 名称、方向、自定义透明度、透明度滑块
 * - 菜单: 属性、撤销更改、重置默认、保存并退出、退出不保存
 *
 * 参考:
 *   Android: LayoutEditorActivity / LayoutEditorView / LayoutEditorManagerView / LayoutsScreen
 *   鸿蒙: ohos/docs/ohosDocs/zh-cn (官方文档)
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { window } from '@kit.ArkUI';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { LayoutConfigManager } from '../../utils/LayoutConfigManager';
import {
  LayoutConfiguration, LayoutComponent, PositionedLayoutComponent, LayoutRect,
  LayoutOrientation, LayoutType, ALL_LAYOUT_COMPONENTS,
  isScreenComponent, getComponentDisplayName, getComponentImageName,
  UILayoutVariant, Orientation, variantToKey, BackgroundMode,
  getBackgroundModeLabel, ALL_BACKGROUND_MODES, LayoutBackground,
  THEME_COLOR_BG_URI,
} from '../../types/LayoutTypes';
import {
  FONT_SIZE_BODY, FONT_SIZE_PAGE_TITLE, FONT_SIZE_SETTING_DESC,
  FONT_SIZE_SETTING_TITLE, FONT_SIZE_SECTION_HEADER, FONT_SIZE_MIN,
  TEXT_PRIMARY, TEXT_SECONDARY, TEXT_DISABLED, TEXT_DANGER,
  TITLE_BAR_BUTTON_BG, TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_PADDING,
  DIALOG_CLOSE_BUTTON_SIZE, DIALOG_CLOSE_BUTTON_HEIGHT, DIALOG_CLOSE_BUTTON_RADIUS,
  OVERLAY_BG, DIALOG_BORDER_RADIUS, DIALOG_PADDING, DIALOG_WIDTH_PERCENT,
  OPACITY_DISABLED, WIDE_SCREEN_BREAKPOINT,
  ICON_SIZE_DIALOG_TITLE, ICON_SIZE_DIALOG_BUTTON,
  INPUT_BORDER_RADIUS, INPUT_HEIGHT,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { LayoutPreviewThumbnail } from '../../components/settings/LayoutPreviewThumbnail';
import { SnapGuideSystem, SnapGuideLine } from '../../utils/SnapGuideSystem';
import { picker } from '@kit.CoreFileKit';
import { ConfirmDialog } from '../../components/ConfirmDialog';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_LayoutsSettings';
const BUILTIN_DEFAULT_ID = '__builtin_default__';

const DS_RATIO = 256 / 192; // 4:3
const WIDESCREEN_RATIO = 16 / 9;
const MIN_COMPONENT_SIZE = 30;
const DEFAULT_COMPONENT_WIDTH = 100;

// ============================================================================
// 页面状态枚举
// ============================================================================

enum PageMode {
  LIST = 'list',
  EDITOR = 'editor',
}

interface SafeBounds {
  left: number
  top: number
  right: number
  bottom: number
  width: number
  height: number
}

interface GridDot {
  x: number
  y: number
}

/**
 * 路由参数接口
 * selectMode: 从 GameConfigSettings 跳转时为 true，选择后回传 layoutId
 * currentLayoutId: 当前 ROM 配置的 layoutId (用于高亮当前选中项)
 */
interface LayoutsSettingsRouterParams {
  selectMode?: boolean;
  currentLayoutId?: string | null;
}

@Entry
@Component
struct LayoutsSettings {
  @State private mode: PageMode = PageMode.LIST;
  @State private isLoading: boolean = true;
  @State private layouts: LayoutConfiguration[] = [];
  @State private selectedLayoutId: string = BUILTIN_DEFAULT_ID;
  @State private refreshKey: number = 0;

  // 选择器模式: 从 GameConfigSettings 跳转过来选择布局 (对齐 Android ActionLauncherItem -> LayoutSelector)
  private isSelectMode: boolean = false;
  private selectModeCurrentId: string | null = null;

  // 编辑器状态
  @State private editingLayout: LayoutConfiguration | null = null;
  @State private initialLayout: LayoutConfiguration | null = null; // 用于撤销
  @State private editorComponents: PositionedLayoutComponent[] = [];
  @State private selectedComponentId: string = '';  // LayoutComponent enum value, '' = none
  @State private editorWidth: number = 360;
  @State private editorHeight: number = 640;
  // 当前编辑器的布局变体 (对齐 Android LayoutEditorViewModel.currentLayoutVariant)
  private currentVariant: UILayoutVariant | null = null;

  // 安全区域偏移 (vp) - 参考 GameView.updateSafeAreaOffsets
  @State private safeTop: number = 0;
  @State private safeBottom: number = 0;
  @State private safeLeft: number = 0;
  @State private safeRight: number = 0;

  // 拖拽状态 (对齐 Android LayoutEditorView 的 touch handling)
  // Android: ACTION_DOWN 记录 downOffsetX/Y, ACTION_MOVE 判断距离>25开始拖拽, ACTION_UP 未拖拽则选中
  private touchDownX: number = 0; // 窗口坐标系下的触摸起始位置
  private touchDownY: number = 0;
  private dragCompStartX: number = 0;
  private dragCompStartY: number = 0;
  private isDragging: boolean = false;
  @State private touchedId: string = ''; // 当前触摸中的组件 (对齐 Android alpha=1 + highlighted)
  // 拖拽偏移量 - 使用 translate 实现视觉移动，避免 ForEach 重建组件导致触摸序列中断
  @State private dragOffsetX: number = 0;
  @State private dragOffsetY: number = 0;
  @State private dragTargetId: string = ''; // 当前正在拖拽的组件

  // 缩放控制状态 (对齐 Android LayoutEditorManagerView 的状态变量)
  @State private showScalingControls: boolean = false;
  @State private showBottomControls: boolean = true;
  @State private currentWidthScale: number = 0;
  @State private currentHeightScale: number = 0;
  @State private selectedViewIsScreen: boolean = false;
  // 对齐 Android: selectedViewMinSize, seekBarWidth.max, seekBarHeight.max
  @State private selectedViewMinSize: number = MIN_COMPONENT_SIZE;
  @State private scalingMaxWidth: number = 0; // 对齐 Android seekBarWidth.max = canvas width (vp)
  @State private scalingMaxHeight: number = 0; // 对齐 Android seekBarHeight.max = canvas height (vp)
  // 对齐 Android: selectedViewAnchor (缩放锚点，基于组件离哪个角最近)
  private selectedViewAnchor: number = 0; // 0=TOP_LEFT, 1=TOP_RIGHT, 2=BOTTOM_LEFT, 3=BOTTOM_RIGHT
  // 组件原始宽高比 (用于缩放时保持比例)
  private selectedComponentRatio: number = 1;

  // 吸附系统
  private snapSystem: SnapGuideSystem = new SnapGuideSystem();
  @State private snapGuideLines: SnapGuideLine[] = [];

  // 对话框状态
  @State private showAddComponentDialog: boolean = false;
  @State private showMenuDialog: boolean = false;
  @State private showPropertiesDialog: boolean = false;
  @State private showBackgroundDialog: boolean = false;
  @State private dialogBackgroundUri: string = '';
  @State private dialogBackgroundMode: BackgroundMode = BackgroundMode.FIT_CENTER;
  // 背景管理页面状态 (对齐 Android BackgroundsActivity)
  @State private showBackgroundManager: boolean = false;
  @State private backgroundList: LayoutBackground[] = [];
  @State private selectedBackgroundId: string = '';
  @State private showBackgroundPreview: boolean = false;
  @State private previewBackground: LayoutBackground | null = null;
  @State private showBackgroundNameInput: boolean = false;
  @State private backgroundNameInputText: string = '';
  @State private pendingBackgroundUri: string = '';
  @State private showNameInputDialog: boolean = false;
  @State private nameInputText: string = I18n.t('custom_layout');
  @State private dialogLayoutName: string = '';
  @State private dialogOrientation: LayoutOrientation = LayoutOrientation.FOLLOW_SYSTEM;
  @State private dialogUseCustomOpacity: boolean = false;
  @State private dialogOpacity: number = 50;
  @State private dialogTargetLayout: LayoutConfiguration | null = null;

  // 主题
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0', gradientStart: '#E8E8E8', gradientEnd: '#A0A0A0', accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  private layoutManager: LayoutConfigManager = LayoutConfigManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private confirmDialogController: CustomDialogController | null = null;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private windowClass: window.Window | null = null;
  private windowInitPromise: Promise<void> | null = null;
  private displayChangeCallback: ((displayId: number) => void) | null = null;

  aboutToAppear(): void {
    // 读取路由参数: 是否为选择器模式 (从 GameConfigSettings 跳转)
    const params = router.getParams() as LayoutsSettingsRouterParams | undefined;
    if (params?.selectMode) {
      this.isSelectMode = true;
      this.selectModeCurrentId = params.currentLayoutId ?? null;
    }

    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);
    this.detectScreenSize();
    this.initSafeAreaMonitoring();
    this.registerDisplayChangeListener();
    this.initAndLoad();
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
    if (this.windowClass) {
      try {
        this.windowClass.off('avoidAreaChange');
      } catch (_e) { /* ignore */ }
    }
    this.unregisterDisplayChangeListener();
  }

  /**
   * 拦截系统返回键 (对齐 Android LayoutEditorActivity.onBackPressedDispatcher)
   * 编辑器模式下: 弹出菜单而不是直接退出
   * 列表模式下: 正常返回
   */
  onBackPress(): boolean {
    if (this.mode === PageMode.EDITOR) {
      this.storeLayoutChanges();
      this.showMenuDialog = true;
      return true; // 消费事件，阻止默认返回
    }
    return false; // 列表模式，走默认返回
  }

  private detectScreenSize(): void {
    try {
      const d = display.getDefaultDisplaySync();
      const dp = d.densityPixels || 1;
      // display.width/height 是物理像素，不随旋转变化，需要根据 orientation 交换
      const isDeviceLandscape = d.orientation === display.Orientation.LANDSCAPE
        || d.orientation === display.Orientation.LANDSCAPE_INVERTED;
      const w = isDeviceLandscape ? Math.max(d.width, d.height) : Math.min(d.width, d.height);
      const h = isDeviceLandscape ? Math.min(d.width, d.height) : Math.max(d.width, d.height);
      this.editorWidth = Math.round(w / dp);
      this.editorHeight = Math.round(h / dp);
    } catch (_e) {
      this.editorWidth = 360;
      this.editorHeight = 640;
    }
  }

  // 编辑器旋转前的方向 (用于检测方向是否真正变化)
  private lastEditorOrientation: string = '';

  /**
   * 注册显示变化监听器 (对齐 GameView.registerDisplayListener)
   * 当设备旋转时，更新编辑器尺寸和当前变体，重新加载组件
   */
  private registerDisplayChangeListener(): void {
    this.displayChangeCallback = (_displayId: number) => {
      const prevWidth = this.editorWidth;
      const prevHeight = this.editorHeight;

      // 编辑器模式下: 先保存旧变体，再更新尺寸
      // 必须在 updateSafeAreaOffsets 之前保存，因为后者会更新 editorWidth/editorHeight 并 clamp 组件
      if (this.mode === PageMode.EDITOR && this.editingLayout) {
        // 预检测方向变化 (使用 display.orientation 而非 editorWidth/editorHeight，因为后者尚未更新)
        const d = display.getDefaultDisplaySync();
        const isDeviceLandscape = d.orientation === display.Orientation.LANDSCAPE
          || d.orientation === display.Orientation.LANDSCAPE_INVERTED;
        const newOrientation = isDeviceLandscape ? 'LANDSCAPE' : 'PORTRAIT';

        if (newOrientation !== this.lastEditorOrientation) {
          // 方向变化: 先保存旧变体 (此时 editorWidth/editorHeight 和组件还是旧方向的)
          this.storeLayoutChanges();
          // 再更新尺寸和安全区域
          this.updateSafeAreaOffsets();
          this.lastEditorOrientation = newOrientation;
          this.currentVariant = LayoutConfigManager.buildVariant(this.editorWidth, this.editorHeight);
          this.loadEditorComponents();
          this.selectedComponentId = '';
          this.showScalingControls = false;
        } else {
          this.updateSafeAreaOffsets();
          if (prevWidth !== this.editorWidth || prevHeight !== this.editorHeight) {
            // 同方向但尺寸变化 (如安全区域更新): 仅 clamp
            this.clampAllComponentsToSafeBounds();
          }
        }
      } else {
        this.updateSafeAreaOffsets();
      }
    };
    try {
      display.on('change', this.displayChangeCallback);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'Failed to register display change listener: %{public}s', (e as Error).message);
    }
  }

  private unregisterDisplayChangeListener(): void {
    if (this.displayChangeCallback) {
      try {
        display.off('change', this.displayChangeCallback);
      } catch (_e) { /* ignore */ }
      this.displayChangeCallback = null;
    }
  }

  // ============================================================================
  // 主题感知颜色工具 (对齐 Index.ets HowToGetGamesDialog / UploadDialog)
  // ============================================================================

  /** 将 hex 颜色字符串转为 number (用于 linearGradient) */
  private hexToNumber(hexColor: string): number {
    const hex = hexColor.startsWith('#') ? hexColor.slice(1) : hexColor;
    return parseInt(hex, 16);
  }

  private getLuminance(hex: string): number {
    const r = parseInt(hex.slice(1, 3), 16) / 255;
    const g = parseInt(hex.slice(3, 5), 16) / 255;
    const b = parseInt(hex.slice(5, 7), 16) / 255;
    const toLinear = (c: number): number => c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
    return 0.2126 * toLinear(r) + 0.7152 * toLinear(g) + 0.0722 * toLinear(b);
  }

  /**
   * 根据主题色亮度计算 noise 纹理透明度 (对齐 iPod 项目 DeviceColorStyle.noiseOpacity)
   *
   * iPod 的规律:
   *   浅色主题 (silver/pink/orange/yellow 等) → noiseOpacity = 1.0
   *   中间色 (blue/brown/green)              → noiseOpacity = 0.6~0.8
   *   深色主题 (black)                        → noiseOpacity = 0.3
   *
   * noise.webp 是白色像素+随机低 alpha 的纹理，深色背景上白色噪点过于突兀需要降低 opacity。
   * 这里基于 gradientStart 亮度线性映射到 [0.3, 1.0] 区间。
   */
  private getNoiseOpacity(): number {
    const lum = this.getLuminance(this.themeColors.gradientStart);
    // lum 范围 [0, 1]，映射到 opacity [0.3, 1.0]
    return 0.3 + lum * 0.7;
  }

  private darkenColor(hex: string, factor: number): string {
    const r = Math.round(parseInt(hex.slice(1, 3), 16) * factor);
    const g = Math.round(parseInt(hex.slice(3, 5), 16) * factor);
    const b = Math.round(parseInt(hex.slice(5, 7), 16) * factor);
    const toHex = (v: number): string => Math.min(255, v).toString(16).padStart(2, '0');
    return `#${toHex(r)}${toHex(g)}${toHex(b)}`;
  }

  private lightenColor(hex: string, minVal: number): string {
    const r = Math.max(parseInt(hex.slice(1, 3), 16), minVal);
    const g = Math.max(parseInt(hex.slice(3, 5), 16), minVal);
    const b = Math.max(parseInt(hex.slice(5, 7), 16), minVal);
    const toHex = (v: number): string => Math.min(255, v).toString(16).padStart(2, '0');
    return `#${toHex(r)}${toHex(g)}${toHex(b)}`;
  }

  private getContrast(hex1: string, hex2: string): number {
    const l1 = this.getLuminance(hex1);
    const l2 = this.getLuminance(hex2);
    return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
  }

  /** 弹窗背景色: 基于 gradientEnd 压暗/提亮 */
  private getThemedDialogBg(): string {
    const base = this.themeColors.gradientEnd;
    const lum = this.getLuminance(base);
    if (lum > 0.05) return this.darkenColor(base, 0.35);
    if (lum < 0.02) return this.lightenColor(base, 0x30);
    return base;
  }

  /** 按钮背景色: 基于 primary + alpha, 对比度不足时回退半透明白 */
  private getThemedButtonBg(): string {
    const bgColor = this.getThemedDialogBg();
    const contrast = this.getContrast(this.themeColors.primary, bgColor);
    if (contrast >= 2.0) {
      return '#40' + this.themeColors.primary.slice(1);
    }
    return TITLE_BAR_BUTTON_BG;
  }

  /** 列表项背景色: 比按钮更淡 */
  private getThemedItemBg(): string {
    const bgColor = this.getThemedDialogBg();
    const contrast = this.getContrast(this.themeColors.primary, bgColor);
    if (contrast >= 1.5) {
      return '#25' + this.themeColors.primary.slice(1);
    }
    return 'rgba(255, 255, 255, 0.12)';
  }

  /** 底部控制栏背景: 基于 gradientEnd 深度压暗 */
  private getThemedBarBg(): string {
    const base = this.themeColors.gradientEnd;
    const lum = this.getLuminance(base);
    if (lum > 0.03) return this.darkenColor(base, 0.25) + 'CC';
    return 'rgba(0, 0, 0, 0.65)';
  }

  /** 编辑器是否使用了亮色背景 (主题色或自定义图片) */
  private hasLightEditorBackground(): boolean {
    if (!this.editingLayout?.backgroundUri) return false;
    if (this.editingLayout.backgroundUri === THEME_COLOR_BG_URI) {
      // 主题色背景: 根据渐变起始色亮度判断
      return this.getLuminance(this.themeColors.gradientStart) > 0.15;
    }
    // 自定义图片背景: 保守地认为可能是亮色
    return true;
  }

  /** 网格点颜色: 暗底用半透明白，亮底用半透明黑 */
  private getGridDotColor(): string {
    return this.hasLightEditorBackground() ? '#55000000' : '#40FFFFFF';
  }

  /** 画布中心十字线颜色 */
  private getCenterCrossColor(): string {
    return this.hasLightEditorBackground() ? '#50FF6600' : '#35FFFF00';
  }

  /** 吸附辅助线颜色 (网格类型) */
  private getGridGuideColor(): string {
    return this.hasLightEditorBackground() ? '#66000000' : '#FFFFFF44';
  }

  private initSafeAreaMonitoring(): void {
    void this.ensureWindowReady();
  }

  private async ensureWindowReady(): Promise<void> {
    if (this.windowClass) return;
    if (this.windowInitPromise) {
      await this.windowInitPromise;
      return;
    }
    this.windowInitPromise = window.getLastWindow(this.context).then((mainWindow: window.Window) => {
      this.windowClass = mainWindow;
      this.updateSafeAreaOffsets();
      try {
        this.windowClass.off('avoidAreaChange');
      } catch (_e) { /* ignore */ }
      this.windowClass.on('avoidAreaChange', (_data) => {
        this.updateSafeAreaOffsets();
      });
    }).catch((err: Error) => {
      hilog.warn(DOMAIN, TAG, 'Failed to init safe area monitoring: %{public}s', err.message);
    }).finally(() => {
      this.windowInitPromise = null;
    });
    await this.windowInitPromise;
  }

  private updateSafeAreaOffsets(): void {
    if (!this.windowClass) return;
    try {
      const defaultDisplay = display.getDefaultDisplaySync();
      const densityPixels = defaultDisplay.densityPixels || 1;
      const physicalW = defaultDisplay.width;
      const physicalH = defaultDisplay.height;

      // display.width/height 是物理像素，不随旋转变化
      // 使用 display.orientation 判断当前方向，横屏时交换宽高
      const isDeviceLandscape = defaultDisplay.orientation === display.Orientation.LANDSCAPE
        || defaultDisplay.orientation === display.Orientation.LANDSCAPE_INVERTED;
      const screenWidthPx = isDeviceLandscape ? Math.max(physicalW, physicalH) : Math.min(physicalW, physicalH);
      const screenHeightPx = isDeviceLandscape ? Math.min(physicalW, physicalH) : Math.max(physicalW, physicalH);

      this.editorWidth = Math.round(screenWidthPx / densityPixels);
      this.editorHeight = Math.round(screenHeightPx / densityPixels);

      const isLandscape = this.editorWidth > this.editorHeight;

      const capInset = (value: number, max: number, name: string): number => {
        if (value <= 0) return 0;
        if (value > max / 2) {
          hilog.warn(DOMAIN, TAG, 'Inset too large (%{public}s=%{public}d, max=%{public}d), capping', name, value, max);
          return Math.floor(max / 2);
        }
        return value;
      };

      const systemArea = this.windowClass.getWindowAvoidAreaIgnoringVisibility(window.AvoidAreaType.TYPE_SYSTEM);
      const cutoutArea = this.windowClass.getWindowAvoidAreaIgnoringVisibility(window.AvoidAreaType.TYPE_CUTOUT);
      let navIndicatorArea: window.AvoidArea | null = null;
      try {
        navIndicatorArea = this.windowClass.getWindowAvoidAreaIgnoringVisibility(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      } catch (_e) { /* ignore */ }

      const toPx = (raw: number): number => {
        if (raw > 0 && raw !== Math.floor(raw)) {
          return Math.round(raw * densityPixels);
        }
        return raw;
      };

      const avoidTop = toPx(Math.max(systemArea.topRect.height, cutoutArea.topRect.height));
      const avoidBottom = toPx(Math.max(
        systemArea.bottomRect.height,
        navIndicatorArea ? navIndicatorArea.bottomRect.height : 0
      ));
      const avoidLeft = toPx(Math.max(
        systemArea.leftRect.width,
        cutoutArea.leftRect.width,
        navIndicatorArea ? navIndicatorArea.leftRect.width : 0
      ));
      const avoidRight = toPx(Math.max(
        systemArea.rightRect.width,
        cutoutArea.rightRect.width,
        navIndicatorArea ? navIndicatorArea.rightRect.width : 0
      ));

      if (isLandscape) {
        const symmetricOffset = capInset(Math.max(avoidLeft, avoidRight), screenWidthPx, 'symmetric_avoid');
        this.safeTop = 0;
        this.safeBottom = 0;
        this.safeLeft = symmetricOffset / densityPixels;
        this.safeRight = symmetricOffset / densityPixels;
      } else {
        this.safeTop = capInset(avoidTop, screenHeightPx, 'top_avoid') / densityPixels;
        this.safeBottom = capInset(avoidBottom, screenHeightPx, 'bottom_avoid') / densityPixels;
        this.safeLeft = 0;
        this.safeRight = 0;
      }
      if (this.mode === PageMode.EDITOR) {
        this.clampAllComponentsToSafeBounds();
      }

      defaultDisplay.getCutoutInfo().then((cutoutInfo: display.CutoutInfo) => {
        let cutoutTop = 0;
        let cutoutBottom = 0;
        let cutoutLeft = 0;
        let cutoutRight = 0;
        if (cutoutInfo.boundingRects && cutoutInfo.boundingRects.length > 0) {
          for (const rect of cutoutInfo.boundingRects) {
            const centerX = rect.left + rect.width / 2;
            const centerY = rect.top + rect.height / 2;
            if (centerY <= screenHeightPx / 2) {
              cutoutTop = Math.max(cutoutTop, Math.min(rect.height, rect.top + rect.height));
            } else {
              cutoutBottom = Math.max(cutoutBottom, Math.min(rect.height, screenHeightPx - rect.top));
            }
            if (centerX <= screenWidthPx / 2) {
              cutoutLeft = Math.max(cutoutLeft, Math.min(rect.width, rect.left + rect.width));
            } else {
              cutoutRight = Math.max(cutoutRight, Math.min(rect.width, screenWidthPx - rect.left));
            }
          }
        }

        let waterfallTop = 0;
        let waterfallBottom = 0;
        let waterfallLeft = 0;
        let waterfallRight = 0;
        if (cutoutInfo.waterfallDisplayAreaRects) {
          const w = cutoutInfo.waterfallDisplayAreaRects;
          waterfallTop = w.top.height;
          waterfallBottom = w.bottom.height;
          waterfallLeft = w.left.width;
          waterfallRight = w.right.width;
        }

        const topOffsetPx = capInset(Math.max(avoidTop, cutoutTop, waterfallTop), screenHeightPx, 'top');
        const bottomOffsetPx = capInset(Math.max(avoidBottom, cutoutBottom, waterfallBottom), screenHeightPx, 'bottom');
        const leftOffsetPx = capInset(Math.max(avoidLeft, cutoutLeft, waterfallLeft), screenWidthPx, 'left');
        const rightOffsetPx = capInset(Math.max(avoidRight, cutoutRight, waterfallRight), screenWidthPx, 'right');

        if (isLandscape) {
          const symmetricOffset = capInset(Math.max(leftOffsetPx, rightOffsetPx), screenWidthPx, 'symmetric');
          this.safeTop = 0;
          this.safeBottom = 0;
          this.safeLeft = symmetricOffset / densityPixels;
          this.safeRight = symmetricOffset / densityPixels;
        } else {
          this.safeTop = topOffsetPx / densityPixels;
          this.safeBottom = bottomOffsetPx / densityPixels;
          this.safeLeft = 0;
          this.safeRight = 0;
        }

        if (this.mode === PageMode.EDITOR) {
          this.clampAllComponentsToSafeBounds();
        }
      }).catch((_err: Error) => {
        return;
      });
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Failed to get safe area: %{public}s', (err as Error).message);
    }
  }

  private getSafeBounds(): SafeBounds {
    const left = this.safeLeft;
    const top = this.safeTop;
    const right = this.editorWidth - this.safeRight;
    const bottom = this.editorHeight - this.safeBottom;
    const bounds: SafeBounds = {
      left,
      top,
      right,
      bottom,
      width: Math.max(0, right - left),
      height: Math.max(0, bottom - top),
    };
    return bounds;
  }

  private buildDefaultPortraitComponentsForCurrentSafeArea(): PositionedLayoutComponent[] {
    const b = this.getSafeBounds();
    // 对齐 native CalculateScreenLayout: availableH = viewportHeight - screenTopOffset - screenGap
    // 屏幕高度计算不应减去 safeBottom，否则编辑器中的 NDS 屏幕会比游戏内更矮
    // 按钮超出安全区域的部分由 clampAllComponentsToSafeBounds 处理
    const layoutHeight = this.editorHeight - this.safeTop;
    const base = this.layoutManager.buildDefaultPortraitLayout(b.width, layoutHeight);
    const mapped = base.map((c: PositionedLayoutComponent): PositionedLayoutComponent => {
      return {
        rect: {
          x: Math.round(c.rect.x + b.left),
          y: Math.round(c.rect.y + b.top),
          width: c.rect.width,
          height: c.rect.height,
        },
        component: c.component
      };
    });

    // 对齐游戏内 VirtualButtonLayer.getPortraitControlMetrics(): actionRow 需要考虑 safeBottom
    const topScreen = mapped.find((c: PositionedLayoutComponent) => c.component === LayoutComponent.TOP_SCREEN);
    const screenH = topScreen ? topScreen.rect.height : Math.round(b.width / DS_RATIO);
    const large = 140;
    const small = 40;
    const minSpacing = 48;
    const safeBottomY = this.editorHeight - this.safeBottom;
    const dpadAbxyY = safeBottomY - large;
    let desiredActionRowY = Math.round(b.top + screenH);
    if (desiredActionRowY + small + minSpacing > dpadAbxyY) {
      desiredActionRowY = Math.round(b.top);
    }

    const actionRowComponents: LayoutComponent[] = [
      LayoutComponent.BUTTON_L,
      LayoutComponent.BUTTON_QUICK_LOAD,
      LayoutComponent.BUTTON_PAUSE,
      LayoutComponent.BUTTON_FAST_FORWARD_TOGGLE,
      LayoutComponent.BUTTON_MORE,
      LayoutComponent.BUTTON_R,
    ];

    return mapped.map((c: PositionedLayoutComponent): PositionedLayoutComponent => {
      if (actionRowComponents.indexOf(c.component) < 0) return c;
      return {
        rect: { x: c.rect.x, y: desiredActionRowY, width: c.rect.width, height: c.rect.height },
        component: c.component
      };
    });
  }

  private buildDefaultLandscapeComponentsForCurrentSafeArea(): PositionedLayoutComponent[] {
    const b = this.getSafeBounds();
    const base = this.layoutManager.buildDefaultLandscapeLayout(b.width, b.height);
    return base.map((c: PositionedLayoutComponent): PositionedLayoutComponent => {
      return {
        rect: {
          x: Math.round(c.rect.x + b.left),
          y: Math.round(c.rect.y + b.top),
          width: c.rect.width,
          height: c.rect.height,
        },
        component: c.component
      };
    });
  }

  private clampAllComponentsToSafeBounds(): void {
    const b = this.getSafeBounds();
    const updated: PositionedLayoutComponent[] = [];
    let changed = false;
    for (const item of this.editorComponents) {
      const maxX = b.right - item.rect.width;
      const maxY = b.bottom - item.rect.height;
      const nextX = Math.round(Math.max(b.left, Math.min(item.rect.x, maxX)));
      const nextY = Math.round(Math.max(b.top, Math.min(item.rect.y, maxY)));
      if (nextX !== item.rect.x || nextY !== item.rect.y) {
        changed = true;
        updated.push({
          rect: { x: nextX, y: nextY, width: item.rect.width, height: item.rect.height },
          component: item.component
        });
      } else {
        updated.push(item);
      }
    }
    const next: PositionedLayoutComponent[] = changed ? updated : this.editorComponents.slice();
    const topIdx = next.findIndex((c: PositionedLayoutComponent) => c.component === LayoutComponent.TOP_SCREEN);
    const bottomIdx = next.findIndex((c: PositionedLayoutComponent) => c.component === LayoutComponent.BOTTOM_SCREEN);
    if (topIdx >= 0 && bottomIdx >= 0) {
      const topRect = next[topIdx].rect;
      const bottomRect = next[bottomIdx].rect;
      const isLandscape = this.editorWidth > this.editorHeight;
      // 检查屏幕矩形是否发生实际重叠（而不是仅靠近/对齐）
      const left = Math.max(topRect.x, bottomRect.x);
      const right = Math.min(topRect.x + topRect.width, bottomRect.x + bottomRect.width);
      const top = Math.max(topRect.y, bottomRect.y);
      const bottom = Math.min(topRect.y + topRect.height, bottomRect.y + bottomRect.height);
      const overlapping = (right - left) > 0 && (bottom - top) > 0;
      if (overlapping) {
        const defaults = isLandscape
          ? this.buildDefaultLandscapeComponentsForCurrentSafeArea()
          : this.buildDefaultPortraitComponentsForCurrentSafeArea();
        const dt = defaults.find((c: PositionedLayoutComponent) => c.component === LayoutComponent.TOP_SCREEN);
        const db = defaults.find((c: PositionedLayoutComponent) => c.component === LayoutComponent.BOTTOM_SCREEN);
        if (dt && db) {
          next[topIdx] = {
            rect: { x: dt.rect.x, y: dt.rect.y, width: dt.rect.width, height: dt.rect.height },
            component: LayoutComponent.TOP_SCREEN
          };
          next[bottomIdx] = {
            rect: { x: db.rect.x, y: db.rect.y, width: db.rect.width, height: db.rect.height },
            component: LayoutComponent.BOTTOM_SCREEN
          };
          changed = true;
        }
      }
    }
    if (changed) {
      this.editorComponents = next;
      this.refreshKey++;
    }
  }

  private async initAndLoad(): Promise<void> {
    try {
      if (!this.layoutManager.isInitialized()) {
        await this.layoutManager.init(this.context);
      }
      this.reloadLayouts();
      this.loadBackgroundList();
      this.isLoading = false;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Init failed: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private reloadLayouts(): void {
    this.layouts = this.layoutManager.getLayouts().slice();
    if (this.isSelectMode) {
      // 选择器模式: 高亮当前 ROM 配置的 layoutId
      // null 表示"使用全局布局"，用空字符串标识
      this.selectedLayoutId = this.selectModeCurrentId ?? '';
    } else {
      this.selectedLayoutId = this.layoutManager.getDefaultLayoutId();
    }
    this.refreshKey++;
  }

  // ============================================================================
  // 列表操作 (对齐 Android LayoutsScreen)
  // ============================================================================

  private async onSetSelected(id: string): Promise<void> {
    if (this.isSelectMode) {
      // 选择器模式: 将选中的 layoutId 存入 AppStorage 并返回
      // 空字符串表示"使用全局布局" (对齐 Android: layoutId=null)
      // 非空字符串表示使用指定布局 (包括 BUILTIN_DEFAULT_ID)
      AppStorage.setOrCreate('layoutPickerResult', id);
      router.back();
      return;
    }
    await this.layoutManager.setDefaultLayoutId(id);
    this.reloadLayouts();
  }

  private async onDeleteLayout(): Promise<void> {
    if (!this.dialogTargetLayout) return;
    await this.layoutManager.deleteLayout(this.dialogTargetLayout.id);
    this.reloadLayouts();
    this.dialogTargetLayout = null;
  }

  // ============================================================================
  // 编辑器操作 (对齐 Android LayoutEditorActivity / LayoutEditorViewModel)
  // ============================================================================

  /** 打开编辑器 - 新建布局 (对齐 Android: + 按钮直接打开编辑器，无名称对话框) */
  private async openEditorForNew(): Promise<void> {
    await this.ensureWindowReady();
    this.updateSafeAreaOffsets();
    const layout = await this.layoutManager.createLayout('', this.editorWidth, this.editorHeight);
    // 新建布局: layoutVariants 为空，编辑器通过 getOptimalLayoutForVariant 获取默认布局
    this.editingLayout = JSON.parse(JSON.stringify(layout)) as LayoutConfiguration;
    this.initialLayout = JSON.parse(JSON.stringify(layout)) as LayoutConfiguration;
    this.currentVariant = LayoutConfigManager.buildVariant(this.editorWidth, this.editorHeight);
    this.lastEditorOrientation = this.editorWidth > this.editorHeight ? 'LANDSCAPE' : 'PORTRAIT';
    this.loadEditorComponents();
    this.selectedComponentId = '';
    this.showScalingControls = false;
    this.showBottomControls = true;
    this.updateSafeAreaOffsets();
    this.mode = PageMode.EDITOR;
  }

  /**
   * 构建布局项的操作菜单项 - 使用 bindMenu 对齐首页"启动固件"交互
   */
  private getLayoutItemMenuItems(layout: LayoutConfiguration): MenuElement[] {
    return [
      {
        value: I18n.t('edit'),
        action: () => {
          this.openEditorForEdit(layout);
        }
      },
      {
        value: I18n.t('delete'),
        action: () => {
          this.dialogTargetLayout = layout;
          this.confirmDialogController = new CustomDialogController({
            builder: ConfirmDialog({
              themeColors: this.themeColors,
              title: I18n.t('delete_layout'),
              message: I18n.tf1('layout_delete_confirm_fmt', 'name', layout.name),
              titleIcon: CupertinoIcons.trash,
              titleIconColor: TEXT_DANGER,
              cancelText: I18n.t('cancel'),
              confirmText: I18n.t('delete'),
              confirmTextColor: TEXT_DANGER,
              confirmIcon: CupertinoIcons.trash,
              confirmIconColor: TEXT_DANGER,
              onConfirm: () => {
                this.onDeleteLayout();
              }
            }),
            autoCancel: true,
            alignment: DialogAlignment.Center,
            customStyle: true,
            maskColor: 'rgba(0, 0, 0, 0.6)',
            backgroundBlurStyle: BlurStyle.Regular,
          });
          this.confirmDialogController.open();
        }
      }
    ];
  }

  /** 打开编辑器 - 编辑已有布局 */
  private async openEditorForEdit(layout: LayoutConfiguration): Promise<void> {
    await this.ensureWindowReady();
    this.updateSafeAreaOffsets();
    this.editingLayout = JSON.parse(JSON.stringify(layout)) as LayoutConfiguration;
    this.initialLayout = JSON.parse(JSON.stringify(layout)) as LayoutConfiguration;
    this.currentVariant = LayoutConfigManager.buildVariant(this.editorWidth, this.editorHeight);
    this.lastEditorOrientation = this.editorWidth > this.editorHeight ? 'LANDSCAPE' : 'PORTRAIT';
    this.loadEditorComponents();
    this.selectedComponentId = '';
    this.showScalingControls = false;
    this.showBottomControls = true;
    this.updateSafeAreaOffsets();
    this.mode = PageMode.EDITOR;
  }

  private loadEditorComponents(): void {
    if (!this.editingLayout || !this.currentVariant) return;
    const key = variantToKey(this.currentVariant);
    const hasSavedVariant = !!this.editingLayout.layoutVariants[key];

    let components: PositionedLayoutComponent[];
    if (hasSavedVariant) {
      // 有保存的变体，直接使用
      components = this.editingLayout.layoutVariants[key].components;
    } else {
      // 无保存的变体，检查是否有同方向的其他尺寸变体可回退
      const similar = this.layoutManager.getOptimalLayoutForVariant(this.editingLayout, this.currentVariant);
      // 判断是否命中了已保存的变体 (非默认生成)
      const hasAnySavedForOrientation = Object.keys(this.editingLayout.layoutVariants).some((k: string) => {
        const v = k.match(/_(PORTRAIT|LANDSCAPE)$/);
        return v !== null && v[1] === this.currentVariant!.orientation;
      });
      if (hasAnySavedForOrientation) {
        // 有同方向的已保存变体，使用回退结果
        components = similar;
      } else {
        // 完全没有该方向的变体，使用安全区域感知的默认布局
        if (this.currentVariant.orientation === Orientation.LANDSCAPE) {
          components = this.buildDefaultLandscapeComponentsForCurrentSafeArea();
        } else {
          components = this.buildDefaultPortraitComponentsForCurrentSafeArea();
        }
      }
    }

    this.editorComponents = components.map(
      (c: PositionedLayoutComponent): PositionedLayoutComponent => {
        return {
          rect: { x: c.rect.x, y: c.rect.y, width: c.rect.width, height: c.rect.height },
          component: c.component
        };
      }
    );
    this.clampAllComponentsToSafeBounds();
    this.refreshKey++;
  }

  /** 保存当前编辑器组件到布局配置 (对齐 Android saveLayoutToCurrentConfiguration) */
  private storeLayoutChanges(): void {
    if (!this.editingLayout || !this.currentVariant) return;
    const key = variantToKey(this.currentVariant);
    const components = this.editorComponents.map(
      (c: PositionedLayoutComponent): PositionedLayoutComponent => {
        return {
          rect: { x: c.rect.x, y: c.rect.y, width: c.rect.width, height: c.rect.height },
          component: c.component
        };
      }
    );
    this.editingLayout.layoutVariants[key] = { components: components };
  }

  /** 保存并退出 (对齐 Android MenuOption.SAVE_AND_EXIT) */
  private async saveAndExit(): Promise<void> {
    this.storeLayoutChanges();
    if (this.editingLayout) {
      // 如果没有名称，使用默认名称
      if (!this.editingLayout.name || this.editingLayout.name.trim().length === 0) {
        this.editingLayout.name = I18n.t('custom_layout');
      }
      this.editingLayout.updatedAt = Date.now();
      await this.layoutManager.updateLayout(this.editingLayout);
    }
    this.reloadLayouts();
    this.mode = PageMode.LIST;
  }

  /** 退出不保存 (对齐 Android MenuOption.EXIT_WITHOUT_SAVING) */
  private async exitWithoutSaving(): Promise<void> {
    // 如果是新建的布局且没有保存过，删除它
    if (this.editingLayout && this.initialLayout) {
      if (!this.initialLayout.name || this.initialLayout.name.trim().length === 0) {
        // 新建的布局，删除
        await this.layoutManager.deleteLayout(this.editingLayout.id);
      } else {
        // 已有布局，恢复初始状态
        await this.layoutManager.updateLayout(this.initialLayout);
      }
    }
    this.reloadLayouts();
    this.mode = PageMode.LIST;
  }

  /** 撤销更改 (对齐 Android MenuOption.REVERT) */
  private revertChanges(): void {
    if (this.initialLayout) {
      this.editingLayout = JSON.parse(JSON.stringify(this.initialLayout)) as LayoutConfiguration;
      this.loadEditorComponents();
      this.selectedComponentId = '';
      this.showScalingControls = false;
      this.showBottomControls = true;
    }
  }

  /** 重置默认 (对齐 Android MenuOption.RESET → LayoutEditorViewModel.resetLayout) */
  private async resetToDefault(): Promise<void> {
    if (!this.editingLayout) return;
    this.editingLayout.orientation = LayoutOrientation.FOLLOW_SYSTEM;
    this.editingLayout.useCustomOpacity = false;
    this.editingLayout.opacity = 50;
    // 对齐 Android: resetLayout() 清空 layoutVariants，让 getOptimalLayoutForVariant 回退到默认布局
    this.editingLayout.layoutVariants = {};
    this.loadEditorComponents();
    this.selectedComponentId = '';
    this.showScalingControls = false;
    this.showBottomControls = true;
  }

  // ============================================================================
  // 组件操作 (对齐 Android LayoutEditorView)
  // ============================================================================

  /** 添加组件 (对齐 Android addLayoutComponent) */
  private addComponent(component: LayoutComponent): void {
    const compWidth = this.getDefaultComponentSize(component);
    const compHeight = Math.round(compWidth / this.getComponentAspectRatio(component));
    const b = this.getSafeBounds();
    const newComp: PositionedLayoutComponent = {
      rect: { x: Math.round(b.left), y: Math.round(b.top), width: compWidth, height: compHeight },
      component: component,
    };
    this.editorComponents = this.editorComponents.concat([newComp]);
    this.refreshKey++;
  }

  private getComponentAspectRatio(component: LayoutComponent): number {
    if (isScreenComponent(component)) return DS_RATIO;
    if (component === LayoutComponent.DPAD || component === LayoutComponent.BUTTONS) return 1.0;
    return 1.0; // 默认正方形
  }

  /** 获取组件默认尺寸 (对齐 LayoutConfigManager 默认布局的尺寸) */
  private getDefaultComponentSize(component: LayoutComponent): number {
    if (isScreenComponent(component)) return DEFAULT_COMPONENT_WIDTH;
    if (component === LayoutComponent.DPAD || component === LayoutComponent.BUTTONS) return 140;
    if (component === LayoutComponent.BUTTON_L || component === LayoutComponent.BUTTON_R) return 50;
    return 40; // small: SELECT, START, HINGE, 麦克风, 快进等
  }

  /** 判断当前选中组件是否不可删除 (更多按钮 + 屏幕组件) */
  private isComponentUndeletable(): boolean {
    if (!this.selectedComponentId) return false;
    return this.selectedComponentId === LayoutComponent.BUTTON_MORE ||
      isScreenComponent(this.selectedComponentId as LayoutComponent);
  }

  /** 删除选中组件 (对齐 Android deleteSelectedView) */
  private deleteSelectedComponent(): void {
    if (!this.selectedComponentId) return;
    // 更多按钮和屏幕组件不可删除
    if (this.selectedComponentId === LayoutComponent.BUTTON_MORE) return;
    if (isScreenComponent(this.selectedComponentId as LayoutComponent)) return;
    this.editorComponents = this.editorComponents.filter(
      (c: PositionedLayoutComponent) => c.component !== this.selectedComponentId
    );
    this.selectedComponentId = '';
    this.showScalingControls = false;
    this.showBottomControls = true;
    this.refreshKey++;
  }

  /**
   * 选中组件 (严格对齐 Android LayoutEditorView.selectView)
   *
   * Android 逻辑:
   *   1. 计算组件到四个角的距离，选择最近的角作为缩放锚点
   *   2. 计算 widthScale / heightScale
   *   3. 调用 onViewSelectedListener(view, widthScale, heightScale, width, height, minComponentSize)
   *   4. ManagerView.showScalingControls 设置 seekBar.max = maxWidth/maxHeight
   */
  private selectComponent(index: number): void {
    if (index < 0 || index >= this.editorComponents.length) return;
    const comp = this.editorComponents[index];
    this.selectedComponentId = comp.component;
    this.selectedViewIsScreen = isScreenComponent(comp.component);

    const b = this.getSafeBounds();
    const canvasW = b.width;
    const canvasH = b.height;

    // === 计算缩放锚点 (对齐 Android selectView 的 anchorDistances) ===
    const x = comp.rect.x;
    const y = comp.rect.y;
    const w = comp.rect.width;
    const h = comp.rect.height;

    // 计算组件原始宽高比
    this.selectedComponentRatio = w / h;

    const distTopLeft = (x - b.left) * (x - b.left) + (y - b.top) * (y - b.top);
    const distTopRight = (b.right - (x + w)) * (b.right - (x + w)) + (y - b.top) * (y - b.top);
    const distBottomLeft = (x - b.left) * (x - b.left) + (b.bottom - (y + h)) * (b.bottom - (y + h));
    const distBottomRight = (b.right - (x + w)) * (b.right - (x + w)) + (b.bottom - (y + h)) * (b.bottom - (y + h));

    let minDist = distTopLeft;
    this.selectedViewAnchor = 0; // TOP_LEFT
    if (distTopRight < minDist) { minDist = distTopRight; this.selectedViewAnchor = 1; } // TOP_RIGHT
    if (distBottomLeft < minDist) { minDist = distBottomLeft; this.selectedViewAnchor = 2; } // BOTTOM_LEFT
    if (distBottomRight < minDist) { this.selectedViewAnchor = 3; } // BOTTOM_RIGHT

    // === 计算缩放比例 (对齐 Android: widthScale = (view.getWidth() - minComponentSize) / (width - minComponentSize)) ===
    const widthScale = (w - MIN_COMPONENT_SIZE) / Math.max(1, canvasW - MIN_COMPONENT_SIZE);
    const heightScale = (h - MIN_COMPONENT_SIZE) / Math.max(1, canvasH - MIN_COMPONENT_SIZE);

    // === 对齐 Android ManagerView.showScalingControls 参数 ===
    this.scalingMaxWidth = canvasW;
    this.scalingMaxHeight = canvasH;
    this.selectedViewMinSize = MIN_COMPONENT_SIZE;
    this.currentWidthScale = widthScale;
    this.currentHeightScale = heightScale;

    // 不再设置 selectedAspectRatio, selectedAlpha, selectedOnTop，因为 UI 已简化

    this.showScalingControls = true;
    this.showBottomControls = false;
  }

  /** 取消选中 (对齐 Android deselectCurrentView) */
  private deselectComponent(): void {
    this.selectedComponentId = '';
    this.showScalingControls = false;
    this.showBottomControls = true;
  }

  /** 水平居中 (对齐 Android centerSelectedViewHorizontally) */
  private centerHorizontally(): void {
    const idx = this.editorComponents.findIndex((c: PositionedLayoutComponent) => c.component === this.selectedComponentId);
    if (idx < 0) return;
    const comp = this.editorComponents[idx];
    const b = this.getSafeBounds();
    const centerX = Math.round(b.left + (b.width - comp.rect.width) / 2);
    this.updateComponentPosition(idx, centerX, comp.rect.y);
  }

  /** 垂直居中 (对齐 Android centerSelectedViewVertically) */
  private centerVertically(): void {
    const idx = this.editorComponents.findIndex((c: PositionedLayoutComponent) => c.component === this.selectedComponentId);
    if (idx < 0) return;
    const comp = this.editorComponents[idx];
    const b = this.getSafeBounds();
    const centerY = Math.round(b.top + (b.height - comp.rect.height) / 2);
    this.updateComponentPosition(idx, comp.rect.x, centerY);
  }

  /** 更新组件位置 */
  private updateComponentPosition(index: number, newX: number, newY: number): void {
    const updated: PositionedLayoutComponent[] = [];
    for (let i = 0; i < this.editorComponents.length; i++) {
      if (i === index) {
        const comp = this.editorComponents[i];
        updated.push({
          rect: { x: Math.round(newX), y: Math.round(newY), width: comp.rect.width, height: comp.rect.height },
          component: comp.component
        });
      } else {
        updated.push(this.editorComponents[i]);
      }
    }
    this.editorComponents = updated;
    this.refreshKey++;
  }

  /**
   * 缩放选中组件 (严格对齐 Android LayoutEditorView.scaleSelectedView)
   *
   * Android 逻辑:
   *   根据 selectedViewAnchor 决定缩放时哪个角固定:
   *   - TOP_LEFT: 左上角固定，右下角移动
   *   - TOP_RIGHT: 右上角固定，左下角移动 (viewX = oldX + oldW - newW)
   *   - BOTTOM_LEFT: 左下角固定，右上角移动 (viewY = oldY + oldH - newH)
   *   - BOTTOM_RIGHT: 右下角固定，左上角移动 (viewX/Y 都调整)
   *   然后边界检查确保不超出画布
   */
  private scaleSelectedView(widthScale: number, heightScale: number): void {
    const idx = this.editorComponents.findIndex((c: PositionedLayoutComponent) => c.component === this.selectedComponentId);
    if (idx < 0) return;
    const comp = this.editorComponents[idx];

    const canvasW = this.scalingMaxWidth;
    const canvasH = this.scalingMaxHeight;
    const minSize = this.selectedViewMinSize;

    const newW = Math.round((canvasW - minSize) * widthScale + minSize);
    const newH = Math.round((canvasH - minSize) * heightScale + minSize);

    let viewX: number;
    let viewY: number;
    const b = this.getSafeBounds();

    if (this.selectedViewAnchor === 0) {
      // TOP_LEFT: 左上角固定
      viewX = comp.rect.x;
      viewY = comp.rect.y;
      if (viewX + newW > b.right) viewX = b.right - newW;
      if (viewY + newH > b.bottom) viewY = b.bottom - newH;
    } else if (this.selectedViewAnchor === 1) {
      // TOP_RIGHT: 右上角固定
      viewX = comp.rect.x + comp.rect.width - newW;
      viewY = comp.rect.y;
      if (viewX < b.left) viewX = b.left;
      if (viewY + newH > b.bottom) viewY = b.bottom - newH;
    } else if (this.selectedViewAnchor === 2) {
      // BOTTOM_LEFT: 左下角固定
      viewX = comp.rect.x;
      viewY = comp.rect.y + comp.rect.height - newH;
      if (viewX + newW > b.right) viewX = b.right - newW;
      if (viewY < b.top) viewY = b.top;
    } else {
      // BOTTOM_RIGHT: 右下角固定
      viewX = comp.rect.x + comp.rect.width - newW;
      viewY = comp.rect.y + comp.rect.height - newH;
      if (viewX < b.left) viewX = b.left;
      if (viewY < b.top) viewY = b.top;
    }

    const updated: PositionedLayoutComponent[] = [];
    for (let i = 0; i < this.editorComponents.length; i++) {
      if (i === idx) {
        updated.push({
          rect: { x: Math.round(viewX), y: Math.round(viewY), width: newW, height: newH },
          component: comp.component
        });
      } else {
        updated.push(this.editorComponents[i]);
      }
    }
    this.editorComponents = updated;
    this.refreshKey++;
  }

  /** 获取未添加的组件列表 (对齐 Android openButtonsMenu) */
  private getAvailableComponents(): LayoutComponent[] {
    const instantiated = new Set<string>();
    for (const comp of this.editorComponents) {
      instantiated.add(comp.component);
    }
    return ALL_LAYOUT_COMPONENTS.filter((c: LayoutComponent) => !instantiated.has(c));
  }

  // ============================================================================
  // 构建 UI
  // ============================================================================

  build() {
    Stack() {
      if (this.mode === PageMode.LIST) {
        WaveBackground({ themeColors: this.themeColors, isPlaying: this.isWaveAnimationPlaying })
      }

      Column() {
        if (this.mode === PageMode.LIST) {
          this.ListModeUI()
        } else {
          this.EditorModeUI()
        }
      }
      .width('100%')
      .height('100%')

      // 对话框层
      if (this.showAddComponentDialog) {
        this.AddComponentDialog()
      }
      if (this.showMenuDialog) {
        this.MenuDialog()
      }
      if (this.showPropertiesDialog) {
        this.PropertiesDialog()
      }
      if (this.showBackgroundDialog) {
        this.BackgroundDialog()
      }
      if (this.showBackgroundManager) {
        this.BackgroundManagerDialog()
      }
      if (this.showBackgroundPreview) {
        this.BackgroundPreviewDialog()
      }
      if (this.showBackgroundNameInput) {
        this.BackgroundNameInputDialog()
      }
      if (this.showNameInputDialog) {
        this.NameInputDialog()
      }
    }
    .width('100%')
    .height('100%')
  }

  // ============================================================================
  // 列表模式 UI (对齐 Android LayoutsScreen)
  // ============================================================================

  @Builder
  ListModeUI() {
    // 标题栏 (对齐 Android TopAppBar: 返回 + 标题 + 添加按钮)
    Row() {
      Button({ type: ButtonType.Normal }) {
        SymbolGlyph($r('sys.symbol.arrow_left')).fontSize(ICON_SIZE_DIALOG_TITLE).fontColor(['#FFFFFF'])
      }
      .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
      .borderRadius(TITLE_BAR_BUTTON_RADIUS)
      .backgroundColor(TITLE_BAR_BUTTON_BG)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); router.back(); })

      Text(I18n.t('layout_manager_title'))
        .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
        .margin({ left: 16 })

      Blank()

      // + 按钮: 直接打开编辑器创建新布局 (对齐 Android onCreateLayout)
      Button({ type: ButtonType.Normal }) {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(ICON_SIZE_DIALOG_TITLE).fontColor(['#FFFFFF'])
      }
      .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
      .borderRadius(TITLE_BAR_BUTTON_RADIUS)
      .backgroundColor(TITLE_BAR_BUTTON_BG)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
        this.openEditorForNew();
      })
    }
    .width('100%')
    .padding({
      left: TITLE_BAR_PADDING.left, right: TITLE_BAR_PADDING.right,
      top: TITLE_BAR_PADDING.top, bottom: TITLE_BAR_PADDING.bottom
    })

    if (this.isLoading) {
      Column() {
        LoadingProgress().width(48).height(48)
        Text(I18n.t('loading')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 8 })
      }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
    } else {
      // 布局列表 (对齐 Android LazyColumn with items)
      Scroll() {
        Column() {
          // 选择器模式: 在顶部显示"使用全局布局"选项 (对齐 Android getGlobalLayoutPlaceholder)
          if (this.isSelectMode) {
            this.LayoutListItem_UseGlobal()
            Divider().color('rgba(255,255,255,0.1)').margin({ left: 16, right: 16 })
          }

          // 默认布局 (对齐 Android: 始终显示 Default 布局项)
          this.LayoutListItem_Default()

          // 分隔线
          Divider().color('rgba(255,255,255,0.1)').margin({ left: 16, right: 16 })

          // 自定义布局列表
          ForEach(this.layouts, (layout: LayoutConfiguration) => {
            this.LayoutListItem_Custom(layout)
            Divider().color('rgba(255,255,255,0.1)').margin({ left: 16, right: 16 })
          }, (layout: LayoutConfiguration) => `${layout.id}_${this.refreshKey}`)

          Blank().height(24)
        }.width('100%')
      }
      .width('100%').layoutWeight(1)
      .scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
    }
  }

  /** "使用全局布局"列表项 — 仅在选择器模式显示 (对齐 Android getGlobalLayoutPlaceholder) */
  @Builder
  LayoutListItem_UseGlobal() {
    Row() {
      Radio({ value: '__use_global__', group: 'layoutGroup' })
        .checked(this.selectedLayoutId === '')
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.onSetSelected('');
          }
        })
        .width(20).height(20)

      Text(I18n.t('use_global_layout'))
        .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
        .margin({ left: 32 })
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Column().width(48).height(48)
    }
    .width('100%')
    .padding({ left: 16, right: 8 })
    .alignItems(VerticalAlign.Center)
    .height(56)
    .onClick(() => {
      SoundEffectManager.getInstance().play(SoundEffect.SELECT);
      this.onSetSelected('');
    })
  }

  /** 默认布局列表项 (对齐 Android LayoutItem with type=DEFAULT) */
  @Builder
  LayoutListItem_Default() {
    Column() {
      Row() {
        Radio({ value: BUILTIN_DEFAULT_ID, group: 'layoutGroup' })
          .checked(this.selectedLayoutId === BUILTIN_DEFAULT_ID)
          .onChange((isChecked: boolean) => {
            if (isChecked) {
              SoundEffectManager.getInstance().play(SoundEffect.SELECT);
              this.onSetSelected(BUILTIN_DEFAULT_ID);
            }
          })
          .width(20).height(20)

        Text(I18n.t('default_layout'))
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
          .margin({ left: 32 })
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        // 默认布局没有 MoreVert 菜单，但保留占位高度 (对齐 Android Box(Modifier.height(48.dp)))
        Column().width(48).height(48)
      }
      .width('100%')
      .padding({ left: 16, right: 8 })
      .alignItems(VerticalAlign.Center)
      .height(56)
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.SELECT);
        this.onSetSelected(BUILTIN_DEFAULT_ID);
      })

      // 布局预览缩略图
      LayoutPreviewThumbnail({ layout: null, previewHeight: 80, updateTrigger: this.refreshKey })
    }
    .width('100%')
  }

  /** 自定义布局列表项 (对齐 Android LayoutItem with type=CUSTOM) */
  @Builder
  LayoutListItem_Custom(layout: LayoutConfiguration) {
    Column() {
      Row() {
        Radio({ value: layout.id, group: 'layoutGroup' })
          .checked(this.selectedLayoutId === layout.id)
          .onChange((isChecked: boolean) => {
            if (isChecked) {
              SoundEffectManager.getInstance().play(SoundEffect.SELECT);
              this.onSetSelected(layout.id);
            }
          })
          .width(20).height(20)

        Text(layout.name || I18n.t('unnamed_layout'))
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
          .margin({ left: 32 })
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        // MoreVert 菜单按钮 - 使用 bindMenu 对齐首页"启动固件"交互
        Button({ type: ButtonType.Normal }) {
          Text('⋮').fontSize(ICON_SIZE_DIALOG_TITLE).fontColor('rgba(255,255,255,0.7)')
        }
        .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
        .borderRadius(TITLE_BAR_BUTTON_RADIUS)
        .backgroundColor(TITLE_BAR_BUTTON_BG)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.DECIDE); })
        .bindMenu(this.getLayoutItemMenuItems(layout), {
          placement: Placement.BottomRight,
          backgroundColor: this.themeColors.gradientEnd,
          backgroundBlurStyle: BlurStyle.Regular
        })
      }
      .width('100%')
      .padding({ left: 16, right: 8 })
      .alignItems(VerticalAlign.Center)
      .height(56)
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.SELECT);
        this.onSetSelected(layout.id);
      })

      // 布局预览缩略图
      LayoutPreviewThumbnail({ layout: layout, previewHeight: 80, updateTrigger: this.refreshKey })
    }
    .width('100%')
  }

  // ============================================================================
  // 编辑器模式 UI (对齐 Android activity_layout_editor.xml + LayoutEditorManagerView)
  // ============================================================================

  @Builder
  EditorModeUI() {
    Stack({ alignContent: Alignment.Bottom }) {
      // 全屏黑色背景 (对齐 Android RelativeLayout android:background="@android:color/black")
      Column()
        .width('100%').height('100%')
        .backgroundColor(Color.Black)

      // 布局背景图片层 (对齐 Android LayoutEditorView 中的背景渲染)
      // 仅填充实际可用的渲染区域 (安全区域内)，不延伸到状态栏/导航栏区域
      if (this.editingLayout?.backgroundUri === THEME_COLOR_BG_URI) {
        // 系统主题色背景: 渐变 + 颗粒感纹理 (参考 iPod 项目 DeviceFrame + noise texture)
        // 填充整个可渲染区域，参考主页 WaveBackground 的全屏显示
        // iPod 项目: noise.webp 是白色像素+随机alpha(0~20%)的纹理图，
        // 外层 noiseOpacity 范围 0.3~1.0，这里使用 0.6 获得适中的颗粒感
        Stack() {
          Column()
            .width('100%')
            .height('100%')
            .linearGradient({
              angle: 180,
              colors: [
                [this.hexToNumber(this.themeColors.gradientStart), 0.0],
                [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
                [this.hexToNumber(this.themeColors.accent), 1.0]
              ]
            })
          Image($rawfile('noise_texture.webp'))
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Cover)
            .opacity(this.getNoiseOpacity())
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.None)
      } else if (this.editingLayout?.backgroundUri) {
        Stack({ alignContent: this.getEditorBackgroundAlignment() }) {
          Image(this.editingLayout.backgroundUri)
            .objectFit((this.editingLayout.backgroundMode ?? BackgroundMode.FIT_CENTER) === BackgroundMode.STRETCH
              ? ImageFit.Fill : ImageFit.Contain)
            .objectRepeat(ImageRepeat.NoRepeat)
            .constraintSize({ maxWidth: '100%', maxHeight: '100%' })
        }
        .width(this.editorWidth - this.safeLeft - this.safeRight)
        .height(this.editorHeight - this.safeTop - this.safeBottom)
        .position({ x: this.safeLeft, y: this.safeTop })
        .hitTestBehavior(HitTestMode.None)
      }

      // 编辑器画布 (对齐 Android LayoutEditorView)
      Column() {
        Stack() {
          // 网格背景点
            this.GridDotsOverlay()

          ForEach(this.editorComponents, (comp: PositionedLayoutComponent) => {
            this.EditorComponentItem(comp)
          }, (comp: PositionedLayoutComponent) =>
            `editor_${comp.component}_${comp.rect.x}_${comp.rect.y}_${comp.rect.width}_${comp.rect.height}`)

          // 吸附辅助线 (拖拽时显示)
          ForEach(this.snapGuideLines, (line: SnapGuideLine, idx: number) => {
            if (line.direction === 'vertical') {
              Column()
                .width(1)
                .height('100%')
                .backgroundColor(line.type === 'center' ? '#FFFF00' :
                  line.type === 'element' ? '#00FF88' : this.getGridGuideColor())
                .position({ x: line.position, y: 0 })
                .hitTestBehavior(HitTestMode.None)
            } else {
              Column()
                .width('100%')
                .height(1)
                .backgroundColor(line.type === 'center' ? '#FFFF00' :
                  line.type === 'element' ? '#00FF88' : this.getGridGuideColor())
                .position({ x: 0, y: line.position })
                .hitTestBehavior(HitTestMode.None)
            }
          }, (line: SnapGuideLine, idx: number) => `guide_${line.direction}_${line.position}_${line.type}_${idx}`)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      // 空白区域点击 (对齐 Android LayoutEditorView init setOnClickListener)
      // 使用 onTouch 代替 onClick，避免与子组件 onTouch 冲突
      .onTouch((event: TouchEvent) => {
        this.handleCanvasTouch(event);
      })

      // 缩放控制面板 (对齐 Android layout_scaling_container, background=#AFFF, alignParentBottom)
      if (this.showScalingControls) {
        Scroll() {
          this.ScalingControlsPanel()
        }
        .width('100%')
        .scrollBar(BarState.Auto)
        .constraintSize({ maxHeight: '50%' })
        .padding({ left: this.safeLeft, right: this.safeRight, bottom: 4 })
        .zIndex(2)
      }

      // 底部控制栏 — 游戏化风格: 半透明深色背景, CupertinoIcons, 无圆角按钮
      if (this.showBottomControls && !this.showScalingControls) {
        Row() {
          // 添加组件按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.add)
                .fontFamily('CupertinoIcons')
                .fontSize(24)
                .fontColor('#FFFFFF')
                .margin({ right: 6 })
              Text(I18n.t('add_component'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .height(40)
          .padding({ left: 16, right: 16 })
          .backgroundColor(this.getThemedButtonBg())
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Up) {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.showBottomControls = false;
              this.showAddComponentDialog = true;
            }
          })

          Blank()

          // 菜单按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.ellipsis_vertical)
                .fontFamily('CupertinoIcons')
                .fontSize(24)
                .fontColor('#FFFFFF')
                .margin({ right: 6 })
              Text(I18n.t('menu'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .height(40)
          .padding({ left: 16, right: 16 })
          .backgroundColor(this.getThemedButtonBg())
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Up) {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.storeLayoutChanges();
              this.showMenuDialog = true;
            }
          })
        }
        .width('100%')
        .padding({ left: 8 + this.safeLeft, right: 8 + this.safeRight, top: 6, bottom: 6 })
        .backgroundColor(this.getThemedBarBg())
        .alignItems(VerticalAlign.Center)
        .onTouch((event: TouchEvent) => {
          event.stopPropagation();
        })
        .zIndex(2)
      }
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  /**
   * 网格背景点 — 在交叉点绘制小圆点，提供视觉参考
   */
  @Builder
  GridDotsOverlay() {
    // 使用轻量级方案: 用半透明小圆点标记网格交叉点
    Stack() {
      // 画布中心十字线 (始终显示)
      Column()
        .width(1)
        .height('100%')
        .backgroundColor(this.getCenterCrossColor())
        .position({ x: (this.safeLeft + this.editorWidth - this.safeRight) / 2, y: 0 })
        .hitTestBehavior(HitTestMode.None)
      Column()
        .width('100%')
        .height(1)
        .backgroundColor(this.getCenterCrossColor())
        .position({ x: 0, y: (this.safeTop + this.editorHeight - this.safeBottom) / 2 })
        .hitTestBehavior(HitTestMode.None)

      // 网格点
      ForEach(this.getGridDotPositions(), (dot: GridDot) => {
        Column()
          .width(2)
          .height(2)
          .borderRadius(1)
          .backgroundColor(this.getGridDotColor())
          .position({ x: dot.x - 1, y: dot.y - 1 })
      }, (dot: GridDot) => `dot_${dot.x}_${dot.y}`)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.None)
  }

  /** 生成网格点位置 (间隔较大以减少节点数) */
  private getGridDotPositions(): GridDot[] {
    const b: SafeBounds = this.getSafeBounds();
    const gridSize: number = SnapGuideSystem.GRID_SIZE;
    // 每隔 2 个网格画一个点，减少渲染压力
    const step: number = gridSize * 2;
    const dots: GridDot[] = [];
    const startX: number = Math.ceil(b.left / step) * step;
    const startY: number = Math.ceil(b.top / step) * step;
    for (let x = startX; x <= b.right; x += step) {
      for (let y = startY; y <= b.bottom; y += step) {
        const dot: GridDot = { x: x, y: y };
        dots.push(dot);
      }
    }
    return dots;
  }

  /**
   * 单个编辑器组件 (对齐 Android LayoutEditorView 的渲染和交互)
   *
   * Android 交互流程:
   *   ACTION_DOWN → 记录 downOffset, alpha=1, highlighted=true
   *   ACTION_MOVE → 距离>25 开始拖拽, dragView(offset)
   *   ACTION_UP   → 未拖拽: selectView(); 已拖拽: alpha=0.5, highlighted=false
   *
   * Android 视觉:
   *   屏幕: 上屏 solid #729F + stroke #28F 2dp; 下屏 solid #7F44 + stroke #F44 2dp
   *   按钮(未选中): dashed border #78AF 1dp
   *   按钮(选中/highlighted): dashed border #F8AF 2dp
   *   所有组件默认 alpha=0.5, 触摸时 alpha=1.0
   */
  @Builder
  EditorComponentItem(comp: PositionedLayoutComponent) {
    if (isScreenComponent(comp.component)) {
      // 屏幕组件 (对齐 Android background_top_screen.xml / background_bottom_screen.xml)
      Column()
        .width(comp.rect.width)
        .height(comp.rect.height)
        .backgroundColor(comp.component === LayoutComponent.TOP_SCREEN
          ? '#772299FF' : '#77FF4444') // 上屏: #729F → #772299FF; 下屏: #7F44 → #77FF4444
        .border({
          width: (this.touchedId === comp.component || this.selectedComponentId === comp.component) ? 2 : 2,
          color: comp.component === LayoutComponent.TOP_SCREEN ? '#2288FF' : '#FF4444',
        })
        .position({ x: comp.rect.x, y: comp.rect.y })
        // 拖拽时通过 translate 实现视觉移动，不触发 ForEach 重建
        .translate({
          x: this.dragTargetId === comp.component ? this.dragOffsetX : 0,
          y: this.dragTargetId === comp.component ? this.dragOffsetY : 0,
        })
        .opacity(this.touchedId === comp.component ? 1.0 : 0.5)
        .onTouch((event: TouchEvent) => {
          this.handleComponentTouchById(comp.component, event);
        })
    } else {
      // 按钮组件 (对齐 Android EditorBackgroundLayoutComponentViewBuilder + background_uiview_selector)
      Stack() {
        Image($rawfile(getComponentImageName(comp.component)))
          .width('100%').height('100%')
          .objectFit(ImageFit.Contain)
      }
      .width(comp.rect.width)
      .height(comp.rect.height)
      .border({
        // 未选中: #78AF (dashed 1dp); 选中/highlighted: #F8AF (dashed 2dp)
        width: (this.touchedId === comp.component || this.selectedComponentId === comp.component) ? 2 : 1,
        color: (this.touchedId === comp.component || this.selectedComponentId === comp.component)
          ? '#FF88AAFF' : '#7788AAFF',
        style: BorderStyle.Dashed,
      })
      .position({ x: comp.rect.x, y: comp.rect.y })
      // 拖拽时通过 translate 实现视觉移动，不触发 ForEach 重建
      .translate({
        x: this.dragTargetId === comp.component ? this.dragOffsetX : 0,
        y: this.dragTargetId === comp.component ? this.dragOffsetY : 0,
      })
      .opacity(this.touchedId === comp.component ? 1.0 : 0.5)
      .onTouch((event: TouchEvent) => {
        this.handleComponentTouchById(comp.component, event);
      })
    }
  }

  /**
   * 画布空白区域触摸处理 (对齐 Android LayoutEditorView init setOnClickListener)
   * 点击空白区域: 有选中组件 → 取消选中; 无选中 → 切换底部控制栏显示
   */
  private handleCanvasTouch(event: TouchEvent): void {
    if (event.type === TouchType.Up) {
      if (this.showScalingControls || this.selectedComponentId !== '') {
        this.deselectComponent();
      } else {
        this.showBottomControls = !this.showBottomControls;
      }
    }
  }

  /**
   * 组件触摸处理 (对齐 Android LayoutEditorView.setupDragHandler)
   *
   * Android 原版: setupDragHandler 为每个 LayoutComponentView 设置独立的 OnTouchListener，
   * 闭包直接捕获 layoutComponentView 对象引用，不依赖数组下标。
   * 删除组件时只 removeView + views.remove(component)，其他组件的 listener 不受影响。
   *
   * 鸿蒙适配:
   *   ForEach 的 onTouch 闭包捕获 comp.component (唯一标识) 而非数组 index，
   *   每次触摸事件通过 findIndex 实时查找当前下标，确保删除组件后不会错位。
   *   拖拽期间通过 @State dragOffsetX/Y + .translate() 实现视觉移动，
   *   避免修改 editorComponents 数组导致 ForEach 重建组件、中断触摸序列。
   *   仅在 UP 时将最终位置提交到 editorComponents 数组。
   */
  private handleComponentTouchById(compId: string, event: TouchEvent): void {
    const touch = event.touches[0];
    if (!touch) return;

    // 阻止事件冒泡到画布，避免触发 canvas onTouch
    event.stopPropagation();

    if (event.type === TouchType.Down) {
      // 对齐 Android ACTION_DOWN
      if (this.selectedComponentId !== '') {
        this.deselectComponent();
      }
      const idx = this.editorComponents.findIndex((c: PositionedLayoutComponent) => c.component === compId);
      if (idx < 0) return;
      const comp = this.editorComponents[idx];
      // 使用窗口坐标记录触摸起始位置
      this.touchDownX = touch.windowX;
      this.touchDownY = touch.windowY;
      this.dragCompStartX = comp.rect.x;
      this.dragCompStartY = comp.rect.y;
      this.isDragging = false;
      this.dragTargetId = compId;
      this.dragOffsetX = 0;
      this.dragOffsetY = 0;
      this.touchedId = compId; // alpha=1, highlighted=true
    } else if (event.type === TouchType.Move) {
      // 对齐 Android ACTION_MOVE
      const currentIdx = this.editorComponents.findIndex((c: PositionedLayoutComponent) => c.component === compId);
      if (currentIdx < 0) return;
      const comp = this.editorComponents[currentIdx];
      // 使用窗口坐标计算移动距离
      const dx = touch.windowX - this.touchDownX;
      const dy = touch.windowY - this.touchDownY;

      if (!this.isDragging) {
        const distance = Math.sqrt(dx * dx + dy * dy);
        if (distance >= 25) {
          this.isDragging = true;
        }
      }

      if (this.isDragging) {
        // 通过 translate 实现视觉移动，不修改数组
        const b = this.getSafeBounds();
        const targetX = this.dragCompStartX + dx;
        const targetY = this.dragCompStartY + dy;
        const clampedX = Math.max(b.left, Math.min(targetX, b.right - comp.rect.width));
        const clampedY = Math.max(b.top, Math.min(targetY, b.bottom - comp.rect.height));

        // 吸附计算
        {
          const targetRect: LayoutRect = { x: clampedX, y: clampedY, width: comp.rect.width, height: comp.rect.height };
          const snapResult = this.snapSystem.calculateSnap(
            targetRect, this.editorComponents, currentIdx,
            b.left, b.top, b.right, b.bottom,
          );
          const snappedX = Math.max(b.left, Math.min(snapResult.x, b.right - comp.rect.width));
          const snappedY = Math.max(b.top, Math.min(snapResult.y, b.bottom - comp.rect.height));
          this.dragOffsetX = snappedX - comp.rect.x;
          this.dragOffsetY = snappedY - comp.rect.y;
          this.snapGuideLines = snapResult.guideLines;
        }
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      // 对齐 Android ACTION_UP
      this.snapGuideLines = [];
      const currentIdx = this.editorComponents.findIndex((c: PositionedLayoutComponent) => c.component === compId);
      if (!this.isDragging) {
        // 未拖拽 → selectView()
        this.dragTargetId = '';
        this.dragOffsetX = 0;
        this.dragOffsetY = 0;
        if (currentIdx >= 0) {
          this.selectComponent(currentIdx);
        }
      } else {
        // 已拖拽 → 提交最终位置到数组，然后清除拖拽状态
        if (currentIdx >= 0) {
          const comp = this.editorComponents[currentIdx];
          const finalX = comp.rect.x + this.dragOffsetX;
          const finalY = comp.rect.y + this.dragOffsetY;
          this.updateComponentPosition(currentIdx, finalX, finalY);
        }
        this.dragTargetId = '';
        this.dragOffsetX = 0;
        this.dragOffsetY = 0;
        this.isDragging = false;
      }
      this.touchedId = '';
    }
  }

  // ============================================================================
  // 缩放控制面板 (对齐 Android layout_scaling: delete, width, height, alpha, aspect, above, center)
  // ============================================================================

  /**
   * 缩放控制面板 (严格对齐 Android activity_layout_editor.xml 的 layout_scaling)
   *
   * Android 结构:
   *   ScrollView(#AFFF, alignParentBottom, clickable=true)
   *     LinearLayout(vertical)
   *       Button(delete, style=Button.Editor: borderless + textColor=black)
   *       [Width row]: LinearLayout(horizontal, center_vertical)
   *         LinearLayout(vertical, minWidth=34sp, center_horizontal): TextView("宽度") + TextView(widthValue)
   *         SeekBar(max=canvasWidth, progress=widthScale*max)
   *       [Height row]: 同上
   *       [Alpha row]: TextView("透明度") + SeekBar(max=100) -- 仅屏幕
   *       [AspectRatio row]: TextView + Spinner -- 仅屏幕
   *       CheckBox("在其他屏幕上方") -- 仅屏幕
   *       [Center row]: Button("水平居中") + Button("垂直居中") -- 仅屏幕
   *
   * Android SeekBar 行为:
   *   seekBarWidth.max = canvasWidth (像素/vp)
   *   seekBarWidth.progress = widthScale * max
   *   textWidth = ((max - minSize) * widthScale + minSize).toInt()
   */
  /**
   * 缩放控制面板 (简化版: 仅显示删除和大小调节，且在同一行)
   * 对齐 Android 原版行为: "原版安卓底部只会显示 删除和大小调节 两个选项"
   */
  @Builder
  ScalingControlsPanel() {
    Row() {
      // 删除按钮 (更多按钮和屏幕组件不可删除)
      Button({ type: ButtonType.Normal }) {
        Row() {
          Text(CupertinoIcons.trash)
            .fontFamily('CupertinoIcons')
            .fontSize(16)
            .fontColor(this.isComponentUndeletable() ? TEXT_DISABLED : '#FF4444')
            .margin({ right: 6 })
          Text(I18n.t('delete'))
            .fontSize(FONT_SIZE_SETTING_TITLE)
            .fontColor(this.isComponentUndeletable() ? TEXT_DISABLED : '#FF4444')
        }
      }
      .height(56)
      .padding({ left: 16, right: 16 })
      .backgroundColor(this.getThemedItemBg())
      .borderRadius(DSI_BUTTON_RADIUS)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .enabled(!this.isComponentUndeletable())
      .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.DECIDE); this.deleteSelectedComponent(); })

      // 尺寸调节: 上 Slider 下 名称+值
      Column() {
        Slider({
          value: this.currentWidthScale * this.scalingMaxWidth,
          min: 0,
          max: this.scalingMaxWidth > 0 ? this.scalingMaxWidth : 1,
          step: 1,
        })
          .width('100%')
          .onChange((value: number, mode: SliderChangeMode) => {
            if (mode === SliderChangeMode.End || mode === SliderChangeMode.Moving) {
              const maxW = this.scalingMaxWidth > 0 ? this.scalingMaxWidth : 1;
              const scale = Math.round(value) / maxW;
              this.onSizeScaleChanged(scale);
            }
          })

        Row() {
          Text(CupertinoIcons.square_split_2x2)
            .fontFamily('CupertinoIcons')
            .fontSize(14)
            .fontColor(TEXT_SECONDARY)
            .margin({ right: 4 })
          Text(I18n.t('size'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
          Text(`${Math.round((this.scalingMaxWidth - this.selectedViewMinSize) * this.currentWidthScale + this.selectedViewMinSize)}`)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: 4 })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .layoutWeight(1)
      .padding({ left: 8, right: 12, top: 4, bottom: 4 })
    }
    .width('100%')
    .backgroundColor(this.getThemedDialogBg())
    .alignItems(VerticalAlign.Center)
  }

  /**
   * 尺寸缩放变化 (替代 Width/Height/Aspect 逻辑)
   *
   * 使用 widthScale 作为主要缩放因子 (Size)
   * heightScale 根据组件原始宽高比自动计算
   */
  private onSizeScaleChanged(scale: number): void {
    const maxW = this.scalingMaxWidth;
    const maxH = this.scalingMaxHeight;
    const minSize = this.selectedViewMinSize;

    // 计算目标宽度
    let width = (maxW - minSize) * scale + minSize;

    // 计算目标高度 (保持原始宽高比)
    let height = width / this.selectedComponentRatio;

    // 检查边界 (Width 已经由 scale 控制在 maxW 内，但需再次检查以防万一)
    // 主要是检查 Height 是否超出 maxH
    if (height > maxH) {
      height = maxH;
      width = height * this.selectedComponentRatio;
    }

    // 再次检查 Width (防止 Height 调整导致 Width 超出)
    if (width > maxW) {
      width = maxW;
      height = width / this.selectedComponentRatio;
    }

    // 反算 scales
    const ws = Math.max(0, Math.min(1, (width - minSize) / Math.max(1, maxW - minSize)));
    const hs = Math.max(0, Math.min(1, (height - minSize) / Math.max(1, maxH - minSize)));

    this.currentWidthScale = ws;
    this.currentHeightScale = hs;
    this.scaleSelectedView(ws, hs);
  }

  // ============================================================================
  // 对话框 (对齐 Android 各种 AlertDialog)
  // ============================================================================

  /** 添加组件对话框 — 游戏化风格 */
  /** 判断编辑器当前是否宽屏模式 (与 PauseMenu/Index 等统一使用 WIDE_SCREEN_BREAKPOINT) */
  private isEditorLandscape(): boolean {
    return this.editorWidth >= WIDE_SCREEN_BREAKPOINT;
  }

  /**
   * 获取编辑器背景图片的对齐方式 (对齐 Android ViewExtensions.setBackgroundMode)
   * Android 的实现根据图片和视图的宽高比关系动态选择对齐方式
   */
  private getEditorBackgroundAlignment(): Alignment {
    const mode = this.editingLayout?.backgroundMode ?? BackgroundMode.FIT_CENTER;
    switch (mode) {
      case BackgroundMode.STRETCH: return Alignment.Center;
      case BackgroundMode.FIT_CENTER: return Alignment.Center;
      case BackgroundMode.FIT_TOP: return Alignment.Top;
      case BackgroundMode.FIT_LEFT: return Alignment.Start;
      case BackgroundMode.FIT_BOTTOM: return Alignment.Bottom;
      case BackgroundMode.FIT_RIGHT: return Alignment.End;
      default: return Alignment.Center;
    }
  }

  @Builder
  AddComponentDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showAddComponentDialog = false; })

      Column() {
        // 标题栏: icon + 标题 + 关闭按钮
        Row() {
          Text(CupertinoIcons.add_circled)
            .fontFamily('CupertinoIcons')
            .fontSize(24)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('select_component'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 8 })
          Blank()
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.xmark)
              .fontFamily('CupertinoIcons')
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
          .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showAddComponentDialog = false; })
        }
        .width('100%')
        .margin({ bottom: 16 })

        Scroll() {
          Column() {
            if (this.isEditorLandscape()) {
              // 横屏: 两列网格布局
              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
                ForEach(this.getAvailableComponents(), (comp: LayoutComponent) => {
                  Button({ type: ButtonType.Normal }) {
                    Row() {
                      if (getComponentImageName(comp)) {
                        Image($rawfile(getComponentImageName(comp)))
                          .width(this.isLargeComponent(comp) ? 44 : 28)
                          .height(this.isLargeComponent(comp) ? 44 : 28)
                          .objectFit(ImageFit.Contain)
                          .margin({ right: 10 })
                      } else {
                        Text(this.getComponentIcon(comp))
                          .fontFamily('CupertinoIcons')
                          .fontSize(this.isLargeComponent(comp) ? 32 : ICON_SIZE_DIALOG_BUTTON)
                          .fontColor(TEXT_PRIMARY)
                          .margin({ right: 10 })
                      }
                      Text(getComponentDisplayName(comp))
                        .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16 })
                    .justifyContent(FlexAlign.Start)
                  }
                  .width('49%')
                  .height(this.isLargeComponent(comp) ? 64 : 46)
                  .backgroundColor(this.getThemedItemBg())
                  .borderRadius(DSI_BUTTON_RADIUS)
                  .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
                  .margin({ bottom: 2 })
                  .onClick(() => {
                    SoundEffectManager.getInstance().play(SoundEffect.SELECT);
                    this.addComponent(comp);
                    this.showAddComponentDialog = false;
                  })
                }, (comp: LayoutComponent) => comp)
              }.width('100%')
            } else {
              // 竖屏: 单列列表
              ForEach(this.getAvailableComponents(), (comp: LayoutComponent) => {
                Button({ type: ButtonType.Normal }) {
                  Row() {
                    if (getComponentImageName(comp)) {
                      Image($rawfile(getComponentImageName(comp)))
                        .width(this.isLargeComponent(comp) ? 44 : 28)
                        .height(this.isLargeComponent(comp) ? 44 : 28)
                        .objectFit(ImageFit.Contain)
                        .margin({ right: 10 })
                    } else {
                      Text(this.getComponentIcon(comp))
                        .fontFamily('CupertinoIcons')
                        .fontSize(this.isLargeComponent(comp) ? 32 : ICON_SIZE_DIALOG_BUTTON)
                        .fontColor(TEXT_PRIMARY)
                        .margin({ right: 10 })
                    }
                    Text(getComponentDisplayName(comp))
                      .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
                  }
                  .width('100%')
                  .padding({ left: 16, right: 16 })
                  .justifyContent(FlexAlign.Start)
                }
                .width('100%')
                .height(this.isLargeComponent(comp) ? 64 : 46)
                .backgroundColor(this.getThemedItemBg())
                .borderRadius(DSI_BUTTON_RADIUS)
                .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
                .margin({ bottom: 2 })
                .onClick(() => {
                  SoundEffectManager.getInstance().play(SoundEffect.SELECT);
                  this.addComponent(comp);
                  this.showAddComponentDialog = false;
                })
              }, (comp: LayoutComponent) => comp)
            }

            if (this.getAvailableComponents().length === 0) {
              Text(I18n.t('no_more_components'))
                .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
                .width('100%').textAlign(TextAlign.Center)
                .padding({ top: 16, bottom: 16 })
            }
          }.width('100%')
        }
        .constraintSize({ maxHeight: this.isEditorLandscape() ? '60%' : 400 })
      }
      .width(this.isEditorLandscape() ? '70%' : DIALOG_WIDTH_PERCENT)
      .padding(DIALOG_PADDING)
      .backgroundColor(this.getThemedDialogBg())
      .borderRadius(DIALOG_BORDER_RADIUS)
    }
    .width('100%')
    .height('100%')
  }

  /** 判断是否为大组件 (上下屏幕、方向键、ABXY) */
  private isLargeComponent(comp: LayoutComponent): boolean {
    return comp === LayoutComponent.TOP_SCREEN || comp === LayoutComponent.BOTTOM_SCREEN ||
      comp === LayoutComponent.DPAD || comp === LayoutComponent.BUTTONS;
  }

  /** 获取组件对应的 CupertinoIcon */
  private getComponentIcon(comp: LayoutComponent): string {
    if (isScreenComponent(comp)) return '\uF803'; // square_fill_on_square_fill
    if (comp === LayoutComponent.DPAD) return CupertinoIcons.game_controller;
    if (comp === LayoutComponent.BUTTONS) return CupertinoIcons.game_controller;
    if (comp === LayoutComponent.BUTTON_L || comp === LayoutComponent.BUTTON_R) return CupertinoIcons.game_controller;
    if (comp === LayoutComponent.BUTTON_START || comp === LayoutComponent.BUTTON_SELECT) return CupertinoIcons.play;
    if (comp === LayoutComponent.BUTTON_HINGE) return CupertinoIcons.chevron_down;
    if (comp === LayoutComponent.BUTTON_FAST_FORWARD_TOGGLE) return CupertinoIcons.forward;
    if (comp === LayoutComponent.BUTTON_TOGGLE_SOFT_INPUT) return CupertinoIcons.hand_raised;
    if (comp === LayoutComponent.BUTTON_RESET) return CupertinoIcons.refresh;
    if (comp === LayoutComponent.BUTTON_PAUSE) return CupertinoIcons.pause;
    if (comp === LayoutComponent.BUTTON_SWAP_SCREENS) return CupertinoIcons.arrow_up_arrow_down;
    if (comp === LayoutComponent.BUTTON_QUICK_SAVE) return CupertinoIcons.square_and_arrow_down;
    if (comp === LayoutComponent.BUTTON_QUICK_LOAD) return CupertinoIcons.square_and_arrow_up;
    if (comp === LayoutComponent.BUTTON_REWIND) return CupertinoIcons.arrow_counterclockwise;
    if (comp === LayoutComponent.BUTTON_MICROPHONE_TOGGLE) return CupertinoIcons.volume_up;
    if (comp === LayoutComponent.BUTTON_MORE) return CupertinoIcons.ellipsis;
    return CupertinoIcons.add;
  }

  /** 菜单对话框 — 游戏化风格, 每项带 CupertinoIcon, 无圆角按钮 */
  @Builder
  MenuDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showMenuDialog = false; })

      Column() {
        // 标题栏: icon + 标题 + 关闭按钮
        Row() {
          Text(CupertinoIcons.ellipsis_vertical)
            .fontFamily('CupertinoIcons')
            .fontSize(24)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('menu'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 8 })
          Blank()
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.xmark)
              .fontFamily('CupertinoIcons')
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
          .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showMenuDialog = false; })
        }
        .width('100%')
        .margin({ bottom: 16 })

        if (this.isEditorLandscape()) {
          // 横屏: 两列网格布局
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            this.MenuOptionItemSized(CupertinoIcons.gear, I18n.t('properties'), '49%', () => {
              this.showMenuDialog = false;
              this.openPropertiesDialog();
            })
            this.MenuOptionItemSized(CupertinoIcons.photo, I18n.t('background'), '49%', () => {
              this.showMenuDialog = false;
              this.openBackgroundDialog();
            })
            this.MenuOptionItemSized(CupertinoIcons.arrow_counterclockwise, I18n.t('undo_changes'), '49%', () => {
              this.showMenuDialog = false;
              this.revertChanges();
            })
            this.MenuOptionItemSized(CupertinoIcons.refresh, I18n.t('reset_default'), '49%', () => {
              this.showMenuDialog = false;
              this.resetToDefault();
            })
            this.MenuOptionItemSized(CupertinoIcons.checkmark, I18n.t('save_and_exit'), '49%', () => {
              this.showMenuDialog = false;
              if (this.editingLayout?.name && this.editingLayout.name.trim().length > 0) {
                this.saveAndExit();
              } else {
                this.showLayoutNameInputDialog();
              }
            })
            this.MenuOptionItemSized(CupertinoIcons.xmark, I18n.t('exit_no_save'), '49%', () => {
              this.showMenuDialog = false;
              this.exitWithoutSaving();
            })
          }.width('100%')
        } else {
          // 竖屏: 单列列表
          this.MenuOptionItem(CupertinoIcons.gear, I18n.t('properties'), () => {
            this.showMenuDialog = false;
            this.openPropertiesDialog();
          })
          this.MenuOptionItem(CupertinoIcons.photo, I18n.t('background'), () => {
            this.showMenuDialog = false;
            this.openBackgroundDialog();
          })
          this.MenuOptionItem(CupertinoIcons.arrow_counterclockwise, I18n.t('undo_changes'), () => {
            this.showMenuDialog = false;
            this.revertChanges();
          })
          this.MenuOptionItem(CupertinoIcons.refresh, I18n.t('reset_default'), () => {
            this.showMenuDialog = false;
            this.resetToDefault();
          })
          this.MenuOptionItem(CupertinoIcons.checkmark, I18n.t('save_and_exit'), () => {
            this.showMenuDialog = false;
            if (this.editingLayout?.name && this.editingLayout.name.trim().length > 0) {
              this.saveAndExit();
            } else {
              this.showLayoutNameInputDialog();
            }
          })
          this.MenuOptionItem(CupertinoIcons.xmark, I18n.t('exit_no_save'), () => {
            this.showMenuDialog = false;
            this.exitWithoutSaving();
          })
        }
      }
      .width(this.isEditorLandscape() ? '70%' : DIALOG_WIDTH_PERCENT)
      .padding(DIALOG_PADDING)
      .backgroundColor(this.getThemedDialogBg())
      .borderRadius(DIALOG_BORDER_RADIUS)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  MenuOptionItem(icon: string, label: string, action: () => void) {
    Button({ type: ButtonType.Normal }) {
      Row() {
        Text(icon)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_BUTTON)
          .fontColor(TEXT_PRIMARY)
          .margin({ right: 10 })
        Text(label)
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .justifyContent(FlexAlign.Start)
    }
    .width('100%')
    .height(46)
    .backgroundColor(this.getThemedItemBg())
    .borderRadius(DSI_BUTTON_RADIUS)
    .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
    .margin({ bottom: 2 })
    .onClick(() => {
      SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
      action();
    })
  }

  @Builder
  MenuOptionItemSized(icon: string, label: string, itemWidth: string, action: () => void) {
    Button({ type: ButtonType.Normal }) {
      Row() {
        Text(icon)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_BUTTON)
          .fontColor(TEXT_PRIMARY)
          .margin({ right: 10 })
        Text(label)
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .justifyContent(FlexAlign.Start)
    }
    .width(itemWidth)
    .height(46)
    .backgroundColor(this.getThemedItemBg())
    .borderRadius(DSI_BUTTON_RADIUS)
    .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
    .margin({ bottom: 2 })
    .onClick(() => {
      SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
      action();
    })
  }

  /** 打开属性对话框 */
  private openPropertiesDialog(): void {
    if (!this.editingLayout) return;
    this.storeLayoutChanges();
    this.dialogLayoutName = this.editingLayout.name || '';
    this.dialogOrientation = this.editingLayout.orientation;
    this.dialogUseCustomOpacity = this.editingLayout.useCustomOpacity;
    this.dialogOpacity = this.editingLayout.opacity;
    this.showPropertiesDialog = true;
  }

  /**
   * 显示布局名称输入对话框 (对齐 Android showLayoutNameInputDialog)
   * Android: TextInputDialog, initialText = "Custom layout", onConfirm → setCurrentLayoutName + saveAndExit
   */
  private showLayoutNameInputDialog(): void {
    this.nameInputText = I18n.t('custom_layout');
    this.showNameInputDialog = true;
  }

  /**
   * 打开背景配置对话框 (对齐 Android openBackgroundsConfigDialog)
   */
  private openBackgroundDialog(): void {
    this.storeLayoutChanges();
    if (this.editingLayout) {
      this.dialogBackgroundUri = this.editingLayout.backgroundUri ?? '';
      this.dialogBackgroundMode = this.editingLayout.backgroundMode ?? BackgroundMode.FIT_CENTER;
    }
    this.showBackgroundDialog = true;
  }

  /** 属性对话框 — 游戏化风格 */
  @Builder
  PropertiesDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showPropertiesDialog = false; })

      Column() {
        // 标题栏: icon + 标题 + 关闭按钮
        Row() {
          Text(CupertinoIcons.gear)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('properties'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 8 })
          Blank()
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.xmark)
              .fontFamily('CupertinoIcons')
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
          .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showPropertiesDialog = false; })
        }
        .width('100%')
        .margin({ bottom: 16 })

        if (this.isEditorLandscape()) {
          // 横屏: 左右两列表单
          Flex({ justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Start }) {
            // 左列: 名称 + 方向
            Column() {
              Column() {
                Text(I18n.t('layout_name')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
                TextInput({ placeholder: I18n.t('layout_name_placeholder'), text: this.dialogLayoutName })
                  .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
                  .placeholderColor(TEXT_SECONDARY)
                  .backgroundColor(this.getThemedItemBg())
                  .borderRadius(INPUT_BORDER_RADIUS)
                  .height(INPUT_HEIGHT)
                  .margin({ top: 4 })
                  .onChange((value: string) => { this.dialogLayoutName = value; })
              }
              .width('100%').alignItems(HorizontalAlign.Start)

              Column() {
                Text(I18n.t('orientation')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 12 })
                Column() {
                  this.OrientationRadio(I18n.t('follow_system'), LayoutOrientation.FOLLOW_SYSTEM)
                  this.OrientationRadio(I18n.t('portrait'), LayoutOrientation.PORTRAIT)
                  this.OrientationRadio(I18n.t('landscape'), LayoutOrientation.LANDSCAPE)
                }.width('100%').margin({ top: 4 })
              }
              .width('100%').alignItems(HorizontalAlign.Start)
            }
            .width('48%')

            // 右列: 透明度
            Column() {
              Row() {
                Text(I18n.t('use_default_opacity')).fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: !this.dialogUseCustomOpacity })
                  .onChange((isOn: boolean) => { SoundEffectManager.getInstance().play(isOn ? SoundEffect.TOGGLE_ON : SoundEffect.TOGGLE_OFF); this.dialogUseCustomOpacity = !isOn; })
              }
              .width('100%')

              Row() {
                Text(I18n.t('opacity')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(
                  this.dialogUseCustomOpacity ? TEXT_PRIMARY : TEXT_SECONDARY
                ).width(60)
                Slider({
                  value: this.dialogOpacity,
                  min: 0,
                  max: 100,
                  step: 1,
                })
                  .layoutWeight(1)
                  .enabled(this.dialogUseCustomOpacity)
                  .onChange((value: number) => { this.dialogOpacity = value; })
                Text(`${Math.round(this.dialogOpacity)}`).fontSize(FONT_SIZE_MIN).fontColor(
                  this.dialogUseCustomOpacity ? TEXT_SECONDARY : TEXT_DISABLED
                ).width(30)
              }
              .width('100%').margin({ top: 8 }).alignItems(VerticalAlign.Center)
              .opacity(this.dialogUseCustomOpacity ? 1.0 : OPACITY_DISABLED)
            }
            .width('48%')
          }
          .width('100%')
        } else {
          // 竖屏: 单列表单
          Column() {
            Text(I18n.t('layout_name')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
            TextInput({ placeholder: I18n.t('layout_name_placeholder'), text: this.dialogLayoutName })
              .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
              .placeholderColor(TEXT_SECONDARY)
              .backgroundColor(this.getThemedItemBg())
              .borderRadius(INPUT_BORDER_RADIUS)
              .height(INPUT_HEIGHT)
              .margin({ top: 4 })
              .onChange((value: string) => { this.dialogLayoutName = value; })
          }
          .width('100%').alignItems(HorizontalAlign.Start)

          Column() {
            Text(I18n.t('orientation')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 12 })
            Column() {
              this.OrientationRadio(I18n.t('follow_system'), LayoutOrientation.FOLLOW_SYSTEM)
              this.OrientationRadio(I18n.t('portrait'), LayoutOrientation.PORTRAIT)
              this.OrientationRadio(I18n.t('landscape'), LayoutOrientation.LANDSCAPE)
            }.width('100%').margin({ top: 4 })
          }
          .width('100%').alignItems(HorizontalAlign.Start)

          Row() {
            Text(I18n.t('use_default_opacity')).fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: !this.dialogUseCustomOpacity })
              .onChange((isOn: boolean) => { SoundEffectManager.getInstance().play(isOn ? SoundEffect.TOGGLE_ON : SoundEffect.TOGGLE_OFF); this.dialogUseCustomOpacity = !isOn; })
          }
          .width('100%').margin({ top: 12 })

          Row() {
            Text(I18n.t('opacity')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(
              this.dialogUseCustomOpacity ? TEXT_PRIMARY : TEXT_SECONDARY
            ).width(60)
            Slider({
              value: this.dialogOpacity,
              min: 0,
              max: 100,
              step: 1,
            })
              .layoutWeight(1)
              .enabled(this.dialogUseCustomOpacity)
              .onChange((value: number) => { this.dialogOpacity = value; })
            Text(`${Math.round(this.dialogOpacity)}`).fontSize(FONT_SIZE_MIN).fontColor(
              this.dialogUseCustomOpacity ? TEXT_SECONDARY : TEXT_DISABLED
            ).width(30)
          }
          .width('100%').margin({ top: 8 }).alignItems(VerticalAlign.Center)
          .opacity(this.dialogUseCustomOpacity ? 1.0 : OPACITY_DISABLED)
        }

        // 按钮
        Row({ space: 12 }) {
          Button(I18n.t('cancel'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('rgba(255, 255, 255, 0.8)')
            .backgroundColor(this.getThemedItemBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              this.showPropertiesDialog = false;
            })

          Button(I18n.t('confirm'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#FFFFFF')
            .backgroundColor(this.getThemedButtonBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              if (this.editingLayout) {
                this.editingLayout.name = this.dialogLayoutName.trim();
                this.editingLayout.orientation = this.dialogOrientation;
                this.editingLayout.useCustomOpacity = this.dialogUseCustomOpacity;
                this.editingLayout.opacity = Math.round(this.dialogOpacity);
              }
              this.showPropertiesDialog = false;
            })
        }
        .width('100%').margin({ top: 20 })
      }
      .width(this.isEditorLandscape() ? '70%' : DIALOG_WIDTH_PERCENT)
    .padding(DIALOG_PADDING)
    .backgroundColor(this.getThemedDialogBg())
    .borderRadius(DIALOG_BORDER_RADIUS)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  OrientationRadio(label: string, value: LayoutOrientation) {
    Row() {
      Radio({ value: value, group: 'orientationGroup' })
        .checked(this.dialogOrientation === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.dialogOrientation = value;
          }
        })
        .width(20).height(20)
      Text(label).fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY).margin({ left: 12 })
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
    .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.SELECT); this.dialogOrientation = value; })
  }

  /**
   * 背景配置对话框 - 对齐 Android LayoutBackgroundDialog
   * 包含: 背景名称(点击打开背景管理器) + 显示模式(6种) + 取消/确定
   */
  @Builder
  BackgroundDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showBackgroundDialog = false; })

      Column() {
        // 标题栏
        Row() {
          Text(CupertinoIcons.doc)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('background'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 8 })
          Blank()
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.xmark)
              .fontFamily('CupertinoIcons')
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
          .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showBackgroundDialog = false; })
        }
        .width('100%')
        .margin({ bottom: 16 })

        // 背景名称 (对齐 Android ActionLauncherItem: 点击打开背景选择器)
        Button({ type: ButtonType.Normal }) {
          Row() {
            Column() {
              Text(I18n.t('bg_image')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
              Text(this.getSelectedBackgroundName())
                .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Text(CupertinoIcons.chevron_right)
              .fontFamily('CupertinoIcons')
              .fontSize(14)
              .fontColor(TEXT_SECONDARY)
          }
          .width('100%')
          .padding({ left: 16, right: 16 })
        }
        .width('100%').height(56)
        .backgroundColor(this.getThemedItemBg())
        .borderRadius(DSI_BUTTON_RADIUS)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.loadBackgroundList();
          this.selectedBackgroundId = this.dialogBackgroundUri;
          this.showBackgroundManager = true;
        })

        // 显示模式 (对齐 Android SingleChoiceItem: 6 种模式)
        Column() {
          Text(I18n.t('display_mode')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 12 })
          if (this.isEditorLandscape()) {
            // 横屏: 3x2 网格
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
              ForEach(ALL_BACKGROUND_MODES, (mode: BackgroundMode) => {
                Row() {
                  Radio({ value: mode, group: 'bgModeGroup6' })
                    .checked(this.dialogBackgroundMode === mode)
                    .onChange((isChecked: boolean) => {
                      if (isChecked) {
                        SoundEffectManager.getInstance().play(SoundEffect.SELECT);
                        this.dialogBackgroundMode = mode;
                      }
                    })
                    .width(20).height(20)
                  Text(getBackgroundModeLabel(mode))
                    .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY).margin({ left: 8 })
                }
                .width('48%')
                .padding({ top: 6, bottom: 6 })
                .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.SELECT); this.dialogBackgroundMode = mode; })
              }, (mode: BackgroundMode) => mode)
            }
            .width('100%').margin({ top: 8 })
          } else {
            // 竖屏: 2x3 网格
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
              ForEach(ALL_BACKGROUND_MODES, (mode: BackgroundMode) => {
                Row() {
                  Radio({ value: mode, group: 'bgModeGroup6' })
                    .checked(this.dialogBackgroundMode === mode)
                    .onChange((isChecked: boolean) => {
                      if (isChecked) {
                        SoundEffectManager.getInstance().play(SoundEffect.SELECT);
                        this.dialogBackgroundMode = mode;
                      }
                    })
                    .width(20).height(20)
                  Text(getBackgroundModeLabel(mode))
                    .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY).margin({ left: 8 })
                }
                .width('48%')
                .padding({ top: 6, bottom: 6 })
                .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.SELECT); this.dialogBackgroundMode = mode; })
              }, (mode: BackgroundMode) => mode)
            }
            .width('100%').margin({ top: 8 })
          }
        }
        .width('100%').alignItems(HorizontalAlign.Start)

        // 按钮
        Row({ space: 12 }) {
          Button(I18n.t('cancel'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('rgba(255, 255, 255, 0.8)')
            .backgroundColor(this.getThemedItemBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              this.showBackgroundDialog = false;
            })

          Button(I18n.t('confirm'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#FFFFFF')
            .backgroundColor(this.getThemedButtonBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              if (this.editingLayout) {
                this.editingLayout.backgroundUri = this.dialogBackgroundUri || undefined;
                this.editingLayout.backgroundMode = this.dialogBackgroundMode;
              }
              this.showBackgroundDialog = false;
              this.refreshKey++;
            })
        }
        .width('100%').margin({ top: 20 })
      }
      .width(this.isEditorLandscape() ? '60%' : DIALOG_WIDTH_PERCENT)
      .padding(DIALOG_PADDING)
      .backgroundColor(this.getThemedDialogBg())
      .borderRadius(DIALOG_BORDER_RADIUS)
    }
    .width('100%')
    .height('100%')
  }

  /** 获取当前选中背景的名称 */
  private getSelectedBackgroundName(): string {
    if (!this.dialogBackgroundUri) return I18n.t('layout_bg_none');
    if (this.dialogBackgroundUri === THEME_COLOR_BG_URI) return I18n.t('layout_bg_theme_color');
    const found = this.backgroundList.find((bg: LayoutBackground) => bg.uri === this.dialogBackgroundUri);
    if (found) return found.name;
    // URI 存在但不在列表中，显示简短路径
    const parts = this.dialogBackgroundUri.split('/');
    return parts[parts.length - 1] || I18n.t('layout_bg_selected');
  }

  /**
   * 背景管理页面 - 对齐 Android BackgroundsActivity
   * 网格列表: "无" + 已添加背景，每项有缩略图、名称、选中标记、菜单(预览/删除)
   * 右下角 FAB: 添加新背景
   */
  @Builder
  BackgroundManagerDialog() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      // 波浪背景动画层 (对齐其他设置页面)
      WaveBackground({ themeColors: this.themeColors, isPlaying: this.isWaveAnimationPlaying })

      Column() {
        // 标题栏 (对齐 Android TopAppBar)
        Row() {
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.chevron_left)
              .fontFamily('CupertinoIcons')
              .fontSize(ICON_SIZE_DIALOG_TITLE)
              .fontColor(TEXT_PRIMARY)
          }
          .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
          .borderRadius(TITLE_BAR_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.showBackgroundManager = false;
          })

          Text(I18n.t('bg_manager'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 12 })
          Blank()
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })

        // 背景网格列表 (对齐 Android LazyVerticalGrid)
        Scroll() {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            // "无" 选项 (对齐 Android NoneBackgroundItem + ic_block)
            Column() {
              Stack() {
                Column() {
                  Text(CupertinoIcons.circle_slash)
                    .fontSize(48)
                    .fontColor(TEXT_SECONDARY)
                }
                .width('100%')
                .aspectRatio(1)
                .justifyContent(FlexAlign.Center)
                .backgroundColor(this.getThemedItemBg())
                .borderRadius(8)

                // 选中状态: 蓝色边框 + 勾选标记 (对齐 ThemeSelector)
                if (this.selectedBackgroundId === '') {
                  Column()
                    .width('100%')
                    .aspectRatio(1)
                    .borderRadius(8)
                    .border({ width: 3, color: '#007AFF' })

                  Row() {
                    SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                      .fontSize(20)
                      .fontColor(['#007AFF'])
                  }
                  .position({ x: '100%', y: 0 })
                  .translate({ x: -24, y: 4 })
                }
              }
              .width('100%')
              .borderRadius(8)
              .border(this.selectedBackgroundId !== '' ? {
                width: 1, color: $r('sys.color.ohos_id_color_component_normal')
              } : { width: 0 })

              Text(I18n.t('bg_none'))
                .fontSize(FONT_SIZE_SETTING_TITLE)
                .fontColor(this.selectedBackgroundId === '' ? '#007AFF' : TEXT_PRIMARY)
                .fontWeight(this.selectedBackgroundId === '' ? FontWeight.Medium : FontWeight.Normal)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%').textAlign(TextAlign.Center)
                .margin({ top: 4 })
            }
            .width(this.isEditorLandscape() ? '23%' : '30%')
            .margin({ left: '1%', right: '1%', bottom: 16 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.SELECT);
              this.selectedBackgroundId = '';
              this.dialogBackgroundUri = '';
              this.showBackgroundManager = false;
            })

            // "系统主题色" 选项 - 参考 iPod 项目的颗粒感纹理效果
            Column() {
              Stack() {
                // 主题色渐变预览 + 颗粒感纹理
                Column()
                  .width('100%')
                  .aspectRatio(1)
                  .linearGradient({
                    angle: 180,
                    colors: [
                      [this.hexToNumber(this.themeColors.gradientStart), 0.0],
                      [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
                      [this.hexToNumber(this.themeColors.accent), 1.0]
                    ]
                  })
                  .borderRadius(8)
                Image($rawfile('noise_texture.webp'))
                  .width('100%')
                  .aspectRatio(1)
                  .objectFit(ImageFit.Cover)
                  .opacity(this.getNoiseOpacity())
                  .borderRadius(8)

                // 选中状态: 蓝色边框 + 勾选标记 (对齐 ThemeSelector)
                if (this.selectedBackgroundId === THEME_COLOR_BG_URI) {
                  Column()
                    .width('100%')
                    .aspectRatio(1)
                    .borderRadius(8)
                    .border({ width: 3, color: '#007AFF' })

                  Row() {
                    SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                      .fontSize(20)
                      .fontColor(['#007AFF'])
                  }
                  .position({ x: '100%', y: 0 })
                  .translate({ x: -24, y: 4 })
                }
              }
              .width('100%')
              .borderRadius(8)
              .border(this.selectedBackgroundId !== THEME_COLOR_BG_URI ? {
                width: 1, color: $r('sys.color.ohos_id_color_component_normal')
              } : { width: 0 })

              Text(I18n.t('bg_theme_color'))
                .fontSize(FONT_SIZE_SETTING_TITLE)
                .fontColor(this.selectedBackgroundId === THEME_COLOR_BG_URI ? '#007AFF' : TEXT_PRIMARY)
                .fontWeight(this.selectedBackgroundId === THEME_COLOR_BG_URI ? FontWeight.Medium : FontWeight.Normal)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%').textAlign(TextAlign.Center)
                .margin({ top: 4 })
            }
            .width(this.isEditorLandscape() ? '23%' : '30%')
            .margin({ left: '1%', right: '1%', bottom: 16 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.SELECT);
              this.selectedBackgroundId = THEME_COLOR_BG_URI;
              this.dialogBackgroundUri = THEME_COLOR_BG_URI;
              this.showBackgroundManager = false;
            })

            // 已添加的背景 (对齐 Android BackgroundItem)
            ForEach(this.backgroundList, (bg: LayoutBackground) => {
              Column() {
                Stack({ alignContent: Alignment.BottomEnd }) {
                  Image(bg.uri)
                    .width('100%')
                    .aspectRatio(1)
                    .objectFit(ImageFit.Cover)
                    .backgroundColor(this.getThemedItemBg())
                    .borderRadius(8)

                  // 选中状态: 蓝色边框 + 勾选标记 (对齐 ThemeSelector)
                  if (this.selectedBackgroundId === bg.uri) {
                    Column()
                      .width('100%')
                      .aspectRatio(1)
                      .borderRadius(8)
                      .border({ width: 3, color: '#007AFF' })
                      .position({ x: 0, y: 0 })

                    Row() {
                      SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                        .fontSize(20)
                        .fontColor(['#007AFF'])
                    }
                    .position({ x: '100%', y: 0 })
                    .translate({ x: -24, y: 4 })
                    .zIndex(1)
                  }

                  // 更多操作按钮 (右下角) - 使用 bindMenu 对齐首页"启动固件"交互
                  Button({ type: ButtonType.Normal }) {
                    Text(CupertinoIcons.ellipsis_vertical)
                      .fontFamily('CupertinoIcons')
                      .fontSize(ICON_SIZE_DIALOG_TITLE)
                      .fontColor('#FFFFFF')
                  }
                  .width(32).height(28)
                  .borderRadius(6)
                  .backgroundColor('rgba(0, 0, 0, 0.5)')
                  .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
                  .margin({ bottom: 4, right: 4 })
                  .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.DECIDE); })
                  .bindMenu(this.getBackgroundItemMenuItems(bg), {
                    placement: Placement.TopRight,
                    backgroundColor: this.getThemedDialogBg(),
                    backgroundBlurStyle: BlurStyle.Regular
                  })
                }
                .width('100%')
                .borderRadius(8)
                .border(this.selectedBackgroundId !== bg.uri ? {
                  width: 1, color: $r('sys.color.ohos_id_color_component_normal')
                } : { width: 0 })
                .onClick(() => {
                  SoundEffectManager.getInstance().play(SoundEffect.SELECT);
                  this.selectedBackgroundId = bg.uri;
                  this.dialogBackgroundUri = bg.uri;
                  this.showBackgroundManager = false;
                })

                Text(bg.name)
                  .fontSize(FONT_SIZE_SETTING_TITLE)
                  .fontColor(this.selectedBackgroundId === bg.uri ? '#007AFF' : TEXT_PRIMARY)
                  .fontWeight(this.selectedBackgroundId === bg.uri ? FontWeight.Medium : FontWeight.Normal)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%').textAlign(TextAlign.Center)
                  .margin({ top: 4 })
              }
              .width(this.isEditorLandscape() ? '23%' : '30%')
              .margin({ left: '1%', right: '1%', bottom: 16 })
            }, (bg: LayoutBackground) => bg.id)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 12, bottom: 80 })
        }
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')

      // FAB: 添加背景 (对齐 Android FloatingActionButton)
      Button({ type: ButtonType.Normal }) {
        Text(CupertinoIcons.add)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_TITLE)
          .fontColor('#FFFFFF')
      }
      .width(56).height(56)
      .borderRadius(DSI_BUTTON_RADIUS)
      .backgroundColor(this.themeColors.accent)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .margin({ right: 24, bottom: 24 })
      .shadow({ radius: 8, color: 'rgba(0,0,0,0.3)', offsetX: 0, offsetY: 4 })
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
        this.pickNewBackground();
      })
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 构建背景项的操作菜单项 - 使用 bindMenu 对齐首页"启动固件"交互
   */
  private getBackgroundItemMenuItems(bg: LayoutBackground): MenuElement[] {
    return [
      {
        value: I18n.t('layout_preview'),
        action: () => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.previewBackground = bg;
          this.showBackgroundPreview = true;
        }
      },
      {
        value: I18n.t('delete'),
        action: () => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.deleteBackground(bg);
        }
      }
    ];
  }


  /**
   * 背景全屏预览 - 对齐 Android BackgroundPreviewScreen
   */
  @Builder
  BackgroundPreviewDialog() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 黑色背景
      Column()
        .width('100%').height('100%')
        .backgroundColor(Color.Black)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showBackgroundPreview = false; })

      // 背景图片
      if (this.previewBackground) {
        Image(this.previewBackground.uri)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
      }

      // 返回按钮 (标准返回组件，与其他页面一致)
      Button({ type: ButtonType.Normal }) {
        SymbolGlyph($r('sys.symbol.arrow_left')).fontSize(ICON_SIZE_DIALOG_TITLE).fontColor(['#FFFFFF'])
      }
      .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
      .borderRadius(TITLE_BAR_BUTTON_RADIUS)
      .backgroundColor(TITLE_BAR_BUTTON_BG)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .margin({ left: 16, top: 16 })
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.BACK);
        this.showBackgroundPreview = false;
      })
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  /**
   * 背景名称输入对话框 - 对齐 Android TextInputDialog
   */
  @Builder
  BackgroundNameInputDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showBackgroundNameInput = false; })

      Column() {
        Row() {
          Text(CupertinoIcons.doc_text)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('bg_name'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 8 })
          Blank()
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.xmark)
              .fontFamily('CupertinoIcons')
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
          .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showBackgroundNameInput = false; })
        }
        .width('100%')
        .margin({ bottom: 16 })

        TextInput({ text: this.backgroundNameInputText })
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
          .placeholderColor(TEXT_SECONDARY)
          .backgroundColor(this.getThemedItemBg())
          .borderRadius(INPUT_BORDER_RADIUS)
          .height(INPUT_HEIGHT)
          .onChange((value: string) => { this.backgroundNameInputText = value; })

        Row({ space: 12 }) {
          Button(I18n.t('cancel'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('rgba(255, 255, 255, 0.8)')
            .backgroundColor(this.getThemedItemBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              this.showBackgroundNameInput = false;
            })

          Button(I18n.t('confirm'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#FFFFFF')
            .backgroundColor(this.getThemedButtonBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              if (this.backgroundNameInputText.trim().length > 0 && this.pendingBackgroundUri) {
                const newBg: LayoutBackground = {
                  id: Date.now().toString() + '_' + Math.random().toString(36).substring(2, 8),
                  name: this.backgroundNameInputText.trim(),
                  uri: this.pendingBackgroundUri,
                };
                this.backgroundList.push(newBg);
                this.saveBackgroundList();
                this.backgroundList = this.backgroundList.slice(); // trigger refresh
              }
              this.showBackgroundNameInput = false;
              this.pendingBackgroundUri = '';
            })
        }
        .width('100%').margin({ top: 20 })
      }
      .width(this.isEditorLandscape() ? '50%' : DIALOG_WIDTH_PERCENT)
      .padding(DIALOG_PADDING)
      .backgroundColor(this.getThemedDialogBg())
      .borderRadius(DIALOG_BORDER_RADIUS)
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 选择新背景图片 (对齐 Android addBackgroundLauncher)
   */
  private pickNewBackground(): void {
    try {
      const photoPicker = new picker.PhotoViewPicker();
      photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1,
      }).then((result: picker.PhotoSelectResult) => {
        if (result.photoUris && result.photoUris.length > 0) {
          const uri = result.photoUris[0];
          // 从 URI 提取文件名作为默认名称
          const parts = uri.split('/');
          const fileName = parts[parts.length - 1] || 'Background';
          const nameWithoutExt = fileName.replace(/\.[^.]+$/, '');
          this.pendingBackgroundUri = uri;
          this.backgroundNameInputText = nameWithoutExt;
          this.showBackgroundNameInput = true;
        }
      }).catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'Failed to pick background image: %{public}s', err.message);
      });
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'PhotoViewPicker error: %{public}s', (err as Error).message);
    }
  }

  /** 删除背景 (对齐 Android BackgroundsViewModel.deleteBackground) */
  private deleteBackground(bg: LayoutBackground): void {
    this.backgroundList = this.backgroundList.filter((b: LayoutBackground) => b.id !== bg.id);
    this.saveBackgroundList();
    // 如果删除的是当前选中的背景，清除选择
    if (this.dialogBackgroundUri === bg.uri) {
      this.dialogBackgroundUri = '';
      this.selectedBackgroundId = '';
    }
  }

  /** 加载背景列表 */
  private loadBackgroundList(): void {
    try {
      const prefs = this.layoutManager.getPreferences();
      if (prefs) {
        const json = prefs.getSync('background_list', '[]') as string;
        this.backgroundList = JSON.parse(json) as LayoutBackground[];
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load backgrounds: %{public}s', (err as Error).message);
      this.backgroundList = [];
    }
  }

  /** 保存背景列表 */
  private saveBackgroundList(): void {
    try {
      const prefs = this.layoutManager.getPreferences();
      if (prefs) {
        prefs.putSync('background_list', JSON.stringify(this.backgroundList));
        prefs.flush();
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to save backgrounds: %{public}s', (err as Error).message);
    }
  }

  /**
   * 布局名称输入对话框 — 游戏化风格
   */
  @Builder
  NameInputDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showNameInputDialog = false; })

      Column() {
        // 标题栏: icon + 标题 + 关闭按钮
        Row() {
          Text(CupertinoIcons.doc_text)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('layout_name'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 8 })
          Blank()
          Button({ type: ButtonType.Normal }) {
            Text(CupertinoIcons.xmark)
              .fontFamily('CupertinoIcons')
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
          .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
          .backgroundColor(this.getThemedButtonBg())
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.showNameInputDialog = false; })
        }
        .width('100%')
        .margin({ bottom: 16 })

        TextInput({ text: this.nameInputText })
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
          .backgroundColor(this.getThemedItemBg())
          .borderRadius(INPUT_BORDER_RADIUS)
          .width('100%').height(INPUT_HEIGHT)
          .onChange((value: string) => { this.nameInputText = value; })

        Row({ space: 12 }) {
          Button(I18n.t('cancel'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('rgba(255, 255, 255, 0.8)')
            .backgroundColor(this.getThemedItemBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              this.showNameInputDialog = false;
            })

          Button(I18n.t('confirm'))
            .type(ButtonType.Normal)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#FFFFFF')
            .backgroundColor(this.getThemedButtonBg())
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .layoutWeight(1).height(44)
            .onClick(() => {
              const name = this.nameInputText.trim();
              if (name.length === 0) return;
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              if (this.editingLayout) {
                this.editingLayout.name = name;
              }
              this.showNameInputDialog = false;
              this.saveAndExit();
            })
        }
        .width('100%').margin({ top: 20 })
      }
      .width(this.isEditorLandscape() ? '50%' : DIALOG_WIDTH_PERCENT)
      .padding(DIALOG_PADDING)
      .backgroundColor(this.getThemedDialogBg())
      .borderRadius(DIALOG_BORDER_RADIUS)
    }
    .width('100%')
    .height('100%')
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
