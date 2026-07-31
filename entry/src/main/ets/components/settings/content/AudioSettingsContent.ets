/**
 * 音频设置内容组件 - 从 AudioSettings 页面提取的可滚动设置内容
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { SelectSettingItem } from '../SelectSettingItem';
import { ToggleSettingItem } from '../ToggleSettingItem';
import { SliderSettingItem } from '../SliderSettingItem';
import { SettingsManager } from '../../../utils/SettingsManager';
import { MelonDSNative } from '../../../types/MelonDSNative';
import { SoundEffectManager, SoundEffect } from '../../../utils/SoundEffectManager';
import { BackgroundMusicManager } from '../../../utils/BackgroundMusicManager';
import {
  AUDIO_INTERPOLATION_OPTIONS,
  AUDIO_BITRATE_OPTIONS,
  AUDIO_LATENCY_OPTIONS,
  MIC_SOURCE_OPTIONS,
  findOptionIndex
} from '../../../types/SettingsOptions';
import { I18n } from '../../../utils/I18nManager';
import { getAudioInterpolationOptions, getAudioBitrateOptions, getAudioLatencyOptions, getMicSourceOptions } from '../../../types/SettingsOptions';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_AudioSettingsContent';

@Component
export struct AudioSettingsContent {
  @State private isLoading: boolean = true;

  @State private soundEnabled: boolean = true;
  @State private audioInterpolation: string = 'cosine';
  @State private audioInterpolationIndex: number = 2;
  @State private audioBitrate: string = 'auto';
  @State private audioBitrateIndex: number = 0;
  @State private volume: number = 100;
  @State private audioLatency: string = 'medium';
  @State private audioLatencyIndex: number = 0;
  @State private micSource: string = 'blow';
  @State private micSourceIndex: number = 0;
  @State private sfxEnabled: boolean = true;
  @State private sfxVolume: number = 30;
  @State private bgmEnabled: boolean = true;
  @State private bgmVolume: number = 20;

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private soundEffectManager: SoundEffectManager = SoundEffectManager.getInstance();

  aboutToAppear(): void {
    this.loadSettings();
  }

  private async loadSettings(): Promise<void> {
    try {
      this.soundEnabled = await this.settingsManager.get<boolean>('sound_enabled', true);

      this.audioInterpolation = await this.settingsManager.get<string>('audio_interpolation', 'cosine');
      this.audioInterpolationIndex = findOptionIndex(AUDIO_INTERPOLATION_OPTIONS, this.audioInterpolation);
      if (this.audioInterpolationIndex < 0) this.audioInterpolationIndex = 0;

      this.audioBitrate = await this.settingsManager.get<string>('audio_bitrate', 'auto');
      this.audioBitrateIndex = findOptionIndex(AUDIO_BITRATE_OPTIONS, this.audioBitrate);
      if (this.audioBitrateIndex < 0) this.audioBitrateIndex = 0;

      const storedVolume = await this.settingsManager.get<number>('volume', 256);
      this.volume = Math.round(storedVolume / 256.0 * 100);

      this.audioLatency = await this.settingsManager.get<string>('audio_latency', 'medium');
      this.audioLatencyIndex = findOptionIndex(AUDIO_LATENCY_OPTIONS, this.audioLatency);
      if (this.audioLatencyIndex < 0) this.audioLatencyIndex = 1;

      this.micSource = await this.settingsManager.get<string>('mic_source', 'blow');
      this.micSourceIndex = findOptionIndex(MIC_SOURCE_OPTIONS, this.micSource);
      if (this.micSourceIndex < 0) this.micSourceIndex = 1;

      this.sfxEnabled = await this.settingsManager.get<boolean>('sfx_enabled', true);
      this.sfxVolume = await this.settingsManager.get<number>('sfx_volume', 30);

      this.bgmEnabled = await this.settingsManager.get<boolean>('bgm_enabled', true);
      this.bgmVolume = await this.settingsManager.get<number>('bgm_volume', 20);

      await this.soundEffectManager.initialize(getContext(this));

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private async onSoundEnabledChange(isOn: boolean): Promise<void> {
    this.soundEnabled = isOn;
    await this.settingsManager.set('sound_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'Sound enabled changed to: %{public}s', isOn.toString());
    MelonDSNative.setConfig('enableAudio', isOn);
  }

  private async onInterpolationChange(index: number, value: string | number): Promise<void> {
    const interpolationValue = value as string;
    this.audioInterpolationIndex = index;
    this.audioInterpolation = interpolationValue;
    await this.settingsManager.set('audio_interpolation', interpolationValue);
    hilog.info(DOMAIN, TAG, 'Audio interpolation changed to: %{public}s', interpolationValue);
    const interpolationMap: Record<string, number> = {
      'none': 0, 'linear': 1, 'cosine': 2, 'cubic': 3
    };
    MelonDSNative.setConfig('audioInterpolation', interpolationMap[interpolationValue] ?? 0);
  }

  private async onBitrateChange(index: number, value: string | number): Promise<void> {
    const bitrateValue = value as string;
    this.audioBitrateIndex = index;
    this.audioBitrate = bitrateValue;
    await this.settingsManager.set('audio_bitrate', bitrateValue);
    hilog.info(DOMAIN, TAG, 'Audio bitrate changed to: %{public}s', bitrateValue);
    const bitrateMap: Record<string, number> = {
      'auto': 0, 'bit10': 1, 'bit16': 2
    };
    MelonDSNative.setConfig('audioBitrate', bitrateMap[bitrateValue] ?? 0);
  }

  private async onVolumeChange(value: number): Promise<void> {
    this.volume = value;
    const internalVolume = Math.round(value / 100.0 * 256);
    await this.settingsManager.set('volume', internalVolume);
    hilog.info(DOMAIN, TAG, 'Volume changed to: %{public}d%% (internal: %{public}d)', value, internalVolume);
    MelonDSNative.setConfig('audioVolume', internalVolume / 256.0);
  }

  private async onLatencyChange(index: number, value: string | number): Promise<void> {
    const latencyValue = value as string;
    this.audioLatencyIndex = index;
    this.audioLatency = latencyValue;
    await this.settingsManager.set('audio_latency', latencyValue);
    hilog.info(DOMAIN, TAG, 'Audio latency changed to: %{public}s', latencyValue);
    const latencyMap: Record<string, number> = {
      'low': 16, 'medium': 64, 'high': 128
    };
    MelonDSNative.setConfig('audioLatency', latencyMap[latencyValue] ?? 64);
  }

  private async onMicSourceChange(index: number, value: string | number): Promise<void> {
    const sourceValue = value as string;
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
    const micSourceMap: Record<string, number> = {
      'none': 0, 'blow': 1, 'device': 2
    };
    MelonDSNative.setConfig('audio.micSource', micSourceMap[sourceValue] ?? 1);
  }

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

  private async onSfxEnabledChange(isOn: boolean): Promise<void> {
    this.sfxEnabled = isOn;
    await this.settingsManager.set('sfx_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'SFX enabled changed to: %{public}s', isOn.toString());
    if (isOn) {
      this.soundEffectManager.play(SoundEffect.TOGGLE_ON);
    }
  }

  private async onSfxVolumeChange(value: number): Promise<void> {
    this.sfxVolume = value;
    await this.settingsManager.set('sfx_volume', value);
    hilog.info(DOMAIN, TAG, 'SFX volume changed to: %{public}d%%', value);
  }

  private async onBgmEnabledChange(isOn: boolean): Promise<void> {
    this.bgmEnabled = isOn;
    await this.settingsManager.set('bgm_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'BGM enabled changed to: %{public}s', isOn.toString());
    BackgroundMusicManager.getInstance().setEnabled(isOn);
  }

  private async onBgmVolumeChange(value: number): Promise<void> {
    this.bgmVolume = value;
    await this.settingsManager.set('bgm_volume', value);
    hilog.info(DOMAIN, TAG, 'BGM volume changed to: %{public}d%%', value);
    BackgroundMusicManager.getInstance().setVolume(value);
  }

  private formatVolumeValue(value: number): string {
    return `${value}%`;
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
          this.buildSectionHeader(I18n.t('section_sound'))

          ToggleSettingItem({
            title: I18n.t('enable_sound'),
            description: '',
            isOn: this.soundEnabled,
            onToggle: (isOn: boolean) => {
              this.onSoundEnabledChange(isOn);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('audio_quality'),
            description: I18n.t('audio_quality_desc'),
            options: getAudioInterpolationOptions(),
            selectedIndex: this.audioInterpolationIndex,
            disabled: !this.soundEnabled,
            onSelect: (index: number, value: string | number) => {
              this.onInterpolationChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('bitrate'),
            description: '',
            options: getAudioBitrateOptions(),
            selectedIndex: this.audioBitrateIndex,
            disabled: !this.soundEnabled,
            onSelect: (index: number, value: string | number) => {
              this.onBitrateChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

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

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('audio_latency'),
            description: I18n.t('audio_latency_desc'),
            options: getAudioLatencyOptions(),
            selectedIndex: this.audioLatencyIndex,
            disabled: !this.soundEnabled,
            onSelect: (index: number, value: string | number) => {
              this.onLatencyChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_mic'))

          SelectSettingItem({
            title: I18n.t('mic_source'),
            description: '',
            options: getMicSourceOptions(),
            selectedIndex: this.micSourceIndex,
            onSelect: (index: number, value: string | number) => {
              this.onMicSourceChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_sfx'))

          ToggleSettingItem({
            title: I18n.t('sfx_toggle'),
            description: '',
            isOn: this.sfxEnabled,
            onToggle: (isOn: boolean) => {
              this.onSfxEnabledChange(isOn);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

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

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_bgm'))

          ToggleSettingItem({
            title: I18n.t('bgm_toggle'),
            description: I18n.t('bgm_desc'),
            isOn: this.bgmEnabled,
            onToggle: (isOn: boolean) => {
              this.onBgmEnabledChange(isOn);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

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
