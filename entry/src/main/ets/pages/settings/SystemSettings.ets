/**
 * melonDS HarmonyOS Port - 系统设置页面
 *
 * 配置模拟器的系统选项，包括固件设置和BIOS配置。
 *
 * Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8
 * - 4.1: THE Settings_Page SHALL display an "Internal Firmware Settings" entry that navigates to a sub-page
 * - 4.2: THE Settings_Page SHALL display a "Custom BIOS and Firmware" entry that navigates to a sub-page
 * - 4.3: THE Settings_Page SHALL display an "Enable JIT" toggle with default ON
 * - 4.4: WHEN JIT is toggled, THE Settings_Page SHALL show a warning that restart is required
 * - 4.5: IF the platform does not support JIT, THEN THE Settings_Page SHALL disable the JIT toggle and show explanation
 * - 4.6: THE Settings_Page SHALL display backup/restore layout buttons
 * - 4.7: WHEN the user taps backup layout, THE Settings_Manager SHALL export the current input layout to a file
 * - 4.8: WHEN the user taps restore layout, THE Settings_Manager SHALL import an input layout from a selected file
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { picker } from '@kit.CoreFileKit';
import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { ButtonSettingItem } from '../../components/settings/ButtonSettingItem';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import {
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_BODY,
  FONT_SIZE_SETTING_DESC,
  DIALOG_PADDING,
  DIALOG_WIDTH_PERCENT,
  DIALOG_BORDER_RADIUS,
  BUTTON_BORDER_RADIUS,
  SETTING_ITEM_BG,
  TITLE_BAR_BUTTON_BG,
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS,
  BUTTON_HEIGHT_MD,
  BUTTON_BG_DIALOG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
  TEXT_DANGER,
} from '../../types/UIConstants';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { LayoutBackupManager } from '../../utils/LayoutBackupManager';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { ConfirmDialog } from '../../components/ConfirmDialog';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_SystemSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 可选的返回滚动位置 */
  scrollPosition?: number;
}

@Entry
@Component
struct SystemSettings {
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
  @State private enableJit: boolean = false; // 鸿蒙平台默认禁用

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private confirmDialogController: CustomDialogController | null = null;

  // 鸿蒙平台不支持JIT
  private readonly isJitSupported: boolean = false;
  private readonly jitUnsupportedReason: string = I18n.t('jit_unsupported');

  /**
   * 页面即将显示时恢复滚动位置并加载设置
   * Requirements: 14.7
   */
  aboutToAppear(): void {
    const params = router.getParams() as RouterParams | undefined;
    if (params?.scrollPosition !== undefined) {
      this.scrollPosition = params.scrollPosition;
    }
    hilog.info(DOMAIN, TAG, 'SystemSettings page appeared');

    // 初始化主题
    this.themeColors = this.themeManager.getCurrentColors();
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors();
    };
    this.themeManager.addListener(this.themeChangeListener);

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
  }

  /**
   * 加载设置值
   */
  private async loadSettings(): Promise<void> {
    try {
      // 加载JIT设置（鸿蒙平台强制禁用）
      // Requirements: 4.3, 4.5
      if (this.isJitSupported) {
        this.enableJit = await this.settingsManager.get<boolean>('enable_jit', true);
      } else {
        this.enableJit = false;
        // 确保持久化存储中也是禁用状态
        await this.settingsManager.set('enable_jit', false);
      }

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Settings loaded successfully');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message);
      this.isLoading = false;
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
   * 导航到内部固件设置子页面
   * Requirements: 4.1, 14.5
   */
  private navigateToFirmwareSettings(): void {
    const params: Record<string, number> = {};
    params['parentScrollPosition'] = this.scrollPosition;
    router.pushUrl({
      url: 'pages/settings/FirmwareSettings',
      params: params
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to FirmwareSettings failed: %{public}s', err.message);
    });
  }

  /**
   * 导航到自定义BIOS设置子页面
   * Requirements: 4.2, 14.5
   */
  private navigateToCustomBiosSettings(): void {
    const params: Record<string, number> = {};
    params['parentScrollPosition'] = this.scrollPosition;
    router.pushUrl({
      url: 'pages/settings/CustomBiosSettings',
      params: params
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to CustomBiosSettings failed: %{public}s', err.message);
    });
  }

  /**
   * 导航到 DSiWare 管理页面
   */
  private navigateToDSiWareManager(): void {
    router.pushUrl({
      url: 'pages/settings/DSiWareManager'
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'Navigation to DSiWareManager failed: %{public}s', err.message);
    });
  }

  /**
   * 处理JIT开关变更
   * Requirements: 4.3, 4.4, 4.5
   */
  private async onJitToggle(isOn: boolean): Promise<void> {
    // 鸿蒙平台不支持JIT，不应该触发此回调
    if (!this.isJitSupported) {
      hilog.warn(DOMAIN, TAG, 'JIT toggle should be disabled on HarmonyOS');
      return;
    }

    this.enableJit = isOn;
    await this.settingsManager.set('enable_jit', isOn);
    hilog.info(DOMAIN, TAG, 'JIT changed to: %{public}s', isOn.toString());

    await this.settingsManager.syncToNative('enable_jit', isOn);
  }

  /**
   * 显示布局备份确认对话框
   * Requirements: 4.7
   */
  private showLayoutBackupConfirm(): void {
    this.confirmDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: this.themeColors,
        title: I18n.t('confirm_backup'),
        message: I18n.t('confirm_backup_msg'),
        titleIcon: CupertinoIcons.exclamationmark_triangle,
        titleIconColor: TEXT_DANGER,
        cancelText: I18n.t('cancel'),
        confirmText: I18n.t('backup'),
        confirmIcon: CupertinoIcons.checkmark,
        onConfirm: () => {
          this.onBackupLayout();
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
   * 显示布局恢复确认对话框
   * Requirements: 4.8
   */
  private showLayoutRestoreConfirm(): void {
    this.confirmDialogController = new CustomDialogController({
      builder: ConfirmDialog({
        themeColors: this.themeColors,
        title: I18n.t('confirm_restore'),
        message: I18n.t('confirm_restore_msg'),
        titleIcon: CupertinoIcons.exclamationmark_triangle,
        titleIconColor: TEXT_DANGER,
        cancelText: I18n.t('cancel'),
        confirmText: I18n.t('restore'),
        confirmIcon: CupertinoIcons.checkmark,
        onConfirm: () => {
          this.onRestoreLayout();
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
   * 执行布局备份
   * Requirements: 5.1, 5.2, 5.3, 5.4, 5.5
   */
  private async onBackupLayout(): Promise<void> {
    hilog.info(DOMAIN, TAG, 'Backup layout clicked');

    try {
      // 使用目录选择器让用户选择备份目标目录
      const documentSelectOptions = new picker.DocumentSelectOptions();
      documentSelectOptions.maxSelectNumber = 1;
      documentSelectOptions.selectMode = picker.DocumentSelectMode.FOLDER;

      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const selectResult = await documentPicker.select(documentSelectOptions);

      if (selectResult && selectResult.length > 0) {
        const destDirUri = selectResult[0];
        hilog.info(DOMAIN, TAG, 'Selected backup directory: %{public}s', destDirUri);

        // 调用 LayoutBackupManager 执行备份
        const backupManager = new LayoutBackupManager(getContext(this) as common.UIAbilityContext);
        await backupManager.backupInternalLayout(destDirUri);

        hilog.info(DOMAIN, TAG, 'Layout backup completed successfully');

        // 成功时显示确认弹窗
        this.confirmDialogController = new CustomDialogController({
          builder: ConfirmDialog({
            themeColors: this.themeColors,
            title: I18n.t('backup_success'),
            message: I18n.t('backup_success_msg'),
            titleIcon: CupertinoIcons.checkmark_circle,
            titleIconColor: '#4CAF50',
            confirmText: I18n.t('confirm'),
          }),
          autoCancel: true,
          alignment: DialogAlignment.Center,
          customStyle: true,
          maskColor: 'rgba(0, 0, 0, 0.6)',
          backgroundBlurStyle: BlurStyle.Regular,
        });
        this.confirmDialogController.open();
      } else {
        hilog.info(DOMAIN, TAG, 'Layout backup cancelled by user');
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Layout backup error: %{public}s', (err as Error).message);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      promptAction.showToast({
        message: I18n.tf1('backup_failed_fmt', 'error', (err as Error).message),
        duration: 3000
      });
    }
  }

  /**
   * 执行布局恢复
   * Requirements: 6.1, 6.2, 6.3, 6.4, 6.5
   */
  private async onRestoreLayout(): Promise<void> {
    hilog.info(DOMAIN, TAG, 'Restore layout clicked');

    try {
      // 使用目录选择器让用户选择包含备份文件的源目录
      const documentSelectOptions = new picker.DocumentSelectOptions();
      documentSelectOptions.maxSelectNumber = 1;
      documentSelectOptions.selectMode = picker.DocumentSelectMode.FOLDER;

      const documentPicker = new picker.DocumentViewPicker(getContext(this));
      const selectResult = await documentPicker.select(documentSelectOptions);

      if (selectResult && selectResult.length > 0) {
        const srcDirUri = selectResult[0];
        hilog.info(DOMAIN, TAG, 'Selected restore source directory: %{public}s', srcDirUri);

        // 调用 LayoutBackupManager 执行恢复
        const backupManager = new LayoutBackupManager(getContext(this) as common.UIAbilityContext);
        await backupManager.restoreInternalLayout(srcDirUri);

        hilog.info(DOMAIN, TAG, 'Layout restore completed successfully');

        // 成功时显示确认弹窗
        this.confirmDialogController = new CustomDialogController({
          builder: ConfirmDialog({
            themeColors: this.themeColors,
            title: I18n.t('restore_success'),
            message: I18n.t('restore_success_msg'),
            titleIcon: CupertinoIcons.checkmark_circle,
            titleIconColor: '#4CAF50',
            confirmText: I18n.t('confirm'),
          }),
          autoCancel: true,
          alignment: DialogAlignment.Center,
          customStyle: true,
          maskColor: 'rgba(0, 0, 0, 0.6)',
          backgroundBlurStyle: BlurStyle.Regular,
        });
        this.confirmDialogController.open();
      } else {
        hilog.info(DOMAIN, TAG, 'Layout restore cancelled by user');
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Layout restore error: %{public}s', (err as Error).message);
      SoundEffectManager.getInstance().play(SoundEffect.FAIL);
      promptAction.showToast({
        message: I18n.tf1('restore_failed_fmt', 'error', (err as Error).message),
        duration: 3000
      });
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

          Text(I18n.t('page_system'))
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
            // 固件设置分组
            this.buildSectionHeader(I18n.t('section_firmware'))

            // 内部固件设置入口
            // Requirements: 4.1
            ButtonSettingItem({
              title: I18n.t('internal_firmware'),
              description: I18n.t('internal_firmware_page_desc'),
              showArrow: true,
              onItemClick: () => {
                this.navigateToFirmwareSettings();
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 自定义BIOS设置入口
            // Requirements: 4.2
            ButtonSettingItem({
              title: I18n.t('custom_bios'),
              description: I18n.t('custom_bios_page_desc'),
              showArrow: true,
              onItemClick: () => {
                this.navigateToCustomBiosSettings();
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 性能设置分组
            this.buildSectionHeader(I18n.t('section_performance'))

            // JIT开关
            // Requirements: 4.3, 4.4, 4.5
            ToggleSettingItem({
              title: I18n.t('enable_jit'),
              description: this.isJitSupported ? I18n.t('enable_jit_desc') : this.jitUnsupportedReason,
              isOn: this.enableJit,
              disabled: !this.isJitSupported,
              requiresRestart: this.isJitSupported,
              onToggle: (isOn: boolean) => {
                this.onJitToggle(isOn);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // NOTE: 布局备份/恢复功能已隐藏 — 对齐 Android 原版 feature_switches.xml:
            // <bool name="settings_backup_restore_enabled">false</bool>
            // 原版中 backup_internal_layout / restore_internal_layout 通过 feature flag 隐藏，属于未发布功能

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // DSiWare 管理分组 — 对齐 Android DSiWareManagerActivity，
            // 原版从主界面/系统设置进入，此处作为系统设置子入口（与固件/BIOS 同属 DSi 系统管理范畴）
            this.buildSectionHeader(I18n.t('section_dsi'))

            ButtonSettingItem({
              title: I18n.t('dsiware_manager'),
              description: I18n.t('dsiware_page_desc'),
              showArrow: true,
              onItemClick: () => {
                this.navigateToDSiWareManager();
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
      .fontSize(FONT_SIZE_SETTING_DESC)
      .fontColor(TEXT_SECONDARY)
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
