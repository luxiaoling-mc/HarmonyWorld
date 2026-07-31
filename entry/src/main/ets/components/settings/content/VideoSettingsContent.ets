/**
 * 视频设置内容组件 - 从 VideoSettings 页面提取的可滚动设置内容
 */

import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SelectSettingItem } from '../SelectSettingItem';
import { ToggleSettingItem } from '../ToggleSettingItem';
import { FilePickerItem } from '../FilePickerItem';
import { SettingsManager } from '../../../utils/SettingsManager';
import { MelonDSNative } from '../../../types/MelonDSNative';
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
} from '../../../types/SettingsOptions';
import { I18n } from '../../../utils/I18nManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_VideoSettingsContent';

@Component
export struct VideoSettingsContent {
  @State private isLoading: boolean = true;

  @State private videoRenderer: string = 'opengl';
  @State private videoRendererIndex: number = 1;
  @State private videoInternalResolution: number = 1;
  @State private videoInternalResolutionIndex: number = 0;
  @State private enableThreadedRendering: boolean = true;
  @State private videoFiltering: string = 'linear';
  @State private videoFilteringIndex: number = 1;
  @State private fpsCounterPosition: string = 'hidden';
  @State private fpsCounterPositionIndex: number = 0;
  @State private dsiCameraSource: string = 'black';
  @State private dsiCameraSourceIndex: number = 0;
  @State private dsiCameraImage: string = '';
  @State private romIconFiltering: string = 'none';
  @State private romIconFilteringIndex: number = 0;

  private settingsManager: SettingsManager = SettingsManager.getInstance();

  aboutToAppear(): void {
    this.loadSettings();
  }

  private async loadSettings(): Promise<void> {
    try {
      this.videoRenderer = await this.settingsManager.get<string>('video_renderer', 'opengl');
      this.videoRendererIndex = findOptionIndex(VIDEO_RENDERER_OPTIONS, this.videoRenderer);
      if (this.videoRendererIndex < 0) this.videoRendererIndex = 0;

      this.videoInternalResolution = await this.settingsManager.get<number>('video_internal_resolution', 1);
      this.videoInternalResolutionIndex = findOptionIndex(VIDEO_RESOLUTION_OPTIONS, this.videoInternalResolution);
      if (this.videoInternalResolutionIndex < 0) this.videoInternalResolutionIndex = 0;

      this.enableThreadedRendering = await this.settingsManager.get<boolean>('enable_threaded_rendering', true);

      this.videoFiltering = await this.settingsManager.get<string>('video_filtering', 'linear');
      this.videoFilteringIndex = findOptionIndex(VIDEO_FILTERING_OPTIONS, this.videoFiltering);
      if (this.videoFilteringIndex < 0) this.videoFilteringIndex = 0;

      this.fpsCounterPosition = await this.settingsManager.get<string>('fps_counter_position', 'hidden');
      this.fpsCounterPositionIndex = findOptionIndex(FPS_COUNTER_POSITION_OPTIONS, this.fpsCounterPosition);
      if (this.fpsCounterPositionIndex < 0) this.fpsCounterPositionIndex = 0;

      this.dsiCameraSource = await this.settingsManager.get<string>('dsi_camera_source', 'black');
      this.dsiCameraSourceIndex = findOptionIndex(DSI_CAMERA_SOURCE_OPTIONS, this.dsiCameraSource);
      if (this.dsiCameraSourceIndex < 0) this.dsiCameraSourceIndex = 0;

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

  private isOpenGLRenderer(): boolean {
    return this.videoRenderer === 'opengl';
  }

  private isSoftwareRenderer(): boolean {
    return this.videoRenderer === 'software';
  }

  private isStaticImageSource(): boolean {
    return this.dsiCameraSource === 'static_image';
  }

  private async onRendererChange(index: number, value: string | number): Promise<void> {
    const rendererValue = value as string;
    const previousRenderer = this.videoRenderer;
    this.videoRendererIndex = index;
    this.videoRenderer = rendererValue;
    await this.settingsManager.set('video_renderer', rendererValue);
    hilog.info(DOMAIN, TAG, 'Renderer changed to: %{public}s', rendererValue);
    if (previousRenderer !== rendererValue) {
      promptAction.showToast({ message: I18n.t('renderer_restart'), duration: 3000 });
    }
  }

  private async onResolutionChange(index: number, value: string | number): Promise<void> {
    const resolutionValue = value as number;
    this.videoInternalResolutionIndex = index;
    this.videoInternalResolution = resolutionValue;
    await this.settingsManager.set('video_internal_resolution', resolutionValue);
    hilog.info(DOMAIN, TAG, 'Internal resolution changed to: %{public}dx', resolutionValue);
    MelonDSNative.setConfig('renderScale', resolutionValue);
  }

  private async onThreadedRenderingChange(isOn: boolean): Promise<void> {
    this.enableThreadedRendering = isOn;
    await this.settingsManager.set('enable_threaded_rendering', isOn);
    hilog.info(DOMAIN, TAG, 'Threaded rendering changed to: %{public}s', isOn.toString());
    MelonDSNative.setConfig('enableThreadedRendering', isOn);
  }

  private async onFilteringChange(index: number, value: string | number): Promise<void> {
    const filteringValue = value as string;
    this.videoFilteringIndex = index;
    this.videoFiltering = filteringValue;
    await this.settingsManager.set('video_filtering', filteringValue);
    hilog.info(DOMAIN, TAG, 'Video filtering changed to: %{public}s', filteringValue);
    const filterMap: Record<string, number> = {
      'none': 0, 'linear': 1, '2xbr': 2, 'hq2x': 3, 'hq4x': 4, 'quilez': 5, 'lcd': 6
    };
    MelonDSNative.setConfig('videoFiltering', filterMap[filteringValue] ?? 0);
  }

  private async onFpsCounterPositionChange(index: number, value: string | number): Promise<void> {
    const positionValue = value as string;
    this.fpsCounterPositionIndex = index;
    this.fpsCounterPosition = positionValue;
    await this.settingsManager.set('fps_counter_position', positionValue);
    hilog.info(DOMAIN, TAG, 'FPS counter position changed to: %{public}s', positionValue);
  }

  private async onCameraSourceChange(index: number, value: string | number): Promise<void> {
    const sourceValue = value as string;
    this.dsiCameraSourceIndex = index;
    this.dsiCameraSource = sourceValue;
    await this.settingsManager.set('dsi_camera_source', sourceValue);
    hilog.info(DOMAIN, TAG, 'DSi camera source changed to: %{public}s', sourceValue);
  }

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

  @Builder
  buildSectionHeader(title: string) {
    Text(title)
      .fontSize(14)
      .fontColor('rgba(255, 255, 255, 0.7)')
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  build() {
    if (this.isLoading) {
      Column() {
        LoadingProgress().width(48).height(48)
        Text(I18n.t('loading')).fontSize(14).fontColor('rgba(255, 255, 255, 0.7)').margin({ top: 8 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
    } else {
      Scroll() {
        Column() {
          this.buildSectionHeader(I18n.t('section_render'))

          SelectSettingItem({
            title: I18n.t('renderer'),
            description: '',
            options: getVideoRendererOptions(),
            selectedIndex: this.videoRendererIndex,
            requiresRestart: true,
            onSelect: (index: number, value: string | number) => {
              this.onRendererChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          if (this.isOpenGLRenderer()) {
            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            SelectSettingItem({
              title: I18n.t('internal_resolution'),
              description: I18n.t('internal_resolution_desc'),
              options: VIDEO_RESOLUTION_OPTIONS,
              selectedIndex: this.videoInternalResolutionIndex,
              onSelect: (index: number, value: string | number) => {
                this.onResolutionChange(index, value);
              }
            })
          }

          if (this.isSoftwareRenderer()) {
            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            ToggleSettingItem({
              title: I18n.t('threaded_rendering'),
              description: I18n.t('threaded_rendering_desc'),
              isOn: this.enableThreadedRendering,
              onToggle: (isOn: boolean) => {
                this.onThreadedRenderingChange(isOn);
              }
            })
          }

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('filter'),
            description: '',
            options: getVideoFilteringOptions(),
            selectedIndex: this.videoFilteringIndex,
            onSelect: (index: number, value: string | number) => {
              this.onFilteringChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_display'))

          SelectSettingItem({
            title: I18n.t('fps_counter'),
            description: '',
            options: getFpsCounterPositionOptions(),
            selectedIndex: this.fpsCounterPositionIndex,
            onSelect: (index: number, value: string | number) => {
              this.onFpsCounterPositionChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('icon_scaling'),
            description: '',
            options: getRomIconFilteringOptions(),
            selectedIndex: this.romIconFilteringIndex,
            onSelect: (index: number, value: string | number) => {
              this.onRomIconFilteringChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_dsi_camera'))

          SelectSettingItem({
            title: I18n.t('camera_source'),
            description: '',
            options: getDsiCameraSourceOptions(),
            selectedIndex: this.dsiCameraSourceIndex,
            onSelect: (index: number, value: string | number) => {
              this.onCameraSourceChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          FilePickerItem({
            title: I18n.t('camera_image'),
            description: I18n.t('camera_image_desc'),
            currentFile: this.dsiCameraImage,
            fileSuffixes: ['.jpg', '.jpeg', '.png'],
            disabled: !this.isStaticImageSource(),
            onSelect: (path: string) => {
              this.onCameraImageSelect(path);
            }
          })

          Blank().height(24)
        }
        .width('100%')
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
    }
  }
}
