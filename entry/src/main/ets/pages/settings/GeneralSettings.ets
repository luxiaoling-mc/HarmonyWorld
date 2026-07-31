/**
 * melonDS HarmonyOS Port - 通用设置页面
 *
 * 配置模拟器的通用选项，包括主题、快进速度和回放功能。
 *
 * Requirements: 1.1, 1.2, 1.3, 1.4, 1.10, 1.11, 1.12, 1.13, 1.14, 6.1, 6.7
 * - 1.1: THE Settings_Page SHALL display a theme selector with options: Light, Dark, System default
 * - 1.2: WHEN the user selects a theme, THE Settings_Manager SHALL apply the theme immediately without restart
 * - 1.3: THE Settings_Page SHALL display a fast forward speed selector with options: Unlimited, 1.5x, 2x, 3x, 4x, 8x
 * - 1.4: WHEN the user changes fast forward speed, THE Native_Bridge SHALL sync the value to C++ layer
 * - 1.10: THE Settings_Page SHALL display a sustained performance mode toggle with default OFF
 * - 1.11: THE Settings_Page SHALL display a backup settings button
 * - 1.12: WHEN the user taps backup settings, THE Settings_Manager SHALL export all settings to a file
 * - 1.13: THE Settings_Page SHALL display a restore settings button
 * - 1.14: WHEN the user taps restore settings, THE Settings_Manager SHALL import settings from a selected file
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 * - 6.1: THE Theme_Selector SHALL display all six NDS themes as selectable options in GeneralSettings page
 * - 6.7: THE Theme_Selector SHALL integrate with existing SelectSettingItem component pattern
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { picker } from '@kit.CoreFileKit';
import { promptAction } from '@kit.ArkUI';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { ButtonSettingItem } from '../../components/settings/ButtonSettingItem';
import { ThemeSelector } from '../../components/settings/ThemeSelector';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { SettingsManager } from '../../utils/SettingsManager';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeId, NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { FAST_FORWARD_SPEED_OPTIONS, DEFAULT_TAB_OPTIONS, GAME_LIST_LAYOUT_OPTIONS, findOptionIndex, getFastForwardSpeedOptions, getDefaultTabOptions, getGameListLayoutOptions } from '../../types/SettingsOptions';
import { MelonDSNative } from '../../types/MelonDSNative';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import {
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_GeneralSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct GeneralSettings {
  @State private scrollPosition: number = 0;
  @State private isLoading: boolean = true;

  // 设置状态
  @State private fastForwardSpeed: number = -1;
  @State private fastForwardSpeedIndex: number = 0; // 默认无限制
  // NOTE: 持续性能模式已注释 — HarmonyOS 没有等价于 Android Window.setSustainedPerformanceMode() 的公开 API
  // @State private enableSustainedPerformance: boolean = false;
  @State private enableRewind: boolean = false;

  // 金手指开关
  @State private cheatsEnabled: boolean = false;

  // NDS 主题状态
  // Requirements: 6.1, 6.7
  @State private selectedNdsThemeId: string = NDSThemeId.PLATINUM_SILVER;

  // 首页默认选项卡
  @State private defaultTab: number = 0;
  @State private defaultTabIndex: number = 0;

  // 游戏列表布局
  @State private gameListLayout: string = 'list';
  @State private gameListLayoutIndex: number = 0;

  // 波浪背景主题颜色
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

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
    hilog.info(DOMAIN, TAG, 'GeneralSettings page appeared');

    // 初始化 NDS 主题选择状态
    // Requirements: 6.1, 6.7
    this.selectedNdsThemeId = this.themeManager.getCurrentThemeId();
    this.themeColors = this.themeManager.getCurrentColors();
    hilog.info(DOMAIN, TAG, 'NDS theme initialized: %{public}s', this.selectedNdsThemeId);

    // 设置主题变更监听器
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
      // 加载快进速度设置
      this.fastForwardSpeed = await this.settingsManager.get<number>('fast_forward_speed', -1);
      this.fastForwardSpeedIndex = findOptionIndex(FAST_FORWARD_SPEED_OPTIONS, this.fastForwardSpeed);
      if (this.fastForwardSpeedIndex < 0) this.fastForwardSpeedIndex = 0; // 默认无限制

      // NOTE: 持续性能模式已注释 — HarmonyOS 无对应公开 API
      // this.enableSustainedPerformance = await this.settingsManager.get<boolean>('enable_sustained_performance', false);

      // 加载回放设置（用于显示子页面入口状态）
      this.enableRewind = await this.settingsManager.get<boolean>('enable_rewind', false);

      // 加载金手指开关
      this.cheatsEnabled = await this.settingsManager.get<boolean>('cheats_enabled', false);

      // 加载首页默认选项卡设置
      this.defaultTab = await this.settingsManager.get<number>('default_tab', 0);
      this.defaultTabIndex = findOptionIndex(DEFAULT_TAB_OPTIONS, this.defaultTab);
      if (this.defaultTabIndex < 0) this.defaultTabIndex = 0;

      // 加载游戏列表布局设置
      this.gameListLayout = await this.settingsManager.get<string>('game_list_layout', 'list');
      this.gameListLayoutIndex = findOptionIndex(GAME_LIST_LAYOUT_OPTIONS, this.gameListLayout);
      if (this.gameListLayoutIndex < 0) this.gameListLayoutIndex = 0;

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
   * 处理 NDS 主题变更
   * Requirements: 6.1, 6.7
   */
  private async onNdsThemeChange(themeId: NDSThemeId): Promise<void> {
    hilog.info(DOMAIN, TAG, 'NDS theme changing to: %{public}s', themeId);

    try {
      // 调用 ThemeManager 设置主题（会自动持久化）
      await this.themeManager.setTheme(themeId);
      hilog.info(DOMAIN, TAG, 'NDS theme changed successfully to: %{public}s', themeId);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to change NDS theme: %{public}s', (err as Error).message);
    }
  }

  /**
   * 处理首页默认选项卡变更
   * 参考 PPSSPP HomeScreen 默认选项卡设置
   */
  private async onDefaultTabChange(index: number, value: string | number): Promise<void> {
    const tabValue = value as number;
    this.defaultTabIndex = index;
    this.defaultTab = tabValue;

    await this.settingsManager.set('default_tab', tabValue);
    hilog.info(DOMAIN, TAG, 'Default tab changed to: %{public}d', tabValue);
  }

  /**
   * 处理游戏列表布局变更
   */
  private async onGameListLayoutChange(index: number, value: string | number): Promise<void> {
    const layoutValue = value as string;
    this.gameListLayoutIndex = index;
    this.gameListLayout = layoutValue;

    await this.settingsManager.set('game_list_layout', layoutValue);
    hilog.info(DOMAIN, TAG, 'Game list layout changed to: %{public}s', layoutValue);
  }

  /**
   * 处理快进速度变更
   * Requirements: 1.3, 1.4
   */
  private async onFastForwardSpeedChange(index: number, value: string | number): Promise<void> {
    const speedValue = value as number;
    this.fastForwardSpeedIndex = index;
    this.fastForwardSpeed = speedValue;

    await this.settingsManager.set('fast_forward_speed', speedValue);
    hilog.info(DOMAIN, TAG, 'Fast forward speed changed to: %{public}s', speedValue.toString());

    // 同步到 Native 层 (对齐 Android: fastForwardSpeedMultiplier)
    MelonDSNative.setConfig('fastForwardSpeed', speedValue);
  }

  // NOTE: 持续性能模式已注释 — HarmonyOS 无对应公开 API
  // /**
  //  * 处理持续性能模式变更
  //  * Requirements: 1.10
  //  */
  // private async onSustainedPerformanceChange(isOn: boolean): Promise<void> {
  //   this.enableSustainedPerformance = isOn;
  //
  //   await this.settingsManager.set('enable_sustained_performance', isOn);
  //   hilog.info(DOMAIN, TAG, 'Sustained performance mode changed to: %{public}s', isOn.toString());
  //
  //   // TODO: 同步到 Native 层 (Task 15.1)
  //   // await this.settingsManager.syncToNative('enable_sustained_performance', isOn);
  // }

  /**
   * 处理金手指开关变更
   */
  private async onCheatsEnabledChange(isOn: boolean): Promise<void> {
    this.cheatsEnabled = isOn;
    await this.settingsManager.set('cheats_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'Cheats enabled: %{public}s', isOn.toString());
  }

  /**
   * 导航到回放设置子页面
   * Requirements: 14.5
   */
  private navigateToRewindSettings(): void {
    const params: Record<string, number> = {};
    params['parentScrollPosition'] = this.scrollPosition;
    router.pushUrl({
      url: 'pages/settings/RewindSettings',
      params: params
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to RewindSettings failed: %{public}s', err.message);
    });
  }

  /**
   * 备份设置
   * Requirements: 1.11, 1.12
   */
  private async onBackupSettings(): Promise<void> {
    hilog.info(DOMAIN, TAG, 'Backup settings clicked');

    try {
      // 创建文件保存选择器
      const documentSaveOptions = new picker.DocumentSaveOptions();
      documentSaveOptions.newFileNames = ['melonds_settings_backup.json'];
      documentSaveOptions.fileSuffixChoices = ['.json'];

      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const saveResult = await documentPicker.save(documentSaveOptions);

      if (saveResult && saveResult.length > 0) {
        const fileUri = saveResult[0];
        hilog.info(DOMAIN, TAG, 'Selected backup file: %{public}s', fileUri);

        // 导出设置
        const result = await this.settingsManager.exportSettings(fileUri);

        if (result.success) {
          promptAction.showToast({
            message: I18n.t('settings_backup_ok'),
            duration: 2000
          });
          hilog.info(DOMAIN, TAG, 'Settings backup completed successfully');
        } else {
          promptAction.showToast({
            message: I18n.tf1('backup_failed_fmt', 'error', result.error?.message || I18n.t('unknown_error')),
            duration: 3000
          });
          hilog.error(DOMAIN, TAG, 'Settings backup failed: %{public}s', result.error?.message || 'Unknown error');
        }
      } else {
        hilog.info(DOMAIN, TAG, 'Backup cancelled by user');
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Backup settings error: %{public}s', (err as Error).message);
      promptAction.showToast({
        message: I18n.tf1('backup_failed_fmt', 'error', (err as Error).message),
        duration: 3000
      });
    }
  }

  /**
   * 恢复设置
   * Requirements: 1.13, 1.14
   */
  private async onRestoreSettings(): Promise<void> {
    hilog.info(DOMAIN, TAG, 'Restore settings clicked');

    try {
      // 创建文件选择器
      const documentSelectOptions = new picker.DocumentSelectOptions();
      documentSelectOptions.maxSelectNumber = 1;
      documentSelectOptions.fileSuffixFilters = ['.json'];

      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const selectResult = await documentPicker.select(documentSelectOptions);

      if (selectResult && selectResult.length > 0) {
        const fileUri = selectResult[0];
        hilog.info(DOMAIN, TAG, 'Selected restore file: %{public}s', fileUri);

        // 导入设置
        const result = await this.settingsManager.importSettings(fileUri);

        if (result.success) {
          const importedCount = result.data || 0;
          promptAction.showToast({
            message: I18n.tf1('settings_restore_ok', 'count', importedCount),
            duration: 2000
          });
          hilog.info(DOMAIN, TAG, 'Settings restore completed, imported %{public}d settings', importedCount);

          // 重新加载设置以更新 UI
          await this.loadSettings();
        } else {
          promptAction.showToast({
            message: I18n.tf1('restore_failed_fmt', 'error', result.error?.message || I18n.t('unknown_error')),
            duration: 3000
          });
          hilog.error(DOMAIN, TAG, 'Settings restore failed: %{public}s', result.error?.message || 'Unknown error');
        }
      } else {
        hilog.info(DOMAIN, TAG, 'Restore cancelled by user');
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Restore settings error: %{public}s', (err as Error).message);
      promptAction.showToast({
        message: I18n.tf1('restore_failed_fmt', 'error', (err as Error).message),
        duration: 3000
      });
    }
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

          Text(I18n.t('page_general'))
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
              // 外观设置分组
              this.buildSectionHeader(I18n.t('section_appearance'))

              // NDS 主题选择器
              // Requirements: 6.1, 6.7
              ThemeSelector({
                selectedThemeId: this.selectedNdsThemeId,
                onThemeChange: (themeId: NDSThemeId) => {
                  this.onNdsThemeChange(themeId);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 首页默认选项卡
              // 参考 PPSSPP HomeScreen 默认选项卡设置
              SelectSettingItem({
                title: I18n.t('default_tab'),
                description: I18n.t('default_tab_desc'),
                options: getDefaultTabOptions(),
                selectedIndex: this.defaultTabIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onDefaultTabChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 游戏列表布局（从首页 appbar 迁移至此）
              SelectSettingItem({
                title: I18n.t('game_list_view'),
                description: I18n.t('game_list_view_desc'),
                options: getGameListLayoutOptions(),
                selectedIndex: this.gameListLayoutIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onGameListLayoutChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 性能设置分组
              this.buildSectionHeader(I18n.t('section_performance'))

              // 快进速度选择器
              // Requirements: 1.3, 1.4
              SelectSettingItem({
                title: I18n.t('fast_forward_speed'),
                description: I18n.t('fast_forward_desc'),
                options: getFastForwardSpeedOptions(),
                selectedIndex: this.fastForwardSpeedIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onFastForwardSpeedChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // NOTE: 持续性能模式已注释 — HarmonyOS 无对应公开 API
              // // 持续性能模式开关
              // // Requirements: 1.10
              // ToggleSettingItem({
              //   title: '持续性能模式',
              //   description: '保持设备高性能运行，可能增加耗电量',
              //   isOn: this.enableSustainedPerformance,
              //   onToggle: (isOn: boolean) => {
              //     this.onSustainedPerformanceChange(isOn);
              //   }
              // })

              // Divider() — 持续性能模式下方的分隔线也一并注释

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 回放设置入口
              // Requirements: 1.5, 1.6, 1.7, 1.8, 1.9 (子页面实现)
              ButtonSettingItem({
                title: I18n.t('rewind_settings'),
                description: this.enableRewind ? I18n.t('rewind_settings_desc_enabled') : I18n.t('rewind_settings_desc_disabled'),
                showArrow: true,
                onItemClick: () => {
                  this.navigateToRewindSettings();
                }
              })

              // 作弊设置分组
              this.buildSectionHeader(I18n.t('section_cheats'))

              // 金手指开关
              ToggleSettingItem({
                title: I18n.t('enable_cheats'),
                isOn: this.cheatsEnabled,
                onToggle: (isOn: boolean) => {
                  this.onCheatsEnabledChange(isOn);
                }
              })

              // NOTE: 备份与恢复功能已隐藏 — 对齐 Android 原版 feature_switches.xml:
              // <bool name="settings_backup_restore_enabled">false</bool>
              // 原版中 backup_settings / restore_settings 通过 feature flag 隐藏，属于未发布功能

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
