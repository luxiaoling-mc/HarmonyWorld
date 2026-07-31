/**
 * melonDS HarmonyOS Port - 音频设置页面
 *
 * 配置模拟器的音频选项，包括声音、插值、比特率、音量、延迟和麦克风。
 *
 * Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 8.10
 * - 8.1: THE Settings_Page SHALL display a sound enabled toggle with default ON
 * - 8.2: WHEN sound is disabled, THE Settings_Page SHALL disable all dependent audio settings
 * - 8.3: THE Settings_Page SHALL display an interpolation selector with options: None, Linear, Cosine, Cubic
 * - 8.4: THE Settings_Page SHALL display a bitrate selector with options: Auto, 10-bit, 16-bit
 * - 8.5: THE Settings_Page SHALL display a volume slider with range 0-256 and default 256
 * - 8.6: WHEN volume changes, THE Native_Bridge SHALL sync the value to C++ layer immediately
 * - 8.7: THE Settings_Page SHALL display an audio latency selector with options: Low, Medium, High
 * - 8.8: THE Settings_Page SHALL display a microphone source selector with options: None, Blow, Device microphone
 * - 8.9: WHEN microphone source is "Device microphone", THE Settings_Manager SHALL request microphone permission
 * - 8.10: WHEN audio settings change, THE Native_Bridge SHALL sync all values to C++ layer
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { SliderSettingItem } from '../../components/settings/SliderSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { MelonDSNative } from '../../types/MelonDSNative';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { BackgroundMusicManager } from '../../utils/BackgroundMusicManager';
import {
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
} from '../../types/UIConstants';
import {
  AUDIO_INTERPOLATION_OPTIONS,
  AUDIO_BITRATE_OPTIONS,
  AUDIO_LATENCY_OPTIONS,
  MIC_SOURCE_OPTIONS,
  findOptionIndex,
  getAudioInterpolationOptions,
  getAudioBitrateOptions,
  getAudioLatencyOptions,
  getMicSourceOptions
} from '../../types/SettingsOptions';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_AudioSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct AudioSettings {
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

  // 声音开关状态
  // Requirements: 8.1, 8.2
  @State private soundEnabled: boolean = true;

  // 插值选择器状态
  // Requirements: 8.3, 8.8
  @State private audioInterpolation: string = 'cosine';
  @State private audioInterpolationIndex: number = 2;

  // 比特率选择器状态
  // Requirements: 8.4, 8.9
  @State private audioBitrate: string = 'auto';
  @State private audioBitrateIndex: number = 0;

  // 音量滑块状态 (百分比 0-100，内部存储仍为 0-256)
  // Requirements: 8.5, 8.6, 8.10
  @State private volume: number = 100;

  // 音频延迟选择器状态
  // Requirements: 8.7
  @State private audioLatency: string = 'medium';
  @State private audioLatencyIndex: number = 0;

  // 麦克风源选择器状态
  // Requirements: 8.8, 8.9
  @State private micSource: string = 'blow';
  @State private micSourceIndex: number = 0;

  // 按键音效状态
  @State private sfxEnabled: boolean = true;
  @State private sfxVolume: number = 30;

  // 背景音乐状态
  @State private bgmEnabled: boolean = true;
  @State private bgmVolume: number = 5;

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private soundEffectManager: SoundEffectManager = SoundEffectManager.getInstance();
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
    hilog.info(DOMAIN, TAG, 'AudioSettings page appeared');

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
      // 加载声音开关设置
      // Requirements: 8.1
      this.soundEnabled = await this.settingsManager.get<boolean>('sound_enabled', true);

      // 加载插值设置
      // Requirements: 8.3
      this.audioInterpolation = await this.settingsManager.get<string>('audio_interpolation', 'cosine');
      this.audioInterpolationIndex = findOptionIndex(AUDIO_INTERPOLATION_OPTIONS, this.audioInterpolation);
      if (this.audioInterpolationIndex < 0) this.audioInterpolationIndex = 0;

      // 加载比特率设置
      // Requirements: 8.4
      this.audioBitrate = await this.settingsManager.get<string>('audio_bitrate', 'auto');
      this.audioBitrateIndex = findOptionIndex(AUDIO_BITRATE_OPTIONS, this.audioBitrate);
      if (this.audioBitrateIndex < 0) this.audioBitrateIndex = 0;

      // 加载音量设置（内部 0-256 → 百分比 0-100）
      // Requirements: 8.5
      const storedVolume = await this.settingsManager.get<number>('volume', 256);
      this.volume = Math.round(storedVolume / 256.0 * 100);

      // 加载音频延迟设置
      // Requirements: 8.7
      this.audioLatency = await this.settingsManager.get<string>('audio_latency', 'medium');
      this.audioLatencyIndex = findOptionIndex(AUDIO_LATENCY_OPTIONS, this.audioLatency);
      if (this.audioLatencyIndex < 0) this.audioLatencyIndex = 1; // 默认中等

      // 加载麦克风源设置
      // Requirements: 8.8
      this.micSource = await this.settingsManager.get<string>('mic_source', 'blow');
      this.micSourceIndex = findOptionIndex(MIC_SOURCE_OPTIONS, this.micSource);
      if (this.micSourceIndex < 0) this.micSourceIndex = 1; // 默认吹气模拟

      // 加载按键音效设置
      this.sfxEnabled = await this.settingsManager.get<boolean>('sfx_enabled', true);
      this.sfxVolume = await this.settingsManager.get<number>('sfx_volume', 30);

      // 加载背景音乐设置
      this.bgmEnabled = await this.settingsManager.get<boolean>('bgm_enabled', true);
      this.bgmVolume = await this.settingsManager.get<number>('bgm_volume', 5);

      // 初始化音效管理器
      await this.soundEffectManager.initialize(getContext(this));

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
   * 处理声音开关变更
   * Requirements: 8.1, 8.2, 8.10
   */
  private async onSoundEnabledChange(isOn: boolean): Promise<void> {
    this.soundEnabled = isOn;

    await this.settingsManager.set('sound_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'Sound enabled changed to: %{public}s', isOn.toString());

    // 同步到 Native 层: enableAudio 控制音频输出开关
    MelonDSNative.setConfig('enableAudio', isOn);
  }

  /**
   * 处理插值变更
   * Requirements: 8.3, 8.8, 8.10
   */
  private async onInterpolationChange(index: number, value: string | number): Promise<void> {
    const interpolationValue = value as string;
    this.audioInterpolationIndex = index;
    this.audioInterpolation = interpolationValue;

    await this.settingsManager.set('audio_interpolation', interpolationValue);
    hilog.info(DOMAIN, TAG, 'Audio interpolation changed to: %{public}s', interpolationValue);

    // 同步到 Native 层: 映射字符串到数值 (对齐 Android AudioInterpolation 枚举)
    // none=0, linear=1, cosine=2, cubic=3
    const interpolationMap: Record<string, number> = {
      'none': 0, 'linear': 1, 'cosine': 2, 'cubic': 3
    };
    MelonDSNative.setConfig('audioInterpolation', interpolationMap[interpolationValue] ?? 0);
  }

  /**
   * 处理比特率变更
   * Requirements: 8.4, 8.9, 8.10
   */
  private async onBitrateChange(index: number, value: string | number): Promise<void> {
    const bitrateValue = value as string;
    this.audioBitrateIndex = index;
    this.audioBitrate = bitrateValue;

    await this.settingsManager.set('audio_bitrate', bitrateValue);
    hilog.info(DOMAIN, TAG, 'Audio bitrate changed to: %{public}s', bitrateValue);

    // 同步到 Native 层: 映射字符串到数值 (对齐 Android AudioBitrate 枚举)
    // auto=0, bit10=1, bit16=2
    const bitrateMap: Record<string, number> = {
      'auto': 0, 'bit10': 1, 'bit16': 2
    };
    MelonDSNative.setConfig('audioBitrate', bitrateMap[bitrateValue] ?? 0);
  }

  /**
   * 处理音量变更（百分比 0-100 → 内部 0-256）
   * Requirements: 8.5, 8.6, 8.10
   */
  private async onVolumeChange(value: number): Promise<void> {
    this.volume = value;

    // 百分比转换为 0-256 内部值存储
    const internalVolume = Math.round(value / 100.0 * 256);
    await this.settingsManager.set('volume', internalVolume);
    hilog.info(DOMAIN, TAG, 'Volume changed to: %{public}d%% (internal: %{public}d)', value, internalVolume);

    // 同步到 Native 层: 将 0-256 整数转换为 0.0-1.0 浮点数
    MelonDSNative.setConfig('audioVolume', internalVolume / 256.0);
  }

  /**
   * 处理音频延迟变更
   * Requirements: 8.7, 8.10
   */
  private async onLatencyChange(index: number, value: string | number): Promise<void> {
    const latencyValue = value as string;
    this.audioLatencyIndex = index;
    this.audioLatency = latencyValue;

    await this.settingsManager.set('audio_latency', latencyValue);
    hilog.info(DOMAIN, TAG, 'Audio latency changed to: %{public}s', latencyValue);

    // 同步到 Native 层: 映射字符串到毫秒值
    // low=16ms, medium=64ms, high=128ms (对齐 Android 缓冲区大小策略)
    const latencyMap: Record<string, number> = {
      'low': 16, 'medium': 64, 'high': 128
    };
    MelonDSNative.setConfig('audioLatency', latencyMap[latencyValue] ?? 64);
  }

  /**
   * 处理麦克风源变更
   * Requirements: 8.8, 8.9, 8.10
   */
  private async onMicSourceChange(index: number, value: string | number): Promise<void> {
    const sourceValue = value as string;

    // 如果选择设备麦克风，需要请求权限
    // Requirements: 8.9
    if (sourceValue === 'device') {
      const hasPermission = await this.requestMicrophonePermission();
      if (!hasPermission) {
        hilog.warn(DOMAIN, TAG, 'Microphone permission denied, reverting to previous source');
        return;
      }
    }

    this.micSourceIndex = index;
    this.micSource = sourceValue;

    await this.settingsManager.set('mic_source', sourceValue);
    hilog.info(DOMAIN, TAG, 'Microphone source changed to: %{public}s', sourceValue);

    // 同步到 Native 层: 映射字符串到数值 (对齐 Android MicSource 枚举)
    // none=0, blow=1, device=2
    const micSourceMap: Record<string, number> = {
      'none': 0, 'blow': 1, 'device': 2
    };
    MelonDSNative.setConfig('audio.micSource', micSourceMap[sourceValue] ?? 1);
  }

  /**
   * 请求麦克风权限
   * Requirements: 8.9
   */
  private async requestMicrophonePermission(): Promise<boolean> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Permissions[] = ['ohos.permission.MICROPHONE'];

      const result = await atManager.requestPermissionsFromUser(getContext(this), permissions);

      if (result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        hilog.info(DOMAIN, TAG, 'Microphone permission granted');
        return true;
      } else {
        hilog.warn(DOMAIN, TAG, 'Microphone permission denied');
        return false;
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to request microphone permission: %{public}s', (err as Error).message);
      return false;
    }
  }

  /**
   * 处理按键音效开关变更
   */
  private async onSfxEnabledChange(isOn: boolean): Promise<void> {
    this.sfxEnabled = isOn;
    await this.settingsManager.set('sfx_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'SFX enabled changed to: %{public}s', isOn.toString());

    // 播放试听音效
    if (isOn) {
      this.soundEffectManager.play(SoundEffect.TOGGLE_ON);
    }
  }

  /**
   * 处理按键音效音量变更
   */
  private async onSfxVolumeChange(value: number): Promise<void> {
    this.sfxVolume = value;
    await this.settingsManager.set('sfx_volume', value);
    hilog.info(DOMAIN, TAG, 'SFX volume changed to: %{public}d%%', value);
  }

  /**
   * 处理背景音乐开关变更
   */
  private async onBgmEnabledChange(isOn: boolean): Promise<void> {
    this.bgmEnabled = isOn;
    await this.settingsManager.set('bgm_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'BGM enabled changed to: %{public}s', isOn.toString());

    // 实时同步到 BackgroundMusicManager
    BackgroundMusicManager.getInstance().setEnabled(isOn);
  }

  /**
   * 处理背景音乐音量变更
   */
  private async onBgmVolumeChange(value: number): Promise<void> {
    this.bgmVolume = value;
    await this.settingsManager.set('bgm_volume', value);
    hilog.info(DOMAIN, TAG, 'BGM volume changed to: %{public}d%%', value);

    // 实时同步到 BackgroundMusicManager
    BackgroundMusicManager.getInstance().setVolume(value);
  }

  /**
   * 格式化音量值显示（百分比）
   * Requirements: 8.5
   */
  private formatVolumeValue(value: number): string {
    return `${value}%`;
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

          Text(I18n.t('page_sound'))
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
              // 声音设置分组
              this.buildSectionHeader(I18n.t('section_sound'))

              // 声音开关
              // Requirements: 8.1, 8.2
              ToggleSettingItem({
                title: I18n.t('enable_sound'),
                description: I18n.t('enable_sound_desc'),
                isOn: this.soundEnabled,
                onToggle: (isOn: boolean) => {
                  this.onSoundEnabledChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 音频质量选择器（插值算法）
              // Requirements: 8.3, 8.8
              SelectSettingItem({
                title: I18n.t('audio_quality'),
                description: I18n.t('audio_quality_page_desc'),
                options: getAudioInterpolationOptions(),
                selectedIndex: this.audioInterpolationIndex,
                disabled: !this.soundEnabled,
                onSelect: (index: number, value: string | number) => {
                  this.onInterpolationChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 比特率选择器
              // Requirements: 8.4, 8.9
              SelectSettingItem({
                title: I18n.t('bitrate'),
                description: I18n.t('bitrate_desc'),
                options: getAudioBitrateOptions(),
                selectedIndex: this.audioBitrateIndex,
                disabled: !this.soundEnabled,
                onSelect: (index: number, value: string | number) => {
                  this.onBitrateChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 音量滑块（百分比 0-100%）
              // Requirements: 8.5, 8.6, 8.10
              SliderSettingItem({
                title: I18n.t('volume'),
                value: this.volume,
                min: 0,
                max: 100,
                step: 1,
                disabled: !this.soundEnabled,
                formatValue: (value: number): string => this.formatVolumeValue(value),
                onChange: (value: number) => {
                  this.onVolumeChange(value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 音频延迟选择器
              // Requirements: 8.7
              SelectSettingItem({
                title: I18n.t('audio_latency'),
                description: I18n.t('audio_latency_page_desc'),
                options: getAudioLatencyOptions(),
                selectedIndex: this.audioLatencyIndex,
                disabled: !this.soundEnabled,
                onSelect: (index: number, value: string | number) => {
                  this.onLatencyChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 麦克风设置分组
              this.buildSectionHeader(I18n.t('section_mic'))

              // 麦克风源选择器
              // Requirements: 8.8, 8.9
              SelectSettingItem({
                title: I18n.t('mic_source'),
                description: I18n.t('mic_source_desc'),
                options: getMicSourceOptions(),
                selectedIndex: this.micSourceIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onMicSourceChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 按键音效分组
              this.buildSectionHeader(I18n.t('section_sfx'))

              // 按键音效开关
              ToggleSettingItem({
                title: I18n.t('sfx_toggle'),
                description: I18n.t('sfx_desc'),
                isOn: this.sfxEnabled,
                onToggle: (isOn: boolean) => {
                  this.onSfxEnabledChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 按键音效音量
              SliderSettingItem({
                title: I18n.t('sfx_volume'),
                value: this.sfxVolume,
                min: 0,
                max: 100,
                step: 1,
                disabled: !this.sfxEnabled,
                formatValue: (value: number): string => `${value}%`,
                onChange: (value: number) => {
                  this.onSfxVolumeChange(value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 背景音乐分组
              this.buildSectionHeader(I18n.t('section_bgm'))

              // 背景音乐开关
              ToggleSettingItem({
                title: I18n.t('bgm_toggle'),
                description: I18n.t('bgm_desc_full'),
                isOn: this.bgmEnabled,
                onToggle: (isOn: boolean) => {
                  this.onBgmEnabledChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 背景音乐音量
              SliderSettingItem({
                title: I18n.t('bgm_volume'),
                value: this.bgmVolume,
                min: 0,
                max: 100,
                step: 1,
                disabled: !this.bgmEnabled,
                formatValue: (value: number): string => `${value}%`,
                onChange: (value: number) => {
                  this.onBgmVolumeChange(value);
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
