/**
 * RetroAchievements设置内容组件 - 从 RetroAchievementsSettings 页面提取的可滚动设置内容
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { ToggleSettingItem } from '../ToggleSettingItem';
import { ButtonSettingItem } from '../ButtonSettingItem';
import { SettingsManager } from '../../../utils/SettingsManager';
import { MelonDSNative } from '../../../types/MelonDSNative';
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
  SETTING_ITEM_BG,
  TEXT_ERROR,
  ICON_SIZE_DIALOG_TITLE,
  ICON_SIZE_DIALOG_BUTTON,
  BUTTON_HEIGHT_SM,
  BUTTON_BORDER_RADIUS,
  BUTTON_HEIGHT_MD,
  BUTTON_RADIUS_SM,
  BUTTON_BG_DIALOG,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../../types/UIConstants';
import { CupertinoIcons } from '../../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../../utils/SoundEffectManager';
import { RAManager } from '../../../utils/RAManager';
import { getRAApiClient } from '../../../utils/RAApiClient';
import { ThemeManager } from '../../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../../types/ThemeTypes';
import { I18n } from '../../../utils/I18nManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RASettingsContent';

@Component
export struct RetroAchievementsSettingsContent {
  @State private isLoading: boolean = true;

  @State private isLoggedIn: boolean = false;
  @State private username: string = '';
  @State private token: string = '';

  @State private showLoginDialog: boolean = false;
  @State private loginUsername: string = '';
  @State private loginPassword: string = '';
  @State private isLoggingIn: boolean = false;
  @State private loginError: string = '';

  @State private hardcoreEnabled: boolean = false;
  @State private richPresenceEnabled: boolean = true;
  @State private challengeIndicatorsEnabled: boolean = true;
  @State private progressIndicatorsEnabled: boolean = true;
  @State private leaderboardIndicatorsEnabled: boolean = true;

  // Theme colors needed for login dialog gradient
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;

  aboutToAppear(): void {
    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

    this.loadSettings();
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
  }

  private async loadSettings(): Promise<void> {
    try {
      this.username = await this.settingsManager.get<string>('ra_username', '');
      this.token = await this.settingsManager.get<string>('ra_token', '');
      this.isLoggedIn = this.username.length > 0 && this.token.length > 0;

      this.hardcoreEnabled = await this.settingsManager.get<boolean>('ra_hardcore_enabled', false);
      this.richPresenceEnabled = await this.settingsManager.get<boolean>('ra_rich_presence', true);
      this.challengeIndicatorsEnabled = await this.settingsManager.get<boolean>('ra_challenge_indicators', true);
      this.progressIndicatorsEnabled = await this.settingsManager.get<boolean>('ra_progress_indicators', true);
      this.leaderboardIndicatorsEnabled = await this.settingsManager.get<boolean>('ra_leaderboard_indicators', true);

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully, logged in: %{public}s', this.isLoggedIn.toString());
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private openLoginDialog(): void {
    this.loginUsername = '';
    this.loginPassword = '';
    this.loginError = '';
    this.showLoginDialog = true;
  }

  private closeLoginDialog(): void {
    this.showLoginDialog = false;
    this.loginUsername = '';
    this.loginPassword = '';
    this.loginError = '';
    this.isLoggingIn = false;
  }

  private async performLogin(): Promise<void> {
    if (this.loginUsername.trim().length === 0) {
      this.loginError = I18n.t('login_error_username');
      return;
    }
    if (this.loginPassword.length === 0) {
      this.loginError = I18n.t('login_error_password');
      return;
    }

    this.isLoggingIn = true;
    this.loginError = '';

    try {
      const raManager = RAManager.getInstance();
      const result = await raManager.login(this.loginUsername.trim(), this.loginPassword);

      if (!result.success) {
        SoundEffectManager.getInstance().play(SoundEffect.FAIL);
        this.loginError = result.error || I18n.t('login_error_credentials');
        return;
      }

      this.username = this.loginUsername.trim();
      this.token = getRAApiClient().getAuth()?.token ?? '';
      this.isLoggedIn = true;

      hilog.info(DOMAIN, TAG, 'Login successful for user: %{public}s', this.username);
      this.closeLoginDialog();
      this.registerRACallbacks();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Login failed: %{public}s', (err as Error).message);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.loginError = I18n.t('login_error_network');
    } finally {
      this.isLoggingIn = false;
    }
  }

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

  private async performLogout(): Promise<void> {
    try {
      await RAManager.getInstance().logout();
      this.username = '';
      this.token = '';
      this.isLoggedIn = false;
      hilog.info(DOMAIN, TAG, 'Logout successful');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Logout failed: %{public}s', (err as Error).message);
    }
  }

  private async onHardcoreEnabledChange(isOn: boolean): Promise<void> {
    this.hardcoreEnabled = isOn;
    await this.settingsManager.set('ra_hardcore_enabled', isOn);
    MelonDSNative.setSettingsConfig('ra_hardcore_enabled', isOn);
    if (isOn && !this.richPresenceEnabled) {
      this.richPresenceEnabled = true;
      await this.settingsManager.set('ra_rich_presence', true);
      MelonDSNative.setSettingsConfig('ra_rich_presence', true);
    }
    hilog.info(DOMAIN, TAG, 'Hardcore mode changed to: %{public}s', isOn.toString());
  }

  private async onRichPresenceChange(isOn: boolean): Promise<void> {
    this.richPresenceEnabled = isOn;
    await this.settingsManager.set('ra_rich_presence', isOn);
    MelonDSNative.setSettingsConfig('ra_rich_presence', isOn);
    hilog.info(DOMAIN, TAG, 'Rich presence changed to: %{public}s', isOn.toString());
  }

  private async onChallengeIndicatorsChange(isOn: boolean): Promise<void> {
    this.challengeIndicatorsEnabled = isOn;
    await this.settingsManager.set('ra_challenge_indicators', isOn);
    MelonDSNative.setSettingsConfig('ra_challenge_indicators', isOn);
    hilog.info(DOMAIN, TAG, 'Challenge indicators changed to: %{public}s', isOn.toString());
  }

  private async onProgressIndicatorsChange(isOn: boolean): Promise<void> {
    this.progressIndicatorsEnabled = isOn;
    await this.settingsManager.set('ra_progress_indicators', isOn);
    MelonDSNative.setSettingsConfig('ra_progress_indicators', isOn);
    hilog.info(DOMAIN, TAG, 'Progress indicators changed to: %{public}s', isOn.toString());
  }

  private async onLeaderboardIndicatorsChange(isOn: boolean): Promise<void> {
    this.leaderboardIndicatorsEnabled = isOn;
    await this.settingsManager.set('ra_leaderboard_indicators', isOn);
    MelonDSNative.setSettingsConfig('ra_leaderboard_indicators', isOn);
    hilog.info(DOMAIN, TAG, 'Leaderboard indicators changed to: %{public}s', isOn.toString());
  }

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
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

  @Builder
  buildLoggedInSection() {
    Column() {
      Row() {
        Column() {
          Text(I18n.t('logged_in'))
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

  @Builder
  buildLoginDialog() {
    Stack() {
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

      Column() {
        Row() {
          Text(CupertinoIcons.rosette)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)

          Text(I18n.t('login_ra'))
            .fontSize(FONT_SIZE_DIALOG_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: 10 })
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .margin({ bottom: 20 })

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

        if (this.loginError.length > 0) {
          Text(this.loginError)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_ERROR)
            .width('100%')
            .margin({ bottom: 14 })
        }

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

        Row() {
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

  build() {
    Stack() {
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(48).height(48)
          Text(I18n.t('loading')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column() {
            this.buildSectionHeader(I18n.t('section_account'))

            if (this.isLoggedIn) {
              this.buildLoggedInSection()
            } else {
              ButtonSettingItem({
                title: I18n.t('login'),
                description: I18n.t('login_desc'),
                showArrow: true,
                onItemClick: () => {
                  this.openLoginDialog();
                }
              })
            }

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            this.buildSectionHeader(I18n.t('section_features'))

            ToggleSettingItem({
              title: I18n.t('hardcore_mode'),
              description: I18n.t('hardcore_desc'),
              isOn: this.hardcoreEnabled,
              disabled: !this.isLoggedIn,
              onToggle: (isOn: boolean) => {
                this.onHardcoreEnabledChange(isOn);
              }
            })

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            ToggleSettingItem({
              title: I18n.t('rich_presence'),
              description: this.hardcoreEnabled
                ? I18n.t('rich_presence_hardcore')
                : I18n.t('rich_presence_desc'),
              isOn: this.richPresenceEnabled,
              disabled: !this.isLoggedIn || this.hardcoreEnabled,
              onToggle: (isOn: boolean) => {
                this.onRichPresenceChange(isOn);
              }
            })

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            this.buildSectionHeader(I18n.t('section_indicators'))

            ToggleSettingItem({
              title: I18n.t('challenge_indicators'),
              description: '',
              isOn: this.challengeIndicatorsEnabled,
              disabled: !this.isLoggedIn,
              onToggle: (isOn: boolean) => {
                this.onChallengeIndicatorsChange(isOn);
              }
            })

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            ToggleSettingItem({
              title: I18n.t('progress_indicators'),
              description: '',
              isOn: this.progressIndicatorsEnabled,
              disabled: !this.isLoggedIn,
              onToggle: (isOn: boolean) => {
                this.onProgressIndicatorsChange(isOn);
              }
            })

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

            ToggleSettingItem({
              title: I18n.t('leaderboard_indicators'),
              description: '',
              isOn: this.leaderboardIndicatorsEnabled,
              disabled: !this.isLoggedIn,
              onToggle: (isOn: boolean) => {
                this.onLeaderboardIndicatorsChange(isOn);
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

      if (this.showLoginDialog) {
        this.buildLoginDialog()
      }
    }
    .width('100%')
    .layoutWeight(1)
  }
}
