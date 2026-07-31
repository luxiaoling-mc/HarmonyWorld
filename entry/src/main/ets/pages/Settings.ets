/**
 * melonDS HarmonyOS Port - 主设置页面
 *
 * 设置分类入口页面，展示9大类设置并提供导航到各分类页面。
 * 宽屏模式下使用 Navigation 分栏布局：左侧分类列表 + 右侧详情页。
 * 默认激活通用设置（左侧高亮 + 右侧显示通用设置内容）。
 *
 * Requirements: 14.1, 14.2, 14.3, 14.4
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { WaveBackground } from '../components/theme/WaveBackground';
import { ThemeManager } from '../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../types/ThemeTypes';
import { CupertinoIcons } from '../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../utils/SoundEffectManager';
import { PAGE_TRANSITION_DURATION } from '../utils/PageTransitionHelper';
import { WIDE_SCREEN_BREAKPOINT, TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG, ICON_SIZE_DIALOG_TITLE, DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT } from '../types/UIConstants';
import { GeneralSettingsContent } from '../components/settings/content/GeneralSettingsContent';
import { InputSettingsContent } from '../components/settings/content/InputSettingsContent';
import { VideoSettingsContent } from '../components/settings/content/VideoSettingsContent';
import { AudioSettingsContent } from '../components/settings/content/AudioSettingsContent';
import { SaveFilesSettingsContent } from '../components/settings/content/SaveFilesSettingsContent';
import { SystemSettingsContent } from '../components/settings/content/SystemSettingsContent';
import { RetroAchievementsSettingsContent } from '../components/settings/content/RetroAchievementsSettingsContent';
import { AboutSettingsContent } from '../components/settings/content/AboutSettingsContent';
import { I18n } from '../utils/I18nManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_Settings';

/**
 * 设置分类信息接口
 */
interface SettingsCategoryInfo {
  key: string;
  title: string;
  description: string;
  route: string;
  icon: string;
}

@Entry
@Component
struct Settings {
  @State themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  // 宽屏适配
  @State isWideScreen: boolean = false;
  @State screenWidthVp: number = 0;
  @State selectedCategoryKey: string = 'general';

  private navPathStack: NavPathStack = new NavPathStack();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private displayCallback: (displayId: number) => void = () => {};
  private soundEffectManager: SoundEffectManager = SoundEffectManager.getInstance();

  private getCategories(): SettingsCategoryInfo[] {
    return [
      { key: 'general', title: I18n.t('cat_general'), description: I18n.t('cat_general_desc'), route: 'pages/settings/GeneralSettings', icon: CupertinoIcons.sun_max },
      { key: 'input', title: I18n.t('cat_input'), description: I18n.t('cat_input_desc'), route: 'pages/settings/InputSettings', icon: CupertinoIcons.game_controller },
      { key: 'video', title: I18n.t('cat_video'), description: I18n.t('cat_video_desc'), route: 'pages/settings/VideoSettings', icon: CupertinoIcons.photo },
      { key: 'audio', title: I18n.t('cat_audio'), description: I18n.t('cat_audio_desc'), route: 'pages/settings/AudioSettings', icon: CupertinoIcons.volume_up },
      { key: 'save_files', title: I18n.t('cat_save'), description: I18n.t('cat_save_desc'), route: 'pages/settings/SaveFilesSettings', icon: CupertinoIcons.folder },
      { key: 'system', title: I18n.t('cat_system'), description: I18n.t('cat_system_desc'), route: 'pages/settings/SystemSettings', icon: CupertinoIcons.gear },
      { key: 'retro_achievements', title: I18n.t('cat_ra'), description: I18n.t('cat_ra_desc'), route: 'pages/settings/RetroAchievementsSettings', icon: CupertinoIcons.rosette },
      { key: 'about', title: I18n.t('cat_about'), description: I18n.t('cat_about_desc'), route: 'pages/settings/AboutSettings', icon: CupertinoIcons.info_circle }
    ];
  }

  async aboutToAppear(): Promise<void> {
    await this.initializeTheme();
    this.initOrientationDetection();
    await this.soundEffectManager.initialize(this.context);
    await I18n.init(this.context);
    // 宽屏默认激活通用设置
    if (this.isWideScreen) {
      this.navPathStack.pushPath({ name: 'general' }, false);
    }
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
    try { display.off('change', this.displayCallback); } catch (_e) { /* ignore */ }
  }

  private initOrientationDetection(): void {
    try {
      const defaultDisplay = display.getDefaultDisplaySync();
      const densityPixels = defaultDisplay.densityPixels || 1;
      this.screenWidthVp = defaultDisplay.width / densityPixels;
      this.isWideScreen = this.screenWidthVp >= WIDE_SCREEN_BREAKPOINT;

      this.displayCallback = (_displayId: number) => {
        try {
          const currentDisplay = display.getDefaultDisplaySync();
          const dp = currentDisplay.densityPixels || 1;
          this.screenWidthVp = currentDisplay.width / dp;
          const wasWide = this.isWideScreen;
          this.isWideScreen = this.screenWidthVp >= WIDE_SCREEN_BREAKPOINT;
          if (!wasWide && this.isWideScreen && this.navPathStack.size() === 0) {
            this.navPathStack.pushPath({ name: 'general' }, false);
            this.selectedCategoryKey = 'general';
          }
        } catch (error) {
          hilog.error(DOMAIN, TAG, 'Display change error: %{public}s', JSON.stringify(error));
        }
      };
      display.on('change', this.displayCallback);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Init screen detection error: %{public}s', JSON.stringify(error));
    }
  }

  private async initializeTheme(): Promise<void> {
    try {
      if (!this.themeManager.isInitialized()) {
        await this.themeManager.init(this.context);
      }
      this.themeColors = this.themeManager.getCurrentColors();
      this.themeChangeListener = (_theme: NDSTheme) => {
        this.themeColors = this.themeManager.getCurrentColors();
      };
      this.themeManager.addListener(this.themeChangeListener);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Init theme error: %{public}s', JSON.stringify(error));
    }
  }

  private goBack(): void {
    SoundEffectManager.getInstance().play(SoundEffect.BACK);
    router.back();
  }

  private onCategoryClick(category: SettingsCategoryInfo): void {
    if (this.isWideScreen) {
      if (this.selectedCategoryKey !== category.key) {
        this.selectedCategoryKey = category.key;
        this.navPathStack.clear();
        this.navPathStack.pushPath({ name: category.key }, false);
      }
    } else {
      router.pushUrl({ url: category.route }).catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'Navigation failed: %{public}s', err.message);
      });
    }
  }

  @Builder
  ItemDivider() {
    Row()
      .width('100%')
      .height(1)
      .backgroundColor($r('sys.color.ohos_id_color_list_separator'))
      .margin({ left: 16 })
  }

  @Builder
  buildCategoryItem(category: SettingsCategoryInfo, index: number) {
    Column() {
      Row() {
        if (category.icon.length > 0) {
          Text(category.icon)
            .fontFamily('CupertinoIcons')
            .fontSize(22)
            .fontColor('#FFFFFF')
            .margin({ right: 14 })
            .textAlign(TextAlign.Center)
            .width(24)
        }
        Column() {
          Text(category.title)
            .fontSize(16)
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Medium)
            .width('100%')
          if (category.description.length > 0) {
            Text(category.description)
              .fontSize(14)
              .fontColor('rgba(255, 255, 255, 0.7)')
              .margin({ top: 4 })
              .width('100%')
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        if (!this.isWideScreen) {
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(16)
            .fontColor(['rgba(255, 255, 255, 0.7)'])
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor(this.isWideScreen && this.selectedCategoryKey === category.key
        ? 'rgba(255, 255, 255, 0.25)' : 'rgba(255, 255, 255, 0.15)')
      .borderRadius(0)
      .onFocus(() => {
        SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
      })
      .onClick(() => {
        SoundEffectManager.getInstance().play(this.isWideScreen ? SoundEffect.SELECT : SoundEffect.DECIDE);
        this.onCategoryClick(category);
      })

      if (index < this.getCategories().length - 1) {
        this.ItemDivider()
      }
    }
  }

  @Builder
  buildCategoryList() {
    Column() {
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

        Text(I18n.t('settings'))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .margin({ left: 16 })

        Blank()
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      Scroll() {
        Column({ space: 0 }) {
          ForEach(this.getCategories(), (category: SettingsCategoryInfo, index: number) => {
            this.buildCategoryItem(category, index)
          }, (category: SettingsCategoryInfo) => category.key)
        }
        .width('100%')
        .padding(this.isWideScreen ? { right: 8, left: 8 } : {})
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
  }

  /**
   * NavDestination 构建器：根据分类 key 创建对应的详情页内容
   */
  @Builder
  settingsNavDestination(name: string, _param: Object) {
    if (name === 'general') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_general'))
          GeneralSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'input') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_input'))
          InputSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'video') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_video'))
          VideoSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'audio') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_audio'))
          AudioSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'save_files') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_save'))
          SaveFilesSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'system') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_system'))
          SystemSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'retro_achievements') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_ra'))
          RetroAchievementsSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    } else if (name === 'about') {
      NavDestination() {
        Column() {
          this.buildDetailTitleBar(I18n.t('cat_about'))
          AboutSettingsContent()
        }.width('100%').height('100%').padding({ left: 8, right: 8 })
      }.hideTitleBar(true).backgroundColor(Color.Transparent)
      .systemTransition(NavigationSystemTransitionType.NONE)
    }
  }

  /**
   * 构建详情页标题栏（宽屏右侧面板）
   */
  @Builder
  buildDetailTitleBar(title: string) {
    Row() {
      Text(title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .margin({ left: 16 })
      Blank()
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }

  build() {
    Stack() {
      // 波浪背景动画层
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      // 主内容层
      if (this.isWideScreen) {
        // 宽屏模式：Navigation 分栏布局
        Navigation(this.navPathStack) {
          this.buildCategoryList()
        }
        .navDestination(this.settingsNavDestination)
        .mode(NavigationMode.Split)
        .navBarPosition(NavBarPosition.Start)
        .navBarWidth('50%')
        .navBarWidthRange([320, 480])
        .minContentWidth(360)
        .hideTitleBar(true)
        .hideToolBar(true)
        .enableDragBar(false)
        .width('100%')
        .height('100%')
      } else {
        // 窄屏模式：传统列表布局
        this.buildCategoryList()
      }
    }
    .width('100%')
    .height('100%')
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
