/**
 * melonDS HarmonyOS Port - 首页
 *
 * 实现两个 Tab：最近的游戏、所有游戏
 * - 最近的游戏：用户每加载一个游戏列表就会更新
 * - 所有游戏：默认读取 Download/应用包名 目录下的游戏列表
 * 参考 PPSSPP 实现
 *
 * Requirements: 5.1, 5.2, 7.2 - 集成 WaveBackground 波浪背景动画
 */

import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileUri } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { image } from '@kit.ImageKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { MelonDSNative } from '../types/MelonDSNative';
import { GameManager, GameInfo } from '../utils/GameManager';
import { PersistedUriManager } from '../utils/PersistedUriManager';
import { DownloadDirManager } from '../utils/DownloadDirManager';
import { WaveBackground } from '../components/theme/WaveBackground';
import { ThemeManager } from '../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../types/ThemeTypes';
import { RomRegion, getRegionInfo } from '../utils/RomParser';
import { SettingsManager } from '../utils/SettingsManager';
import { FileManagerHelper, OpenFolderResult } from '../utils/FileManagerHelper';
import { CupertinoIcons } from '../utils/CupertinoIcons';
import { WebUploadServer, ServerStatus, ServerInfo } from '../utils/WebUploadServer';
import { FullscreenController } from '../utils/FullscreenController';
import { RomConfigManager } from '../utils/RomConfigManager';
import { NdsCartridgeListItem, NdsCartridgeGridItem, computeCartridgeColors } from '../components/game/NdsCartridgeItem';
import { NdsEmptySlot } from '../components/game/NdsEmptySlot';
import {
  DIALOG_PADDING,
  DIALOG_WIDTH_PERCENT,
  DIALOG_BORDER_RADIUS,
  DIALOG_BG,
  INPUT_BORDER_RADIUS,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_ERROR,
  TEXT_SUCCESS,
  TEXT_DANGER,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  FONT_SIZE_BODY,
  WIDE_SCREEN_BREAKPOINT,
  ICON_SIZE_DIALOG_TITLE,
  ICON_SIZE_DIALOG_BUTTON,
  TITLE_BAR_BUTTON_BG,
  BUTTON_HEIGHT_SM,
  BUTTON_HEIGHT_MD,
  BUTTON_HEIGHT_LG,
  BUTTON_BG_PRIMARY,
  BUTTON_BG_SECONDARY,
  BUTTON_BG_DIALOG,
  BUTTON_GHOST_BORDER,
  BUTTON_BORDER_RADIUS,
  BUTTON_RADIUS_SM,
  BUTTON_RADIUS_PILL,
  BUTTON_ICON_SM,
  BUTTON_ICON_MD,
  INPUT_FONT_SIZE,
  DSI_BORDER_TOP,
  DSI_BORDER_BOTTOM,
  DSI_BORDER_LEFT,
  DSI_BORDER_RIGHT,
  DSI_BUTTON_RADIUS,
} from '../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../utils/SoundEffectManager';
import { PAGE_TRANSITION_DURATION } from '../utils/PageTransitionHelper';
import { BackgroundMusicManager } from '../utils/BackgroundMusicManager';
import { BiosValidator, BiosValidationStatus } from '../utils/BiosValidator';
import { I18n } from '../utils/I18nManager';
import { ConfirmDialog } from '../components/ConfirmDialog';

/**
 * 布局类型枚举
 */
type LayoutType = 'list' | 'grid';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_Index';

// 初始化 AppStorage 用于跨页面通信
// Requirements: 7.1, 7.2 - 波浪动画在游戏视图中暂停，退出时恢复
AppStorage.setOrCreate('isWaveAnimationPlaying', true);
// 游戏配置变更版本号，用于跨页面同步自定义名称等配置变更
AppStorage.setOrCreate('gameConfigVersion', 0);

@Entry
@Component
struct Index {
  @State isInitialized: boolean = true;
  @State initError: string = '';
  @State isLoading: boolean = false;
  @State currentTabIndex: number = 0;

  // 横屏适配状态 - 对齐 Android RomListActivity 支持横竖屏自由旋转
  @State isLandscape: boolean = false;
  @State screenWidth: number = 0;
  @State screenHeight: number = 0;

  // 布局类型状态
  @State layoutType: LayoutType = 'list';

  // 最近游戏列表
  @State recentGames: GameInfo[] = [];

  // 所有游戏列表
  @State allGames: GameInfo[] = [];
  @State isScanning: boolean = false;
  @State downloadDirInitialized: boolean = false;

  // 搜索相关状态 - 对齐 Android RomListActivity SearchView
  @State isSearchMode: boolean = false;
  @State searchQuery: string = '';

  // 排序相关状态 - 对齐 Android SortingMode/SortingOrder
  @State sortAscending: boolean = true;

  // 游戏配置变更版本号（通过 AppStorage 跨页面同步）
  @StorageLink('gameConfigVersion') gameConfigVersion: number = 0;

  // 游戏图标缓存
  @State gameIcons: Map<string, image.PixelMap> = new Map();

  // 图标过滤设置 - 对齐 Android RomIconFiltering，扩展支持四种插值模式
  // 'none' = 最近邻插值, 'linear' = 双线性插值, 'mipmap' = MipMap插值, 'cubic' = 三次插值
  @State romIconFiltering: string = 'linear';

  // 固件就绪状态 - 通过 BiosValidator 校验固件文件是否齐全且大小正确
  @State dsFirmwareReady: boolean = false;
  @State dsiFirmwareReady: boolean = false;

  // 清除确认对话框控制器
  private clearRecentDialogController: CustomDialogController | null = null;

  // 如何获取游戏对话框控制器
  private howToGetGamesDialogController: CustomDialogController | null = null;

  // 上传对话框控制器
  private uploadDialogController: CustomDialogController | null = null;

  // Web 上传服务器状态
  @State uploadServerInfo: ServerInfo = {
    status: ServerStatus.STOPPED,
    port: 8080,
    localIp: '',
    uploadPath: ''
  };

  // 主题相关状态
  // Requirements: 5.1, 5.2 - 跟踪当前主题颜色用于波浪背景
  @State themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private gameManager: GameManager = GameManager.getInstance();
  private uriManager: PersistedUriManager = PersistedUriManager.getInstance();
  private downloadDirManager: DownloadDirManager = DownloadDirManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private fileManagerHelper: FileManagerHelper = FileManagerHelper.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private displayCallback: (displayId: number) => void = () => {};

  async aboutToAppear(): Promise<void> {
    // 注册 CupertinoIcons 字体
    CupertinoIcons.registerFont(this.getUIContext());

    // 初始化横屏检测
    this.initOrientationDetection();

    await this.initializeAll();

    // 初始化音效管理器
    await SoundEffectManager.getInstance().initialize(this.context);

    // 初始化并播放背景音乐
    await BackgroundMusicManager.getInstance().initialize(this.context);
  }

  /**
   * 组件即将消失时的生命周期回调
   * 移除主题变更监听器
   */
  aboutToDisappear(): void {
    // 移除主题变更监听器
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
      hilog.info(DOMAIN, TAG, 'Theme change listener removed');
    }
    // 移除显示变化监听器
    try {
      display.off('change', this.displayCallback);
    } catch (_e) { /* ignore */ }
  }

  /**
   * 页面重新显示时恢复全屏模式
   * 从 GameView 返回时，GameView.aboutToDisappear 会恢复状态栏，
   * 需要在此重新隐藏以保持首页全屏沉浸式体验。
   */
  onPageShow(): void {
    FullscreenController.getInstance().enableFullscreen().then((success: boolean) => {
      if (success) {
        hilog.info(DOMAIN, TAG, 'Fullscreen restored on page show');
      }
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to restore fullscreen: %{public}s', err.message);
    });

    // 从游戏返回时恢复背景音乐
    BackgroundMusicManager.getInstance().resumeFromGame();

    // 刷新图标过滤设置（从设置页面返回时可能已更改）
    this.refreshIconFilteringSetting();

    // 刷新游戏列表布局（从设置页面返回时可能已更改）
    this.refreshLayoutSetting();
  }

  /**
   * 刷新图标过滤设置
   * 从设置页面返回时调用，确保设置变更立即生效
   */
  private async refreshIconFilteringSetting(): Promise<void> {
    try {
      const newFiltering = await this.settingsManager.get<string>('rom_icon_filtering', 'linear');
      if (newFiltering !== this.romIconFiltering) {
        this.romIconFiltering = newFiltering;
        hilog.info(DOMAIN, TAG, 'ROM icon filtering refreshed: %{public}s', this.romIconFiltering);
      }
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'Failed to refresh icon filtering: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 刷新游戏列表布局设置
   * 从设置页面返回时调用，确保设置变更立即生效
   */
  private async refreshLayoutSetting(): Promise<void> {
    try {
      const newLayout = await this.settingsManager.get<string>('game_list_layout', 'list');
      if (newLayout !== this.layoutType) {
        this.layoutType = (newLayout === 'grid' ? 'grid' : 'list') as LayoutType;
        hilog.info(DOMAIN, TAG, 'Game list layout refreshed: %{public}s', this.layoutType);
      }
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'Failed to refresh layout setting: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 获取图标插值模式
   * 将设置值转换为 ImageInterpolation 枚举
   */
  private getIconInterpolation(): ImageInterpolation {
    switch (this.romIconFiltering) {
      case 'none':
        return ImageInterpolation.None;
      case 'linear':
        return ImageInterpolation.Low;
      case 'cubic':
        return ImageInterpolation.High;
      default:
        return ImageInterpolation.Low;
    }
  }

  /**
   * 获取卡带主题色（预计算）
   * 根据当前主题和游戏类型计算卡带所需的全部颜色
   */
  private getCartridgeColors(isDsiWare: boolean) {
    return computeCartridgeColors(this.themeColors, isDsiWare);
  }

  /**
   * 初始化横屏检测
   * 对齐 Android: RomListActivity 支持横竖屏自由旋转，通过 WindowInsetsCompat 适配
   */
  private initOrientationDetection(): void {
    try {
      const defaultDisplay = display.getDefaultDisplaySync();
      this.updateOrientation(defaultDisplay);

      this.displayCallback = (_displayId: number) => {
        try {
          const currentDisplay = display.getDefaultDisplaySync();
          this.updateOrientation(currentDisplay);
        } catch (error) {
          hilog.error(DOMAIN, TAG, 'Failed to handle display change: %{public}s', JSON.stringify(error));
        }
      };
      display.on('change', this.displayCallback);
      hilog.info(DOMAIN, TAG, 'Orientation detection initialized: isLandscape=%{public}s', this.isLandscape.toString());
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to init orientation detection: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 根据显示信息更新横竖屏状态
   */
  private updateOrientation(displayInfo: display.Display): void {
    const densityPixels = displayInfo.densityPixels || 1;
    this.screenWidth = displayInfo.width / densityPixels;
    this.screenHeight = displayInfo.height / densityPixels;
    this.isLandscape = this.screenWidth > this.screenHeight;
    hilog.info(DOMAIN, TAG, 'Orientation updated: %{public}dx%{public}d, isLandscape=%{public}s',
      this.screenWidth, this.screenHeight, this.isLandscape.toString());
  }

  /**
   * 根据屏幕宽度动态计算列表模式的列数
   * 屏幕宽度 >= 640vp 时使用两列，充分利用宽屏空间
   */
  private getListLanes(): number {
    return this.screenWidth >= WIDE_SCREEN_BREAKPOINT ? 2 : 1;
  }

  /**
   * 根据屏幕宽度动态计算网格列模板
   * 每个网格项约 116vp（108 卡带宽度 + 8 间距），根据实际可用宽度自动填充列数
   */
  private getGridColumns(): string {
    const itemWidth = 116; // 108vp 卡带 + 8vp 间距
    const padding = 16; // 左右各 8vp padding
    const available = this.screenWidth > 0 ? this.screenWidth - padding : 360;
    const count = Math.max(3, Math.floor(available / itemWidth));
    const parts: string[] = [];
    for (let i = 0; i < count; i++) {
      parts.push('1fr');
    }
    return parts.join(' ');
  }

  /**
   * 初始化所有组件
   */
  private async initializeAll(): Promise<void> {
    try {
      // 初始化游戏管理器
      await this.gameManager.init(this.context);

      // 初始化持久化 URI 管理器
      await this.uriManager.init(this.context);

      // 初始化下载目录管理器
      await this.downloadDirManager.init(this.context);

      // 初始化设置管理器并加载布局类型
      await this.initializeSettings();

      // 初始化主题管理器并获取当前主题颜色
      // Requirements: 5.1, 5.2 - 集成 ThemeManager 获取当前主题颜色
      await this.initializeTheme();

      // 加载最近游戏列表并刷新元数据
      await this.gameManager.refreshRecentGamesMetadata();
      this.recentGames = this.gameManager.getRecentGames();

      // 加载最近游戏的图标
      await this.loadGameIcons(this.recentGames);

      // 初始化下载目录（参考 PPSSPP 实现：首次启动时自动弹出选择器）
      this.downloadDirInitialized = this.downloadDirManager.isInitialized();

      if (!this.downloadDirInitialized) {
        // 首次启动，自动初始化下载目录
        hilog.info(DOMAIN, TAG, 'Download directory not initialized, initializing...');
        await this.initDownloadDir();
      } else {
        // 已初始化，直接扫描游戏
        await this.scanAllGames();
      }

      hilog.info(DOMAIN, TAG, 'All components initialized');
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 初始化设置管理器并加载布局类型
   */
  private async initializeSettings(): Promise<void> {
    try {
      if (!this.settingsManager.isInitialized()) {
        await this.settingsManager.initialize(this.context);
      }
      // 加载保存的布局类型
      const savedLayout = await this.settingsManager.get<string>('game_list_layout', 'list');
      this.layoutType = (savedLayout === 'grid' ? 'grid' : 'list') as LayoutType;
      hilog.info(DOMAIN, TAG, 'Layout type loaded: %{public}s', this.layoutType);

      // 加载图标过滤设置
      this.romIconFiltering = await this.settingsManager.get<string>('rom_icon_filtering', 'linear');
      hilog.info(DOMAIN, TAG, 'ROM icon filtering loaded: %{public}s', this.romIconFiltering);

      // 加载首页默认选项卡设置（参考 PPSSPP HomeScreen 默认选项卡）
      const savedDefaultTab = await this.settingsManager.get<number>('default_tab', 0);
      this.currentTabIndex = (savedDefaultTab === 1) ? 1 : 0;
      hilog.info(DOMAIN, TAG, 'Default tab loaded: %{public}d', this.currentTabIndex);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize settings: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 切换布局类型
   */
  private async toggleLayoutType(): Promise<void> {
    this.layoutType = this.layoutType === 'list' ? 'grid' : 'list';
    // 保存布局类型
    await this.settingsManager.set('game_list_layout', this.layoutType);
    hilog.info(DOMAIN, TAG, 'Layout type changed to: %{public}s', this.layoutType);
  }

  /**
   * 获取游戏显示名称
   * 优先使用 RomConfigManager 中的 customName，回退到 gameName，最后用 name
   */
  private getDisplayName(game: GameInfo): string {
    return game.gameName || game.name;
  }

  /**
   * 对齐 Android RomListViewModel.setRomSearchQuery
   * 使用 NFD 规范化去除变音符号，大小写不敏感匹配 name 和 fileName
   */
  private normalizeForSearch(text: string): string {
    // ArkTS 没有 Normalizer，直接转小写做 ASCII 匹配即可
    return text.toLowerCase();
  }

  /**
   * 根据搜索关键词过滤游戏列表
   * 扩展 Android 实现：除 name/fileName 外，还匹配 gameCode、developer、region
   */
  private filterGames(games: GameInfo[]): GameInfo[] {
    if (this.searchQuery.length === 0) {
      return games;
    }
    const query = this.normalizeForSearch(this.searchQuery);
    return games.filter((game: GameInfo) => {
      const name = this.normalizeForSearch(this.getDisplayName(game));
      const fileName = this.normalizeForSearch(game.fileName);
      const gameCode = this.normalizeForSearch(game.gameCode || '');
      const developer = this.normalizeForSearch(game.developer || '');
      const regionName = game.region ? this.normalizeForSearch(getRegionInfo(game.region).name) : '';
      return name.includes(query) || fileName.includes(query) ||
        gameCode.includes(query) || developer.includes(query) || regionName.includes(query);
    });
  }

  /**
   * 获取过滤后的最近游戏列表
   */
  private getFilteredRecentGames(): GameInfo[] {
    return this.filterGames(this.recentGames);
  }

  /**
   * 获取过滤并排序后的所有游戏列表
   * 对齐 Android SortingMode/SortingOrder
   */
  private getFilteredAllGames(): GameInfo[] {
    const filtered = this.filterGames(this.allGames);
    return this.sortGames(filtered);
  }

  /**
   * 排序游戏列表
   */
  private sortGames(games: GameInfo[]): GameInfo[] {
    const sorted = games.slice();
    const asc = this.sortAscending ? 1 : -1;
    sorted.sort((a: GameInfo, b: GameInfo): number => {
      const nameA = this.getDisplayName(a);
      const nameB = this.getDisplayName(b);
      return asc * nameA.localeCompare(nameB);
    });
    return sorted;
  }

  /**
   * 初始化主题管理器
   * 获取当前主题颜色并设置主题变更监听器
   *
   * Requirements: 5.1, 5.2, 7.2
   */
  private async initializeTheme(): Promise<void> {
    try {
      // 初始化 ThemeManager（如果尚未初始化）
      if (!this.themeManager.isInitialized()) {
        await this.themeManager.init(this.context);
      }

      // 获取当前主题颜色
      this.themeColors = this.themeManager.getCurrentColors();
      hilog.info(DOMAIN, TAG, 'Theme colors initialized: primary=%{public}s', this.themeColors.primary);

      // 设置主题变更监听器
      // Requirements: 5.2 - 监听主题变更更新背景
      this.themeChangeListener = (_theme: NDSTheme) => {
        // 当主题变更时，更新 themeColors 状态
        this.themeColors = this.themeManager.getCurrentColors();
        hilog.info(DOMAIN, TAG, 'Theme changed, new colors: primary=%{public}s', this.themeColors.primary);
      };
      this.themeManager.addListener(this.themeChangeListener);
      hilog.info(DOMAIN, TAG, 'Theme change listener added');
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize theme: %{public}s', JSON.stringify(error));
      // 使用默认主题颜色继续
    }
  }

  /**
   * 初始化下载目录
   */
  private async initDownloadDir(): Promise<void> {
    this.isLoading = true;
    try {
      const path = await this.downloadDirManager.initDownloadDirectory();
      if (path) {
        this.downloadDirInitialized = true;
        await this.scanAllGames();
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to init download dir: %{public}s', JSON.stringify(error));
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 扫描所有游戏
   */
  private async scanAllGames(): Promise<void> {
    const downloadDir = this.downloadDirManager.getDownloadDirPath();
    if (!downloadDir) {
      hilog.warn(DOMAIN, TAG, 'Download directory not initialized');
      return;
    }

    this.isScanning = true;
    try {
      this.allGames = await this.gameManager.scanDirectory(downloadDir);
      hilog.info(DOMAIN, TAG, 'Scanned %{public}d games', this.allGames.length);

      // 加载游戏图标
      await this.loadGameIcons(this.allGames);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to scan games: %{public}s', JSON.stringify(error));
    } finally {
      this.isScanning = false;
    }
  }

  /**
   * 加载游戏图标
   */
  private async loadGameIcons(games: GameInfo[]): Promise<void> {
    for (const game of games) {
      if (game.hasIcon && !this.gameIcons.has(game.path)) {
        try {
          const icon = await this.gameManager.getGameIcon(game.path);
          if (icon) {
            this.gameIcons.set(game.path, icon);
          }
        } catch (err) {
          hilog.warn(DOMAIN, TAG, 'Failed to load icon for %{public}s', game.path);
        }
      }
    }
    // 触发 UI 更新
    this.gameIcons = new Map(this.gameIcons);
  }

  /**
   * 打开文件选择器选择 ROM
   */
  private async selectRomFile(): Promise<void> {
    try {
      this.isLoading = true;

      const documentPicker = new picker.DocumentViewPicker(this.context);
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.nds', '.NDS', '.dsi', '.DSI', '.ids', '.IDS', '.zip', '.ZIP', '.7z', '.7Z'];

      const result = await documentPicker.select(options);

      if (result && result.length > 0) {
        const romUri = result[0];
        hilog.info(DOMAIN, TAG, 'Selected ROM URI: %{public}s', romUri);

        // 持久化文件权限
        await this.persistAndLaunchGame(romUri);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to select ROM: %{public}s', JSON.stringify(error));
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.initError = I18n.tf1('file_select_failed_fmt', 'error', String(error));
    } finally {
      this.isLoading = false;
    }
  }

  /**
   * 持久化权限并启动游戏
   */
  private async persistAndLaunchGame(uri: string): Promise<void> {
    try {
      // 尝试持久化权限
      const persistedUri = await this.uriManager.persistFilePermission(uri);

      let romPath: string;
      if (persistedUri) {
        romPath = persistedUri.path;
        hilog.info(DOMAIN, TAG, 'File permission persisted: %{public}s', romPath);
      } else {
        // 如果持久化失败，直接转换 URI
        romPath = new fileUri.FileUri(uri).path;
        hilog.warn(DOMAIN, TAG, 'Failed to persist, using direct path: %{public}s', romPath);
      }

      // 添加到最近游戏列表
      await this.gameManager.addToRecentGames(uri, romPath, 'un');
      this.recentGames = this.gameManager.getRecentGames();

      // 启动游戏
      const gameInfo : GameInfo = {
        uri: '',
        path: romPath,
        name: romPath,
        fileName: romPath,
        engine: "un",
        lastPlayed: 0,
        playCount: 0,
        gameCode: "",
        gameTitle: "",
        gameName: "",
        region: RomRegion.CHINA,
        developer: "",
        isDsiWareTitle: true,
        hasIcon: false
      }
      await this.launchGame(gameInfo);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to persist and launch: %{public}s', JSON.stringify(error));
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.initError = I18n.tf1('launch_game_failed_fmt', 'error', String(error));
    }
  }

  /**
   * 启动游戏
   */
  private async launchGame(romPath: GameInfo): Promise<void> {
    if (!this.isInitialized) {
      this.initError = I18n.t('init_not_ready');
      return;
    }

    router.pushUrl({
      url: 'pages/GameView',
      params: {
        gamePath: romPath.path,
        gameType: romPath.engine
      }
    }).catch((error: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to navigate to GameView: %{public}s', error.message);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.initError = I18n.tf1('navigate_failed_fmt', 'error', error.message);
    });
  }

  /**
   * 从最近列表启动游戏
   */
  private async launchRecentGame(game: GameInfo): Promise<void> {
    SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
    // 更新最近游戏列表
    await this.gameManager.addToRecentGames(game.uri, game.path, game.engine);
    this.recentGames = this.gameManager.getRecentGames();

    // 启动游戏
    await this.launchGame(game);
  }

  /**
   * 从所有游戏列表启动游戏
   */
  private async launchAllGame(game: GameInfo): Promise<void> {
    SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
    // 添加到最近游戏列表
    await this.gameManager.addToRecentGames(game.uri || game.path, game.path, game.engine);
    this.recentGames = this.gameManager.getRecentGames();

    // 启动游戏
    await this.launchGame(game);
  }

  /**
   * 删除最近游戏
   */
  private async removeRecentGame(game: GameInfo): Promise<void> {
    await this.gameManager.removeFromRecentGames(game.uri);
    this.recentGames = this.gameManager.getRecentGames();
  }

  /**
   * 显示清除所有最近游戏的确认对话框
   */
  private showClearRecentGamesDialog(): void {
    this.clearRecentDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: this.themeColors,
        title: I18n.t('clear_history'),
        message: I18n.t('clear_history_confirm'),
        titleIcon: CupertinoIcons.trash,
        titleIconColor: TEXT_DANGER,
        cancelText: I18n.t('cancel'),
        confirmText: I18n.t('clear_history_ok'),
        confirmTextColor: TEXT_DANGER,
        confirmIcon: CupertinoIcons.trash,
        confirmIconColor: TEXT_DANGER,
        onConfirm: async () => {
          await this.clearAllRecentGames();
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.6)',
      backgroundBlurStyle: BlurStyle.Regular,
    });
    this.clearRecentDialogController.open();
  }

  /**
   * 显示如何获取游戏的说明对话框
   * 参考 PPSSPP 的 HowToGetGamesScreen 实现
   */
  private showHowToGetGamesDialog(): void {
    SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
    this.howToGetGamesDialogController = new CustomDialogController({
      builder: HowToGetGamesDialog({ themeColors: this.themeColors }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.6)',
      backgroundBlurStyle: BlurStyle.Regular
    });
    this.howToGetGamesDialogController.open();
  }

  /**
   * 显示上传对话框
   * 参考 PPSSPP 的 UploadScreen 实现
   */
  private showUploadDialog(): void {
    SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
    const downloadDir = this.downloadDirManager.getDownloadDirPath();
    if (!downloadDir) {
      hilog.warn(DOMAIN, TAG, 'Download directory not initialized');
      return;
    }

    this.uploadDialogController = new CustomDialogController({
      builder: UploadDialog({
        themeColors: this.themeColors,
        uploadPath: downloadDir,
        onClose: () => {
          // 关闭对话框后刷新游戏列表
          this.scanAllGames();
        }
      }),
      autoCancel: false,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.6)',
      backgroundBlurStyle: BlurStyle.Regular
    });
    this.uploadDialogController.open();
  }

  /**
   * 清除所有最近游戏记录
   */
  private async clearAllRecentGames(): Promise<void> {
    await this.gameManager.clearRecentGames();
    this.recentGames = [];
    hilog.info(DOMAIN, TAG, 'All recent games cleared');
  }

  /**
   * 导航到设置页面
   */
  private navigateToSettings(): void {
    SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
    router.pushUrl({
      url: 'pages/Settings'
    }).catch((error: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to navigate to Settings: %{public}s', error.message);
    });
  }

  /**
   * 启动固件 (不加载 ROM)
   * 对齐 Android: RomListActivity -> EmulatorActivity.getFirmwareEmulatorActivityIntent
   * @param consoleType 0=DS, 1=DSi
   */
  private launchFirmware(consoleType: number): void {
    if (!this.isInitialized) {
      this.initError = I18n.t('init_not_ready_short');
      return;
    }
    SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
    router.pushUrl({
      url: 'pages/GameView',
      params: {
        bootFirmware: true,
        firmwareConsoleType: consoleType
      }
    }).catch((error: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to navigate to GameView for firmware: %{public}s', error.message);
    });
  }

  /**
   * 获取固件启动下拉菜单项
   * 对齐 Android: rom_list_menu.xml 中 action_boot_firmware 的 DS/DSi 子菜单
   * 菜单值对齐原版: "DS" / "DSi (Experimental)"
   * 增加 ready 指标：固件文件校验通过显示 ✅，否则显示 ⚠️
   */
  private getFirmwareMenuItems(): MenuElement[] {
    const dsStatus = this.dsFirmwareReady ? '✅' : '⚠️';
    const dsiStatus = this.dsiFirmwareReady ? '✅' : '⚠️';
    return [
      {
        value: `DS  ${dsStatus}`,
        action: () => {
          SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
          this.launchFirmware(0);
        }
      },
      {
        value: `DSi (Experimental)  ${dsiStatus}`,
        action: () => {
          SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
          this.launchFirmware(1);
        }
      }
    ];
  }

  /**
   * 导航到单个游戏配置页面
   * 对齐 Android: RomListFragment.onRomConfigClicked -> RomDetailsActivity
   */
  private navigateToGameConfig(game: GameInfo): void {
    router.pushUrl({
      url: 'pages/settings/GameConfigSettings',
      params: {
        romPath: game.path,
        gameName: this.getDisplayName(game),
        originalRomName: game.gameName || game.name,
        isDsiWareTitle: game.isDsiWareTitle ?? false
      }
    }).catch((error: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to navigate to GameConfig: %{public}s', error.message);
    });
  }

  /**
   * 获取简化的目录显示路径
   * 将 /storage/Users/currentUser/Download/xxx 简化为 ~/Download/xxx
   */
  private getDisplayPath(): string {
    const fullPath = this.downloadDirManager.getDownloadDirPath();
    if (!fullPath) return '';

    // 匹配 /storage/Users/xxx/Download/ 或直接 /Download/
    const downloadMatch = fullPath.match(/\/storage\/Users\/[^/]+\/(.+)/);
    if (downloadMatch) {
      return '~/' + downloadMatch[1];
    }

    // 备用：提取 Download/xxx 部分
    const downloadIndex = fullPath.indexOf('/Download/');
    if (downloadIndex >= 0) {
      return '~' + fullPath.substring(downloadIndex);
    }

    return fullPath;
  }

  /**
   * 打开游戏目录
   * 优先尝试使用系统文件管理器，失败时回退到 DocumentViewPicker
   */
  private async openGameDirectory(): Promise<void> {
    SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
    const dirUri = this.downloadDirManager.getDownloadDirUri();
    const dirPath = this.downloadDirManager.getDownloadDirPath();

    if (!dirUri && !dirPath) {
      hilog.warn(DOMAIN, TAG, 'Download directory not initialized');
      return;
    }

    try {
      hilog.info(DOMAIN, TAG, 'Opening directory: uri=%{public}s, path=%{public}s', dirUri, dirPath);

      // 优先使用 URI，如果没有则使用路径
      let result: OpenFolderResult;
      if (dirUri) {
        result = await this.fileManagerHelper.openFolder(this.context, dirUri);
      } else {
        result = await this.fileManagerHelper.openFolderByPath(this.context, dirPath);
      }

      if (result.success) {
        hilog.info(DOMAIN, TAG, 'Successfully opened directory picker');
        // 如果用户选择了文件，直接启动游戏
        if (result.selectedUri) {
          hilog.info(DOMAIN, TAG, 'User selected file: %{public}s', result.selectedUri);
          await this.persistAndLaunchGame(result.selectedUri);
        }
      } else {
        hilog.warn(DOMAIN, TAG, 'Failed to open directory: %{public}s', result.message);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open directory: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 构建游戏列表项 — NDS 卡带风格
   * 模拟真实 NDS 卡带横向插入卡槽的效果
   */
  @Builder
  GameListItem(game: GameInfo, showDelete: boolean = false, onDelete?: () => void,
    showConfig: boolean = false, onConfig?: () => void) {
    NdsCartridgeListItem({
      game: game,
      gameIcon: this.gameIcons.get(game.path),
      displayName: this.getDisplayName(game),
      iconInterpolation: this.getIconInterpolation(),
      showDelete: showDelete,
      showConfig: showConfig,
      onDelete: onDelete,
      onConfig: onConfig,
      shellColor: this.getCartridgeColors(game.isDsiWareTitle ?? false).shellColor,
      slotBg: this.getCartridgeColors(game.isDsiWareTitle ?? false).slotBg,
      highlight: this.getCartridgeColors(game.isDsiWareTitle ?? false).highlight,
      shadowEdge: this.getCartridgeColors(game.isDsiWareTitle ?? false).shadowEdge,
      borderRight: this.getCartridgeColors(game.isDsiWareTitle ?? false).borderRight,
      accentColor: this.getCartridgeColors(game.isDsiWareTitle ?? false).accentColor,
      accentBg: this.getCartridgeColors(game.isDsiWareTitle ?? false).accentBg,
    })
  }

  /**
   * 构建游戏网格项 — NDS 卡带正面视图风格
   * 模拟真实 NDS 卡带的外形（缺角、标签贴纸、金手指触点）
   */
  @Builder
  GameGridItem(game: GameInfo) {
    NdsCartridgeGridItem({
      game: game,
      gameIcon: this.gameIcons.get(game.path),
      displayName: this.getDisplayName(game),
      iconInterpolation: this.getIconInterpolation(),
      shellColor: this.getCartridgeColors(game.isDsiWareTitle ?? false).shellColor,
      slotBg: this.getCartridgeColors(game.isDsiWareTitle ?? false).slotBg,
      highlight: this.getCartridgeColors(game.isDsiWareTitle ?? false).highlight,
      shadowEdge: this.getCartridgeColors(game.isDsiWareTitle ?? false).shadowEdge,
      borderRight: this.getCartridgeColors(game.isDsiWareTitle ?? false).borderRight,
      contactArea: this.getCartridgeColors(game.isDsiWareTitle ?? false).contactArea,
      accentColor: this.getCartridgeColors(game.isDsiWareTitle ?? false).accentColor,
      accentBgStrong: this.getCartridgeColors(game.isDsiWareTitle ?? false).accentBgStrong,
    })
  }

  /**
   * 构建最近游戏 Tab
   */
  @Builder
  RecentGamesTab() {
    Column() {
      if (this.getFilteredRecentGames().length > 0) {
        if (this.layoutType === 'list') {
          // 列表布局 — 卡带卡槽排列
          List({ space: 6 }) {
            ForEach(this.getFilteredRecentGames(), (game: GameInfo) => {
              ListItem() {
                this.GameListItem(game, true, () => this.removeRecentGame(game))
              }
              .onClick(() => this.launchRecentGame(game))
            }, (game: GameInfo) => `${game.uri || game.path}_${this.gameConfigVersion}_${this.gameIcons.has(game.path)}`)
          }
          .lanes(this.getListLanes(), 6)
          .width('100%')
          .layoutWeight(1)
          .padding({ top: 6, left: 4, right: 4 })
        } else {
          // 网格布局 — 卡带正面陈列
          Grid() {
            ForEach(this.getFilteredRecentGames(), (game: GameInfo) => {
              GridItem() {
                this.GameGridItem(game)
              }
              .onClick(() => this.launchRecentGame(game))
            }, (game: GameInfo) => `${game.uri || game.path}_${this.gameConfigVersion}_${this.gameIcons.has(game.path)}`)
          }
          .columnsTemplate(this.getGridColumns())
          .columnsGap(10)
          .rowsGap(12)
          .width('100%')
          .layoutWeight(1)
          .padding({ top: 10, left: 8, right: 8 })
        }

        // 底部按钮区域
        Row() {
          // 选择 ROM 按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.plus)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_MD)
                .fontColor('#FFFFFF')
                .margin({ right: 8 })
              Text(this.isLoading ? I18n.t('loading') : I18n.t('load_game'))
                .fontSize(FONT_SIZE_BODY)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .layoutWeight(1)
          .height(BUTTON_HEIGHT_LG)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(this.isInitialized ? BUTTON_BG_PRIMARY : 'rgba(128, 128, 128, 0.3)')
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .enabled(this.isInitialized && !this.isLoading)
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.selectRomFile();
          })

          // 清除历史记录按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.trash)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_MD)
                .fontColor(TEXT_SECONDARY)
                .margin({ right: 6 })
              Text(I18n.t('clear_history'))
                .fontSize(FONT_SIZE_SETTING_DESC)
                .fontColor(TEXT_SECONDARY)
            }
          }
          .width(120)
          .height(BUTTON_HEIGHT_LG)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_SECONDARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .margin({ left: 10 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.showClearRecentGamesDialog();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      } else if (this.searchQuery.length > 0 && this.recentGames.length > 0) {
        // 搜索无结果
        Column() {
          Text(CupertinoIcons.search)
            .fontFamily('CupertinoIcons')
            .fontSize(48)
            .fontColor('rgba(255, 255, 255, 0.4)')
            .margin({ bottom: 16 })

          Text(I18n.tf1('no_search_results', 'query', this.searchQuery))
            .fontSize(FONT_SIZE_BODY)
            .fontColor('rgba(255, 255, 255, 0.6)')
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // 空状态 — NDS 空卡槽
        Column() {
          NdsEmptySlot({
            title: I18n.t('no_recent_games'),
            subtitle: I18n.t('tap_load_game'),
            themeColors: this.themeColors
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)

        // 选择 ROM 按钮（使用主题强调色）
        Button({ type: ButtonType.Normal }) {
          Row() {
            Text(CupertinoIcons.plus)
              .fontFamily('CupertinoIcons')
              .fontSize(BUTTON_ICON_MD)
              .fontColor('#FFFFFF')
              .margin({ right: 10 })
            Text(this.isLoading ? I18n.t('loading') : I18n.t('load_game'))
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .width('90%')
        .height(50)
        .borderRadius(DSI_BUTTON_RADIUS)
        .backgroundColor(this.isInitialized ? BUTTON_BG_PRIMARY : 'rgba(128, 128, 128, 0.3)')
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .enabled(this.isInitialized && !this.isLoading)
        .margin({ top: 16, bottom: 16 })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.selectRomFile();
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 构建所有游戏 Tab
   */
  @Builder
  AllGamesTab() {
    Column() {
      if (!this.downloadDirInitialized) {
        // 未初始化下载目录
        Column() {
          Text(CupertinoIcons.folder)
            .fontFamily('CupertinoIcons')
            .fontSize(48)
            .fontColor('rgba(255, 255, 255, 0.6)')
            .margin({ bottom: 16 })

          Text(I18n.t('need_init_dir'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor('#FFFFFF')
            .margin({ bottom: 8 })

          Text(I18n.t('init_dir_desc'))
            .fontSize(14)
            .fontColor('rgba(255, 255, 255, 0.7)')
            .margin({ bottom: 24 })

          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.folder_open)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_MD)
                .fontColor('#FFFFFF')
                .margin({ right: 8 })
              Text(this.isLoading ? I18n.t('initializing') : I18n.t('init_dir_button'))
                .fontSize(FONT_SIZE_BODY)
                .fontColor('#FFFFFF')
            }
          }
          .width('80%')
          .height(BUTTON_HEIGHT_LG)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_PRIMARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .enabled(!this.isLoading)
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
            this.initDownloadDir();
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.isScanning) {
        // 扫描中 — DS 卡带读取风格
        Column() {
          // 模拟卡带读取中的指示灯闪烁
          Row({ space: 6 }) {
            ForEach([0, 1, 2, 3, 4], (i: number) => {
              Column()
                .width(8)
                .height(8)
                .borderRadius(4)
                .backgroundColor('#B8860B')
                .opacity(0.3 + (i * 0.15))
            })
          }
          .margin({ bottom: 12 })

          LoadingProgress()
            .width(36)
            .height(36)
            .color('#B8860B')

          Text(I18n.t('scanning_games'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor('rgba(255, 255, 255, 0.7)')
            .margin({ top: 12 })

          Text('READING...')
            .fontSize(10)
            .fontColor('rgba(255, 255, 255, 0.4)')
            .fontFamily('monospace')
            .letterSpacing(2)
            .margin({ top: 4 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.getFilteredAllGames().length > 0) {
        // 目录信息栏
        Row() {
          Column() {
            Text(I18n.t('game_dir'))
              .fontSize(FONT_SIZE_MIN)
              .fontColor('rgba(255, 255, 255, 0.5)')

            Text(this.getDisplayPath())
              .fontSize(13)
              .fontColor('rgba(255, 255, 255, 0.8)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.folder_open)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_SM)
                .fontColor(TEXT_SECONDARY)
                .margin({ right: 4 })
              Text(I18n.t('open_dir'))
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_SECONDARY)
            }
          }
          .height(BUTTON_HEIGHT_SM)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_SECONDARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .padding({ left: 12, right: 12 })
          .onClick(() => this.openGameDirectory())
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .backgroundColor('rgba(0, 0, 0, 0.15)')

        // 排序控制栏 - 对齐 Android SortingMode
        Row() {
          Text(I18n.tf1('game_count_fmt', 'count', this.getFilteredAllGames().length))
            .fontSize(FONT_SIZE_MIN)
            .fontColor('rgba(255, 255, 255, 0.5)')

          Blank()

          // 升降序切换
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.arrow_up_arrow_down)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_SM)
                .fontColor(TEXT_SECONDARY)
                .margin({ right: 4 })
              Text(this.sortAscending ? 'A→Z' : 'Z→A')
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_SECONDARY)
            }
          }
          .height(28)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor('rgba(255, 255, 255, 0.12)')
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .padding({ left: 8, right: 8 })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.sortAscending = !this.sortAscending;
          })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })

        // 游戏列表
        if (this.layoutType === 'list') {
          // 列表布局 — 卡带卡槽排列
          List({ space: 6 }) {
            ForEach(this.getFilteredAllGames(), (game: GameInfo) => {
              ListItem() {
                this.GameListItem(game, false, undefined, true, () => this.navigateToGameConfig(game))
              }
              .onClick(() => this.launchAllGame(game))
            }, (game: GameInfo) => `${game.path}_${this.gameConfigVersion}_${this.gameIcons.has(game.path)}`)
          }
          .lanes(this.getListLanes(), 6)
          .width('100%')
          .layoutWeight(1)
          .padding({ top: 6, left: 4, right: 4 })
        } else {
          // 网格布局 — 卡带正面陈列
          Grid() {
            ForEach(this.getFilteredAllGames(), (game: GameInfo) => {
              GridItem() {
                this.GameGridItem(game)
              }
              .onClick(() => this.launchAllGame(game))
            }, (game: GameInfo) => `${game.path}_${this.gameConfigVersion}_${this.gameIcons.has(game.path)}`)
          }
          .columnsTemplate(this.getGridColumns())
          .columnsGap(10)
          .rowsGap(12)
          .width('100%')
          .layoutWeight(1)
          .padding({ top: 10, left: 8, right: 8 })
        }

        // 底部按钮区域
        Row() {
          // 刷新按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.arrow_clockwise)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_MD)
                .fontColor('#FFFFFF')
                .margin({ right: 8 })
              Text(I18n.t('refresh'))
                .fontSize(FONT_SIZE_BODY)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .layoutWeight(1)
          .height(BUTTON_HEIGHT_LG)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_PRIMARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
            this.scanAllGames();
          })

          // 上传按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.arrow_up_circle)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_MD)
                .fontColor('#FFFFFF')
                .margin({ right: 6 })
              Text(I18n.t('upload'))
                .fontSize(FONT_SIZE_BODY)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .layoutWeight(1)
          .height(BUTTON_HEIGHT_LG)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_PRIMARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .margin({ left: 10 })
          .onClick(() => this.showUploadDialog())

          // 如何获取游戏按钮
          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.question_circle)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_MD)
                .fontColor(TEXT_SECONDARY)
            }
          }
          .width(BUTTON_HEIGHT_LG)
          .height(BUTTON_HEIGHT_LG)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_SECONDARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .margin({ left: 10 })
          .onClick(() => this.showHowToGetGamesDialog())
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      } else if (this.searchQuery.length > 0 && this.allGames.length > 0) {
        // 搜索无结果
        Column() {
          Text(CupertinoIcons.search)
            .fontFamily('CupertinoIcons')
            .fontSize(48)
            .fontColor('rgba(255, 255, 255, 0.4)')
            .margin({ bottom: 16 })

          Text(I18n.tf1('no_search_results', 'query', this.searchQuery))
            .fontSize(FONT_SIZE_BODY)
            .fontColor('rgba(255, 255, 255, 0.6)')
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        // 空状态 - 顶部目录信息栏
        Row() {
          Column() {
            Text(I18n.t('game_dir'))
              .fontSize(FONT_SIZE_MIN)
              .fontColor('rgba(255, 255, 255, 0.5)')

            Text(this.getDisplayPath())
              .fontSize(13)
              .fontColor('rgba(255, 255, 255, 0.8)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Button({ type: ButtonType.Normal }) {
            Row() {
              Text(CupertinoIcons.folder_open)
                .fontFamily('CupertinoIcons')
                .fontSize(BUTTON_ICON_SM)
                .fontColor(TEXT_SECONDARY)
                .margin({ right: 4 })
              Text(I18n.t('open_dir'))
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_SECONDARY)
            }
          }
          .height(BUTTON_HEIGHT_SM)
          .borderRadius(DSI_BUTTON_RADIUS)
          .backgroundColor(BUTTON_BG_SECONDARY)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .padding({ left: 12, right: 12 })
          .onClick(() => this.openGameDirectory())
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .backgroundColor('rgba(0, 0, 0, 0.15)')

        // 空状态提示 — NDS 空卡槽
        Column() {
          NdsEmptySlot({
            title: I18n.t('game_dir_empty'),
            subtitle: I18n.t('upload_hint'),
            themeColors: this.themeColors
          })

          Row() {
            Button({ type: ButtonType.Normal }) {
              Row() {
                Text(CupertinoIcons.arrow_clockwise)
                  .fontFamily('CupertinoIcons')
                  .fontSize(BUTTON_ICON_SM)
                  .fontColor('#FFFFFF')
                  .margin({ right: 6 })
                Text(I18n.t('refresh'))
                  .fontSize(FONT_SIZE_SETTING_DESC)
                  .fontColor('#FFFFFF')
              }
            }
            .layoutWeight(1)
            .height(BUTTON_HEIGHT_MD)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor(BUTTON_BG_PRIMARY)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              this.scanAllGames();
            })

            // 上传按钮
            Button({ type: ButtonType.Normal }) {
              Row() {
                Text(CupertinoIcons.arrow_up_circle)
                  .fontFamily('CupertinoIcons')
                  .fontSize(BUTTON_ICON_SM)
                  .fontColor('#FFFFFF')
                  .margin({ right: 6 })
                Text(I18n.t('upload'))
                  .fontSize(FONT_SIZE_SETTING_DESC)
                  .fontColor('#FFFFFF')
              }
            }
            .layoutWeight(1)
            .height(BUTTON_HEIGHT_MD)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor(BUTTON_BG_PRIMARY)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .margin({ left: 10 })
            .onClick(() => this.showUploadDialog())

            // 如何获取游戏按钮
            Button({ type: ButtonType.Normal }) {
              Row() {
                Text(CupertinoIcons.question_circle)
                  .fontFamily('CupertinoIcons')
                  .fontSize(BUTTON_ICON_MD)
                  .fontColor(TEXT_SECONDARY)
              }
            }
            .width(BUTTON_HEIGHT_MD)
            .height(BUTTON_HEIGHT_MD)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor(BUTTON_BG_SECONDARY)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .margin({ left: 10 })
            .onClick(() => this.showHowToGetGamesDialog())
          }
          .width('90%')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
  }

  build() {
    // 使用 Stack 布局将 WaveBackground 作为背景层
    // Requirements: 5.1, 5.2, 7.2 - WaveBackground 作为背景层，主内容在上层
    Stack() {
      // 波浪背景动画层（最底层）
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      // 主内容层（透明背景，让底层渐变可见）
      Column() {
        // 标题栏（半透明背景）
        // 对齐 Android RomListActivity toolbar: Logo + SearchView + 布局切换 + 设置
        if (this.isSearchMode) {
          // 搜索模式：显示搜索输入框（对齐 Android SearchView 展开状态）
          Row() {
            // 返回按钮 — DSi 触摸按钮风格
            Button({ type: ButtonType.Normal }) {
              Text(CupertinoIcons.back)
                .fontFamily('CupertinoIcons')
                .fontSize(ICON_SIZE_DIALOG_TITLE)
                .fontColor('#FFFFFF')
            }
            .width(38)
            .height(34)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.BACK);
              this.isSearchMode = false;
              this.searchQuery = '';
            })

            // 搜索输入框
            TextInput({ placeholder: I18n.t('search_games'), text: this.searchQuery })
              .layoutWeight(1)
              .height(40)
              .fontSize(INPUT_FONT_SIZE)
              .fontColor('#FFFFFF')
              .placeholderColor(TEXT_DISABLED)
              .placeholderFont({ size: INPUT_FONT_SIZE })
              .backgroundColor('rgba(255, 255, 255, 0.15)')
              .borderRadius(BUTTON_RADIUS_PILL)
              .padding({ left: 16, right: 16 })
              .margin({ left: 8, right: 8 })
              .onChange((value: string) => {
                this.searchQuery = value;
              })
              .defaultFocus(true)
              .id('searchInput')
              .onAppear(() => {
                focusControl.requestFocus('searchInput');
              })

            // 清除按钮（仅在有输入时显示）— DSi 风格
            if (this.searchQuery.length > 0) {
              Button({ type: ButtonType.Normal }) {
                Text(CupertinoIcons.xmark)
                  .fontFamily('CupertinoIcons')
                  .fontSize(14)
                  .fontColor('#FFFFFF')
              }
              .width(34)
              .height(30)
              .borderRadius(DSI_BUTTON_RADIUS)
              .backgroundColor('rgba(255, 255, 255, 0.12)')
              .border({
                width: 1,
                color: {
                  top: DSI_BORDER_TOP,
                  bottom: DSI_BORDER_BOTTOM,
                  left: DSI_BORDER_LEFT,
                  right: DSI_BORDER_RIGHT
                }
              })
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.BACK);
                this.searchQuery = '';
              })
            }
          }
          .width('100%')
          .height(60)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .backgroundColor('rgba(0, 0, 0, 0.15)')
          .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ x: 50 })).animation({ duration: 250, curve: Curve.EaseOut }))
        } else {
          // 正常模式：Logo + 搜索 + 布局切换 + 设置
          Row() {
            // 左侧：Logo + 应用信息（点击进入关于页面）
            Row() {
              // Logo 图标（使用前景色图片）
              Image($r('app.media.foreground'))
                .width(48)
                .height(48)
                .objectFit(ImageFit.Contain)

              // 应用名称和版本号
              Column() {
                // 应用名称
                Text($r('app.string.app_name'))
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#FFFFFF')

                // 版本号
                Text($r('app.string.app_version'))
                  .fontSize(11)
                  .fontColor('rgba(255, 255, 255, 0.6)')
                  .fontFamily('monospace')
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 6 })
            }
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              router.pushUrl({ url: 'pages/settings/AboutSettings' }).catch((err: Error) => {
                hilog.error(DOMAIN, TAG, 'Failed to navigate to About: %{public}s', err.message);
              });
            })

            Blank()

            // DSi 触摸按钮风格 — 圆角矩形 + 立体感边框
            // 搜索按钮
            Button({ type: ButtonType.Normal }) {
              Text('🔍')
                .fontSize(ICON_SIZE_DIALOG_TITLE)
            }
            .width(38)
            .height(34)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .margin({ right: 8 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.isSearchMode = true;
            })

            // 启动固件按钮
            Button({ type: ButtonType.Normal }) {
              Text('📲')
                .fontSize(ICON_SIZE_DIALOG_TITLE)
            }
            .width(38)
            .height(34)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .margin({ right: 8 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            })
            .bindMenu(this.getFirmwareMenuItems(), {
              title: I18n.t('launch_firmware'),
              placement: Placement.BottomRight,
              backgroundColor: this.themeColors.gradientEnd,
              backgroundBlurStyle: BlurStyle.Regular
            })

            // 设置按钮
            Button({ type: ButtonType.Normal }) {
              Text('⚙️')
                .fontSize(ICON_SIZE_DIALOG_TITLE)
            }
            .width(38)
            .height(34)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .onClick(() => this.navigateToSettings())
          }
          .width('100%')
          .height(60)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .backgroundColor('rgba(0, 0, 0, 0.15)')
          .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))
        }

        // 错误提示
        if (this.initError) {
          Row() {
            Text(this.initError)
              .fontSize(14)
              .fontColor('#FF4444')
              .layoutWeight(1)

            Text('✕')
              .fontSize(16)
              .fontColor('#FF4444')
              .padding(4)
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.BACK);
                this.initError = '';
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .backgroundColor('rgba(255, 238, 238, 0.9)')
          .borderRadius(DSI_BUTTON_RADIUS)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .alignItems(VerticalAlign.Center)
        }

        // Tab 栏
        Tabs({ barPosition: BarPosition.Start, index: this.currentTabIndex }) {
          TabContent() {
            this.RecentGamesTab()
          }
          .tabBar(this.TabBarBuilder(CupertinoIcons.clock, I18n.t('recent_games_tab'), 0))

          TabContent() {
            this.AllGamesTab()
          }
          .tabBar(this.TabBarBuilder(CupertinoIcons.game_controller, I18n.t('all_games_tab'), 1))
        }
        .layoutWeight(1)
        .barMode(BarMode.Fixed)
        .barBackgroundColor('rgba(0, 0, 0, 0.25)')
        .onChange((index: number) => {
          if (index !== this.currentTabIndex) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
          }
          this.currentTabIndex = index;
        })


      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }

  /**
   * Tab 栏 - 对齐 GameConfigSettings 配置/成就 样式
   * 图标 + 文字横排，底部白色下划线指示选中态
   */
  @Builder
  TabBarBuilder(icon: string, title: string, index: number) {
    Column() {
      Row() {
        Text(icon)
          .fontFamily('CupertinoIcons')
          .fontSize(18)
          .fontColor(this.currentTabIndex === index ? '#FFFFFF' : 'rgba(255, 255, 255, 0.7)')
          .margin({ right: 6 })

        Text(title)
          .fontSize(FONT_SIZE_BODY)
          .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.currentTabIndex === index ? '#FFFFFF' : 'rgba(255, 255, 255, 0.7)')
      }
      .justifyContent(FlexAlign.Center)
      .padding({ bottom: 8 })
      .border({
        width: { bottom: 2 },
        color: { bottom: this.currentTabIndex === index ? '#FFFFFF' : 'transparent' }
      })
    }
    .justifyContent(FlexAlign.Center)
    .height('100%')
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}

/**
 * 如何获取游戏说明对话框
 * 参考 PPSSPP 的 HowToGetGamesScreen 实现
 */
@CustomDialog
struct HowToGetGamesDialog {
  controller: CustomDialogController;
  themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  build() {
    Column() {
      // 标题
      Row() {
        Text(CupertinoIcons.question_circle)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_TITLE)
          .fontColor(TEXT_PRIMARY)

        Text(I18n.t('how_to_get_games'))
          .fontSize(FONT_SIZE_DIALOG_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)
          .margin({ left: 10 })
      }
      .justifyContent(FlexAlign.Center)
      .width('100%')
      .margin({ bottom: 20 })

      // 可滚动内容区域
      Scroll() {
        Column() {
          // Section 1: 什么是 NDS 游戏？
          Text(I18n.t('what_is_nds'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .width('100%')
            .margin({ bottom: 10 })

          Text(I18n.t('nds_desc'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(24)
            .width('100%')
            .margin({ bottom: 20 })

          // Section 2: 游戏文件格式
          Text(I18n.t('game_file_formats'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .width('100%')
            .margin({ bottom: 10 })

          Text(I18n.t('nds_file_desc'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('gba_file_desc'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('zip_file_desc'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')
            .margin({ bottom: 20 })

          // Section 3: 如何获取游戏文件？
          Text(I18n.t('how_to_get_files'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .width('100%')
            .margin({ bottom: 10 })

          Text(I18n.t('dump_cartridge'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('buy_digital'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')
            .margin({ bottom: 20 })

          // Section 4: 如何导入游戏？
          Text(I18n.t('how_to_import'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .width('100%')
            .margin({ bottom: 10 })

          Text(I18n.t('import_from_storage'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('copy_to_dir'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('first_run_hint'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_DISABLED)
            .fontStyle(FontStyle.Italic)
            .lineHeight(22)
            .width('100%')
            .margin({ top: 8, bottom: 20 })

          // Section 5: 重要提示
          Text(I18n.t('important_notice'))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FF9800')
            .width('100%')
            .margin({ bottom: 10 })

          Text(I18n.t('legal_games_only'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('no_piracy'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')

          Text(I18n.t('support_devs'))
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
            .lineHeight(26)
            .width('100%')
            .margin({ bottom: 12 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)

      // 关闭按钮
      Row() {
        Text(CupertinoIcons.back)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_BUTTON)
          .fontColor(TEXT_PRIMARY)
          .width(24)
          .textAlign(TextAlign.Center)

        Text(I18n.t('i_understand'))
          .fontSize(FONT_SIZE_BODY)
          .fontWeight(FontWeight.Medium)
          .fontColor(TEXT_PRIMARY)
          .margin({ left: 6 })
      }
      .width('100%')
      .height(44)
      .justifyContent(FlexAlign.Center)
      .backgroundColor('rgba(0, 0, 0, 0.25)')
      .borderRadius(DSI_BUTTON_RADIUS)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .margin({ top: 16 })
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.BACK);
        this.controller.close();
      })
    }
    .width('90%')
    .height('70%')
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
}

/**
 * 上传对话框
 * 参考 PPSSPP 的 UploadScreen 实现
 * 启动 Web 服务器，显示访问地址供用户通过浏览器上传文件
 */
@CustomDialog
struct UploadDialog {
  controller: CustomDialogController;
  themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };
  uploadPath: string = '';
  onClose: () => void = () => {};

  @State serverStatus: ServerStatus = ServerStatus.STOPPED;
  @State serverIp: string = '';
  @State serverPort: number = 8080;
  @State errorMessage: string = '';
  @State copied: boolean = false;

  private uploadServer: WebUploadServer = WebUploadServer.getInstance();
  private statusListener: ((info: ServerInfo) => void) | null = null;
  private uploadCompleteListener: ((filename: string, size: number) => void) | null = null;

  /** 将 hex 颜色转为数字 */
  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  aboutToAppear(): void {
    this.statusListener = (info: ServerInfo) => {
      this.serverStatus = info.status;
      this.serverIp = info.localIp;
      this.serverPort = info.port;
    };
    this.uploadServer.addStatusListener(this.statusListener);

    // 添加上传完成监听器，参考 PPSSPP 的 g_OSD.Show() 实现
    this.uploadCompleteListener = (filename: string, size: number) => {
      // 格式化文件大小
      const formatSize = (bytes: number): string => {
        if (bytes < 1024) return `${bytes} B`;
        if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
        return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
      };
      // 显示 toast 提示
      promptAction.showToast({
        message: I18n.tf2('file_transfer_done', 'name', filename, 'size', formatSize(size)),
        duration: 2000
      });
    };
    this.uploadServer.addUploadCompleteListener(this.uploadCompleteListener);

    this.startServer();
  }

  aboutToDisappear(): void {
    if (this.statusListener) {
      this.uploadServer.removeStatusListener(this.statusListener);
      this.statusListener = null;
    }
    if (this.uploadCompleteListener) {
      this.uploadServer.removeUploadCompleteListener(this.uploadCompleteListener);
      this.uploadCompleteListener = null;
    }
    this.stopServer();
  }

  private async startServer(): Promise<void> {
    this.errorMessage = '';
    const success = await this.uploadServer.start(this.uploadPath, 8080);
    if (!success) {
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.errorMessage = I18n.t('server_start_failed');
    }
  }

  private async stopServer(): Promise<void> {
    await this.uploadServer.stop();
  }

  private getServerUrl(): string {
    if (this.serverIp && this.serverPort) {
      return `http://${this.serverIp}:${this.serverPort}/upload`;
    }
    return '';
  }

  private getDisplayPath(): string {
    if (!this.uploadPath) return '';
    const match = this.uploadPath.match(/\/storage\/Users\/[^/]+\/(.+)/);
    if (match) return '~/' + match[1];
    const idx = this.uploadPath.indexOf('/Download/');
    if (idx >= 0) return '~' + this.uploadPath.substring(idx);
    return this.uploadPath;
  }

  private copyToClipboard(): void {
    const url = this.getServerUrl();
    if (url) {
      // 使用系统剪贴板
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
      pasteboard.getSystemPasteboard().setData(pasteData).then(() => {
        this.copied = true;
        setTimeout(() => { this.copied = false; }, 2000);
      });
    }
  }

  build() {
    Column() {
      // 标题栏：图标 + 标题 + 关闭按钮
      Row() {
        Text(CupertinoIcons.arrow_up_circle)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_TITLE)
          .fontColor(TEXT_PRIMARY)
        
        Text(I18n.t('upload_file'))
          .fontSize(FONT_SIZE_DIALOG_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)
          .margin({ left: 8 })
        
        Blank()
        
        Button({ type: ButtonType.Normal }) {
          Text(CupertinoIcons.xmark)
            .fontFamily('CupertinoIcons')
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
        }
        .width(32)
        .height(32)
        .borderRadius(DSI_BUTTON_RADIUS)
        .backgroundColor(TITLE_BAR_BUTTON_BG)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.BACK);
          this.onClose();
          this.controller.close();
        })
      }
      .width('100%')
      .margin({ bottom: 16 })

      // 目标目录：icon + 文本
      Row() {
        Text(CupertinoIcons.folder)
          .fontFamily('CupertinoIcons')
          .fontSize(18)
          .fontColor(TEXT_SECONDARY)
          .margin({ right: 8 })
        Text(this.getDisplayPath())
          .fontSize(FONT_SIZE_BODY)
          .fontColor(TEXT_SECONDARY)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      .margin({ bottom: 16 })

      // 服务器状态
      if (this.serverStatus === ServerStatus.STARTING) {
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(TEXT_PRIMARY)
          Text(I18n.t('server_starting'))
            .fontSize(FONT_SIZE_MIN)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 8 })
        }
        .width('100%')
        .padding(24)
      } else if (this.serverStatus === ServerStatus.RUNNING) {
        Column() {
          // 提示文案：wifi icon + 文本
          Row() {
            Text(CupertinoIcons.wifi)
              .fontFamily('CupertinoIcons')
              .fontSize(18)
              .fontColor(TEXT_SECONDARY)
              .margin({ right: 8 })
            Text(I18n.t('upload_browser_hint'))
              .fontSize(FONT_SIZE_BODY)
              .fontColor(TEXT_SECONDARY)
          }
          .width('100%')
          .margin({ bottom: 12 })

          // URL + 复制按钮
          Row() {
            Text(this.getServerUrl())
              .fontSize(FONT_SIZE_BODY)
              .fontWeight(FontWeight.Medium)
              .fontColor(TEXT_PRIMARY)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            
            Button({ type: ButtonType.Normal }) {
              Text(this.copied ? CupertinoIcons.checkmark : CupertinoIcons.doc_on_doc)
                .fontFamily('CupertinoIcons')
                .fontSize(18)
                .fontColor(this.copied ? TEXT_SUCCESS : TEXT_PRIMARY)
            }
            .width(36)
            .height(36)
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 255, 255, 0.15)')
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .margin({ left: 8 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              this.copyToClipboard();
            })
          }
          .width('100%')
          .padding({ left: 12, right: 8, top: 8, bottom: 8 })
          .backgroundColor('rgba(255, 255, 255, 0.1)')
          .borderRadius(INPUT_BORDER_RADIUS)
        }
        .width('100%')
      } else if (this.errorMessage) {
        Column() {
          Text(CupertinoIcons.exclamationmark_triangle)
            .fontFamily('CupertinoIcons')
            .fontSize(32)
            .fontColor(TEXT_ERROR)
            .margin({ bottom: 8 })
          Text(this.errorMessage)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_ERROR)
            .textAlign(TextAlign.Center)
          
          Button(I18n.t('retry'))
            .type(ButtonType.Normal)
            .height(36)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_PRIMARY)
            .backgroundColor('rgba(255, 255, 255, 0.15)')
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .margin({ top: 12 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              this.startServer();
            })
        }
        .width('100%')
        .padding(16)
      }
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
}
