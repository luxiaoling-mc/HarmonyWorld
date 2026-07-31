/**
 * ROM设置内容组件 - 从 RomSettings 页面提取的可滚动设置内容
 */

import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { SelectSettingItem } from '../SelectSettingItem';
import { SliderSettingItem } from '../SliderSettingItem';
import { ButtonSettingItem } from '../ButtonSettingItem';
import { SettingsManager } from '../../../utils/SettingsManager';
import { DownloadDirManager } from '../../../utils/DownloadDirManager';
import { FileManagerHelper, OpenFolderResult } from '../../../utils/FileManagerHelper';
import { CupertinoIcons } from '../../../utils/CupertinoIcons';
import { NdsRomCache } from '../../../utils/NdsRomCache';
import {
  ROM_ICON_FILTERING_OPTIONS,
  ROM_CACHE_SIZE_OPTIONS,
  findOptionIndex,
  formatBytes
} from '../../../types/SettingsOptions';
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
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../../utils/SoundEffectManager';
import { I18n } from '../../../utils/I18nManager';
import { getRomIconFilteringOptions } from '../../../types/SettingsOptions';
import { ConfirmDialog } from '../../ConfirmDialog';
import { ThemeManager } from '../../../utils/ThemeManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RomSettingsContent';

@Component
export struct RomSettingsContent {
  @State private isLoading: boolean = true;

  @State private romSearchDirs: string[] = [];
  @State private romIconFiltering: string = 'none';
  @State private romIconFilteringIndex: number = 0;
  @State private romCacheMaxSize: number = 3;
  @State private currentCacheSize: number = 0;
  @State private isClearingCache: boolean = false;
  @State private downloadDirPath: string = '';
  @State private downloadDirUri: string = '';

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private downloadDirManager: DownloadDirManager = DownloadDirManager.getInstance();
  private fileManagerHelper: FileManagerHelper = FileManagerHelper.getInstance();
  private romCache: NdsRomCache = NdsRomCache.getInstance();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private cacheChangeListener: (() => void) | null = null;
  private confirmDialogController: CustomDialogController | null = null;

  async aboutToAppear(): Promise<void> {
    await this.romCache.initialize(this.context);

    this.cacheChangeListener = () => {
      this.updateCacheSize();
    };
    this.romCache.addCacheChangeListener(this.cacheChangeListener);

    this.loadSettings();
  }

  aboutToDisappear(): void {
    if (this.cacheChangeListener) {
      this.romCache.removeCacheChangeListener(this.cacheChangeListener);
      this.cacheChangeListener = null;
    }
  }

  private async loadSettings(): Promise<void> {
    try {
      this.downloadDirPath = this.downloadDirManager.getDownloadDirPath();
      this.downloadDirUri = this.downloadDirManager.getDownloadDirUri();
      this.romSearchDirs = await this.settingsManager.get<string[]>('rom_search_dirs', []);

      this.romIconFiltering = await this.settingsManager.get<string>('rom_icon_filtering', 'none');
      this.romIconFilteringIndex = findOptionIndex(ROM_ICON_FILTERING_OPTIONS, this.romIconFiltering);
      if (this.romIconFilteringIndex < 0) this.romIconFilteringIndex = 0;

      this.romCacheMaxSize = await this.settingsManager.get<number>('rom_cache_max_size', 3);

      await this.updateCacheSize();

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
    }
  }

  private async updateCacheSize(): Promise<void> {
    try {
      const cacheSize = await this.romCache.getCacheSizeAsync();
      this.currentCacheSize = cacheSize.getBytes();
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to get cache size: %{public}s', (err as Error).message);
      this.currentCacheSize = 0;
    }
  }

  private getDisplayPath(): string {
    if (!this.downloadDirPath) return I18n.t('not_set');
    const downloadMatch = this.downloadDirPath.match(/\/storage\/Users\/[^/]+\/(.+)/);
    if (downloadMatch) {
      return '~/' + downloadMatch[1];
    }
    const downloadIndex = this.downloadDirPath.indexOf('/Download/');
    if (downloadIndex >= 0) {
      return '~' + this.downloadDirPath.substring(downloadIndex);
    }
    return this.downloadDirPath;
  }

  private async openRomDirectory(): Promise<void> {
    if (!this.downloadDirUri && !this.downloadDirPath) {
      hilog.warn(DOMAIN, TAG, 'Download directory not initialized');
      promptAction.showToast({ message: I18n.t('rom_dir_not_set'), duration: 2000 });
      return;
    }
    try {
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

  private async onRomIconFilteringChange(index: number, value: string | number): Promise<void> {
    const filterValue = value as string;
    this.romIconFilteringIndex = index;
    this.romIconFiltering = filterValue;
    await this.settingsManager.set('rom_icon_filtering', filterValue);
    hilog.info(DOMAIN, TAG, 'ROM icon filtering changed to: %{public}s', filterValue);
  }

  private async onRomCacheSizeChange(value: number): Promise<void> {
    this.romCacheMaxSize = value;
    await this.settingsManager.set('rom_cache_max_size', value);
    hilog.info(DOMAIN, TAG, 'ROM cache max size changed to index: %{public}d', value);
  }

  private formatCacheSize(value: number): string {
    const index = Math.round(value);
    if (index >= 0 && index < ROM_CACHE_SIZE_OPTIONS.length) {
      return ROM_CACHE_SIZE_OPTIONS[index].label;
    }
    return '';
  }

  private showClearCacheConfirmDialog(): void {
    if (this.currentCacheSize === 0) {
      promptAction.showToast({ message: I18n.t('cache_empty'), duration: 2000 });
      return;
    }
    this.confirmDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: ThemeManager.getInstance().getCurrentColors(),
        title: I18n.t('clear_cache_title'),
        message: I18n.tf1('clear_cache_confirm_fmt', 'size', formatBytes(this.currentCacheSize)),
        titleIcon: CupertinoIcons.trash,
        titleIconColor: TEXT_DANGER,
        cancelText: I18n.t('cancel'),
        confirmText: I18n.t('delete'),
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

  private async clearRomCache(): Promise<void> {
    if (this.isClearingCache) return;
    this.isClearingCache = true;
    try {
      const success = await this.romCache.clearCacheAsync();
      if (success) {
        this.currentCacheSize = 0;
        promptAction.showToast({ message: I18n.t('cache_cleared'), duration: 2000 });
        hilog.info(DOMAIN, TAG, 'ROM cache cleared successfully');
      } else {
        SoundEffectManager.getInstance().play(SoundEffect.FAIL);
        promptAction.showToast({ message: I18n.t('clear_cache_failed'), duration: 3000 });
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to clear ROM cache: %{public}s', (err as Error).message);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      promptAction.showToast({ message: I18n.tf1('clear_cache_failed_fmt', 'error', (err as Error).message), duration: 3000 });
    } finally {
      this.isClearingCache = false;
    }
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

  build() {
    if (this.isLoading) {
      Column() {
        LoadingProgress().width(48).height(48)
        Text(I18n.t('loading')).fontSize(14).fontColor('rgba(255, 255, 255, 0.7)').margin({ top: 8 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
    } else {
      Scroll() {
        Column() {
          this.buildSectionHeader(I18n.t('section_rom_dir'))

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

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_rom_display'))

          SelectSettingItem({
            title: I18n.t('icon_scaling'),
            description: '',
            options: getRomIconFilteringOptions(),
            selectedIndex: this.romIconFilteringIndex,
            onSelect: (index: number, value: string | number) => {
              this.onRomIconFilteringChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_cache'))

          SliderSettingItem({
            title: I18n.t('rom_cache_limit'),
            description: '',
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

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          ButtonSettingItem({
            title: I18n.t('clear_rom_cache'),
            description: I18n.tf1('current_cache_size_display_fmt', 'size', formatBytes(this.currentCacheSize)),
            showArrow: false,
            disabled: this.isClearingCache,
            onItemClick: () => {
              this.showClearCacheConfirmDialog();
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
  }
}
