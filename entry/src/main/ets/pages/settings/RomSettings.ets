/**
 * melonDS HarmonyOS Port - ROM设置页面
 *
 * 配置ROM文件的搜索目录和缓存选项。
 *
 * Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7
 * - 2.1: THE Settings_Page SHALL display a ROM search directories picker supporting multiple directory selection
 * - 2.2: WHEN the user adds a directory, THE Directory_Picker SHALL request read/write permissions and persist them
 * - 2.3: THE Settings_Page SHALL display a ROM icon filtering selector with options: None, Linear
 * - 2.4: THE Settings_Page SHALL display a max ROM cache size slider with 7 levels
 * - 2.5: WHEN the cache size slider changes, THE Settings_Page SHALL display the corresponding size value
 * - 2.6: THE Settings_Page SHALL display a clear ROM cache button with current cache size shown
 * - 2.7: WHEN the user taps clear cache, THE Settings_Manager SHALL delete all cached ROM files and update the displayed size
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { SliderSettingItem } from '../../components/settings/SliderSettingItem';
import { ButtonSettingItem } from '../../components/settings/ButtonSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { DownloadDirManager } from '../../utils/DownloadDirManager';
import { FileManagerHelper, OpenFolderResult } from '../../utils/FileManagerHelper';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { NdsRomCache } from '../../utils/NdsRomCache';
import {
  ROM_ICON_FILTERING_OPTIONS,
  ROM_CACHE_SIZE_OPTIONS,
  findOptionIndex,
  formatBytes,
  getRomIconFilteringOptions
} from '../../types/SettingsOptions';
import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DANGER,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  BUTTON_HEIGHT_SM,
  BUTTON_BORDER_RADIUS,
  BUTTON_BG_SECONDARY,
  BUTTON_ICON_SM,
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { ConfirmDialog } from '../../components/ConfirmDialog';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RomSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct RomSettings {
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

  // 设置状态
  @State private romSearchDirs: string[] = [];
  @State private romIconFiltering: string = 'none';
  @State private romIconFilteringIndex: number = 0;
  @State private romCacheMaxSize: number = 3; // 默认 1GB (索引3)
  @State private currentCacheSize: number = 0;
  @State private isClearingCache: boolean = false;
  @State private downloadDirPath: string = '';
  @State private downloadDirUri: string = '';

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private downloadDirManager: DownloadDirManager = DownloadDirManager.getInstance();
  private fileManagerHelper: FileManagerHelper = FileManagerHelper.getInstance();
  private romCache: NdsRomCache = NdsRomCache.getInstance();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private cacheChangeListener: (() => void) | null = null;
  private confirmDialogController: CustomDialogController | null = null;

  /**
   * 页面即将显示时恢复滚动位置并加载设置
   * Requirements: 14.7
   */
  async aboutToAppear(): Promise<void> {
    const params = router.getParams() as RouterParams | undefined;
    if (params?.scrollPosition !== undefined) {
      this.scrollPosition = params.scrollPosition;
    }
    hilog.info(DOMAIN, TAG, 'RomSettings page appeared');

    // 初始化主题
    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

    // 初始化 ROM 缓存管理器
    await this.romCache.initialize(this.context);

    // 添加缓存变化监听器
    this.cacheChangeListener = () => {
      this.updateCacheSize();
    };
    this.romCache.addCacheChangeListener(this.cacheChangeListener);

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
    if (this.cacheChangeListener) {
      this.romCache.removeCacheChangeListener(this.cacheChangeListener);
      this.cacheChangeListener = null;
    }
  }

  /**
   * 加载设置值
   */
  private async loadSettings(): Promise<void> {
    try {
      // 加载ROM搜索目录（下载目录）
      // Requirements: 2.1
      this.downloadDirPath = this.downloadDirManager.getDownloadDirPath();
      this.downloadDirUri = this.downloadDirManager.getDownloadDirUri();
      this.romSearchDirs = await this.settingsManager.get<string[]>('rom_search_dirs', []);

      // 加载ROM图标过滤设置
      // Requirements: 2.3
      this.romIconFiltering = await this.settingsManager.get<string>('rom_icon_filtering', 'none');
      this.romIconFilteringIndex = findOptionIndex(ROM_ICON_FILTERING_OPTIONS, this.romIconFiltering);
      if (this.romIconFilteringIndex < 0) this.romIconFilteringIndex = 0;

      // 加载ROM缓存大小设置
      // Requirements: 2.4
      this.romCacheMaxSize = await this.settingsManager.get<number>('rom_cache_max_size', 3);

      // 获取当前缓存大小
      // Requirements: 2.5
      await this.updateCacheSize();

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  /**
   * 更新当前缓存大小显示
   * Requirements: 2.5
   */
  private async updateCacheSize(): Promise<void> {
    try {
      const cacheSize = await this.romCache.getCacheSizeAsync();
      this.currentCacheSize = cacheSize.getBytes();
      hilog.info(DOMAIN, TAG, 'Current cache size: %{public}d bytes', this.currentCacheSize);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to get cache size: %{public}s', (err as Error).message);
      this.currentCacheSize = 0;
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
   * 处理ROM搜索目录变更
   * Requirements: 2.1, 2.2
   */
  private async onRomSearchDirsChange(paths: string[]): Promise<void> {
    this.romSearchDirs = paths;

    await this.settingsManager.set('rom_search_dirs', paths);
    hilog.info(DOMAIN, TAG, 'ROM search directories changed: %{public}d dirs', paths.length);
  }

  /**
   * 获取简化的目录显示路径
   * 将 /storage/Users/currentUser/Download/xxx 简化为 ~/Download/xxx
   */
  private getDisplayPath(): string {
    if (!this.downloadDirPath) return I18n.t('not_set');

    // 匹配 /storage/Users/xxx/Download/ 或直接 /Download/
    const downloadMatch = this.downloadDirPath.match(/\/storage\/Users\/[^/]+\/(.+)/);
    if (downloadMatch) {
      return '~/' + downloadMatch[1];
    }

    // 备用：提取 Download/xxx 部分
    const downloadIndex = this.downloadDirPath.indexOf('/Download/');
    if (downloadIndex >= 0) {
      return '~' + this.downloadDirPath.substring(downloadIndex);
    }

    return this.downloadDirPath;
  }

  /**
   * 打开ROM搜索目录
   * 使用 DocumentViewPicker 打开目录
   */
  private async openRomDirectory(): Promise<void> {
    if (!this.downloadDirUri && !this.downloadDirPath) {
      hilog.warn(DOMAIN, TAG, 'Download directory not initialized');
      promptAction.showToast({
        message: I18n.t('rom_dir_not_set_toast'),
        duration: 2000
      });
      return;
    }

    try {
      hilog.info(DOMAIN, TAG, 'Opening ROM directory: uri=%{public}s, path=%{public}s',
        this.downloadDirUri, this.downloadDirPath);

      let result: OpenFolderResult;
      if (this.downloadDirUri) {
        result = await this.fileManagerHelper.openFolder(this.context, this.downloadDirUri,
          ['.nds', '.NDS', '.dsi', '.DSI', '.ids', '.IDS', '.zip', '.ZIP', '.7z', '.7Z']);
      } else {
        result = await this.fileManagerHelper.openFolderByPath(this.context, this.downloadDirPath);
      }

      if (result.success) {
        hilog.info(DOMAIN, TAG, 'Successfully opened ROM directory');
      } else {
        hilog.warn(DOMAIN, TAG, 'Failed to open ROM directory: %{public}s', result.message);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open ROM directory: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 处理ROM图标过滤变更
   * Requirements: 2.3
   */
  private async onRomIconFilteringChange(index: number, value: string | number): Promise<void> {
    const filterValue = value as string;
    this.romIconFilteringIndex = index;
    this.romIconFiltering = filterValue;

    await this.settingsManager.set('rom_icon_filtering', filterValue);
    hilog.info(DOMAIN, TAG, 'ROM icon filtering changed to: %{public}s', filterValue);
  }

  /**
   * 处理ROM缓存大小变更
   * Requirements: 2.4, 2.5
   */
  private async onRomCacheSizeChange(value: number): Promise<void> {
    this.romCacheMaxSize = value;

    await this.settingsManager.set('rom_cache_max_size', value);
    hilog.info(DOMAIN, TAG, 'ROM cache max size changed to index: %{public}d', value);
  }

  /**
   * 格式化缓存大小滑块值
   * Requirements: 2.5
   */
  private formatCacheSize(value: number): string {
    const index = Math.round(value);
    if (index >= 0 && index < ROM_CACHE_SIZE_OPTIONS.length) {
      return ROM_CACHE_SIZE_OPTIONS[index].label;
    }
    return '';
  }

  /**
   * 显示清除缓存确认对话框
   * Requirements: 2.6
   */
  private showClearCacheConfirmDialog(): void {
    if (this.currentCacheSize === 0) {
      promptAction.showToast({
        message: I18n.t('cache_empty'),
        duration: 2000
      });
      return;
    }

    this.confirmDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: this.themeColors,
        title: I18n.t('clear_cache_title'),
        message: I18n.tf1('clear_cache_confirm_msg', 'size', formatBytes(this.currentCacheSize)),
        titleIcon: CupertinoIcons.trash,
        titleIconColor: TEXT_DANGER,
        cancelText: I18n.t('cancel'),
        confirmText: I18n.t('clear'),
        confirmTextColor: TEXT_DANGER,
        confirmIcon: CupertinoIcons.trash,
        confirmIconColor: TEXT_DANGER,
        onConfirm: () => {
          this.clearRomCache();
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

  /**
   * 清除ROM缓存
   * Requirements: 2.6, 2.7
   */
  private async clearRomCache(): Promise<void> {
    if (this.isClearingCache) {
      return;
    }

    this.isClearingCache = true;
    hilog.info(DOMAIN, TAG, 'Clearing ROM cache...');

    try {
      // 使用 NdsRomCache 清除缓存
      const success = await this.romCache.clearCacheAsync();

      if (success) {
        // 更新缓存大小显示
        this.currentCacheSize = 0;

        // 显示成功提示
        // Requirements: 2.7
        promptAction.showToast({
          message: I18n.t('cache_cleared'),
          duration: 2000
        });

        hilog.info(DOMAIN, TAG, 'ROM cache cleared successfully');
      } else {
        promptAction.showToast({
          message: I18n.t('clear_cache_failed'),
          duration: 3000
        });
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to clear ROM cache: %{public}s', (err as Error).message);
      promptAction.showToast({
        message: I18n.tf1('clear_cache_failed_fmt', 'error', (err as Error).message),
        duration: 3000
      });
    } finally {
      this.isClearingCache = false;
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

          Text(I18n.t('page_rom'))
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
            // ROM目录设置分组
            this.buildSectionHeader(I18n.t('section_rom_dir'))

            // ROM搜索目录（只读，点击打开目录）
            // Requirements: 2.1, 2.2
            Row() {
              Column() {
                Text(I18n.t('search_dir'))
                  .fontSize(FONT_SIZE_SETTING_TITLE)
                  .fontColor(TEXT_PRIMARY)
                  .fontWeight(FontWeight.Medium)
                  .width('100%')

                Text(this.getDisplayPath())
                  .fontSize(FONT_SIZE_SETTING_DESC)
                  .fontColor(TEXT_SECONDARY)
                  .margin({ top: 4 })
                  .width('100%')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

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
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
                this.openRomDirectory();
              })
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
              this.openRomDirectory();
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 显示设置分组
            this.buildSectionHeader(I18n.t('section_rom_display'))

            // ROM图标过滤选择器
            // Requirements: 2.3
            SelectSettingItem({
              title: I18n.t('icon_scaling'),
              description: I18n.t('icon_scaling_desc'),
              options: getRomIconFilteringOptions(),
              selectedIndex: this.romIconFilteringIndex,
              onSelect: (index: number, value: string | number) => {
                this.onRomIconFilteringChange(index, value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 缓存设置分组
            this.buildSectionHeader(I18n.t('section_cache'))

            // ROM缓存大小滑块
            // Requirements: 2.4, 2.5
            SliderSettingItem({
              title: I18n.t('rom_cache_limit'),
              description: I18n.t('rom_cache_desc'),
              value: this.romCacheMaxSize,
              min: 0,
              max: 6,
              step: 1,
              formatValue: (value: number): string => {
                return this.formatCacheSize(value);
              },
              onChange: (value: number) => {
                this.onRomCacheSizeChange(value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 清除缓存按钮
            // Requirements: 2.6, 2.7
            ButtonSettingItem({
              title: I18n.t('clear_rom_cache'),
              description: I18n.tf1('current_cache_size_fmt', 'size', formatBytes(this.currentCacheSize)),
              showArrow: false,
              disabled: this.isClearingCache,
              onItemClick: () => {
                this.showClearCacheConfirmDialog();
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
