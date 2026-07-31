/**
 * 系统设置内容组件 - 从 SystemSettings 页面提取的可滚动设置内容
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ButtonSettingItem } from '../ButtonSettingItem';
import { ToggleSettingItem } from '../ToggleSettingItem';
import { SettingsManager } from '../../../utils/SettingsManager';
import {
  FONT_SIZE_SETTING_DESC,
  TEXT_SECONDARY,
} from '../../../types/UIConstants';
import { I18n } from '../../../utils/I18nManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_SystemSettingsContent';

@Component
export struct SystemSettingsContent {
  @State private isLoading: boolean = true;

  @State private enableJit: boolean = false;

  private settingsManager: SettingsManager = SettingsManager.getInstance();

  private readonly isJitSupported: boolean = false;
  private readonly jitUnsupportedReason: string = I18n.t('jit_unsupported');

  aboutToAppear(): void {
    this.loadSettings();
  }

  private async loadSettings(): Promise<void> {
    try {
      if (this.isJitSupported) {
        this.enableJit = await this.settingsManager.get<boolean>('enable_jit', true);
      } else {
        this.enableJit = false;
        await this.settingsManager.set('enable_jit', false);
      }

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private navigateToFirmwareSettings(): void {
    router.pushUrl({
      url: 'pages/settings/FirmwareSettings'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to FirmwareSettings failed: %{public}s', err.message);
    });
  }

  private navigateToCustomBiosSettings(): void {
    router.pushUrl({
      url: 'pages/settings/CustomBiosSettings'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to CustomBiosSettings failed: %{public}s', err.message);
    });
  }

  private navigateToDSiWareManager(): void {
    router.pushUrl({
      url: 'pages/settings/DSiWareManager'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to DSiWareManager failed: %{public}s', err.message);
    });
  }

  private async onJitToggle(isOn: boolean): Promise<void> {
    if (!this.isJitSupported) {
      hilog.warn(DOMAIN, TAG, 'JIT toggle should be disabled on HarmonyOS');
      return;
    }
    this.enableJit = isOn;
    await this.settingsManager.set('enable_jit', isOn);
    hilog.info(DOMAIN, TAG, 'JIT changed to: %{public}s', isOn.toString());
    await this.settingsManager.syncToNative('enable_jit', isOn);
  }

  @Builder
  buildSectionHeader(title: string) {
    Text(title)
      .fontSize(FONT_SIZE_SETTING_DESC)
      .fontColor(TEXT_SECONDARY)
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
          this.buildSectionHeader(I18n.t('section_firmware'))

          ButtonSettingItem({
            title: I18n.t('internal_firmware'),
            description: I18n.t('internal_firmware_desc'),
            showArrow: true,
            onItemClick: () => {
              this.navigateToFirmwareSettings();
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          ButtonSettingItem({
            title: I18n.t('custom_bios'),
            description: I18n.t('custom_bios_desc'),
            showArrow: true,
            onItemClick: () => {
              this.navigateToCustomBiosSettings();
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_performance'))

          ToggleSettingItem({
            title: I18n.t('enable_jit'),
            description: this.isJitSupported ? I18n.t('jit_desc') : I18n.t('jit_unsupported'),
            isOn: this.enableJit,
            disabled: !this.isJitSupported,
            requiresRestart: this.isJitSupported,
            onToggle: (isOn: boolean) => {
              this.onJitToggle(isOn);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_dsi'))

          ButtonSettingItem({
            title: I18n.t('dsiware_manager'),
            description: I18n.t('dsiware_manager_desc'),
            showArrow: true,
            onItemClick: () => {
              this.navigateToDSiWareManager();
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
