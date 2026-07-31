/**
 * 通用设置内容组件 - 从 GeneralSettings 页面提取的可滚动设置内容
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { appRecovery } from '@kit.AbilityKit';
import { SelectSettingItem } from '../SelectSettingItem';
import { ToggleSettingItem } from '../ToggleSettingItem';
import { ButtonSettingItem } from '../ButtonSettingItem';
import { ThemeSelector } from '../ThemeSelector';
import { SettingsManager } from '../../../utils/SettingsManager';
import { ThemeManager } from '../../../utils/ThemeManager';
import { NDSThemeId } from '../../../types/ThemeTypes';
import { FAST_FORWARD_SPEED_OPTIONS, DEFAULT_TAB_OPTIONS, GAME_LIST_LAYOUT_OPTIONS, findOptionIndex } from '../../../types/SettingsOptions';
import { MelonDSNative } from '../../../types/MelonDSNative';
import { I18n, AppLanguage } from '../../../utils/I18nManager';
import { getDefaultTabOptions, getGameListLayoutOptions, getFastForwardSpeedOptions, getLanguageOptions } from '../../../types/SettingsOptions';
import { ConfirmDialog } from '../../ConfirmDialog';
import { CupertinoIcons } from '../../../utils/CupertinoIcons';
import { TEXT_PRIMARY } from '../../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_GeneralContent';

@Component
export struct GeneralSettingsContent {
  @State private isLoading: boolean = true;
  @State private fastForwardSpeed: number = -1;
  @State private fastForwardSpeedIndex: number = 0;
  @State private enableRewind: boolean = false;
  @State private cheatsEnabled: boolean = false;
  @State private selectedNdsThemeId: string = NDSThemeId.PLATINUM_SILVER;
  @State private defaultTab: number = 0;
  @State private defaultTabIndex: number = 0;
  @State private gameListLayout: string = 'list';
  @State private gameListLayoutIndex: number = 0;
  @State private appLanguage: string = 'zh';
  @State private appLanguageIndex: number = 0;

  private confirmDialogController: CustomDialogController | null = null;
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();

  aboutToAppear(): void {
    this.selectedNdsThemeId = this.themeManager.getCurrentThemeId();
    this.loadSettings();
  }

  private async loadSettings(): Promise<void> {
    try {
      this.fastForwardSpeed = await this.settingsManager.get<number>('fast_forward_speed', -1);
      this.fastForwardSpeedIndex = findOptionIndex(FAST_FORWARD_SPEED_OPTIONS, this.fastForwardSpeed);
      if (this.fastForwardSpeedIndex < 0) this.fastForwardSpeedIndex = 0;
      this.enableRewind = await this.settingsManager.get<boolean>('enable_rewind', false);
      this.cheatsEnabled = await this.settingsManager.get<boolean>('cheats_enabled', false);
      this.defaultTab = await this.settingsManager.get<number>('default_tab', 0);
      this.defaultTabIndex = findOptionIndex(DEFAULT_TAB_OPTIONS, this.defaultTab);
      if (this.defaultTabIndex < 0) this.defaultTabIndex = 0;
      this.gameListLayout = await this.settingsManager.get<string>('game_list_layout', 'list');
      this.gameListLayoutIndex = findOptionIndex(GAME_LIST_LAYOUT_OPTIONS, this.gameListLayout);
      if (this.gameListLayoutIndex < 0) this.gameListLayoutIndex = 0;
      this.appLanguage = await this.settingsManager.get<string>('app_language', 'zh');
      this.appLanguageIndex = this.appLanguage === 'en' ? 1 : 0;
      this.isLoading = false;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private async onNdsThemeChange(themeId: NDSThemeId): Promise<void> {
    try { await this.themeManager.setTheme(themeId); } catch (err) {
      hilog.error(DOMAIN, TAG, 'Theme change failed: %{public}s', (err as Error).message);
    }
  }

  private async onDefaultTabChange(index: number, value: string | number): Promise<void> {
    this.defaultTabIndex = index;
    this.defaultTab = value as number;
    await this.settingsManager.set('default_tab', value as number);
  }

  private async onGameListLayoutChange(index: number, value: string | number): Promise<void> {
    this.gameListLayoutIndex = index;
    this.gameListLayout = value as string;
    await this.settingsManager.set('game_list_layout', value as string);
  }

  private async onLanguageChange(index: number, value: string | number): Promise<void> {
    const lang = value as AppLanguage;
    if (lang === this.appLanguage) return;
    this.appLanguageIndex = index;
    this.appLanguage = lang;
    await I18n.setLanguage(lang);
    // 语言切换后弹窗提示重启
    this.showRestartDialog(lang);
  }

  private showRestartDialog(lang: AppLanguage): void {
    // 使用目标语言显示对话框文案（因为 I18n 已切换到新语言）
    this.confirmDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: this.themeManager.getCurrentColors(),
        title: I18n.t('lang_change_title'),
        message: I18n.t('lang_change_message'),
        titleIcon: CupertinoIcons.info_circle,
        titleIconColor: TEXT_PRIMARY,
        cancelText: I18n.t('restart_later'),
        confirmText: I18n.t('restart_now'),
        confirmIcon: CupertinoIcons.arrow_clockwise,
        onCancel: () => {
          hilog.info(DOMAIN, TAG, 'User chose to restart later after language change');
        },
        onConfirm: () => {
          hilog.info(DOMAIN, TAG, 'User chose to restart now after language change to: %{public}s', lang);
          appRecovery.restartApp();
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

  private async onFastForwardSpeedChange(index: number, value: string | number): Promise<void> {
    const speedValue = value as number;
    this.fastForwardSpeedIndex = index;
    this.fastForwardSpeed = speedValue;
    await this.settingsManager.set('fast_forward_speed', speedValue);
    MelonDSNative.setConfig('fastForwardSpeed', speedValue);
  }

  private async onCheatsEnabledChange(isOn: boolean): Promise<void> {
    this.cheatsEnabled = isOn;
    await this.settingsManager.set('cheats_enabled', isOn);
  }

  private navigateToRewindSettings(): void {
    router.pushUrl({ url: 'pages/settings/RewindSettings' }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Nav to RewindSettings failed: %{public}s', err.message);
    });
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
          this.buildSectionHeader(I18n.t('section_language'))

          SelectSettingItem({
            title: I18n.t('language_setting'),
            description: '',
            options: getLanguageOptions(),
            selectedIndex: this.appLanguageIndex,
            onSelect: (index: number, value: string | number) => { this.onLanguageChange(index, value); }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_appearance'))

          ThemeSelector({
            selectedThemeId: this.selectedNdsThemeId,
            onThemeChange: (themeId: NDSThemeId) => { this.onNdsThemeChange(themeId); }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('default_tab'),
            description: '',
            options: getDefaultTabOptions(),
            selectedIndex: this.defaultTabIndex,
            onSelect: (index: number, value: string | number) => { this.onDefaultTabChange(index, value); }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('game_list_view'),
            description: '',
            options: getGameListLayoutOptions(),
            selectedIndex: this.gameListLayoutIndex,
            onSelect: (index: number, value: string | number) => { this.onGameListLayoutChange(index, value); }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_performance'))

          SelectSettingItem({
            title: I18n.t('fast_forward_speed'),
            description: '',
            options: getFastForwardSpeedOptions(),
            selectedIndex: this.fastForwardSpeedIndex,
            onSelect: (index: number, value: string | number) => { this.onFastForwardSpeedChange(index, value); }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })
          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          ButtonSettingItem({
            title: I18n.t('rewind_settings'),
            description: this.enableRewind ? I18n.t('enabled') : I18n.t('disabled'),
            showArrow: true,
            onItemClick: () => { this.navigateToRewindSettings(); }
          })

          this.buildSectionHeader(I18n.t('section_cheats'))

          ToggleSettingItem({
            title: I18n.t('enable_cheats'),
            isOn: this.cheatsEnabled,
            onToggle: (isOn: boolean) => { this.onCheatsEnabledChange(isOn); }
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
