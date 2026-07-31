/**
 * melonDS HarmonyOS Port - 视频设置页面
 *
 * 配置模拟器的视频选项，包括渲染器、分辨率、滤镜和DSi相机设置。
 *
 * Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 7.11
 * - 7.1: THE Settings_Page SHALL display a renderer selector with options: Software, OpenGL
 * - 7.2: WHEN renderer changes, THE Settings_Page SHALL show a warning that restart is required
 * - 7.3: THE Settings_Page SHALL display an internal resolution selector with options: 1x to 8x native
 * - 7.4: WHEN internal resolution changes, THE Native_Bridge SHALL sync the value to C++ layer
 * - 7.5: THE Settings_Page SHALL display a threaded rendering toggle with default ON
 * - 7.6: THE Settings_Page SHALL display a filter selector with options: None, Linear, 2xBR, HQ2X, HQ4X, Quilez, LCD
 * - 7.7: THE Settings_Page SHALL display an FPS counter position selector
 * - 7.8: THE Settings_Page SHALL display a DSi camera source selector
 * - 7.9: WHEN DSi camera source is "Static image", THE Settings_Page SHALL enable the image picker
 * - 7.10: THE Settings_Page SHALL display a DSi camera image picker accepting JPEG and PNG files
 * - 7.11: WHEN video settings change, THE Native_Bridge SHALL sync all values to C++ layer
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { FilePickerItem } from '../../components/settings/FilePickerItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { MelonDSNative } from '../../types/MelonDSNative';
import {
  VIDEO_RENDERER_OPTIONS,
  VIDEO_RESOLUTION_OPTIONS,
  VIDEO_FILTERING_OPTIONS,
  FPS_COUNTER_POSITION_OPTIONS,
  DSI_CAMERA_SOURCE_OPTIONS,
  ROM_ICON_FILTERING_OPTIONS,
  findOptionIndex,
  getVideoRendererOptions,
  getVideoFilteringOptions,
  getFpsCounterPositionOptions,
  getDsiCameraSourceOptions,
  getRomIconFilteringOptions
} from '../../types/SettingsOptions';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import {
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_VideoSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct VideoSettings {
  @State private scrollPosition: number = 0;
  @State private isLoading: boolean = true;

  // 主题相关状态
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  // 渲染器设置状态
  // Requirements: 7.1, 7.2
  @State private videoRenderer: string = 'opengl';
  @State private videoRendererIndex: number = 1;

  // 内部分辨率设置状态
  // Requirements: 7.3, 7.4
  @State private videoInternalResolution: number = 1;
  @State private videoInternalResolutionIndex: number = 0;

  // 多线程渲染设置状态
  // Requirements: 7.5
  @State private enableThreadedRendering: boolean = true;

  // 滤镜设置状态
  // Requirements: 7.6
  @State private videoFiltering: string = 'linear';
  @State private videoFilteringIndex: number = 1;

  // FPS计数器位置设置状态
  // Requirements: 7.7
  @State private fpsCounterPosition: string = 'hidden';
  @State private fpsCounterPositionIndex: number = 0;

  // DSi相机源设置状态
  // Requirements: 7.8, 7.9, 7.10
  @State private dsiCameraSource: string = 'black';
  @State private dsiCameraSourceIndex: number = 0;
  @State private dsiCameraImage: string = '';
  @State private romIconFiltering: string = 'none';
  @State private romIconFilteringIndex: number = 0;

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;

  /**
   * 页面即将显示时恢复滚动位置并加载设置
   * Requirements: 14.7
   */
  aboutToAppear(): void {
    const params = router.getParams() as RouterParams | undefined;
    if (params?.scrollPosition !== undefined) {
      this.scrollPosition = params.scrollPosition;
    }
    hilog.info(DOMAIN, TAG, 'VideoSettings page appeared');

    // 初始化主题
    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

    this.loadSettings();
  }

  /**
   * 组件即将消失时移除监听器
   */
  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
  }

  /**
   * 加载设置值
   */
  private async loadSettings(): Promise<void> {
    try {
      // 加载渲染器设置
      // Requirements: 7.1
      this.videoRenderer = await this.settingsManager.get<string>('video_renderer', 'opengl');
      this.videoRendererIndex = findOptionIndex(VIDEO_RENDERER_OPTIONS, this.videoRenderer);
      if (this.videoRendererIndex < 0) this.videoRendererIndex = 0;

      // 加载内部分辨率设置
      // Requirements: 7.3
      this.videoInternalResolution = await this.settingsManager.get<number>('video_internal_resolution', 1);
      this.videoInternalResolutionIndex = findOptionIndex(VIDEO_RESOLUTION_OPTIONS, this.videoInternalResolution);
      if (this.videoInternalResolutionIndex < 0) this.videoInternalResolutionIndex = 0;

      // 加载多线程渲染设置
      // Requirements: 7.5
      this.enableThreadedRendering = await this.settingsManager.get<boolean>('enable_threaded_rendering', true);

      // 加载滤镜设置
      // Requirements: 7.6
      this.videoFiltering = await this.settingsManager.get<string>('video_filtering', 'linear');
      this.videoFilteringIndex = findOptionIndex(VIDEO_FILTERING_OPTIONS, this.videoFiltering);
      if (this.videoFilteringIndex < 0) this.videoFilteringIndex = 0;

      // 加载FPS计数器位置设置
      // Requirements: 7.7
      this.fpsCounterPosition = await this.settingsManager.get<string>('fps_counter_position', 'hidden');
      this.fpsCounterPositionIndex = findOptionIndex(FPS_COUNTER_POSITION_OPTIONS, this.fpsCounterPosition);
      if (this.fpsCounterPositionIndex < 0) this.fpsCounterPositionIndex = 0;

      // 加载DSi相机源设置
      // Requirements: 7.8
      this.dsiCameraSource = await this.settingsManager.get<string>('dsi_camera_source', 'black');
      this.dsiCameraSourceIndex = findOptionIndex(DSI_CAMERA_SOURCE_OPTIONS, this.dsiCameraSource);
      if (this.dsiCameraSourceIndex < 0) this.dsiCameraSourceIndex = 0;

      // 加载DSi相机图片设置
      // Requirements: 7.9, 7.10
      this.dsiCameraImage = await this.settingsManager.get<string>('dsi_camera_image', '');

      this.romIconFiltering = await this.settingsManager.get<string>('rom_icon_filtering', 'none');
      this.romIconFilteringIndex = findOptionIndex(ROM_ICON_FILTERING_OPTIONS, this.romIconFiltering);
      if (this.romIconFilteringIndex < 0) this.romIconFilteringIndex = 0;

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  /**
   * 返回上一页
   * Requirements: 14.6
   */
  private goBack(): void {
    SoundEffectManager.getInstance().play(SoundEffect.BACK);
    router.back();
  }

  /**
   * 检查是否使用OpenGL渲染器
   * 用于控制分辨率设置的启用状态
   * Requirements: 7.3 (分辨率仅OpenGL)
   */
  private isOpenGLRenderer(): boolean {
    return this.videoRenderer === 'opengl';
  }

  /**
   * 检查是否使用软件渲染器
   * 用于控制多线程渲染的启用状态
   * 对齐 Android: 多线程渲染仅在软件渲染器下可用
   * Requirements: 7.5
   */
  private isSoftwareRenderer(): boolean {
    return this.videoRenderer === 'software';
  }

  /**
   * 检查DSi相机源是否为静态图片
   * 用于控制图片选择器的启用状态
   * Requirements: 7.9, 7.10
   */
  private isStaticImageSource(): boolean {
    return this.dsiCameraSource === 'static_image';
  }

  /**
   * 处理渲染器变更
   * Requirements: 7.1, 7.2, 7.11
   */
  private async onRendererChange(index: number, value: string | number): Promise<void> {
    const rendererValue = value as string;
    const previousRenderer = this.videoRenderer;

    this.videoRendererIndex = index;
    this.videoRenderer = rendererValue;

    await this.settingsManager.set('video_renderer', rendererValue);
    hilog.info(DOMAIN, TAG, 'Renderer changed to: %{public}s', rendererValue);

    // 显示需要重启的提示
    // Requirements: 7.2
    if (previousRenderer !== rendererValue) {
      promptAction.showToast({
        message: I18n.t('renderer_restart_toast'),
        duration: 3000
      });
    }
  }

  /**
   * 处理内部分辨率变更
   * Requirements: 7.3, 7.4, 7.11
   */
  private async onResolutionChange(index: number, value: string | number): Promise<void> {
    const resolutionValue = value as number;
    this.videoInternalResolutionIndex = index;
    this.videoInternalResolution = resolutionValue;

    await this.settingsManager.set('video_internal_resolution', resolutionValue);
    hilog.info(DOMAIN, TAG, 'Internal resolution changed to: %{public}dx', resolutionValue);

    // 同步到 Native 层
    MelonDSNative.setConfig('renderScale', resolutionValue);
  }

  /**
   * 处理多线程渲染变更
   * Requirements: 7.5, 7.11
   */
  private async onThreadedRenderingChange(isOn: boolean): Promise<void> {
    this.enableThreadedRendering = isOn;

    await this.settingsManager.set('enable_threaded_rendering', isOn);
    hilog.info(DOMAIN, TAG, 'Threaded rendering changed to: %{public}s', isOn.toString());

    // 同步到 Native 层
    MelonDSNative.setConfig('enableThreadedRendering', isOn);
  }

  /**
   * 处理滤镜变更
   * Requirements: 7.6, 7.11
   */
  private async onFilteringChange(index: number, value: string | number): Promise<void> {
    const filteringValue = value as string;
    this.videoFilteringIndex = index;
    this.videoFiltering = filteringValue;

    await this.settingsManager.set('video_filtering', filteringValue);
    hilog.info(DOMAIN, TAG, 'Video filtering changed to: %{public}s', filteringValue);

    // 同步到 Native 层 (滤镜字符串映射为数字, 对齐 Android VideoFiltering 枚举序号)
    // 0=none, 1=linear, 2=2xbr, 3=hq2x, 4=hq4x, 5=quilez, 6=lcd
    const filterMap: Record<string, number> = {
      'none': 0, 'linear': 1, '2xbr': 2, 'hq2x': 3, 'hq4x': 4, 'quilez': 5, 'lcd': 6
    };
    MelonDSNative.setConfig('videoFiltering', filterMap[filteringValue] ?? 0);
  }

  /**
   * 处理FPS计数器位置变更
   * Requirements: 7.7, 7.11
   */
  private async onFpsCounterPositionChange(index: number, value: string | number): Promise<void> {
    const positionValue = value as string;
    this.fpsCounterPositionIndex = index;
    this.fpsCounterPosition = positionValue;

    await this.settingsManager.set('fps_counter_position', positionValue);
    hilog.info(DOMAIN, TAG, 'FPS counter position changed to: %{public}s', positionValue);
  }

  /**
   * 处理DSi相机源变更
   * Requirements: 7.8, 7.11
   */
  private async onCameraSourceChange(index: number, value: string | number): Promise<void> {
    const sourceValue = value as string;
    this.dsiCameraSourceIndex = index;
    this.dsiCameraSource = sourceValue;

    await this.settingsManager.set('dsi_camera_source', sourceValue);
    hilog.info(DOMAIN, TAG, 'DSi camera source changed to: %{public}s', sourceValue);
  }

  /**
   * 处理DSi相机图片选择
   * Requirements: 7.9, 7.10, 7.11
   */
  private async onCameraImageSelect(path: string): Promise<void> {
    this.dsiCameraImage = path;

    await this.settingsManager.set('dsi_camera_image', path);
    hilog.info(DOMAIN, TAG, 'DSi camera image changed to: %{public}s', path);
  }

  private async onRomIconFilteringChange(index: number, value: string | number): Promise<void> {
    const filterValue = value as string;
    this.romIconFilteringIndex = index;
    this.romIconFiltering = filterValue;
    await this.settingsManager.set('rom_icon_filtering', filterValue);
    hilog.info(DOMAIN, TAG, 'ROM icon filtering changed to: %{public}s', filterValue);
  }

  build() {
    Stack() {
      // 波浪背景动画层
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      // 主内容层
      Column() {
        // 标题栏
        Row() {
          Button({ type: ButtonType.Normal }) {
            SymbolGlyph($r('sys.symbol.arrow_left'))
              .fontSize(ICON_SIZE_DIALOG_TITLE)
              .fontColor(['#FFFFFF'])
          }
          .width(TITLE_BAR_BUTTON_SIZE)
          .height(TITLE_BAR_BUTTON_HEIGHT)
          .borderRadius(TITLE_BAR_BUTTON_RADIUS)
          .backgroundColor(TITLE_BAR_BUTTON_BG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => this.goBack())

          Text(I18n.t('page_video'))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .margin({ left: 16 })

          Blank()
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })

        // 设置内容区域
        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .width(48)
              .height(48)
            Text(I18n.t('loading'))
              .fontSize(14)
              .fontColor('rgba(255, 255, 255, 0.7)')
              .margin({ top: 8 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              // 渲染设置分组
              this.buildSectionHeader(I18n.t('section_render'))

              // 渲染器选择器
              // Requirements: 7.1, 7.2
              SelectSettingItem({
                title: I18n.t('renderer'),
                description: I18n.t('renderer_desc'),
                options: getVideoRendererOptions(),
                selectedIndex: this.videoRendererIndex,
                requiresRestart: true,
                onSelect: (index: number, value: string | number) => {
                  this.onRendererChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 内部分辨率选择器 (仅 OpenGL 渲染器显示, 对齐 Android)
              // Requirements: 7.3, 7.4
              if (this.isOpenGLRenderer()) {
                Divider()
                  .strokeWidth(0.5)
                  .color($r('sys.color.ohos_id_color_list_separator'))
                  .margin({ left: 16 })

                SelectSettingItem({
                  title: I18n.t('internal_resolution'),
                  description: I18n.t('resolution_desc'),
                  options: VIDEO_RESOLUTION_OPTIONS,
                  selectedIndex: this.videoInternalResolutionIndex,
                  onSelect: (index: number, value: string | number) => {
                    this.onResolutionChange(index, value);
                  }
                })
              }

              // 多线程渲染开关 (仅软件渲染器显示, 对齐 Android)
              // Requirements: 7.5
              if (this.isSoftwareRenderer()) {
                Divider()
                  .strokeWidth(0.5)
                  .color($r('sys.color.ohos_id_color_list_separator'))
                  .margin({ left: 16 })

                ToggleSettingItem({
                  title: I18n.t('threaded_rendering'),
                  description: I18n.t('threaded_rendering_page_desc'),
                  isOn: this.enableThreadedRendering,
                  onToggle: (isOn: boolean) => {
                    this.onThreadedRenderingChange(isOn);
                  }
                })
              }

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 滤镜选择器
              // Requirements: 7.6
              SelectSettingItem({
                title: I18n.t('filter'),
                description: I18n.t('filter_desc'),
                options: getVideoFilteringOptions(),
                selectedIndex: this.videoFilteringIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onFilteringChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 显示设置分组
              this.buildSectionHeader(I18n.t('section_display'))

              // FPS计数器位置选择器
              // Requirements: 7.7
              SelectSettingItem({
                title: I18n.t('fps_counter'),
                description: I18n.t('fps_counter_desc'),
                options: getFpsCounterPositionOptions(),
                selectedIndex: this.fpsCounterPositionIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onFpsCounterPositionChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              SelectSettingItem({
                title: I18n.t('icon_scaling'),
                description: '',
                options: getRomIconFilteringOptions(),
                selectedIndex: this.romIconFilteringIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onRomIconFilteringChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // DSi相机设置分组
              this.buildSectionHeader(I18n.t('section_dsi_camera'))

              // DSi相机源选择器
              // Requirements: 7.8
              SelectSettingItem({
                title: I18n.t('camera_source'),
                description: I18n.t('camera_source_desc'),
                options: getDsiCameraSourceOptions(),
                selectedIndex: this.dsiCameraSourceIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onCameraSourceChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // DSi相机图片选择器
              // Requirements: 7.9, 7.10
              FilePickerItem({
                title: I18n.t('camera_image'),
                description: I18n.t('camera_image_page_desc'),
                currentFile: this.dsiCameraImage,
                fileSuffixes: ['.jpg', '.jpeg', '.png'],
                disabled: !this.isStaticImageSource(),
                onSelect: (path: string) => {
                  this.onCameraImageSelect(path);
                }
              })

              // 底部间距
              Blank()
                .height(24)
            }
            .width('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Auto)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 构建分组标题
   */
  @Builder
  buildSectionHeader(title: string) {
    Text(title)
      .fontSize(14)
      .fontColor('rgba(255, 255, 255, 0.7)')
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
