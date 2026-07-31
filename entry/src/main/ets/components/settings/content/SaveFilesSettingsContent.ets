/**
 * 存档设置内容组件 - 从 SaveFilesSettings 页面提取的可滚动设置内容
 */

import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { SelectSettingItem } from '../SelectSettingItem';
import { DownloadDirManager } from '../../../utils/DownloadDirManager';
import { FileManagerHelper, OpenFolderResult } from '../../../utils/FileManagerHelper';
import { SettingsManager } from '../../../utils/SettingsManager';
import { CupertinoIcons } from '../../../utils/CupertinoIcons';
import { SAVE_STATE_SLOT_COUNT_OPTIONS, findOptionIndex } from '../../../types/SettingsOptions';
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
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../../types/UIConstants';
import { SoundEffectManager, SoundEffect } from '../../../utils/SoundEffectManager';
import { I18n } from '../../../utils/I18nManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_SaveFilesSettingsContent';

const SAVES_DIR_NAME = 'saves';
const STATES_DIR_NAME = 'states';
const CHEATS_DIR_NAME = 'cheats';

@Component
export struct SaveFilesSettingsContent {
  @State private isLoading: boolean = true;

  @State private savesDir: string = '';
  @State private statesDir: string = '';
  @State private savesDirUri: string = '';
  @State private statesDirUri: string = '';
  @State private slotCount: number = 10;
  @State private slotCountIndex: number = 0;
  @State private romDir: string = '';
  @State private romDirUri: string = '';
  @State private cheatsDir: string = '';
  @State private cheatsDirUri: string = '';

  private downloadDirManager: DownloadDirManager = DownloadDirManager.getInstance();
  private fileManagerHelper: FileManagerHelper = FileManagerHelper.getInstance();
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  aboutToAppear(): void {
    this.initDirectories();
  }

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

      if (downloadDirUri) {
        const base = downloadDirUri.endsWith('/') ? downloadDirUri.slice(0, -1) : downloadDirUri;
        this.savesDirUri = `${base}/${SAVES_DIR_NAME}`;
        this.statesDirUri = `${base}/${STATES_DIR_NAME}`;
        this.cheatsDirUri = `${base}/${CHEATS_DIR_NAME}`;
      }

      this.ensureDirectory(this.savesDir);
      this.ensureDirectory(this.statesDir);
      this.ensureDirectory(this.cheatsDir);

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
      if (result.success) {
        hilog.info(DOMAIN, TAG, 'Successfully opened directory');
      } else {
        hilog.warn(DOMAIN, TAG, 'Failed to open directory: %{public}s', result.message);
      }
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to open directory: %{public}s', JSON.stringify(error));
    }
  }

  private async onSlotCountChange(index: number, value: string | number): Promise<void> {
    this.slotCountIndex = index;
    this.slotCount = value as number;
    await this.settingsManager.set('save_state_slot_count', this.slotCount);
    hilog.info(DOMAIN, TAG, 'Save state slot count changed to: %{public}d', this.slotCount);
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

          this.buildDirectoryItem(
            I18n.t('search_dir'),
            this.romDir,
            this.romDirUri
          )

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_game_save'))

          this.buildDirectoryItem(
            I18n.t('save_dir'),
            this.savesDir,
            this.savesDirUri
          )

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_save_state'))

          this.buildDirectoryItem(
            I18n.t('state_dir'),
            this.statesDir,
            this.statesDirUri
          )

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          SelectSettingItem({
            title: I18n.t('slot_count'),
            description: '',
            options: SAVE_STATE_SLOT_COUNT_OPTIONS,
            selectedIndex: this.slotCountIndex,
            onSelect: (index: number, value: string | number) => {
              this.onSlotCountChange(index, value);
            }
          })

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 16 })

          this.buildSectionHeader(I18n.t('section_cheats_dir'))

          this.buildDirectoryItem(
            I18n.t('cheats_dir'),
            this.cheatsDir,
            this.cheatsDirUri
          )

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
