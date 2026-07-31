/**
 * melonDS HarmonyOS Port - 内部固件设置子页面
 *
 * 配置模拟器的内部固件参数，自定义虚拟DS系统信息。
 *
 * Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.9
 * - 5.1: THE Sub_Settings_Page SHALL display a nickname text input with max 10 characters and default "Player"
 * - 5.2: THE Sub_Settings_Page SHALL display a message text input with max 26 characters and default "Hello!"
 * - 5.3: THE Sub_Settings_Page SHALL display a language selector with options: English, French, German, Italian, Spanish, Japanese
 * - 5.4: THE Sub_Settings_Page SHALL display a favorite color picker with 16 DS firmware colors
 * - 5.5: THE Sub_Settings_Page SHALL display a birthday date picker with month and day selection
 * - 5.6: THE Sub_Settings_Page SHALL display a "randomize MAC address" toggle with default OFF
 * - 5.7: WHEN "randomize MAC address" is OFF, THE Sub_Settings_Page SHALL enable the MAC address input
 * - 5.8: THE Sub_Settings_Page SHALL display a MAC address input with format validation (XX:XX:XX:XX:XX:XX)
 * - 5.9: WHEN firmware settings change, THE Native_Bridge SHALL sync all values to C++ layer
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { TextInputSettingItem } from '../../components/settings/TextInputSettingItem';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ColorPickerItem } from '../../components/settings/ColorPickerItem';
import { DatePickerItem } from '../../components/settings/DatePickerItem';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { MacAddressItem } from '../../components/settings/MacAddressItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { FIRMWARE_LANGUAGE_OPTIONS, FIRMWARE_COLOR_OPTIONS, findOptionIndex, getFirmwareLanguageOptions, getFirmwareColorOptions } from '../../types/SettingsOptions';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import {
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_FirmwareSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct FirmwareSettings {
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

  // 固件设置状态
  // Requirements: 5.1 - 昵称输入 (max 10字符)
  @State private nickname: string = 'Player';
  // Requirements: 5.2 - 消息输入 (max 26字符)
  @State private message: string = 'Hello!';
  // Requirements: 5.3 - 语言选择
  @State private language: number = 1; // 默认英语
  @State private languageIndex: number = 1;
  // Requirements: 5.4 - 喜欢的颜色
  @State private favoriteColor: number = 0; // 默认灰色
  // Requirements: 5.5 - 生日日期
  @State private birthdayMonth: number = 1;
  @State private birthdayDay: number = 1;
  // Requirements: 5.6 - 随机MAC地址开关
  @State private randomizeMac: boolean = false;
  // Requirements: 5.7, 5.8 - MAC地址输入
  @State private macAddress: string = '00:09:BF:00:00:00';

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
    hilog.info(DOMAIN, TAG, 'FirmwareSettings page appeared');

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
      // 加载昵称设置
      this.nickname = await this.settingsManager.get<string>('firmware_nickname', 'Player');

      // 加载消息设置
      this.message = await this.settingsManager.get<string>('firmware_message', 'Hello!');

      // 加载语言设置
      this.language = await this.settingsManager.get<number>('firmware_language', 1);
      this.languageIndex = findOptionIndex(FIRMWARE_LANGUAGE_OPTIONS, this.language);
      if (this.languageIndex < 0) this.languageIndex = 1; // 默认英语

      // 加载喜欢的颜色设置
      this.favoriteColor = await this.settingsManager.get<number>('firmware_colour', 0);

      // 加载生日设置
      this.birthdayMonth = await this.settingsManager.get<number>('firmware_birthday_month', 1);
      this.birthdayDay = await this.settingsManager.get<number>('firmware_birthday_day', 1);

      // 加载随机MAC地址设置
      this.randomizeMac = await this.settingsManager.get<boolean>('internal_randomize_mac', false);

      // 加载MAC地址设置
      this.macAddress = await this.settingsManager.get<string>('internal_mac_address', '00:09:BF:00:00:00');

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Firmware settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load firmware settings: %{public}s', (err as Error).message);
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
   * 处理昵称变更
   * Requirements: 5.1, 5.9
   */
  private async onNicknameChange(value: string): Promise<void> {
    this.nickname = value;
    await this.settingsManager.set('firmware_nickname', value);
    hilog.info(DOMAIN, TAG, 'Nickname changed to: %{public}s', value);

    await this.settingsManager.syncToNative('firmware_nickname', value);
  }

  /**
   * 处理消息变更
   * Requirements: 5.2, 5.9
   */
  private async onMessageChange(value: string): Promise<void> {
    this.message = value;
    await this.settingsManager.set('firmware_message', value);
    hilog.info(DOMAIN, TAG, 'Message changed to: %{public}s', value);

    await this.settingsManager.syncToNative('firmware_message', value);
  }

  /**
   * 处理语言变更
   * Requirements: 5.3, 5.9
   */
  private async onLanguageChange(index: number, value: string | number): Promise<void> {
    const languageValue = value as number;
    this.languageIndex = index;
    this.language = languageValue;

    await this.settingsManager.set('firmware_language', languageValue);
    hilog.info(DOMAIN, TAG, 'Language changed to: %{public}d', languageValue);

    await this.settingsManager.syncToNative('firmware_language', languageValue);
  }

  /**
   * 处理喜欢的颜色变更
   * Requirements: 5.4, 5.9
   */
  private async onColorChange(colorIndex: number): Promise<void> {
    this.favoriteColor = colorIndex;

    await this.settingsManager.set('firmware_colour', colorIndex);
    hilog.info(DOMAIN, TAG, 'Favorite color changed to: %{public}d', colorIndex);

    await this.settingsManager.syncToNative('firmware_colour', colorIndex);
  }

  /**
   * 处理生日日期变更
   * Requirements: 5.5, 5.9
   */
  private async onBirthdayChange(month: number, day: number): Promise<void> {
    this.birthdayMonth = month;
    this.birthdayDay = day;

    await this.settingsManager.set('firmware_birthday_month', month);
    await this.settingsManager.set('firmware_birthday_day', day);
    hilog.info(DOMAIN, TAG, 'Birthday changed to: %{public}d/%{public}d', month, day);

    await this.settingsManager.syncToNative('firmware_birthday_month', month);
    await this.settingsManager.syncToNative('firmware_birthday_day', day);
  }

  /**
   * 处理随机MAC地址开关变更
   * Requirements: 5.6, 5.7, 5.9
   */
  private async onRandomizeMacChange(isOn: boolean): Promise<void> {
    this.randomizeMac = isOn;

    await this.settingsManager.set('internal_randomize_mac', isOn);
    hilog.info(DOMAIN, TAG, 'Randomize MAC changed to: %{public}s', isOn.toString());

    await this.settingsManager.syncToNative('internal_randomize_mac', isOn);
  }

  /**
   * 处理MAC地址变更
   * Requirements: 5.7, 5.8, 5.9
   */
  private async onMacAddressChange(value: string): Promise<void> {
    this.macAddress = value;

    await this.settingsManager.set('internal_mac_address', value);
    hilog.info(DOMAIN, TAG, 'MAC address changed to: %{public}s', value);

    await this.settingsManager.syncToNative('internal_mac_address', value);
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

          Text(I18n.t('page_firmware'))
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
            // 用户信息分组
            this.buildSectionHeader(I18n.t('fw_section_user_info'))

            // 昵称输入
            // Requirements: 5.1
            TextInputSettingItem({
              title: I18n.t('fw_nickname'),
              description: I18n.t('fw_nickname_desc'),
              value: this.nickname,
              placeholder: 'Player',
              maxLength: 10,
              onChange: (value: string) => {
                this.onNicknameChange(value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 消息输入
            // Requirements: 5.2
            TextInputSettingItem({
              title: I18n.t('fw_message'),
              description: I18n.t('fw_message_desc'),
              value: this.message,
              placeholder: 'Hello!',
              maxLength: 26,
              onChange: (value: string) => {
                this.onMessageChange(value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 语言选择器
            // Requirements: 5.3
            SelectSettingItem({
              title: I18n.t('fw_language'),
              description: I18n.t('fw_language_desc'),
              options: getFirmwareLanguageOptions(),
              selectedIndex: this.languageIndex,
              onSelect: (index: number, value: string | number) => {
                this.onLanguageChange(index, value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 个性化分组
            this.buildSectionHeader(I18n.t('fw_section_personalize'))

            // 喜欢的颜色选择器
            // Requirements: 5.4
            ColorPickerItem({
              title: I18n.t('fw_fav_color'),
              description: I18n.t('fw_fav_color_desc'),
              selectedColorIndex: this.favoriteColor,
              colors: getFirmwareColorOptions(),
              themeColors: this.themeColors,
              onSelect: (colorIndex: number) => {
                this.onColorChange(colorIndex);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 生日日期选择器
            // Requirements: 5.5
            DatePickerItem({
              title: I18n.t('fw_birthday'),
              description: I18n.t('fw_birthday_desc'),
              month: this.birthdayMonth,
              day: this.birthdayDay,
              themeColors: this.themeColors,
              onSelect: (month: number, day: number) => {
                this.onBirthdayChange(month, day);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 网络设置分组
            this.buildSectionHeader(I18n.t('fw_section_network'))

            // 随机MAC地址开关
            // Requirements: 5.6
            ToggleSettingItem({
              title: I18n.t('fw_random_mac'),
              description: I18n.t('fw_random_mac_desc'),
              isOn: this.randomizeMac,
              onToggle: (isOn: boolean) => {
                this.onRandomizeMacChange(isOn);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // MAC地址输入
            // Requirements: 5.7, 5.8, 5.9
            MacAddressItem({
              title: I18n.t('fw_mac_address'),
              description: I18n.t('fw_mac_address_desc'),
              value: this.macAddress,
              disabled: this.randomizeMac,
              themeColors: this.themeColors,
              onChange: (value: string) => {
                this.onMacAddressChange(value);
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
