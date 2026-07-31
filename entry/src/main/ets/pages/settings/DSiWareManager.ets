/**
 * melonDS HarmonyOS Port - DSiWare 管理页面
 *
 * 对齐 Android DSiWareManagerActivity / DSiWareManagerScreen，提供 DSiWare 标题管理功能：
 * - 列出已安装的 DSiWare 标题（含真实图标、标题、作者）
 * - 通过可展开 FAB 导入 DSiWare 标题（从文件 / 从 ROM 列表）
 * - 每个标题的三点菜单：导入数据 / 导出数据 / 删除
 * - 导入/导出数据文件时根据 savSize/appFlags 条件启用菜单项
 * - 导入过程中显示加载指示器
 *
 * UI 对齐"所有游戏 tab"列表模式，保持一致性，适配宽屏两列布局
 */

import { router } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { picker } from '@kit.CoreFileKit';
import { promptAction } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { MelonDSNative, DSiWareTitleNative } from '../../types/MelonDSNative';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { DownloadDirManager } from '../../utils/DownloadDirManager';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import {
  TEXT_PRIMARY, TEXT_SECONDARY, FONT_SIZE_DIALOG_TITLE, FONT_SIZE_BODY,
  FONT_SIZE_SETTING_DESC, FONT_SIZE_MIN, SETTING_ITEM_BG, OVERLAY_BG,
  WIDE_SCREEN_BREAKPOINT,
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_DSiWareManager';

// FAB 尺寸/间距 (vp) - 对齐 Android 常见 56dp + 16dp margin
const FAB_SIZE = 56;
const FAB_MARGIN_RIGHT = 16;
const FAB_MARGIN_BOTTOM = 16;
const FAB_ACTION_SIZE = 40;
const FAB_ACTION_GAP = 18;

/** DSiWare 标题数据文件类型 - 对齐 Android DSiWareTitleFileType */
enum DSiWareTitleFileType {
  PUBLIC_SAV = 0,
  PRIVATE_SAV = 1,
  BANNER_SAV = 2,
}

/** FAB 展开状态 - 对齐 Android MultiActionFloatingActionButton */
enum FabState {
  COLLAPSED,
  EXPANDED,
}

/** 判断标题是否有 public.sav - 对齐 Android DSiWareTitle.hasPublicSavFile() */
function hasPublicSavFile(title: DSiWareTitleNative): boolean {
  return (title.publicSavSize ?? 0) !== 0;
}

/** 判断标题是否有 private.sav - 对齐 Android DSiWareTitle.hasPrivateSavFile() */
function hasPrivateSavFile(title: DSiWareTitleNative): boolean {
  return (title.privateSavSize ?? 0) !== 0;
}

/** 判断标题是否有 banner.sav - 对齐 Android DSiWareTitle.hasBannerSavFile() */
function hasBannerSavFile(title: DSiWareTitleNative): boolean {
  return ((title.appFlags ?? 0) & 0x04) !== 0;
}

/** 文件类型名称 - 对齐 Android DSiWareTitleFileType.fileName */
function fileTypeName(fileType: DSiWareTitleFileType): string {
  const names: string[] = ['public.sav', 'private.sav', 'banner.sav'];
  return names[fileType];
}

@Entry
@Component
struct DSiWareManager {
  @State private isLoading: boolean = true;
  @State private titles: DSiWareTitleNative[] = [];
  @State private errorMessage: string = '';
  @State private isImporting: boolean = false;

  // FAB 状态 - 对齐 Android MultiActionFloatingActionButton
  @State private fabState: FabState = FabState.COLLAPSED;

  // 图标缓存: titleId -> PixelMap
  @State private iconCache: Map<number, image.PixelMap> = new Map();

  // 宽屏适配 - 对齐 Index.ets 的 screenWidth / getListLanes
  @State private screenWidth: number = 0;

  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0', gradientStart: '#E8E8E8', gradientEnd: '#A0A0A0', accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private displayCallback: ((displayId: number) => void) | null = null;

  aboutToAppear(): void {
    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

    // 初始化屏幕宽度 & 监听旋转
    try {
      const displayInfo = display.getDefaultDisplaySync();
      this.updateScreenWidth(displayInfo);
      this.displayCallback = (_displayId: number) => {
        const info = display.getDefaultDisplaySync();
        this.updateScreenWidth(info);
      };
      display.on('change', this.displayCallback);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'Failed to get display info');
    }

    this.loadTitles();
  }

  aboutToDisappear(): void {
    MelonDSNative.closeNand();
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
    }
    if (this.displayCallback) {
      try { display.off('change', this.displayCallback); } catch (_) {}
    }
  }

  private updateScreenWidth(displayInfo: display.Display): void {
    const densityPixels = displayInfo.densityPixels || 1;
    this.screenWidth = displayInfo.width / densityPixels;
  }

  /** 宽屏时使用两列列表 - 对齐 Index.ets getListLanes() */
  private getListLanes(): number {
    return this.screenWidth >= WIDE_SCREEN_BREAKPOINT ? 2 : 1;
  }

  /**
   * 加载 DSiWare 标题列表 - 对齐 Android DSiWareManagerViewModel.loadDSiWareData()
   */
  private loadTitles(): void {
    this.isLoading = true;
    this.errorMessage = '';

    const downloadDir = DownloadDirManager.getInstance().getDownloadDirPath();
    if (!downloadDir) {
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.errorMessage = I18n.t('download_dir_not_init_full');
      this.isLoading = false;
      return;
    }

    const dsiBiosDir = `${downloadDir}/bios/DSi`;
    const bios9Path = `${dsiBiosDir}/bios9.bin`;
    const bios7Path = `${dsiBiosDir}/bios7.bin`;
    const firmwarePath = `${dsiBiosDir}/firmware.bin`;
    const nandPath = `${dsiBiosDir}/nand.bin`;

    MelonDSNative.setDSiPaths(bios9Path, bios7Path, firmwarePath, nandPath);

    const result = MelonDSNative.openNand();
    if (result !== 0) {
      const errors: Record<number, string> = {
        1: I18n.t('nand_missing'),
        2: I18n.t('bios7_missing'),
        3: I18n.t('nand_open_failed'),
        4: I18n.t('nand_mount_failed'),
      };
      this.errorMessage = errors[result] ?? I18n.tf1('open_nand_failed_fmt', 'code', result);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      this.isLoading = false;
      return;
    }

    this.titles = MelonDSNative.listDSiWareTitles();
    this.buildIconCache();
    this.isLoading = false;
    hilog.info(DOMAIN, TAG, 'Loaded %{public}d DSiWare titles', this.titles.length);
  }

  /**
   * 从 NAND 图标数据构建 PixelMap 缓存
   */
  private buildIconCache(): void {
    this.iconCache.clear();
    for (const title of this.titles) {
      if (title.icon && title.icon.byteLength > 0) {
        try {
          const pixelMap = image.createPixelMapSync(title.icon, {
            size: { width: 32, height: 32 },
            pixelFormat: image.PixelMapFormat.RGBA_8888,
          });
          this.iconCache.set(title.titleId, pixelMap);
        } catch (e) {
          hilog.warn(DOMAIN, TAG, 'Failed to create icon for title %{public}d', title.titleId);
        }
      }
    }
  }

  /**
   * 从文件导入 DSiWare 标题 - 对齐 Android DSiWareManagerViewModel.importTitleToNand()
   */
  private async importTitleFromFile(): Promise<void> {
    try {
      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.app', '.nds'];
      const selectResult = await documentPicker.select(options);

      if (selectResult && selectResult.length > 0) {
        this.isImporting = true;
        const result = MelonDSNative.importDSiWareTitle(selectResult[0]);
        this.isImporting = false;
        if (result === 0) {
          promptAction.showToast({ message: I18n.t('import_success'), duration: 2000 });
          this.titles = MelonDSNative.listDSiWareTitles();
          this.buildIconCache();
        } else {
          const errors: Record<number, string> = {
            1: I18n.t('nand_not_open'),
            2: I18n.t('file_open_failed'),
            3: I18n.t('not_dsiware'),
            4: I18n.t('title_exists'),
            5: I18n.t('install_failed'),
          };
          promptAction.showToast({
            message: errors[result] ?? I18n.tf1('import_failed_fmt', 'code', result),
            duration: 3000
          });
          SoundEffectManager.getInstance().play(SoundEffect.FAIL);
        }
      }
    } catch (err) {
      this.isImporting = false;
      hilog.error(DOMAIN, TAG, 'Import error: %{public}s', (err as Error).message);
    }
  }

  /**
   * 删除标题 - 对齐 Android DSiWareManagerViewModel.deleteTitle()
   */
  private deleteTitle(title: DSiWareTitleNative): void {
    const success = MelonDSNative.deleteDSiWareTitle(title.titleId);
    if (success) {
      this.titles = MelonDSNative.listDSiWareTitles();
      this.buildIconCache();
      promptAction.showToast({ message: I18n.tf1('deleted_title_fmt', 'name', title.name), duration: 2000 });
    }
  }

  /**
   * 导入标题数据文件 - 对齐 Android DSiWareManagerViewModel.importDSiWareTitleFile()
   */
  private async importTitleFile(title: DSiWareTitleNative, fileType: DSiWareTitleFileType): Promise<void> {
    try {
      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.sav'];
      const selectResult = await documentPicker.select(options);

      if (selectResult && selectResult.length > 0) {
        this.isImporting = true;
        const success = MelonDSNative.importDSiWareTitleFile(title.titleId, fileType, selectResult[0]);
        this.isImporting = false;
        const fileName = fileTypeName(fileType);
        promptAction.showToast({
          message: success ? I18n.tf1('imported_file_fmt', 'name', fileName) : I18n.t('import_failed'),
          duration: 2000
        });
        if (!success) SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      }
    } catch (err) {
      this.isImporting = false;
      hilog.error(DOMAIN, TAG, 'Import file error: %{public}s', (err as Error).message);
    }
  }

  /**
   * 导出标题数据文件 - 对齐 Android DSiWareManagerViewModel.exportDSiWareTitleFile()
   */
  private async exportTitleFile(title: DSiWareTitleNative, fileType: DSiWareTitleFileType): Promise<void> {
    try {
      const fileName = fileTypeName(fileType);
      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const options = new picker.DocumentSaveOptions();
      options.newFileNames = [fileName];
      const saveResult = await documentPicker.save(options);

      if (saveResult && saveResult.length > 0) {
        this.isImporting = true;
        const success = MelonDSNative.exportDSiWareTitleFile(title.titleId, fileType, saveResult[0]);
        this.isImporting = false;
        promptAction.showToast({
          message: success ? I18n.tf1('exported_file_fmt', 'name', fileName) : I18n.t('import_failed'),
          duration: 2000
        });
        if (!success) SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      }
    } catch (err) {
      this.isImporting = false;
      hilog.error(DOMAIN, TAG, 'Export file error: %{public}s', (err as Error).message);
    }
  }

  /**
   * 构建每个 DSiWare 标题的操作菜单项 - 对齐 Android DSiWareItemDropdownMenu
   * 使用 bindMenu 替代自定义全屏弹窗，与首页"启动固件"菜单交互一致
   * 扁平化菜单: 导入 xxx / 导出 xxx / 删除
   */
  private getTitleMenuItems(title: DSiWareTitleNative): MenuElement[] {
    const items: MenuElement[] = [];

    // 导入数据项 - 根据 savSize/appFlags 条件显示
    if (hasPublicSavFile(title)) {
      items.push({
        value: I18n.tf1('import_file_fmt', 'name', 'public.sav'),
        action: () => { this.importTitleFile(title, DSiWareTitleFileType.PUBLIC_SAV); }
      });
    }
    if (hasPrivateSavFile(title)) {
      items.push({
        value: I18n.tf1('import_file_fmt', 'name', 'private.sav'),
        action: () => { this.importTitleFile(title, DSiWareTitleFileType.PRIVATE_SAV); }
      });
    }
    if (hasBannerSavFile(title)) {
      items.push({
        value: I18n.tf1('import_file_fmt', 'name', 'banner.sav'),
        action: () => { this.importTitleFile(title, DSiWareTitleFileType.BANNER_SAV); }
      });
    }

    // 导出数据项
    if (hasPublicSavFile(title)) {
      items.push({
        value: I18n.tf1('export_file_fmt', 'name', 'public.sav'),
        action: () => { this.exportTitleFile(title, DSiWareTitleFileType.PUBLIC_SAV); }
      });
    }
    if (hasPrivateSavFile(title)) {
      items.push({
        value: I18n.tf1('export_file_fmt', 'name', 'private.sav'),
        action: () => { this.exportTitleFile(title, DSiWareTitleFileType.PRIVATE_SAV); }
      });
    }
    if (hasBannerSavFile(title)) {
      items.push({
        value: I18n.tf1('export_file_fmt', 'name', 'banner.sav'),
        action: () => { this.exportTitleFile(title, DSiWareTitleFileType.BANNER_SAV); }
      });
    }

    // 删除
    items.push({
      value: I18n.t('delete'),
      action: () => { this.deleteTitle(title); }
    });

    return items;
  }

  build() {
    Stack() {
      WaveBackground({ themeColors: this.themeColors, isPlaying: this.isWaveAnimationPlaying })

      Column() {
        // 标题栏 - 对齐 Android TopAppBar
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
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); router.back(); })

          Text(I18n.t('dsiware_title'))
            .fontSize(FONT_SIZE_DIALOG_TITLE).fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY).margin({ left: 16 })

          Blank()
        }
        .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })

        // 内容区域 - 对齐 Android DSiWareManagerScreen 的状态切换
        if (this.isLoading) {
          Column() {
            LoadingProgress().width(48).height(48)
            Text(I18n.t('loading')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 8 })
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.errorMessage) {
          Column() {
            Text(this.errorMessage)
              .fontSize(FONT_SIZE_BODY).fontColor(TEXT_SECONDARY).textAlign(TextAlign.Center)
              .padding(32)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.titles.length === 0) {
          Column() {
            Text(CupertinoIcons.game_controller)
              .fontFamily('CupertinoIcons')
              .fontSize(48)
              .fontColor('rgba(255, 255, 255, 0.6)')
              .margin({ bottom: 16 })
            Text(I18n.t('no_dsiware'))
              .fontSize(FONT_SIZE_BODY).fontColor(TEXT_SECONDARY)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          // 标题计数栏 - 对齐所有游戏 tab 的排序控制栏
          Row() {
            Text(I18n.tf1('title_count_fmt', 'count', this.titles.length))
              .fontSize(FONT_SIZE_MIN)
              .fontColor('rgba(255, 255, 255, 0.5)')
            Blank()
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 4, bottom: 4 })

          // DSiWare 列表 - 对齐所有游戏 tab 的列表模式
          List({ space: 3 }) {
            ForEach(this.titles, (title: DSiWareTitleNative) => {
              ListItem() {
                this.DSiWareListItem(title)
              }
            }, (title: DSiWareTitleNative) => title.titleId.toString())
          }
          .lanes(this.getListLanes(), 6)
          .width('100%')
          .layoutWeight(1)
          .padding({ top: 3, bottom: FAB_MARGIN_BOTTOM })
        }
      }.width('100%').height('100%')

      // FAB 展开时的背景遮罩
      if (this.fabState === FabState.EXPANDED) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('rgba(0,0,0,0.3)')
          .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.BACK); this.fabState = FabState.COLLAPSED; })
          .transition(TransitionEffect.OPACITY)
      }

      // 可展开 FAB - 仅在 Ready 状态显示
      if (!this.isLoading && !this.errorMessage) {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(24).fontColor([Color.White])
        }
        .width(56).height(56)
        .backgroundColor(this.themeColors.accent)
        .borderRadius(DSI_BUTTON_RADIUS)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .clip(true)
        .shadow({ radius: 8, color: 'rgba(0,0,0,0.3)', offsetY: 4 })
        .rotate({ angle: this.fabState === FabState.EXPANDED ? 45 : 0 })
        .animation({ duration: 200, curve: Curve.EaseInOut })
        .position({ bottom: FAB_MARGIN_BOTTOM, right: FAB_MARGIN_RIGHT })
        .zIndex(10)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.fabState = this.fabState === FabState.COLLAPSED ? FabState.EXPANDED : FabState.COLLAPSED;
        })

        // FAB 展开后的操作项
        if (this.fabState === FabState.EXPANDED) {
          Row() {
            Text(I18n.t('import_from_file'))
              .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_PRIMARY)
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .backgroundColor(SETTING_ITEM_BG).borderRadius(20)
              .shadow({ radius: 4, color: 'rgba(0,0,0,0.2)', offsetY: 2 })
            Blank().width(16)
            Button({ type: ButtonType.Normal }) {
              SymbolGlyph($r('sys.symbol.doc'))
                .fontSize(ICON_SIZE_DIALOG_TITLE).fontColor([TEXT_PRIMARY])
            }
            .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
            .borderRadius(TITLE_BAR_BUTTON_RADIUS)
            .backgroundColor(TITLE_BAR_BUTTON_BG)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .shadow({ radius: 4, color: 'rgba(0,0,0,0.2)', offsetY: 2 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.fabState = FabState.COLLAPSED;
              this.importTitleFromFile();
            })
          }
          .alignItems(VerticalAlign.Center)
          .position({
            bottom: FAB_MARGIN_BOTTOM + FAB_SIZE + FAB_ACTION_GAP,
            right: FAB_MARGIN_RIGHT + 8
          })
          .zIndex(10)
          .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 10 })))

          Row() {
            Text(I18n.t('import_from_rom_list'))
              .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_PRIMARY)
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .backgroundColor(SETTING_ITEM_BG).borderRadius(20)
              .shadow({ radius: 4, color: 'rgba(0,0,0,0.2)', offsetY: 2 })
            Blank().width(16)
            Button({ type: ButtonType.Normal }) {
              SymbolGlyph($r('sys.symbol.list_bullet'))
                .fontSize(ICON_SIZE_DIALOG_TITLE).fontColor([TEXT_PRIMARY])
            }
            .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
            .borderRadius(TITLE_BAR_BUTTON_RADIUS)
            .backgroundColor(TITLE_BAR_BUTTON_BG)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .shadow({ radius: 4, color: 'rgba(0,0,0,0.2)', offsetY: 2 })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.fabState = FabState.COLLAPSED;
              promptAction.showToast({ message: I18n.t('import_from_rom_not_impl'), duration: 2000 });
            })
          }
          .alignItems(VerticalAlign.Center)
          .position({
            bottom: FAB_MARGIN_BOTTOM + FAB_SIZE + FAB_ACTION_GAP + FAB_ACTION_SIZE + FAB_ACTION_GAP,
            right: FAB_MARGIN_RIGHT + 8
          })
          .zIndex(10)
          .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 20 })))
        }
      }

      // 导入进度指示器
      if (this.isImporting) {
        Stack() {
          Column().width('100%').height('100%').backgroundColor(OVERLAY_BG)
          LoadingProgress().width(48).height(48).color(Color.White)
        }.width('100%').height('100%')
      }
    }.width('100%').height('100%')
  }

  /**
   * DSiWare 列表项 - 对齐 Index.ets GameListItem 布局
   * 从左到右：DSiWare 图标、标题+作者、三点菜单按钮
   * 高度 64vp，背景 rgba(0,0,0,0.25)，与游戏列表保持一致
   */
  @Builder
  DSiWareListItem(title: DSiWareTitleNative) {
    Row() {
      // DSiWare 图标 - 对齐 GameListItem 的游戏图标 (56x56)
      if (this.iconCache.has(title.titleId)) {
        Image(this.iconCache.get(title.titleId))
          .width(56)
          .height(56)
          .objectFit(ImageFit.Contain)
          .interpolation(ImageInterpolation.None)
          .margin({ left: 6 })
      } else {
        Column() {
          Text(CupertinoIcons.game_controller)
            .fontFamily('CupertinoIcons')
            .fontSize(28)
            .fontColor('rgba(255, 255, 255, 0.6)')
        }
        .width(56)
        .height(56)
        .backgroundColor('rgba(0, 0, 0, 0.2)')
        .justifyContent(FlexAlign.Center)
        .margin({ left: 6 })
      }

      // 标题 + 作者 - 对齐 Android DSiWareItem: name + producer (无 titleId)
      Column() {
        Text(title.name || `Title 0x${title.titleId.toString(16).toUpperCase()}`)
          .fontSize(FONT_SIZE_BODY)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        if (title.producer) {
          Text(title.producer)
            .fontSize(FONT_SIZE_MIN)
            .fontColor('rgba(255, 255, 255, 0.5)')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 4 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })

      // 三点菜单按钮 - 使用 bindMenu 对齐首页"启动固件"交互
      Button({ type: ButtonType.Normal }) {
        Text(CupertinoIcons.ellipsis_vertical)
          .fontFamily('CupertinoIcons')
          .fontSize(ICON_SIZE_DIALOG_TITLE)
          .fontColor('rgba(255, 255, 255, 0.7)')
      }
      .width(TITLE_BAR_BUTTON_SIZE)
      .height(TITLE_BAR_BUTTON_HEIGHT)
      .borderRadius(TITLE_BAR_BUTTON_RADIUS)
      .backgroundColor(TITLE_BAR_BUTTON_BG)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .margin({ left: 4 })
      .onClick(() => { SoundEffectManager.getInstance().play(SoundEffect.DECIDE); })
      .bindMenu(this.getTitleMenuItems(title), {
        placement: Placement.BottomRight,
        backgroundColor: this.themeColors.gradientEnd,
        backgroundBlurStyle: BlurStyle.Regular
      })
    }
    .width('100%')
    .height(64)
    .padding({ left: 8, right: 12 })
    .backgroundColor('rgba(0, 0, 0, 0.25)')
  }

  /**
   * 判断文件类型是否启用
   */
  private isFileTypeEnabled(title: DSiWareTitleNative, fileType: DSiWareTitleFileType): boolean {
    switch (fileType) {
      case DSiWareTitleFileType.PUBLIC_SAV:
        return hasPublicSavFile(title);
      case DSiWareTitleFileType.PRIVATE_SAV:
        return hasPrivateSavFile(title);
      case DSiWareTitleFileType.BANNER_SAV:
        return hasBannerSavFile(title);
      default:
        return false;
    }
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
