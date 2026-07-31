/**
 * 输入设置内容组件 - 从 InputSettings 页面提取的可滚动设置内容
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ButtonSettingItem } from '../ButtonSettingItem';
import { SelectSettingItem } from '../SelectSettingItem';
import { ToggleSettingItem } from '../ToggleSettingItem';
import { SliderSettingItem } from '../SliderSettingItem';
import { SettingsManager } from '../../../utils/SettingsManager';
import {
  SOFT_INPUT_BEHAVIOUR_OPTIONS,
  findOptionIndex
} from '../../../types/SettingsOptions';
import { SoundEffectManager, SoundEffect } from '../../../utils/SoundEffectManager';
import { I18n } from '../../../utils/I18nManager';
import { getSoftInputBehaviourOptions } from '../../../types/SettingsOptions';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_InputSettingsContent';

@Component
export struct InputSettingsContent {
  @State private isLoading: boolean = true;

  @State private softInputBehaviour: string = 'hide_system_buttons_when_controller_connected';
  @State private softInputBehaviourIndex: number = 1;
  @State private hapticEnabled: boolean = true;
  @State private hapticStrength: number = 70;
  @State private inputOpacity: number = 70;

  private settingsManager: SettingsManager = SettingsManager.getInstance();

  aboutToAppear(): void {
    this.loadSettings();
  }

  private async loadSettings(): Promise<void> {
    try {
      this.softInputBehaviour = await this.settingsManager.get<string>(
        'soft_input_behaviour',
        'hide_system_buttons_when_controller_connected'
      );
      this.softInputBehaviourIndex = findOptionIndex(SOFT_INPUT_BEHAVIOUR_OPTIONS, this.softInputBehaviour);
      if (this.softInputBehaviourIndex < 0) this.softInputBehaviourIndex = 1;

      this.hapticEnabled = await this.settingsManager.get<boolean>('input_haptic_enabled', true);
      this.hapticStrength = await this.settingsManager.get<number>('input_haptic_strength', 70);
      this.inputOpacity = await this.settingsManager.get<number>('input_opacity', 70);

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private navigateToKeyMappingSettings(): void {
    router.pushUrl({
      url: 'pages/settings/KeyMappingSettings'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to KeyMappingSettings failed: %{public}s', err.message);
    });
  }

  private navigateToLayoutsSettings(): void {
    router.pushUrl({
      url: 'pages/settings/LayoutsSettings'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to LayoutsSettings failed: %{public}s', err.message);
    });
  }

  private async onSoftInputBehaviourChange(index: number, value: string | number): Promise<void> {
    const behaviourValue = value as string;
    this.softInputBehaviourIndex = index;
    this.softInputBehaviour = behaviourValue;
    await this.settingsManager.set('soft_input_behaviour', behaviourValue);
    hilog.info(DOMAIN, TAG, 'Soft input behaviour changed to: %{public}s', behaviourValue);
  }

  private async onHapticEnabledChange(isOn: boolean): Promise<void> {
    this.hapticEnabled = isOn;
    await this.settingsManager.set('input_haptic_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'Haptic feedback enabled changed to: %{public}s', isOn.toString());
  }

  private async onHapticStrengthChange(value: number): Promise<void> {
    this.hapticStrength = value;
    await this.settingsManager.set('input_haptic_strength', value);
    hilog.info(DOMAIN, TAG, 'Haptic strength changed to: %{public}d', value);
  }

  private async onInputOpacityChange(value: number): Promise<void> {
    this.inputOpacity = value;
    await this.settingsManager.set('input_opacity', value);
    hilog.info(DOMAIN, TAG, 'Input opacity changed to: %{public}d', value);
  }

  private formatHapticStrengthValue(value: number): string {
    return `${value}%`;
  }

  private formatOpacityValue(value: number): string {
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
          this.buildSectionHeader(I18n.t('section_config'))

          ButtonSettingItem({
            title: I18n.t('key_mapping'),
            description: I18n.t('key_mapping_desc'),
            showArrow: true,
            onItemClick: () => {
              this.navigateToKeyMappingSettings();
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          ButtonSettingItem({
            title: I18n.t('layout_manager'),
            description: I18n.t('layout_manager_desc'),
            showArrow: true,
            onItemClick: () => {
              this.navigateToLayoutsSettings();
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('soft_input_behaviour'),
            description: '',
            options: getSoftInputBehaviourOptions(),
            selectedIndex: this.softInputBehaviourIndex,
            onSelect: (index: number, value: string | number) => {
              this.onSoftInputBehaviourChange(index, value);
            }
          })

          this.buildSectionHeader(I18n.t('section_feedback'))

          ToggleSettingItem({
            title: I18n.t('haptic_feedback'),
            description: '',
            isOn: this.hapticEnabled,
            onToggle: (isOn: boolean) => {
              this.onHapticEnabledChange(isOn);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SliderSettingItem({
            title: I18n.t('haptic_strength'),
            description: '',
            value: this.hapticStrength,
            min: 1,
            max: 100,
            step: 1,
            disabled: !this.hapticEnabled,
            formatValue: (value: number): string => this.formatHapticStrengthValue(value),
            onChange: (value: number) => {
              this.onHapticStrengthChange(value);
            }
          })

          this.buildSectionHeader(I18n.t('section_appearance'))

          SliderSettingItem({
            title: I18n.t('input_opacity'),
            description: '',
            value: this.inputOpacity,
            min: 0,
            max: 100,
            step: 1,
            formatValue: (value: number): string => this.formatOpacityValue(value),
            onChange: (value: number) => {
              this.onInputOpacityChange(value);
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
