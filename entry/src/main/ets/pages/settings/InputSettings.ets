/**
 * melonDS HarmonyOS Port - 输入设置页面
 *
 * 配置模拟器的输入选项，包括按键映射、布局管理和触摸反馈。
 *
 * Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8
 * - 9.1: THE Settings_Page SHALL display a "Key Mapping" entry that navigates to key mapping configuration page
 * - 9.2: THE Settings_Page SHALL display a "Layouts" entry that navigates to layout management page
 * - 9.3: THE Settings_Page SHALL display a soft input behavior selector with options
 * - 9.4: THE Settings_Page SHALL display a key haptic feedback toggle with default ON
 * - 9.5: WHEN haptic feedback is disabled, THE Settings_Page SHALL disable the vibration strength slider
 * - 9.6: THE Settings_Page SHALL display a vibration strength slider with range 1-100 and default 30
 * - 9.7: THE Settings_Page SHALL display a soft input opacity slider with range 0-100 and default 50
 * - 9.8: WHEN input settings change, THE Native_Bridge SHALL sync all values to C++ layer
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ButtonSettingItem } from '../../components/settings/ButtonSettingItem';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { SliderSettingItem } from '../../components/settings/SliderSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import {
  SOFT_INPUT_BEHAVIOUR_OPTIONS,
  findOptionIndex,
  getSoftInputBehaviourOptions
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
const TAG = 'MelonDS_InputSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct InputSettings {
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

  // 触屏按键行为选择器状态
  // Requirements: 9.3
  @State private softInputBehaviour: string = 'hide_system_buttons_when_controller_connected';
  @State private softInputBehaviourIndex: number = 1;

  // 按键震动开关状态
  // Requirements: 9.4, 9.5, 9.6
  @State private hapticEnabled: boolean = true;

  // 振动强度滑块状态
  // Requirements: 9.5, 9.6
  @State private hapticStrength: number = 70;

  // 触屏按键透明度滑块状态
  // Requirements: 9.7
  @State private inputOpacity: number = 70;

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
    hilog.info(DOMAIN, TAG, 'InputSettings page appeared');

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
      // 加载触屏按键行为设置
      // Requirements: 9.3
      this.softInputBehaviour = await this.settingsManager.get<string>(
        'soft_input_behaviour',
        'hide_system_buttons_when_controller_connected'
      );
      this.softInputBehaviourIndex = findOptionIndex(SOFT_INPUT_BEHAVIOUR_OPTIONS, this.softInputBehaviour);
      if (this.softInputBehaviourIndex < 0) this.softInputBehaviourIndex = 1;

      // 加载按键震动开关设置
      // Requirements: 9.4
      this.hapticEnabled = await this.settingsManager.get<boolean>('input_haptic_enabled', true);

      // 加载振动强度设置
      // Requirements: 9.6
      this.hapticStrength = await this.settingsManager.get<number>('input_haptic_strength', 70);

      // 加载触屏按键透明度设置
      // Requirements: 9.7
      this.inputOpacity = await this.settingsManager.get<number>('input_opacity', 70);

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
   * 导航到按键映射设置子页面
   * Requirements: 9.1, 14.5
   */
  private navigateToKeyMappingSettings(): void {
    router.pushUrl({
      url: 'pages/settings/KeyMappingSettings'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to KeyMappingSettings failed: %{public}s', err.message);
    });
  }

  /**
   * 导航到布局管理设置子页面
   * Requirements: 9.2, 14.5
   */
  private navigateToLayoutsSettings(): void {
    router.pushUrl({
      url: 'pages/settings/LayoutsSettings'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to LayoutsSettings failed: %{public}s', err.message);
    });
  }

  /**
   * 处理触屏按键行为变更
   * Requirements: 9.3, 9.8
   */
  private async onSoftInputBehaviourChange(index: number, value: string | number): Promise<void> {
    const behaviourValue = value as string;
    this.softInputBehaviourIndex = index;
    this.softInputBehaviour = behaviourValue;

    await this.settingsManager.set('soft_input_behaviour', behaviourValue);
    hilog.info(DOMAIN, TAG, 'Soft input behaviour changed to: %{public}s', behaviourValue);

    // TODO: 同步到 Native 层 (Task 15.1)
    // await this.settingsManager.syncToNative('soft_input_behaviour', behaviourValue);
  }

  /**
   * 处理触摸振动开关变更
   * Requirements: 9.4, 9.5, 9.8
   */
  private async onHapticEnabledChange(isOn: boolean): Promise<void> {
    this.hapticEnabled = isOn;

    await this.settingsManager.set('input_haptic_enabled', isOn);
    hilog.info(DOMAIN, TAG, 'Haptic feedback enabled changed to: %{public}s', isOn.toString());

    // TODO: 同步到 Native 层 (Task 15.1)
    // await this.settingsManager.syncToNative('input_haptic_enabled', isOn);
  }

  /**
   * 处理振动强度变更
   * Requirements: 9.5, 9.6, 9.8
   */
  private async onHapticStrengthChange(value: number): Promise<void> {
    this.hapticStrength = value;

    await this.settingsManager.set('input_haptic_strength', value);
    hilog.info(DOMAIN, TAG, 'Haptic strength changed to: %{public}d', value);

    // TODO: 同步到 Native 层 (Task 15.1)
    // await this.settingsManager.syncToNative('input_haptic_strength', value);
  }

  /**
   * 处理触屏按键透明度变更
   * Requirements: 9.7, 9.8
   */
  private async onInputOpacityChange(value: number): Promise<void> {
    this.inputOpacity = value;

    await this.settingsManager.set('input_opacity', value);
    hilog.info(DOMAIN, TAG, 'Input opacity changed to: %{public}d', value);

    // TODO: 同步到 Native 层 (Task 15.1)
    // await this.settingsManager.syncToNative('input_opacity', value);
  }

  /**
   * 格式化振动强度值显示
   * Requirements: 9.6
   */
  private formatHapticStrengthValue(value: number): string {
    return `${value}%`;
  }

  /**
   * 格式化透明度值显示
   * Requirements: 9.7
   */
  private formatOpacityValue(value: number): string {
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

          Text(I18n.t('page_input'))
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
            // 配置分组
            this.buildSectionHeader(I18n.t('section_config'))

            // 按键映射入口
            // Requirements: 9.1
            ButtonSettingItem({
              title: I18n.t('key_mapping'),
              description: I18n.t('key_mapping_page_desc'),
              showArrow: true,
              onItemClick: () => {
                this.navigateToKeyMappingSettings();
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 布局管理入口
            // Requirements: 9.2
            ButtonSettingItem({
              title: I18n.t('layout_manager'),
              description: I18n.t('layout_manager_page_desc'),
              showArrow: true,
              onItemClick: () => {
                this.navigateToLayoutsSettings();
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 触屏按键行为选择器
            // Requirements: 9.3
            SelectSettingItem({
              title: I18n.t('soft_input_behaviour'),
              description: I18n.t('soft_input_desc'),
              options: getSoftInputBehaviourOptions(),
              selectedIndex: this.softInputBehaviourIndex,
              onSelect: (index: number, value: string | number) => {
                this.onSoftInputBehaviourChange(index, value);
              }
            })

            // 触摸反馈分组
            this.buildSectionHeader(I18n.t('section_feedback'))

            // 按键震动开关
            // Requirements: 9.4, 9.5
            ToggleSettingItem({
              title: I18n.t('haptic_feedback'),
              description: I18n.t('haptic_desc'),
              isOn: this.hapticEnabled,
              onToggle: (isOn: boolean) => {
                this.onHapticEnabledChange(isOn);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 振动强度滑块
            // Requirements: 9.5, 9.6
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

            // 外观分组
            this.buildSectionHeader(I18n.t('section_appearance'))

            // 触屏按键透明度滑块
            // Requirements: 9.7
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
