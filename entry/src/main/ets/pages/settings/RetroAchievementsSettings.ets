/**
 * melonDS HarmonyOS Port - RetroAchievements设置页面
 *
 * 配置RetroAchievements集成，包括登录、成就追踪和排行榜。
 *
 * Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 10.10
 * - 10.1: THE Settings_Page SHALL display a login button for RetroAchievements
 * - 10.2: WHEN the user taps login, THE Settings_Manager SHALL open a login dialog requesting username and password
 * - 10.3: WHEN login is successful, THE Settings_Page SHALL display the logged-in username and enable dependent settings
 * - 10.4: THE Settings_Page SHALL display a hardcore mode toggle with default OFF, dependent on login
 * - 10.5: THE Settings_Page SHALL display a rich presence toggle with default ON, dependent on login
 * - 10.6: THE Settings_Page SHALL display an active challenge indicators toggle with default ON, dependent on login
 * - 10.7: THE Settings_Page SHALL display a progress indicators toggle with default ON, dependent on login
 * - 10.8: THE Settings_Page SHALL display a leaderboard indicators toggle with default ON, dependent on login
 * - 10.9: WHEN RetroAchievements settings change, THE Native_Bridge SHALL sync all values to C++ layer
 * - 10.10: WHEN the user logs out, THE Settings_Manager SHALL clear credentials and disable dependent settings
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { ButtonSettingItem } from '../../components/settings/ButtonSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { MelonDSNative } from '../../types/MelonDSNative';
import {
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_BODY,
  FONT_SIZE_SETTING_DESC,
  DIALOG_PADDING,
  DIALOG_BORDER_RADIUS,
  DIALOG_WIDTH_PERCENT,
  INPUT_BORDER_RADIUS,
  INPUT_HEIGHT,
  INPUT_BG_DIALOG,
  INPUT_FONT_SIZE,
  BUTTON_BORDER_RADIUS,
  SETTING_ITEM_BG,
  TEXT_ERROR,
  ICON_SIZE_DIALOG_TITLE,
  ICON_SIZE_DIALOG_BUTTON,
  BUTTON_HEIGHT_SM,
  BUTTON_HEIGHT_MD,
  BUTTON_RADIUS_SM,
  BUTTON_BG_DIALOG,
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { RAManager } from '../../utils/RAManager';
import { getRAApiClient } from '../../utils/RAApiClient';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RetroAchievementsSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct RetroAchievementsSettings {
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

  // 登录状态
  // Requirements: 10.1, 10.2, 10.3, 10.10
  @State private isLoggedIn: boolean = false;
  @State private username: string = '';
  @State private token: string = '';

  // 登录对话框状态
  // Requirements: 10.2
  @State private showLoginDialog: boolean = false;
  @State private loginUsername: string = '';
  @State private loginPassword: string = '';
  @State private isLoggingIn: boolean = false;
  @State private loginError: string = '';

  // 硬核模式开关状态
  // Requirements: 10.4
  @State private hardcoreEnabled: boolean = false;

  // 丰富状态开关状态
  // Requirements: 10.5
  @State private richPresenceEnabled: boolean = true;

  // 活跃挑战指示器开关状态
  // Requirements: 10.6
  @State private challengeIndicatorsEnabled: boolean = true;

  // 进度指示器开关状态
  // Requirements: 10.7
  @State private progressIndicatorsEnabled: boolean = true;

  // 排行榜指示器开关状态
  // Requirements: 10.8
  @State private leaderboardIndicatorsEnabled: boolean = true;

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
    hilog.info(DOMAIN, TAG, 'RetroAchievementsSettings page appeared');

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
      // 加载登录凭据
      // Requirements: 10.3
      this.username = await this.settingsManager.get<string>('ra_username', '');
      this.token = await this.settingsManager.get<string>('ra_token', '');
      this.isLoggedIn = this.username.length > 0 && this.token.length > 0;

      // 加载硬核模式设置
      // Requirements: 10.4
      this.hardcoreEnabled = await this.settingsManager.get<boolean>('ra_hardcore_enabled', false);

      // 加载丰富状态设置
      // Requirements: 10.5
      this.richPresenceEnabled = await this.settingsManager.get<boolean>('ra_rich_presence', true);

      // 加载活跃挑战指示器设置
      // Requirements: 10.6
      this.challengeIndicatorsEnabled = await this.settingsManager.get<boolean>('ra_challenge_indicators', true);

      // 加载进度指示器设置
      // Requirements: 10.7
      this.progressIndicatorsEnabled = await this.settingsManager.get<boolean>('ra_progress_indicators', true);

      // 加载排行榜指示器设置
      // Requirements: 10.8
      this.leaderboardIndicatorsEnabled = await this.settingsManager.get<boolean>('ra_leaderboard_indicators', true);

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully, logged in: %{public}s', this.isLoggedIn.toString());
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
   * 打开登录对话框
   * Requirements: 10.1, 10.2
   */
  private openLoginDialog(): void {
    this.loginUsername = '';
    this.loginPassword = '';
    this.loginError = '';
    this.showLoginDialog = true;
  }

  /**
   * 关闭登录对话框
   */
  private closeLoginDialog(): void {
    this.showLoginDialog = false;
    this.loginUsername = '';
    this.loginPassword = '';
    this.loginError = '';
    this.isLoggingIn = false;
  }

  /**
   * 执行登录
   * Requirements: 10.2, 10.3
   * 对齐 Android: RAApi.login() -> 调用 RetroAchievements Web API
   */
  private async performLogin(): Promise<void> {
    if (this.loginUsername.trim().length === 0) {
      this.loginError = I18n.t('ra_enter_username');
      return;
    }
    if (this.loginPassword.length === 0) {
      this.loginError = I18n.t('ra_enter_password');
      return;
    }

    this.isLoggingIn = true;
    this.loginError = '';

    try {
      // 使用 RAManager 统一登录 (对齐 Android RAApi.login)
      const raManager = RAManager.getInstance();
      const result = await raManager.login(this.loginUsername.trim(), this.loginPassword);

      if (!result.success) {
        SoundEffectManager.getInstance().play(SoundEffect.FAIL);
        this.loginError = result.error || I18n.t('ra_login_failed_default');
        return;
      }

      // 更新状态
      this.username = this.loginUsername.trim();
      this.token = getRAApiClient().getAuth()?.token ?? '';
      this.isLoggedIn = true;

      hilog.info(DOMAIN, TAG, 'Login successful for user: %{public}s', this.username);

      // 关闭对话框
      this.closeLoginDialog();

      // 注册成就和排行榜事件回调
      this.registerRACallbacks();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Login failed: %{public}s', (err as Error).message);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.loginError = I18n.t('ra_login_failed_network');
    } finally {
      this.isLoggingIn = false;
    }
  }

  /**
   * 注册 RA 事件回调
   */
  private registerRACallbacks(): void {
    try {
      MelonDSNative.setAchievementCallback(
        (type: string, id: number, current: number, target: number, progress: string) => {
          hilog.info(DOMAIN, TAG, 'Achievement event: type=%{public}s, id=%{public}d', type, id);
        });
      MelonDSNative.setLeaderboardCallback(
        (type: string, id: number, value: number, formattedValue: string) => {
          hilog.info(DOMAIN, TAG, 'Leaderboard event: type=%{public}s, id=%{public}d', type, id);
        });
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to register RA callbacks: %{public}s', (err as Error).message);
    }
  }

  /**
   * 执行登出
   * Requirements: 10.10
   */
  private async performLogout(): Promise<void> {
    try {
      // 使用 RAManager 统一登出
      await RAManager.getInstance().logout();

      // 更新状态
      this.username = '';
      this.token = '';
      this.isLoggedIn = false;

      hilog.info(DOMAIN, TAG, 'Logout successful');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Logout failed: %{public}s', (err as Error).message);
    }
  }

  /**
   * 处理硬核模式变更
   * Requirements: 10.4, 10.9
   */
  private async onHardcoreEnabledChange(isOn: boolean): Promise<void> {
    this.hardcoreEnabled = isOn;

    await this.settingsManager.set('ra_hardcore_enabled', isOn);
    MelonDSNative.setSettingsConfig('ra_hardcore_enabled', isOn);

    // 对齐 Android RetroAchievementsPreferencesFragment:
    // 硬核模式启用时，强制开启丰富状态并禁用其开关
    if (isOn && !this.richPresenceEnabled) {
      this.richPresenceEnabled = true;
      await this.settingsManager.set('ra_rich_presence', true);
      MelonDSNative.setSettingsConfig('ra_rich_presence', true);
    }

    hilog.info(DOMAIN, TAG, 'Hardcore mode changed to: %{public}s', isOn.toString());
  }

  /**
   * 处理丰富状态变更
   * Requirements: 10.5, 10.9
   */
  private async onRichPresenceChange(isOn: boolean): Promise<void> {
    this.richPresenceEnabled = isOn;

    await this.settingsManager.set('ra_rich_presence', isOn);
    MelonDSNative.setSettingsConfig('ra_rich_presence', isOn);
    hilog.info(DOMAIN, TAG, 'Rich presence changed to: %{public}s', isOn.toString());
  }

  /**
   * 处理活跃挑战指示器变更
   * Requirements: 10.6, 10.9
   */
  private async onChallengeIndicatorsChange(isOn: boolean): Promise<void> {
    this.challengeIndicatorsEnabled = isOn;

    await this.settingsManager.set('ra_challenge_indicators', isOn);
    MelonDSNative.setSettingsConfig('ra_challenge_indicators', isOn);
    hilog.info(DOMAIN, TAG, 'Challenge indicators changed to: %{public}s', isOn.toString());
  }

  /**
   * 处理进度指示器变更
   * Requirements: 10.7, 10.9
   */
  private async onProgressIndicatorsChange(isOn: boolean): Promise<void> {
    this.progressIndicatorsEnabled = isOn;

    await this.settingsManager.set('ra_progress_indicators', isOn);
    MelonDSNative.setSettingsConfig('ra_progress_indicators', isOn);
    hilog.info(DOMAIN, TAG, 'Progress indicators changed to: %{public}s', isOn.toString());
  }

  /**
   * 处理排行榜指示器变更
   * Requirements: 10.8, 10.9
   */
  private async onLeaderboardIndicatorsChange(isOn: boolean): Promise<void> {
    this.leaderboardIndicatorsEnabled = isOn;

    await this.settingsManager.set('ra_leaderboard_indicators', isOn);
    MelonDSNative.setSettingsConfig('ra_leaderboard_indicators', isOn);
    hilog.info(DOMAIN, TAG, 'Leaderboard indicators changed to: %{public}s', isOn.toString());
  }

  build() {
    Stack() {
      // 波浪背景动画层
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      // 主内容层
      Stack() {
        Column() {
          // 标题栏
          Row() {
            Button({ type: ButtonType.Normal }) {
              SymbolGlyph($r('sys.symbol.arrow_left'))
                .fontSize(ICON_SIZE_DIALOG_TITLE)
                .fontColor([TEXT_PRIMARY])
            }
            .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
            .borderRadius(TITLE_BAR_BUTTON_RADIUS)
            .backgroundColor(TITLE_BAR_BUTTON_BG)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => this.goBack())

            Text(I18n.t('page_achievements'))
              .fontSize(FONT_SIZE_DIALOG_TITLE)
              .fontWeight(FontWeight.Bold)
              .fontColor(TEXT_PRIMARY)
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
              .fontSize(FONT_SIZE_SETTING_DESC)
              .fontColor(TEXT_SECONDARY)
              .margin({ top: 8 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              // 账户设置分组
              this.buildSectionHeader(I18n.t('ra_section_account'))

              // 登录/登出按钮
              // Requirements: 10.1, 10.3, 10.10
              if (this.isLoggedIn) {
                // 已登录状态：显示用户名和登出按钮
                this.buildLoggedInSection()
              } else {
                // 未登录状态：显示登录按钮
                ButtonSettingItem({
                  title: I18n.t('ra_login'),
                  description: I18n.t('ra_login_desc'),
                  showArrow: true,
                  onItemClick: () => {
                    this.openLoginDialog();
                  }
                })
              }

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 功能设置分组
              this.buildSectionHeader(I18n.t('ra_section_features'))

              // 硬核模式开关
              // Requirements: 10.4
              ToggleSettingItem({
                title: I18n.t('ra_hardcore_mode'),
                description: I18n.t('ra_hardcore_mode_desc'),
                isOn: this.hardcoreEnabled,
                disabled: !this.isLoggedIn,
                onToggle: (isOn: boolean) => {
                  this.onHardcoreEnabledChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 丰富状态开关
              // Requirements: 10.5
              // 对齐 Android: 硬核模式启用时，丰富状态强制开启且不可关闭
              ToggleSettingItem({
                title: I18n.t('ra_rich_presence'),
                description: this.hardcoreEnabled
                  ? I18n.t('ra_rich_presence_desc_hardcore')
                  : I18n.t('ra_rich_presence_desc'),
                isOn: this.richPresenceEnabled,
                disabled: !this.isLoggedIn || this.hardcoreEnabled,
                onToggle: (isOn: boolean) => {
                  this.onRichPresenceChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 指示器设置分组
              this.buildSectionHeader(I18n.t('ra_section_indicators'))

              // 活跃挑战指示器开关
              // Requirements: 10.6
              ToggleSettingItem({
                title: I18n.t('ra_challenge_indicator'),
                description: I18n.t('ra_challenge_indicator_desc'),
                isOn: this.challengeIndicatorsEnabled,
                disabled: !this.isLoggedIn,
                onToggle: (isOn: boolean) => {
                  this.onChallengeIndicatorsChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 进度指示器开关
              // Requirements: 10.7
              ToggleSettingItem({
                title: I18n.t('ra_progress_indicator'),
                description: I18n.t('ra_progress_indicator_desc'),
                isOn: this.progressIndicatorsEnabled,
                disabled: !this.isLoggedIn,
                onToggle: (isOn: boolean) => {
                  this.onProgressIndicatorsChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 排行榜指示器开关
              // Requirements: 10.8
              ToggleSettingItem({
                title: I18n.t('ra_leaderboard_indicator'),
                description: I18n.t('ra_leaderboard_indicator_desc'),
                isOn: this.leaderboardIndicatorsEnabled,
                disabled: !this.isLoggedIn,
                onToggle: (isOn: boolean) => {
                  this.onLeaderboardIndicatorsChange(isOn);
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

        // 登录对话框
        // Requirements: 10.2
        if (this.showLoginDialog) {
          this.buildLoginDialog()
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
      .fontSize(FONT_SIZE_SETTING_DESC)
      .fontColor(TEXT_SECONDARY)
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  /**
   * 构建已登录状态区域
   * Requirements: 10.3, 10.10
   */
  @Builder
  buildLoggedInSection() {
    Column() {
      Row() {
        Column() {
          Text(I18n.t('logged_in_label'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
            .width('100%')

          Text(this.username)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 4 })
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button(I18n.t('logout'))
          .type(ButtonType.Normal)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_PRIMARY)
          .backgroundColor('#CC5500')
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .height(BUTTON_HEIGHT_SM)
          .padding({ left: 16, right: 16 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
            this.performLogout();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor(SETTING_ITEM_BG)
    }
  }

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  /**
   * 构建登录对话框
   * Requirements: 10.2
   * 对齐 SaveStateDetailDialog / PauseMenu 弹窗风格：
   * Stack 遮罩 + 主题渐变卡片 + CupertinoIcons
   */
  @Builder
  buildLoginDialog() {
    Stack() {
      // 半透明遮罩（对齐 SaveStateDetailDialog）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          if (!this.isLoggingIn) {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.closeLoginDialog();
          }
        })

      // 弹窗卡片（主题渐变背景）
      Column() {
        // ---- 标题区域 ----
        Row() {
          Text(CupertinoIcons.rosette)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)

          Text(I18n.t('page_login_ra'))
            .fontSize(FONT_SIZE_DIALOG_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: 10 })
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .margin({ bottom: 20 })

        // ---- 用户名输入 ----
        Column() {
          Text(I18n.t('username'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .width('100%')
            .margin({ bottom: 6 })

          TextInput({ placeholder: I18n.t('username_placeholder'), text: this.loginUsername })
            .type(InputType.Normal)
            .width('100%')
            .height(INPUT_HEIGHT)
            .borderRadius(INPUT_BORDER_RADIUS)
            .backgroundColor(INPUT_BG_DIALOG)
            .fontSize(INPUT_FONT_SIZE)
            .fontColor(TEXT_PRIMARY)
            .placeholderColor(TEXT_DISABLED)
            .enabled(!this.isLoggingIn)
            .onChange((value: string) => {
              this.loginUsername = value;
              this.loginError = '';
            })
        }
        .width('100%')
        .margin({ bottom: 14 })

        // ---- 密码输入 ----
        Column() {
          Text(I18n.t('password'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .width('100%')
            .margin({ bottom: 6 })

          TextInput({ placeholder: I18n.t('password_placeholder'), text: this.loginPassword })
            .type(InputType.Password)
            .width('100%')
            .height(INPUT_HEIGHT)
            .borderRadius(INPUT_BORDER_RADIUS)
            .backgroundColor(INPUT_BG_DIALOG)
            .fontSize(INPUT_FONT_SIZE)
            .fontColor(TEXT_PRIMARY)
            .placeholderColor(TEXT_DISABLED)
            .enabled(!this.isLoggingIn)
            .onChange((value: string) => {
              this.loginPassword = value;
              this.loginError = '';
            })
        }
        .width('100%')
        .margin({ bottom: 14 })

        // ---- 错误提示 ----
        if (this.loginError.length > 0) {
          Text(this.loginError)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_ERROR)
            .width('100%')
            .margin({ bottom: 14 })
        }

        // ---- 加载指示器 ----
        if (this.isLoggingIn) {
          Row() {
            LoadingProgress()
              .width(20)
              .height(20)
              .color(TEXT_PRIMARY)
            Text(I18n.t('logging_in'))
              .fontSize(FONT_SIZE_SETTING_DESC)
              .fontColor(TEXT_SECONDARY)
              .margin({ left: 8 })
          }
          .justifyContent(FlexAlign.Center)
          .width('100%')
          .margin({ bottom: 14 })
        }

        // ---- 按钮区域（对齐 SaveStateDetailDialog 按钮风格） ----
        Row() {
          // 取消按钮
          Row() {
            Text(CupertinoIcons.back)
              .fontFamily('CupertinoIcons')
              .fontSize(ICON_SIZE_DIALOG_BUTTON)
              .fontColor(TEXT_PRIMARY)
              .width(24)
              .textAlign(TextAlign.Center)

            Text(I18n.t('cancel'))
              .fontSize(FONT_SIZE_BODY)
              .fontWeight(FontWeight.Medium)
              .fontColor(TEXT_PRIMARY)
              .margin({ left: 6 })
          }
          .height(BUTTON_HEIGHT_MD)
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_DIALOG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .enabled(!this.isLoggingIn)
          .opacity(this.isLoggingIn ? 0.5 : 1.0)
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.closeLoginDialog();
          })

          Blank().width(8)

          // 登录按钮
          Row() {
            Text(CupertinoIcons.rosette)
              .fontFamily('CupertinoIcons')
              .fontSize(ICON_SIZE_DIALOG_BUTTON)
              .fontColor(TEXT_PRIMARY)
              .width(24)
              .textAlign(TextAlign.Center)

            Text(I18n.t('login'))
              .fontSize(FONT_SIZE_BODY)
              .fontWeight(FontWeight.Medium)
              .fontColor(TEXT_PRIMARY)
              .margin({ left: 6 })
          }
          .height(BUTTON_HEIGHT_MD)
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_DIALOG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .enabled(!this.isLoggingIn)
          .opacity(this.isLoggingIn ? 0.5 : 1.0)
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
            this.performLogin();
          })
        }
        .width('100%')
      }
      .width(DIALOG_WIDTH_PERCENT)
      .constraintSize({ maxWidth: 420 })
      .padding(DIALOG_PADDING)
      .borderRadius(DIALOG_BORDER_RADIUS)
      .clip(true)
      .linearGradient({
        angle: 180,
        colors: [
          [this.hexToNumber(this.themeColors.gradientStart), 0.0],
          [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
          [this.hexToNumber(this.themeColors.accent), 1.0]
        ]
      })
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Default)
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
