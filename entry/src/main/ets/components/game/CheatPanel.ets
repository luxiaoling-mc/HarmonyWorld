/**
 * CheatPanel - 金手指面板组件
 *
 * 在暂停菜单内展示金手指列表，支持：
 * - 按 folder 分组，可折叠/展开
 * - 每条 cheat 有 Toggle 开关
 * - 来源标签 [在线]/[本地] 用不同颜色区分
 * - 顶部刷新按钮、底部导入按钮
 * - 硬核模式下整个面板禁用
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { picker } from '@kit.CoreFileKit';
import { promptAction } from '@kit.ArkUI';
import { CheatManager, MergedCheatFolder, CheatItem } from '../../utils/CheatManager';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import {
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  FONT_SIZE_BODY,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  BUTTON_HEIGHT_SM,
  BUTTON_HEIGHT_MD,
  BUTTON_BG_SECONDARY,
  BUTTON_ICON_SM,
  BUTTON_ICON_MD,
  ICON_SIZE_DIALOG_BUTTON,
  SETTING_ITEM_MIN_HEIGHT,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_CheatPanel';

@Component
export struct CheatPanel {
  @Prop gameCode: string = '';
  @Prop checksum: string = '';
  @Prop isHardcoreMode: boolean = false;
  @State folders: MergedCheatFolder[] = [];
  @State expandedFolders: Set<string> = new Set<string>();
  @State isLoading: boolean = true;
  @State errorMsg: string = '';

  onCheatsChanged: () => void = () => {};

  aboutToAppear(): void {
    this.loadCheats();
  }

  private async loadCheats(): Promise<void> {
    if (!this.gameCode || !this.checksum) {
      this.isLoading = false;
      this.errorMsg = I18n.t('cannot_get_game_info');
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    try {
      this.folders = await CheatManager.getInstance().getCheatsForGame(this.gameCode, this.checksum);
      // 默认展开所有 folder
      const expanded = new Set<string>();
      for (const f of this.folders) {
        expanded.add(`${f.source}/${f.name}`);
      }
      this.expandedFolders = expanded;
    } catch (err) {
      this.errorMsg = I18n.t('load_failed');
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      hilog.error(DOMAIN, TAG, 'Load cheats failed: %{public}s', (err as Error).message);
    }
    this.isLoading = false;
  }

  private async onRefresh(): Promise<void> {
    if (!this.gameCode || !this.checksum) return;
    this.isLoading = true;
    try {
      await CheatManager.getInstance().refreshOnlineCheats(this.gameCode, this.checksum);
      this.folders = await CheatManager.getInstance().getCheatsForGame(this.gameCode, this.checksum);
      promptAction.showToast({ message: I18n.t('refreshed_online') });
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Refresh failed: %{public}s', (err as Error).message);
    }
    this.isLoading = false;
  }

  private onToggleCheat(folder: MergedCheatFolder, cheat: CheatItem, enabled: boolean): void {
    CheatManager.getInstance().toggleCheat(
      this.gameCode, this.checksum, folder.name, cheat.name, enabled, this.folders
    );
    // 触发数组更新以刷新 UI
    this.folders = this.folders.slice();
    // 同步到 native
    CheatManager.getInstance().syncToNative(this.folders);
    this.onCheatsChanged();
  }

  private toggleFolder(key: string): void {
    const next = new Set<string>(this.expandedFolders);
    if (next.has(key)) {
      next.delete(key);
    } else {
      next.add(key);
    }
    this.expandedFolders = next;
  }

  private async onImport(): Promise<void> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.xml'];
      const docPicker = new picker.DocumentViewPicker(getContext(this));
      const result = await docPicker.select(options);
      if (result && result.length > 0) {
        const success = CheatManager.getInstance().importLocalCheatsXml(result[0]);
        if (success) {
          promptAction.showToast({ message: I18n.t('import_success') });
          await this.loadCheats();
        } else {
          SoundEffectManager.getInstance().play(SoundEffect.FAIL);
          promptAction.showToast({ message: I18n.t('import_failed') });
        }
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Import failed: %{public}s', (err as Error).message);
    }
  }

  build() {
    Column() {
      // 标题行
      Row() {
        Text(I18n.t('cheats'))
          .fontSize(FONT_SIZE_BODY)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)
          .layoutWeight(1)

        // 刷新按钮
        Text(CupertinoIcons.refresh)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_BUTTON)
          .fontColor(this.isHardcoreMode ? TEXT_DISABLED : TEXT_PRIMARY)
          .onClick(() => {
            if (!this.isHardcoreMode) {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.onRefresh();
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 4 })

      if (this.isHardcoreMode) {
        Text(I18n.t('hardcore_no_cheats'))
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_DISABLED)
          .padding(16)
      } else if (this.isLoading) {
        Row() {
          LoadingProgress().width(24).height(24)
          Text(I18n.t('loading'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .margin({ left: 8 })
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .padding(16)
      } else if (this.folders.length === 0 && this.errorMsg === '') {
        Text(I18n.t('no_cheat_data'))
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .padding(16)
      } else if (this.errorMsg !== '') {
        Text(this.errorMsg)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .padding(16)
      } else {
        // 金手指列表
        List() {
          ForEach(this.folders, (folder: MergedCheatFolder, folderIdx: number) => {
            ListItem() {
              this.buildFolderItem(folder)
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .divider({ strokeWidth: 0 })
        .scrollBar(BarState.Auto)
      }

      // 底部导入按钮
      if (!this.isHardcoreMode) {
        Row() {
          Text(CupertinoIcons.doc)
            .fontFamily('CupertinoIcons')
            .fontSize(BUTTON_ICON_SM)
            .fontColor(TEXT_PRIMARY)
          Text(I18n.t('import_cheats_xml'))
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: 6 })
        }
        .width('100%')
        .height(BUTTON_HEIGHT_SM)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(BUTTON_BG_SECONDARY)
        .borderRadius(DSI_BUTTON_RADIUS)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .margin({ top: 4 })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.onImport();
        })
      }
    }
    .width('100%')
  }

  @Builder
  buildFolderItem(folder: MergedCheatFolder) {
    Column() {
      // Folder header
      Row() {
        // 来源标签
        Text(folder.source === 'online' ? I18n.t('online') : I18n.t('local'))
          .fontSize(FONT_SIZE_MIN)
          .fontColor(Color.White)
          .backgroundColor(folder.source === 'online' ? '#4A90D9' : '#6B8E6B')
          .padding({ left: 4, right: 4, top: 1, bottom: 1 })
          .borderRadius(3)

        Text(folder.name)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontWeight(FontWeight.Medium)
          .fontColor(TEXT_PRIMARY)
          .margin({ left: 6 })
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        // 展开/折叠箭头
        Text(this.expandedFolders.has(`${folder.source}/${folder.name}`)
          ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down)
          .fontFamily('CupertinoIcons')
          .fontSize(BUTTON_ICON_SM)
          .fontColor(TEXT_SECONDARY)
      }
      .width('100%')
      .height(BUTTON_HEIGHT_MD)
      .padding({ left: 16, right: 16 })
      .backgroundColor('rgba(0, 0, 0, 0.2)')
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
        this.toggleFolder(`${folder.source}/${folder.name}`);
      })

      // Cheat items (展开时显示)
      if (this.expandedFolders.has(`${folder.source}/${folder.name}`)) {
        ForEach(folder.cheats, (cheat: CheatItem) => {
          Row() {
            Column() {
              Text(cheat.name)
                .fontSize(FONT_SIZE_SETTING_DESC)
                .fontColor(TEXT_PRIMARY)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')

              if (cheat.description && cheat.description.length > 0) {
                Text(cheat.description)
                  .fontSize(FONT_SIZE_MIN)
                  .fontColor(TEXT_SECONDARY)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                  .margin({ top: 2 })
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: cheat.enabled })
              .selectedColor('#4A8080')
              .width(44)
              .height(24)
              .onChange((isOn: boolean) => {
                SoundEffectManager.getInstance().play(isOn ? SoundEffect.TOGGLE_ON : SoundEffect.TOGGLE_OFF);
                this.onToggleCheat(folder, cheat, isOn);
              })
          }
          .width('100%')
          .padding({ left: 20, right: 12, top: 6, bottom: 6 })
          .constraintSize({ minHeight: BUTTON_HEIGHT_MD })
          .alignItems(VerticalAlign.Center)
        })
      }
    }
    .width('100%')
    .margin({ bottom: 2 })
  }
}
