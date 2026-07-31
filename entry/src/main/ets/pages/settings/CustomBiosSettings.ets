/**
 * melonDS HarmonyOS Port - 自定义BIOS和固件设置子页面
 *
 * 使用固定的应用下载目录存放 BIOS 文件：
 * - DS BIOS: ~/Download/{bundleName}/bios/DS/
 * - DSi BIOS: ~/Download/{bundleName}/bios/DSi/
 * 用户只需将 BIOS 文件放置到对应目录即可。
 *
 * Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 6.9, 6.10
 */

import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { SelectSettingItem } from '../../components/settings/SelectSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { CONSOLE_TYPE_OPTIONS, findOptionIndex } from '../../types/SettingsOptions';
import {
  BiosValidator, BiosValidationResult, BiosValidationStatus,
  BiosFileStatus, BiosFileResult
} from '../../utils/BiosValidator';
import { DownloadDirManager } from '../../utils/DownloadDirManager';
import { FileManagerHelper, OpenFolderResult } from '../../utils/FileManagerHelper';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { ConfirmDialog } from '../../components/ConfirmDialog';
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

const DOMAIN = 0x0000;
const TAG = 'MelonDS_CustomBiosSettings';

/** DS BIOS 子目录 */
const DS_BIOS_DIR_NAME = 'bios/DS';
/** DSi BIOS 子目录 */
const DSI_BIOS_DIR_NAME = 'bios/DSi';

interface RouterParams {
  scrollPosition?: number;
}

@Entry
@Component
struct CustomBiosSettings {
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

  // 自定义BIOS设置状态
  @State private useCustomBios: boolean = false;
  @State private showBootScreen: boolean = false;
  @State private consoleType: string = 'ds';
  @State private consoleTypeIndex: number = 0;
  @State private customRandomizeMac: boolean = false;

  // 固定 BIOS 目录路径
  @State private dsBiosDir: string = '';
  @State private dsiBiosDir: string = '';
  @State private dsBiosDirUri: string = '';
  @State private dsiBiosDirUri: string = '';

  // BIOS 验证结果
  @State private dsValidation: BiosValidationResult | null = null;
  @State private dsiValidation: BiosValidationResult | null = null;

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private downloadDirManager: DownloadDirManager = DownloadDirManager.getInstance();
  private fileManagerHelper: FileManagerHelper = FileManagerHelper.getInstance();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private confirmDialogController: CustomDialogController | null = null;

  aboutToAppear(): void {
    const params = router.getParams() as RouterParams | undefined;
    if (params?.scrollPosition !== undefined) {
      this.scrollPosition = params.scrollPosition;
    }
    hilog.info(DOMAIN, TAG, 'CustomBiosSettings page appeared');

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
   * 初始化固定 BIOS 目录并加载设置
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

      this.dsBiosDir = `${downloadDir}/${DS_BIOS_DIR_NAME}`;
      this.dsiBiosDir = `${downloadDir}/${DSI_BIOS_DIR_NAME}`;

      if (downloadDirUri) {
        const base = downloadDirUri.endsWith('/') ? downloadDirUri.slice(0, -1) : downloadDirUri;
        this.dsBiosDirUri = `${base}/${DS_BIOS_DIR_NAME}`;
        this.dsiBiosDirUri = `${base}/${DSI_BIOS_DIR_NAME}`;
      }

      this.ensureDirectory(this.dsBiosDir);
      this.ensureDirectory(this.dsiBiosDir);

      await this.settingsManager.set('bios_dir', this.dsBiosDir);
      await this.settingsManager.set('dsi_bios_dir', this.dsiBiosDir);
      await this.settingsManager.syncToNative('bios_dir', this.dsBiosDir);
      await this.settingsManager.syncToNative('dsi_bios_dir', this.dsiBiosDir);

      this.useCustomBios = await this.settingsManager.get<boolean>('use_custom_bios', false);
      this.showBootScreen = await this.settingsManager.get<boolean>('show_bios', false);
      this.consoleType = await this.settingsManager.get<string>('console_type', 'ds');
      this.consoleTypeIndex = findOptionIndex(CONSOLE_TYPE_OPTIONS, this.consoleType);
      if (this.consoleTypeIndex < 0) this.consoleTypeIndex = 0;
      this.customRandomizeMac = await this.settingsManager.get<boolean>('custom_randomize_mac', false);

      // 执行 BIOS 验证
      this.dsValidation = BiosValidator.validateDsDirectory(this.dsBiosDir);
      this.dsiValidation = BiosValidator.validateDsiDirectory(this.dsiBiosDir);

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'BIOS directories initialized: DS=%{public}s, DSi=%{public}s',
        this.dsBiosDir, this.dsiBiosDir);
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

  private async openDirectory(dirUri: string): Promise<void> {
    if (!dirUri) {
      promptAction.showToast({ message: I18n.t('dir_not_set'), duration: 2000 });
      return;
    }
    try {
      const result: OpenFolderResult = await this.fileManagerHelper.openFolder(this.context, dirUri);
      if (!result.success) {
        hilog.warn(DOMAIN, TAG, 'Failed to open directory: %{public}s', result.message);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open directory: %{public}s', JSON.stringify(error));
    }
  }

  private goBack(): void {
    SoundEffectManager.getInstance().play(SoundEffect.BACK);
    router.back();
  }

  private async onUseCustomBiosChange(isOn: boolean): Promise<void> {
    this.useCustomBios = isOn;
    await this.settingsManager.set('use_custom_bios', isOn);
    await this.settingsManager.syncToNative('use_custom_bios', isOn);
  }

  private async onShowBootScreenChange(isOn: boolean): Promise<void> {
    this.showBootScreen = isOn;
    await this.settingsManager.set('show_bios', isOn);
    await this.settingsManager.syncToNative('show_bios', isOn);
  }

  private async onConsoleTypeChange(index: number, value: string | number): Promise<void> {
    const consoleTypeValue = value as string;
    this.consoleTypeIndex = index;
    this.consoleType = consoleTypeValue;
    await this.settingsManager.set('console_type', consoleTypeValue);
    await this.settingsManager.syncToNative('console_type', consoleTypeValue);
  }

  private async onCustomRandomizeMacChange(isOn: boolean): Promise<void> {
    this.customRandomizeMac = isOn;
    await this.settingsManager.set('custom_randomize_mac', isOn);
    await this.settingsManager.syncToNative('custom_randomize_mac', isOn);
  }

  /**
   * 获取验证状态的颜色
   */
  private getStatusColor(status: BiosValidationStatus): string {
    switch (status) {
      case BiosValidationStatus.VALID:
        return '#4CAF50'; // 绿色
      case BiosValidationStatus.INVALID:
        return '#FF9800'; // 橙色警告
      case BiosValidationStatus.UNSET:
        return '#F44336'; // 红色错误
      default:
        return 'rgba(255, 255, 255, 0.5)';
    }
  }

  /**
   * 获取验证状态的摘要文本
   */
  private getValidationSummary(result: BiosValidationResult | null): string {
    if (!result) return I18n.t('not_verified');

    if (result.status === BiosValidationStatus.VALID) {
      return I18n.t('all_files_ready');
    }

    const missing = result.files.filter(f => f.status === BiosFileStatus.MISSING);
    const invalidSize = result.files.filter(f => f.status === BiosFileStatus.INVALID_SIZE);

    const parts: string[] = [];
    if (missing.length > 0) {
      parts.push(I18n.tf1('missing_files_fmt', 'files', missing.map(f => f.fileName).join(', ')));
    }
    if (invalidSize.length > 0) {
      parts.push(I18n.tf1('invalid_size_files_fmt', 'files', invalidSize.map(f => f.fileName).join(', ')));
    }
    return '⚠️ ' + parts.join('; ');
  }

  /**
   * 显示 BIOS 文件详细状态弹窗（点击验证结果时）
   */
  private showFileStatusPopup(result: BiosValidationResult): void {
    const lines = result.files.map((f: BiosFileResult) => {
      if (f.status === BiosFileStatus.PRESENT) {
        return I18n.tf1('file_present_fmt', 'name', f.fileName);
      } else if (f.status === BiosFileStatus.MISSING) {
        return I18n.tf1('file_missing_fmt', 'name', f.fileName);
      } else {
        return I18n.tf1('file_invalid_size_fmt', 'name', f.fileName);
      }
    }).join('\n');

    this.confirmDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: this.themeColors,
        title: result.consoleType === 'ds' ? I18n.t('ds_bios_status') : I18n.t('dsi_bios_status'),
        message: lines,
        titleIcon: CupertinoIcons.info_circle,
        titleIconColor: TEXT_PRIMARY,
        confirmText: I18n.t('confirm'),
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.6)',
      backgroundBlurStyle: BlurStyle.Regular,
    });
    this.confirmDialogController.open();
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

          Text(I18n.t('custom_bios_title'))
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
              // 基本设置
              this.buildSectionHeader(I18n.t('section_basic'))

              // Use custom BIOS and firmware
              ToggleSettingItem({
                title: I18n.t('use_custom_bios'),
                description: I18n.t('use_custom_bios_desc'),
                isOn: this.useCustomBios,
                onToggle: (isOn: boolean) => {
                  this.onUseCustomBiosChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // Show boot screen
              ToggleSettingItem({
                title: I18n.t('show_boot_screen'),
                description: '',
                isOn: this.showBootScreen,
                disabled: !this.useCustomBios,
                onToggle: (isOn: boolean) => {
                  this.onShowBootScreenChange(isOn);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // Default system
              SelectSettingItem({
                title: I18n.t('default_system'),
                description: '',
                options: CONSOLE_TYPE_OPTIONS,
                selectedIndex: this.consoleTypeIndex,
                onSelect: (index: number, value: string | number) => {
                  this.onConsoleTypeChange(index, value);
                }
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // BIOS 目录
              this.buildSectionHeader(I18n.t('section_bios_dir'))

              Text(I18n.t('bios_hint'))
                .fontSize(FONT_SIZE_MIN)
                .fontColor('rgba(255, 255, 255, 0.5)')
                .width('100%')
                .padding({ left: 16, right: 16, bottom: 8 })

              // DS BIOS directory
              this.buildBiosDirectoryItem(
                I18n.t('ds_bios_dir'),
                this.dsBiosDir,
                this.dsBiosDirUri,
                this.dsValidation
              )

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // DSi BIOS directory
              this.buildBiosDirectoryItem(
                I18n.t('dsi_bios_dir'),
                this.dsiBiosDir,
                this.dsiBiosDirUri,
                this.dsiValidation
              )

              Divider()
                .strokeWidth(0.5)
                .color($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })

              // 网络
              this.buildSectionHeader(I18n.t('section_network'))

              // Randomize MAC address
              ToggleSettingItem({
                title: I18n.t('random_mac'),
                description: I18n.t('random_mac_desc'),
                isOn: this.customRandomizeMac,
                onToggle: (isOn: boolean) => {
                  this.onCustomRandomizeMacChange(isOn);
                }
              })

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
  buildBiosDirectoryItem(
    title: string,
    dirPath: string,
    dirUri: string,
    validation: BiosValidationResult | null
  ) {
    Column() {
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
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          // 验证结果直接显示
          Text(this.getValidationSummary(validation))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(validation ? this.getStatusColor(validation.status) : 'rgba(255, 255, 255, 0.5)')
            .margin({ top: 4 })
            .width('100%')
            .onClick(() => {
              if (validation) {
                SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
                this.showFileStatusPopup(validation);
              }
            })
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
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: SETTING_ITEM_PADDING.top,
      bottom: SETTING_ITEM_PADDING.bottom
    })
    .backgroundColor(SETTING_ITEM_BG)
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
