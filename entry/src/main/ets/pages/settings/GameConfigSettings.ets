/**
 * melonDS HarmonyOS Port - 单个游戏详情页面
 *
 * 对齐 Android RomDetailsActivity / RomDetailsScreen，提供两个标签页：
 * 1. 配置 (Configuration) - 对齐 Android RomConfigUi
 * 2. 成就 (RetroAchievements) - 对齐 Android RomRetroAchievementsUi
 *
 * 配置项（与 Android RomConfigUi 完全一致）：
 * 1. ROM 显示名称 (Custom Name) - ActionLauncherItem + TextInputDialog
 * 2. 启动系统 (Boot System: Default / DS / DSi) - SingleChoiceItem
 * 3. 麦克风来源 (Mic Source: Default / None / Blow / Device) - SingleChoiceItem
 * 4. 控制器布局 (Controller Layout) - ActionLauncherItem
 * 5. GBA 插槽 (GBA Slot: None / GBA ROM / Rumble Pak / Memory expansion) - SingleChoiceItem
 *    - GBA ROM 时显示: GBA ROM 路径、GBA 存档路径
 *
 * 成就标签页（对齐 Android RomRetroAchievementsUi）：
 * - 未登录: 显示登录提示和登录按钮
 * - 加载中: 显示加载指示器
 * - 已就绪: 显示成就摘要（分数、完成进度）和成就列表（已解锁/未解锁）
 * - 无成就: 显示无成就提示
 * - 错误: 显示错误提示和重试按钮
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { picker, fileUri } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ButtonSettingItem } from '../../components/settings/ButtonSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SelectOption } from '../../types/SettingsTypes';
import {
  RomConfigManager,
  RomConfig,
  RuntimeConsoleType,
  RuntimeMicSource,
  GbaSlotType,
  defaultRomConfig
} from '../../utils/RomConfigManager';
import {
  FONT_SIZE_PAGE_TITLE,
  FONT_SIZE_BODY,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_SECTION_HEADER,
  TITLE_BAR_HEIGHT,
  TITLE_BAR_PADDING,
  TITLE_BAR_BUTTON_SIZE,
  TITLE_BAR_BUTTON_HEIGHT,
  TITLE_BAR_BUTTON_RADIUS,
  TITLE_BAR_BUTTON_BG,
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  OPACITY_DISABLED,
  OVERLAY_BG,
  FONT_SIZE_DIALOG_TITLE,
  DIALOG_PADDING,
  DIALOG_BORDER_RADIUS,
  DIALOG_WIDTH_PERCENT,
  INPUT_BORDER_RADIUS,
  INPUT_HEIGHT,
  INPUT_BG_DIALOG,
  INPUT_FONT_SIZE,
  INPUT_PADDING_H,
  ICON_SIZE_DIALOG_TITLE,
  ICON_SIZE_DIALOG_BUTTON,
  TEXT_ERROR,
  BUTTON_HEIGHT_MD,
  BUTTON_HEIGHT_SM,
  BUTTON_RADIUS_PILL,
  BUTTON_RADIUS_SM,
  BUTTON_BG_DIALOG,
  BUTTON_BORDER_RADIUS,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { RAManager, RALoadState, RASessionData } from '../../utils/RAManager';
import { getRAApiClient, RAAchievementData, RAGameData } from '../../utils/RAApiClient';
import { SettingsManager } from '../../utils/SettingsManager';
import { computeRAGameHash } from '../../utils/RAGameHasher';
import { LayoutConfigManager } from '../../utils/LayoutConfigManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_GameConfig';

/**
 * 路由参数接口
 */
interface GameConfigRouterParams {
  romPath: string;
  gameName: string;
  originalRomName?: string;
  isDsiWareTitle?: boolean;
}

/**
 * 标签页枚举 - 对齐 Android RomDetailsTab
 */
enum RomDetailsTab {
  CONFIG = 0,
  RETRO_ACHIEVEMENTS = 1,
}

/**
 * 成就 UI 状态 - 对齐 Android RomRetroAchievementsUiState
 */
enum RAUiState {
  LOGGED_OUT,
  LOADING,
  READY,
  NO_ACHIEVEMENTS,
  LOGIN_ERROR,
  LOAD_ERROR,
}

/**
 * 成就摘要 - 对齐 Android RomAchievementsSummary
 */
interface AchievementsSummary {
  forHardcoreMode: boolean;
  totalPoints: number;
  completedAchievements: number;
  totalAchievements: number;
  completedPercentage: number;
}

/**
 * 用户成就数据 - 对齐 Android RAUserAchievement
 */
interface UserAchievement {
  achievement: RAAchievementData;
  isUnlocked: boolean;
}

// 对齐 Android string-array: game_runtime_console_type_options
function getConsoleTypeOptions(): SelectOption[] {
  return [
    { value: RuntimeConsoleType.DEFAULT, label: I18n.t('opt_default') },
    { value: RuntimeConsoleType.DS, label: 'DS' },
    { value: RuntimeConsoleType.DSi, label: 'DSi' }
  ];
}

// 对齐 Android string-array: game_runtime_mic_source_options
function getMicSourceOptions(): SelectOption[] {
  return [
    { value: RuntimeMicSource.DEFAULT, label: I18n.t('opt_default') },
    { value: RuntimeMicSource.NONE, label: I18n.t('opt_none') },
    { value: RuntimeMicSource.BLOW, label: I18n.t('opt_blow_short') },
    { value: RuntimeMicSource.DEVICE, label: I18n.t('opt_device_mic_short') }
  ];
}

// 对齐 Android string-array: gba_slot_options
// Rumble Pak 在 commit 73d5ce0 加入，nightly-release 已包含
function getGbaSlotOptions(): SelectOption[] {
  return [
    { value: GbaSlotType.NONE, label: I18n.t('opt_none') },
    { value: GbaSlotType.GBA_ROM, label: 'GBA ROM' },
    { value: GbaSlotType.RUMBLE_PAK, label: 'Rumble Pak' },
    { value: GbaSlotType.MEMORY_EXPANSION, label: I18n.t('opt_memory_expansion') }
  ];
}

@Entry
@Component
struct GameConfigSettings {
  @State private romPath: string = '';
  @State private gameName: string = '';
  @State private originalRomName: string = '';
  @State private isDsiWareTitle: boolean = false;
  @State private config: RomConfig = defaultRomConfig();
  @State private isLoading: boolean = true;

  // 标签页状态 - 对齐 Android RomDetailsScreen HorizontalPager
  @State private currentTab: RomDetailsTab = RomDetailsTab.CONFIG;

  // 自定义名称编辑状态
  @State private isEditingName: boolean = false;
  @State private editNameValue: string = '';

  // RetroAchievements 状态 - 对齐 Android RomRetroAchievementsUiState
  @State private raUiState: RAUiState = RAUiState.LOGGED_OUT;
  @State private raAchievements: UserAchievement[] = [];
  @State private raSummary: AchievementsSummary = {
    forHardcoreMode: false,
    totalPoints: 0,
    completedAchievements: 0,
    totalAchievements: 0,
    completedPercentage: 0
  };
  @State private showLoginDialog: boolean = false;
  @State private loginUsername: string = '';
  @State private loginPassword: string = '';
  @State private isLoggingIn: boolean = false;
  @State private loginError: string = '';

  // 布局选择器: 通过 AppStorage 接收 LayoutsSettings 回传的 layoutId
  @StorageLink('layoutPickerResult') layoutPickerResult: string = '__unset__';

  // 波浪背景主题颜色
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;
  @StorageLink('gameConfigVersion') gameConfigVersion: number = 0;

  private configManager: RomConfigManager = RomConfigManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    const params = router.getParams() as GameConfigRouterParams | undefined;
    if (params) {
      this.romPath = params.romPath;
      this.gameName = params.gameName;
      this.originalRomName = params.originalRomName || params.gameName;
      this.isDsiWareTitle = params.isDsiWareTitle ?? false;
    }

    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

    this.loadConfig();
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
  }

  /**
   * 页面重新显示时检查布局选择器回传结果
   * 对齐 Android: LayoutSelector 返回后更新 RomConfig.layoutId
   */
  onPageShow(): void {
    if (this.layoutPickerResult !== '__unset__') {
      const selectedId = this.layoutPickerResult;
      // 重置标记
      this.layoutPickerResult = '__unset__';
      // 空字符串表示"使用全局布局" (layoutId = null)
      // 非空字符串表示使用指定布局 (包括内置默认布局 __builtin_default__)
      const newLayoutId = selectedId.length > 0 ? selectedId : null;
      this.updateConfig((c: RomConfig): RomConfig => {
        return {
          runtimeConsoleType: c.runtimeConsoleType,
          runtimeMicSource: c.runtimeMicSource,
          layoutId: newLayoutId,
          gbaSlotType: c.gbaSlotType,
          gbaRomPath: c.gbaRomPath,
          gbaSavePath: c.gbaSavePath,
          customName: c.customName
        };
      });
      hilog.info(DOMAIN, TAG, 'Layout picker result applied: %{public}s', newLayoutId ?? 'global');
    }
  }

  private async loadConfig(): Promise<void> {
    try {
      await this.configManager.init(this.context);
      this.config = this.configManager.getConfig(this.romPath);
      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Config loaded for: %{public}s', this.romPath);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to load config: %{public}s', JSON.stringify(error));
      this.isLoading = false;
    }
  }

  private async updateConfig(updater: (c: RomConfig) => RomConfig): Promise<void> {
    this.config = await this.configManager.updateConfig(this.romPath, updater);
    // 通过 AppStorage 通知首页刷新游戏列表
    this.gameConfigVersion++;
  }

  /**
   * 启动游戏 - 对齐 Android PortraitTopBar PlayButton -> onLaunchRom
   */
  private launchGame(): void {
    if (!this.romPath) {
      hilog.error(DOMAIN, TAG, 'Cannot launch game: romPath is empty');
      return;
    }
    router.pushUrl({
      url: 'pages/GameView',
      params: { romPath: this.romPath }
    }).catch((error: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to navigate to GameView: %{public}s', error.message);
    });
  }

  private getFileName(path: string): string {
    if (!path) return '';
    const parts = path.split('/');
    return parts[parts.length - 1] || path;
  }

  /**
   * 获取当前布局的描述文字
   * 对齐 Android: layoutId 为 null 时显示"使用全局布局"，否则显示布局名称
   */
  private getLayoutDescription(): string {
    if (!this.config.layoutId) {
      return I18n.t('use_global_layout');
    }
    const layoutMgr = LayoutConfigManager.getInstance();
    const layout = layoutMgr.getLayoutById(this.config.layoutId);
    return layout ? layout.name : I18n.t('use_global_layout');
  }

  // ========== RetroAchievements 数据加载 ==========

  /**
   * 加载成就数据 - 对齐 Android RomDetailsRetroAchievementsViewModel
   */
  private async loadAchievements(): Promise<void> {
    const raManager = RAManager.getInstance();
    await raManager.initAuth();

    if (!raManager.isAuthenticated()) {
      this.raUiState = RAUiState.LOGGED_OUT;
      return;
    }

    this.raUiState = RAUiState.LOADING;

    try {
      const apiClient = getRAApiClient();

      // 计算 ROM 哈希
      const gameHash = await computeRAGameHash(this.romPath);
      if (gameHash.length === 0) {
        this.raUiState = RAUiState.LOAD_ERROR;
        return;
      }

      // 查询游戏 ID
      const gameId = await apiClient.getGameIdFromHash(gameHash);
      if (gameId === null || gameId === 0) {
        this.raUiState = RAUiState.NO_ACHIEVEMENTS;
        return;
      }

      // 获取游戏数据
      const gameData = await apiClient.getGameData(gameId);
      if (!gameData) {
        this.raUiState = RAUiState.LOAD_ERROR;
        return;
      }

      // 获取用户已解锁成就
      const isHardcore = await this.settingsManager.get<boolean>('ra_hardcore_enabled', false);
      const unlockedIds = await apiClient.getUserUnlockedAchievements(gameId, isHardcore);

      // 过滤 CORE 成就 (type === 3) - 对齐 Android
      const coreAchievements = gameData.achievements.filter((a: RAAchievementData) => a.type === 3);

      if (coreAchievements.length === 0) {
        this.raUiState = RAUiState.NO_ACHIEVEMENTS;
        return;
      }

      // 构建用户成就列表 - 对齐 Android buildAchievementBuckets
      const userAchievements: UserAchievement[] = coreAchievements.map((a: RAAchievementData): UserAchievement => {
        const ua: UserAchievement = {
          achievement: a,
          isUnlocked: unlockedIds.includes(a.id)
        };
        return ua;
      });

      // 已解锁排前面 - 对齐 Android sortedBy (Unlocked first)
      userAchievements.sort((a: UserAchievement, b: UserAchievement): number => {
        if (a.isUnlocked && !b.isUnlocked) return -1;
        if (!a.isUnlocked && b.isUnlocked) return 1;
        return 0;
      });

      this.raAchievements = userAchievements;

      // 计算摘要 - 对齐 Android RomAchievementsSummary
      const completedCount = userAchievements.filter((a: UserAchievement) => a.isUnlocked).length;
      const totalPoints = coreAchievements.reduce((sum: number, a: RAAchievementData) => sum + a.points, 0);
      this.raSummary = {
        forHardcoreMode: isHardcore,
        totalPoints: totalPoints,
        completedAchievements: completedCount,
        totalAchievements: coreAchievements.length,
        completedPercentage: coreAchievements.length > 0
          ? Math.round((completedCount / coreAchievements.length) * 100) : 0
      };

      this.raUiState = RAUiState.READY;
      hilog.info(DOMAIN, TAG, 'Achievements loaded: %{public}d total, %{public}d unlocked',
        coreAchievements.length, completedCount);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load achievements: %{public}s', (err as Error).message);
      this.raUiState = RAUiState.LOAD_ERROR;
    }
  }

  /**
   * 执行登录 - 对齐 Android RetroAchievementsLoginDialog
   */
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
        this.loginError = result.error || I18n.t('login_error_credentials');
        this.isLoggingIn = false;
        return;
      }

      this.showLoginDialog = false;
      this.loginUsername = '';
      this.loginPassword = '';
      this.loginError = '';
      this.isLoggingIn = false;

      // 登录成功后加载成就
      await this.loadAchievements();
    } catch (err) {
      this.loginError = I18n.t('login_error_network');
      this.isLoggingIn = false;
    }
  }

  /**
   * 打开文件选择器选择 GBA ROM
   */
  private openGbaRomPicker(): void {
    try {
      const documentPicker = new picker.DocumentViewPicker(this.context);
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.gba', '.GBA'];
      documentPicker.select(options).then((result: string[]) => {
        if (result && result.length > 0) {
          // 将 URI 转换为文件系统路径，C++ 层需要文件路径而非 URI
          const gbaPath = new fileUri.FileUri(result[0]).path;
          this.updateConfig((c: RomConfig): RomConfig => {
            return {
              runtimeConsoleType: c.runtimeConsoleType,
              runtimeMicSource: c.runtimeMicSource,
              layoutId: c.layoutId,
              gbaSlotType: c.gbaSlotType,
              gbaRomPath: gbaPath,
              gbaSavePath: c.gbaSavePath,
              customName: c.customName
            };
          });
        }
      }).catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'GBA ROM picker error: %{public}s', err.message);
      });
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open GBA ROM picker: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 打开文件选择器选择 GBA 存档
   */
  private openGbaSavePicker(): void {
    try {
      const documentPicker = new picker.DocumentViewPicker(this.context);
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.sav', '.SAV'];
      documentPicker.select(options).then((result: string[]) => {
        if (result && result.length > 0) {
          // 将 URI 转换为文件系统路径
          const savePath = new fileUri.FileUri(result[0]).path;
          this.updateConfig((c: RomConfig): RomConfig => {
            return {
              runtimeConsoleType: c.runtimeConsoleType,
              runtimeMicSource: c.runtimeMicSource,
              layoutId: c.layoutId,
              gbaSlotType: c.gbaSlotType,
              gbaRomPath: c.gbaRomPath,
              gbaSavePath: savePath,
              customName: c.customName
            };
          });
        }
      }).catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'GBA save picker error: %{public}s', err.message);
      });
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open GBA save picker: %{public}s', JSON.stringify(error));
    }
  }

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  build() {
    Stack() {
      // 波浪背景
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      Column() {
        // ========== 顶部区域 - 对齐 Android RomHeaderUi ==========
        // 标题栏 + 标签页
        Column() {
          // 标题栏 - 对齐 Android PortraitTopBar
          Row() {
            Button({ type: ButtonType.Normal }) {
              SymbolGlyph($r('sys.symbol.chevron_left'))
                .fontSize(ICON_SIZE_DIALOG_TITLE)
                .fontColor([TEXT_PRIMARY])
            }
            .width(TITLE_BAR_BUTTON_SIZE)
            .height(TITLE_BAR_BUTTON_HEIGHT)
            .borderRadius(TITLE_BAR_BUTTON_RADIUS)
            .backgroundColor(TITLE_BAR_BUTTON_BG)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              router.back();
            })

            Column() {
              Text(this.config.customName || this.gameName || I18n.t('game_settings'))
                .fontSize(FONT_SIZE_PAGE_TITLE)
                .fontWeight(FontWeight.Bold)
                .fontColor(TEXT_PRIMARY)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .margin({ left: 12 })
            .alignItems(HorizontalAlign.Start)

            // 播放按钮 - DSi 风格统一
            Button(I18n.t('start_game'))
              .type(ButtonType.Normal)
              .fontSize(FONT_SIZE_BODY)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .backgroundColor(this.themeColors.primary)
              .borderRadius(DSI_BUTTON_RADIUS)
              .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
              .height(BUTTON_HEIGHT_SM)
              .padding({ left: 20, right: 20 })
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
                this.launchGame();
              })
          }
          .width('100%')
          .height(TITLE_BAR_HEIGHT)
          .padding({
            left: TITLE_BAR_PADDING.left,
            right: TITLE_BAR_PADDING.right,
            top: TITLE_BAR_PADDING.top,
            bottom: TITLE_BAR_PADDING.bottom
          })

        }
        .width('100%')

        // ========== Tab 栏 + 内容区域 - 对齐首页 Tabs 样式 ==========
        Tabs({ barPosition: BarPosition.Start, index: this.currentTab }) {
          TabContent() {
            if (this.isLoading) {
              Column() {
                LoadingProgress()
                  .width(48)
                  .height(48)
                  .color(TEXT_PRIMARY)
              }
              .width('100%')
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
            } else {
              this.ConfigTabContent()
            }
          }
          .tabBar(this.TabBarBuilder(CupertinoIcons.gear, I18n.t('config_tab'), RomDetailsTab.CONFIG))

          TabContent() {
            if (this.isLoading) {
              Column() {
                LoadingProgress()
                  .width(48)
                  .height(48)
                  .color(TEXT_PRIMARY)
              }
              .width('100%')
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
            } else {
              this.AchievementsTabContent()
            }
          }
          .tabBar(this.TabBarBuilder(CupertinoIcons.rosette, I18n.t('achievements'), RomDetailsTab.RETRO_ACHIEVEMENTS))
        }
        .layoutWeight(1)
        .barMode(BarMode.Fixed)
        .barBackgroundColor('rgba(0, 0, 0, 0.25)')
        .onChange((index: number) => {
          if (index !== this.currentTab) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
          }
          this.currentTab = index;
          if (index === RomDetailsTab.RETRO_ACHIEVEMENTS && this.raUiState === RAUiState.LOGGED_OUT) {
            this.loadAchievements();
          }
        })
      }
      .width('100%')
      .height('100%')

      // ROM 显示名称编辑弹窗
      if (this.isEditingName) {
        this.RenameDialog()
      }

      // RA 登录弹窗
      if (this.showLoginDialog) {
        this.LoginDialog()
      }
    }
    .width('100%')
    .height('100%')
  }

  // ========== 自定义 Tab 栏 - 对齐首页 TabBarBuilder 样式 ==========
  @Builder
  TabBarBuilder(icon: string, title: string, index: number) {
    Column() {
      Row() {
        Text(icon)
          .fontFamily('CupertinoIcons')
          .fontSize(18)
          .fontColor(this.currentTab === index ? '#FFFFFF' : 'rgba(255, 255, 255, 0.7)')
          .margin({ right: 6 })

        Text(title)
          .fontSize(FONT_SIZE_BODY)
          .fontWeight(this.currentTab === index ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.currentTab === index ? '#FFFFFF' : 'rgba(255, 255, 255, 0.7)')
      }
      .justifyContent(FlexAlign.Center)
      .padding({ bottom: 8 })
      .border({
        width: { bottom: 2 },
        color: { bottom: this.currentTab === index ? '#FFFFFF' : 'transparent' }
      })
    }
    .justifyContent(FlexAlign.Center)
    .height('100%')
  }

  // ========== 配置标签页 - 对齐 Android RomConfigUi Content ==========
  @Builder
  ConfigTabContent() {
    Scroll() {
      Column({ space: 2 }) {
        // 1. ROM 显示名称 - 对齐 Android ActionLauncherItem(label_rom_config_custom_name)
        Row() {
          Column() {
            Text(I18n.t('rom_display_name'))
              .fontSize(FONT_SIZE_SETTING_TITLE)
              .fontColor(TEXT_PRIMARY)
              .fontWeight(FontWeight.Medium)
              .width('100%')
            Text(this.config.customName || this.gameName)
              .fontSize(FONT_SIZE_SETTING_DESC)
              .fontColor(TEXT_SECONDARY)
              .margin({ top: 4 })
              .width('100%')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(FONT_SIZE_SETTING_TITLE)
            .fontColor([TEXT_SECONDARY])
        }
        .width('100%')
        .padding({
          left: SETTING_ITEM_PADDING.left,
          right: SETTING_ITEM_PADDING.right,
          top: SETTING_ITEM_PADDING.top,
          bottom: SETTING_ITEM_PADDING.bottom
        })
        .backgroundColor(SETTING_ITEM_BG)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.editNameValue = this.config.customName || this.gameName;
          this.isEditingName = true;
        })

        // 2. 启动系统 - 对齐 Android SingleChoiceItem(label_rom_config_console)
        SelectSettingItem({
          title: I18n.t('boot_system'),
          description: this.isDsiWareTitle ? I18n.t('dsiware_fixed_dsi') : I18n.t('boot_system_desc'),
          options: getConsoleTypeOptions(),
          selectedIndex: this.config.runtimeConsoleType,
          disabled: this.isDsiWareTitle,
          onSelect: (index: number) => {
            this.updateConfig((c: RomConfig): RomConfig => {
              return {
                runtimeConsoleType: index as RuntimeConsoleType,
                runtimeMicSource: c.runtimeMicSource,
                layoutId: c.layoutId,
                gbaSlotType: c.gbaSlotType,
                gbaRomPath: c.gbaRomPath,
                gbaSavePath: c.gbaSavePath,
                customName: c.customName
              };
            });
          }
        })

        // 3. 麦克风来源 - 对齐 Android SingleChoiceItem(microphone_source)
        SelectSettingItem({
          title: I18n.t('mic_source'),
          options: getMicSourceOptions(),
          selectedIndex: this.config.runtimeMicSource,
          onSelect: (index: number) => {
            this.updateConfig((c: RomConfig): RomConfig => {
              return {
                runtimeConsoleType: c.runtimeConsoleType,
                runtimeMicSource: index as RuntimeMicSource,
                layoutId: c.layoutId,
                gbaSlotType: c.gbaSlotType,
                gbaRomPath: c.gbaRomPath,
                gbaSavePath: c.gbaSavePath,
                customName: c.customName
              };
            });
          }
        })

        // 4. 控制器布局 - 对齐 Android ActionLauncherItem(controller_layout)
        // 跳转到布局选择页面，选中后回传 layoutId (对齐 Android 直接跳转布局列表)
        ButtonSettingItem({
          title: I18n.t('controller_layout'),
          description: this.getLayoutDescription(),
          onItemClick: () => {
            router.pushUrl({
              url: 'pages/settings/LayoutsSettings',
              params: {
                selectMode: true,
                currentLayoutId: this.config.layoutId
              }
            });
          }
        })

        // 5. GBA 插槽 - 对齐 Android SingleChoiceItem(label_rom_config_gba_slot)
        SelectSettingItem({
          title: I18n.t('gba_slot'),
          options: getGbaSlotOptions(),
          selectedIndex: this.config.gbaSlotType,
          onSelect: (index: number) => {
            this.updateConfig((c: RomConfig): RomConfig => {
              return {
                runtimeConsoleType: c.runtimeConsoleType,
                runtimeMicSource: c.runtimeMicSource,
                layoutId: c.layoutId,
                gbaSlotType: index as GbaSlotType,
                gbaRomPath: index === GbaSlotType.GBA_ROM ? c.gbaRomPath : null,
                gbaSavePath: index === GbaSlotType.GBA_ROM ? c.gbaSavePath : null,
                customName: c.customName
              };
            });
          }
        })

        // GBA ROM 路径 (仅 GBA ROM 模式) - 对齐 Android AnimatedVisibility
        if (this.config.gbaSlotType === GbaSlotType.GBA_ROM) {
          ButtonSettingItem({
            title: I18n.t('gba_rom_path'),
            description: this.config.gbaRomPath
              ? this.getFileName(this.config.gbaRomPath) : I18n.t('not_set'),
            onItemClick: () => this.openGbaRomPicker()
          })

          ButtonSettingItem({
            title: I18n.t('gba_save_path'),
            description: this.config.gbaSavePath
              ? this.getFileName(this.config.gbaSavePath) : I18n.t('not_set'),
            onItemClick: () => this.openGbaSavePicker()
          })
        }
      }
      .width('100%')
    }
    .layoutWeight(1)
    .scrollBar(BarState.Off)
  }

  // ========== 成就标签页 - 对齐 Android RomRetroAchievementsUi ==========
  @Builder
  AchievementsTabContent() {
    if (this.raUiState === RAUiState.LOGGED_OUT) {
      // 未登录 - 对齐 Android LoggedOut
      Column() {
        Text(I18n.t('login_ra_view'))
          .fontSize(FONT_SIZE_BODY)
          .fontColor(TEXT_PRIMARY)
          .textAlign(TextAlign.Center)
          .padding({ left: 32, right: 32 })

        Button(I18n.t('login_ra_button'))
          .type(ButtonType.Normal)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_PRIMARY)
          .backgroundColor(this.themeColors.accent)
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .height(BUTTON_HEIGHT_MD)
          .padding({ left: 24, right: 24 })
          .margin({ top: 16 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.loginUsername = '';
            this.loginPassword = '';
            this.loginError = '';
            this.showLoginDialog = true;
          })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .padding(32)
    } else if (this.raUiState === RAUiState.LOADING) {
      // 加载中 - 对齐 Android Loading
      Column() {
        LoadingProgress()
          .width(48)
          .height(48)
          .color(this.themeColors.accent)
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
    } else if (this.raUiState === RAUiState.NO_ACHIEVEMENTS) {
      // 无成就 - 对齐 Android NoAchievements
      Column() {
        Text(I18n.t('no_achievements_game'))
          .fontSize(FONT_SIZE_BODY)
          .fontColor(TEXT_PRIMARY)
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .padding(32)
    } else if (this.raUiState === RAUiState.LOGIN_ERROR) {
      // 登录错误 - 对齐 Android LoginError
      Column() {
        Text(I18n.t('login_ra_error'))
          .fontSize(FONT_SIZE_BODY)
          .fontColor(TEXT_PRIMARY)
          .textAlign(TextAlign.Center)

        Button(I18n.t('login_ra_button'))
          .type(ButtonType.Normal)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_PRIMARY)
          .backgroundColor(this.themeColors.accent)
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .height(BUTTON_HEIGHT_MD)
          .padding({ left: 24, right: 24 })
          .margin({ top: 16 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.loginUsername = '';
            this.loginPassword = '';
            this.loginError = '';
            this.showLoginDialog = true;
          })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .padding(32)
    } else if (this.raUiState === RAUiState.LOAD_ERROR) {
      // 加载错误 - 对齐 Android LoadError
      Column() {
        Text(I18n.t('load_achievements_error'))
          .fontSize(FONT_SIZE_BODY)
          .fontColor(TEXT_PRIMARY)
          .textAlign(TextAlign.Center)

        Button(I18n.t('retry'))
          .type(ButtonType.Normal)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_PRIMARY)
          .backgroundColor(this.themeColors.accent)
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .height(BUTTON_HEIGHT_MD)
          .padding({ left: 24, right: 24 })
          .margin({ top: 16 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.loadAchievements();
          })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .padding(32)
    } else if (this.raUiState === RAUiState.READY) {
      // 成就列表 - 对齐 Android Ready
      this.AchievementsReadyContent()
    }
  }

  // ========== 成就就绪内容 - 对齐 Android Ready ==========
  @Builder
  AchievementsReadyContent() {
    Scroll() {
      Column() {
        // 摘要头部 - 对齐 Android Header
        Column() {
          // 分数行 - 对齐 Android "icon-points" + totalPoints + points_abbreviated
          Row() {
            Text('⭐')
              .fontSize(FONT_SIZE_BODY)
            Text(` ${this.raSummary.totalPoints} `)
              .fontSize(FONT_SIZE_BODY)
              .fontWeight(FontWeight.Bold)
              .fontColor(TEXT_PRIMARY)
            Text(I18n.t('points'))
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_PRIMARY)
            Text(this.raSummary.forHardcoreMode ? I18n.t('hardcore_mode_label') : I18n.t('normal_mode_label'))
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_PRIMARY)
          }

          // 完成行 - 对齐 Android "icon-completed" + completed_achievements
          Row() {
            Text('✅')
              .fontSize(FONT_SIZE_BODY)
            Text(` ${this.raSummary.completedAchievements}/${this.raSummary.totalAchievements} (${this.raSummary.completedPercentage}%)`)
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_PRIMARY)
          }
          .margin({ top: 4 })

          // 进度条 - 对齐 Android LinearProgressIndicator
          Progress({
            value: this.raSummary.totalAchievements > 0
              ? (this.raSummary.completedAchievements / this.raSummary.totalAchievements) * 100 : 0,
            total: 100,
            type: ProgressType.Linear
          })
            .width('100%')
            .height(6)
            .color(this.themeColors.accent)
            .backgroundColor('rgba(255, 255, 255, 0.2)')
            .margin({ top: 8 })
        }
        .width('100%')
        .padding(16)

        Divider()
          .strokeWidth(0.5)
          .color('rgba(255, 255, 255, 0.2)')

        // 成就列表 - 对齐 Android items(buckets.flatMap { it.achievements })
        ForEach(this.raAchievements, (item: UserAchievement) => {
          this.AchievementItem(item)
        }, (item: UserAchievement) => item.achievement.id.toString())
      }
      .width('100%')
    }
    .layoutWeight(1)
    .scrollBar(BarState.Auto)
  }

  // ========== 单个成就项 - 对齐 Android RomAchievementUi ==========
  @Builder
  AchievementItem(item: UserAchievement) {
    Row() {
      // 成就图标/徽章
      Column() {
        Text(item.isUnlocked ? '🏆' : '🔒')
          .fontSize(24)
      }
      .width(48)
      .height(48)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(item.isUnlocked ? 'rgba(255, 215, 0, 0.2)' : 'rgba(128, 128, 128, 0.2)')
      .borderRadius(8)

      Column() {
        Text(item.achievement.title)
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor(TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Text(item.achievement.description)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 2 })
          .width('100%')
      }
      .layoutWeight(1)
      .margin({ left: 12 })
      .alignItems(HorizontalAlign.Start)

      // 分值
      Text(`${item.achievement.points}`)
        .fontSize(FONT_SIZE_SETTING_DESC)
        .fontColor(item.isUnlocked ? '#FFD700' : TEXT_SECONDARY)
        .fontWeight(FontWeight.Bold)
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: 10,
      bottom: 10
    })
    .opacity(item.isUnlocked ? 1.0 : 0.7)
  }

  // ========== ROM 显示名称编辑弹窗 - 对齐 Android TextInputDialog ==========
  @Builder
  RenameDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.BACK);
          this.isEditingName = false;
        })

      Column() {
        Row() {
          Text(CupertinoIcons.doc_text)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_TITLE)
            .fontColor(TEXT_PRIMARY)

          Text(I18n.t('rom_display_name'))
            .fontSize(FONT_SIZE_DIALOG_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: 10 })
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .margin({ bottom: 16 })

        TextInput({ text: this.editNameValue, placeholder: this.gameName })
          .fontSize(INPUT_FONT_SIZE)
          .fontColor(TEXT_PRIMARY)
          .placeholderColor(TEXT_DISABLED)
          .width('100%')
          .height(INPUT_HEIGHT)
          .backgroundColor(INPUT_BG_DIALOG)
          .borderRadius(INPUT_BORDER_RADIUS)
          .padding({ left: INPUT_PADDING_H, right: INPUT_PADDING_H })
          .onChange((value: string) => {
            this.editNameValue = value;
          })

        Row() {
          // 重置按钮 - 恢复为原始 ROM 文件名
          Row() {
            Text(CupertinoIcons.arrow_counterclockwise)
              .fontFamily('CupertinoIcons')
              .fontSize(ICON_SIZE_DIALOG_BUTTON)
              .fontColor(TEXT_SECONDARY)
              .width(24)
              .textAlign(TextAlign.Center)

            Text(I18n.t('reset_name'))
              .fontSize(FONT_SIZE_BODY)
              .fontWeight(FontWeight.Medium)
              .fontColor(TEXT_SECONDARY)
              .margin({ left: 6 })
          }
          .height(BUTTON_HEIGHT_MD)
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_DIALOG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            // 用 ROM 解析的原始名称替换输入框内容
            this.editNameValue = this.originalRomName;
          })

          Blank().width(8)

          // 确定按钮
          Row() {
            Text(CupertinoIcons.checkmark)
              .fontFamily('CupertinoIcons')
              .fontSize(ICON_SIZE_DIALOG_BUTTON)
              .fontColor(TEXT_PRIMARY)
              .width(24)
              .textAlign(TextAlign.Center)

            Text(I18n.t('confirm'))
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
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
            const newName = this.editNameValue.trim();
            this.updateConfig((c: RomConfig): RomConfig => {
              return {
                runtimeConsoleType: c.runtimeConsoleType,
                runtimeMicSource: c.runtimeMicSource,
                layoutId: c.layoutId,
                gbaSlotType: c.gbaSlotType,
                gbaRomPath: c.gbaRomPath,
                gbaSavePath: c.gbaSavePath,
                customName: newName.length > 0 ? newName : null
              };
            });
            this.isEditingName = false;
          })
        }
        .width('100%')
        .margin({ top: 16 })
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

  // ========== RA 登录弹窗 - 对齐 Android RetroAchievementsLoginDialog ==========
  @Builder
  LoginDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          if (!this.isLoggingIn) {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.showLoginDialog = false;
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
            this.showLoginDialog = false;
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


  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
