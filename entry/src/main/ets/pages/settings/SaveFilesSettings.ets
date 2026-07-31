/**
 * melonDS HarmonyOS Port - 存档设置页面
 *
 * 显示固定的游戏存档和即时存档目录，支持打开目录查看。
 * - 游戏存档目录: 应用下载目录/saves
 * - 即时存档目录: 应用下载目录/states
 *
 * Requirements: 3.1, 3.5, 3.6
 * - 3.1: THE Settings_Page SHALL display the fixed save file directory
 * - 3.5: THE Settings_Page SHALL display the fixed save state directory
 * - 3.6: WHEN save settings change, THE Native_Bridge SHALL sync the paths to C++ layer
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { DownloadDirManager } from '../../utils/DownloadDirManager';
import { FileManagerHelper, OpenFolderResult } from '../../utils/FileManagerHelper';
import { SettingsManager } from '../../utils/SettingsManager';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SAVE_STATE_SLOT_COUNT_OPTIONS, findOptionIndex } from '../../types/SettingsOptions';
import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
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

const DOMAIN = 0x0000;
const TAG = 'MelonDS_SaveFilesSettings';

/** 游戏存档子目录名 */
const SAVES_DIR_NAME = 'saves';
/** 即时存档子目录名 */
const STATES_DIR_NAME = 'states';
/** 作弊子目录名 */
const CHEATS_DIR_NAME = 'cheats';

/**
 * 路由参数接口
 */
interface RouterParams {
  scrollPosition?: number;
}

@Entry
@Component
struct SaveFilesSettings {
  @State private isLoading: boolean = true;

  // 主题相关状态
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  // 目录路径状态（用于显示）
  @State private savesDir: string = '';
  @State private statesDir: string = '';
  // 目录 URI 状态（用于打开目录）
  @State private savesDirUri: string = '';
  @State private statesDirUri: string = '';
  // ROM 目录
  @State private romDir: string = '';
  @State private romDirUri: string = '';
  // 作弊目录
  @State private cheatsDir: string = '';
  @State private cheatsDirUri: string = '';
  // 即时存档槽位数量
  @State private slotCount: number = 10;
  @State private slotCountIndex: number = 0;

  private downloadDirManager: DownloadDirManager = DownloadDirManager.getInstance();
  private fileManagerHelper: FileManagerHelper = FileManagerHelper.getInstance();
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;

  aboutToAppear(): void {
    hilog.info(DOMAIN, TAG, 'SaveFilesSettings page appeared');

    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

    this.initDirectories();
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
  }

  /**
   * 初始化固定目录，不存在则自动创建
   */
  private async initDirectories(): Promise<void> {
    try {
      const downloadDir = this.downloadDirManager.getDownloadDirPath();
      const downloadDirUri = this.downloadDirManager.getDownloadDirUri();
      if (!downloadDir) {
        hilog.warn(DOMAIN, TAG, 'Download directory not initialized');
        this.isLoading = false;
        return;
      }

      this.savesDir = `${downloadDir}/${SAVES_DIR_NAME}`;
      this.statesDir = `${downloadDir}/${STATES_DIR_NAME}`;
      this.cheatsDir = `${downloadDir}/${CHEATS_DIR_NAME}`;
      this.romDir = downloadDir;
      this.romDirUri = downloadDirUri;

      // 构造子目录 URI（与 ROM 搜索目录打开逻辑一致）
      if (downloadDirUri) {
        const base = downloadDirUri.endsWith('/') ? downloadDirUri.slice(0, -1) : downloadDirUri;
        this.savesDirUri = `${base}/${SAVES_DIR_NAME}`;
        this.statesDirUri = `${base}/${STATES_DIR_NAME}`;
        this.cheatsDirUri = `${base}/${CHEATS_DIR_NAME}`;
      }

      // 确保目录存在
      this.ensureDirectory(this.savesDir);
      this.ensureDirectory(this.statesDir);
      this.ensureDirectory(this.cheatsDir);

      // 加载即时存档槽位数量设置
      this.slotCount = await this.settingsManager.get<number>('save_state_slot_count', 10);
      this.slotCountIndex = findOptionIndex(SAVE_STATE_SLOT_COUNT_OPTIONS, this.slotCount);
      if (this.slotCountIndex < 0) this.slotCountIndex = 0;

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Directories initialized: saves=%{public}s, states=%{public}s',
        this.savesDir, this.statesDir);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to init directories: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private ensureDirectory(dirPath: string): void {
    try {
      if (!fileIo.accessSync(dirPath)) {
        fileIo.mkdirSync(dirPath, true);
        hilog.info(DOMAIN, TAG, 'Created directory: %{public}s', dirPath);
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to ensure directory %{public}s: %{public}s',
        dirPath, (err as Error).message);
    }
  }

  /**
   * 获取简化的目录显示路径
   */
  private getDisplayPath(fullPath: string): string {
    if (!fullPath) return I18n.t('not_set');

    const downloadMatch = fullPath.match(/\/storage\/Users\/[^/]+\/(.+)/);
    if (downloadMatch) {
      return '~/' + downloadMatch[1];
    }

    const downloadIndex = fullPath.indexOf('/Download/');
    if (downloadIndex >= 0) {
      return '~' + fullPath.substring(downloadIndex);
    }

    return fullPath;
  }

  /**
   * 打开指定目录
   * 使用 DocumentViewPicker 打开目录，与 ROM 搜索目录打开逻辑一致
   */
  private async openDirectory(dirUri: string): Promise<void> {
    if (!dirUri) {
      promptAction.showToast({ message: I18n.t('dir_not_set_toast'), duration: 2000 });
      return;
    }

    try {
      hilog.info(DOMAIN, TAG, 'Opening directory: %{public}s', dirUri);

      const result: OpenFolderResult = await this.fileManagerHelper.openFolder(this.context, dirUri);

      if (result.success) {
        hilog.info(DOMAIN, TAG, 'Successfully opened directory');
      } else {
        hilog.warn(DOMAIN, TAG, 'Failed to open directory: %{public}s', result.message);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open directory: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 处理即时存档槽位数量变更
   */
  private async onSlotCountChange(index: number, value: string | number): Promise<void> {
    this.slotCountIndex = index;
    this.slotCount = value as number;
    await this.settingsManager.set('save_state_slot_count', this.slotCount);
    hilog.info(DOMAIN, TAG, 'Save state slot count changed to: %{public}d', this.slotCount);
  }

  private goBack(): void {
    SoundEffectManager.getInstance().play(SoundEffect.BACK);
    router.back();
  }

  build() {
    Stack() {
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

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

          Text(I18n.t('page_save_files'))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .margin({ left: 16 })

          Blank()
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })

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
              // ROM 目录
              this.buildSectionHeader(I18n.t('section_rom_dir'))

              this.buildDirectoryItem(
                I18n.t('search_dir'),
                this.romDir,
                this.romDirUri
              )

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 游戏存档
              this.buildSectionHeader(I18n.t('section_game_save'))

              this.buildDirectoryItem(
                I18n.t('save_dir'),
                this.savesDir,
                this.savesDirUri
              )

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 即时存档
              this.buildSectionHeader(I18n.t('section_save_state'))

              this.buildDirectoryItem(
                I18n.t('state_dir'),
                this.statesDir,
                this.statesDirUri
              )

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 即时存档槽位数量选择器
              SelectSettingItem({
                title: I18n.t('slot_count'),
                description: I18n.t('slot_count_desc'),
                options: SAVE_STATE_SLOT_COUNT_OPTIONS,
                selectedIndex: this.slotCountIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onSlotCountChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 作弊目录
              this.buildSectionHeader(I18n.t('section_cheats_dir'))

              this.buildDirectoryItem(
                I18n.t('cheats_dir'),
                this.cheatsDir,
                this.cheatsDirUri
              )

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

  @Builder
  buildSectionHeader(title: string) {
    Text(title)
      .fontSize(14)
      .fontColor('rgba(255, 255, 255, 0.7)')
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  @Builder
  buildDirectoryItem(title: string, dirPath: string, dirUri: string) {
    Row() {
      Column() {
        Text(title)
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor(TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')

        Text(this.getDisplayPath(dirPath))
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .margin({ top: 4 })
          .width('100%')
          .maxLines(2)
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
        this.openDirectory(dirUri);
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
      this.openDirectory(dirUri);
    })
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
