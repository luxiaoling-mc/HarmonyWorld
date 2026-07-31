/**
 * melonDS HarmonyOS Port - 回放设置子页面
 *
 * 配置回放功能，包括回放开关、回放周期和回放窗口。
 *
 * Requirements: 1.5, 1.6, 1.7, 1.8, 1.9
 * - 1.5: THE Settings_Page SHALL display a rewind toggle switch with default value OFF
 * - 1.6: WHEN rewind is enabled, THE Settings_Page SHALL show sub-settings for rewind period and rewind window
 * - 1.7: THE Settings_Page SHALL display a rewind period slider with range 1-60 seconds and default 10 seconds
 * - 1.8: THE Settings_Page SHALL display a rewind window slider with range 10 seconds to 5 minutes and default 1 minute
 * - 1.9: WHEN rewind settings change, THE Settings_Page SHALL display estimated maximum memory usage
 * - 14.5: WHEN navigating to a sub-page, THE Settings_Page SHALL use router with parameters
 * - 14.6: THE Settings_Page SHALL support swipe-back gesture for navigation
 * - 14.7: THE Settings_Page SHALL preserve scroll position when returning from sub-pages
 */

import { router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ToggleSettingItem } from '../../components/settings/ToggleSettingItem';
import { SliderSettingItem } from '../../components/settings/SliderSettingItem';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { FONT_SIZE_MIN, TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG, ICON_SIZE_DIALOG_TITLE, DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT } from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RewindSettings';

/**
 * 路由参数接口
 */
interface RouterParams {
  /** 父页面滚动位置 */
  parentScrollPosition?: number;
}

/**
 * DS 状态帧大小估算常量
 * 基于 melonDS 的状态保存大小估算
 */
const DS_STATE_FRAME_SIZE_KB = 512; // 每帧状态约 512KB

@Entry
@Component
struct RewindSettings {
  @State private isLoading: boolean = true;

  // 主题相关状态
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  // 回放设置状态
  @State private enableRewind: boolean = false;
  @State private rewindPeriod: number = 10; // 1-60 秒
  @State private rewindWindow: number = 60; // 10-300 秒 (10秒-5分钟)

  // 计算的内存使用量
  @State private estimatedMemoryMB: number = 0;

  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;

  /**
   * 页面即将显示时处理参数并加载设置
   * Requirements: 14.5, 14.7
   */
  aboutToAppear(): void {
    const params = router.getParams() as RouterParams | undefined;
    if (params?.parentScrollPosition !== undefined) {
      hilog.info(DOMAIN, TAG, 'Received parent scroll position: %{public}d', params.parentScrollPosition);
    }
    hilog.info(DOMAIN, TAG, 'RewindSettings page appeared');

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
      // 加载回放开关
      this.enableRewind = await this.settingsManager.get<boolean>('enable_rewind', false);

      // 加载回放周期 (1-60秒)
      this.rewindPeriod = await this.settingsManager.get<number>('rewind_period', 10);

      // 加载回放窗口 (10-300秒)
      this.rewindWindow = await this.settingsManager.get<number>('rewind_window', 60);

      // 计算内存使用量
      this.calculateMemoryUsage();

      this.isLoading = false;
      hilog.info(DOMAIN, TAG, 'Rewind settings loaded: enabled=%{public}s, period=%{public}d, window=%{public}d',
        this.enableRewind.toString(), this.rewindPeriod, this.rewindWindow);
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
   * 计算预估内存使用量
   * Requirements: 1.9
   *
   * 计算公式: 帧数 = 回放窗口 / 回放周期
   * 内存 = 帧数 * 每帧大小
   */
  private calculateMemoryUsage(): void {
    if (!this.enableRewind) {
      this.estimatedMemoryMB = 0;
      return;
    }

    // 计算需要保存的帧数
    const frameCount = Math.ceil(this.rewindWindow / this.rewindPeriod);

    // 计算总内存 (KB -> MB)
    const totalKB = frameCount * DS_STATE_FRAME_SIZE_KB;
    this.estimatedMemoryMB = Math.round(totalKB / 1024 * 10) / 10; // 保留一位小数

    hilog.info(DOMAIN, TAG, 'Memory estimation: %{public}d frames, %{public}s MB',
      frameCount, this.estimatedMemoryMB.toString());
  }

  /**
   * 处理回放开关变更
   * Requirements: 1.5, 1.6
   */
  private async onRewindToggle(isOn: boolean): Promise<void> {
    this.enableRewind = isOn;

    await this.settingsManager.set('enable_rewind', isOn);
    hilog.info(DOMAIN, TAG, 'Rewind enabled changed to: %{public}s', isOn.toString());

    // 重新计算内存使用量
    this.calculateMemoryUsage();
  }

  /**
   * 处理回放周期变更
   * Requirements: 1.7
   */
  private async onRewindPeriodChange(value: number): Promise<void> {
    this.rewindPeriod = value;

    await this.settingsManager.set('rewind_period', value);
    hilog.info(DOMAIN, TAG, 'Rewind period changed to: %{public}d seconds', value);

    // 重新计算内存使用量
    this.calculateMemoryUsage();
  }

  /**
   * 处理回放窗口变更
   * Requirements: 1.8
   */
  private async onRewindWindowChange(value: number): Promise<void> {
    this.rewindWindow = value;

    await this.settingsManager.set('rewind_window', value);
    hilog.info(DOMAIN, TAG, 'Rewind window changed to: %{public}d seconds', value);

    // 重新计算内存使用量
    this.calculateMemoryUsage();
  }

  /**
   * 格式化回放周期显示
   */
  private formatRewindPeriod(value: number): string {
    return I18n.tf1('seconds_value_fmt', 'value', value);
  }

  /**
   * 格式化回放窗口显示
   * 将秒数转换为更友好的格式
   */
  private formatRewindWindow(value: number): string {
    if (value >= 60) {
      const minutes = Math.floor(value / 60);
      const seconds = value % 60;
      if (seconds === 0) {
        return I18n.tf1('minutes_value_fmt', 'value', minutes);
      }
      return I18n.tf2('min_sec_format', 'm', minutes, 's', seconds);
    }
    return I18n.tf1('seconds_value_fmt', 'value', value);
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

          Text(I18n.t('page_rewind'))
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
            // 回放功能说明
            this.buildInfoCard()

            // 回放开关
            // Requirements: 1.5
            this.buildSectionHeader(I18n.t('section_rewind_func'))

            ToggleSettingItem({
              title: I18n.t('enable_rewind'),
              description: I18n.t('enable_rewind_desc'),
              isOn: this.enableRewind,
              onToggle: (isOn: boolean) => {
                this.onRewindToggle(isOn);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 回放子设置 (依赖回放开关)
            // Requirements: 1.6, 1.7, 1.8
            this.buildSectionHeader(I18n.t('section_rewind_params'))

            // 回放周期滑块
            // Requirements: 1.7
            SliderSettingItem({
              title: I18n.t('rewind_period'),
              description: I18n.t('rewind_period_desc'),
              value: this.rewindPeriod,
              min: 1,
              max: 60,
              step: 1,
              disabled: !this.enableRewind,
              formatValue: (value: number) => this.formatRewindPeriod(value),
              onChange: (value: number) => {
                this.onRewindPeriodChange(value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 回放窗口滑块
            // Requirements: 1.8
            SliderSettingItem({
              title: I18n.t('rewind_window'),
              description: I18n.t('rewind_window_desc'),
              value: this.rewindWindow,
              min: 10,
              max: 300,
              step: 10,
              disabled: !this.enableRewind,
              formatValue: (value: number) => this.formatRewindWindow(value),
              onChange: (value: number) => {
                this.onRewindWindowChange(value);
              }
            })

            Divider()
              .strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 16 })

            // 内存使用量显示
            // Requirements: 1.9
            this.buildMemoryUsageCard()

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

  /**
   * 构建功能说明卡片
   */
  @Builder
  buildInfoCard() {
    Column() {
      Row() {
        SymbolGlyph($r('sys.symbol.info_circle'))
          .fontSize(20)
          .fontColor(['rgba(255, 255, 255, 0.7)'])

        Text(I18n.t('about_rewind'))
          .fontSize(14)
          .fontColor('#FFFFFF')
          .fontWeight(FontWeight.Medium)
          .margin({ left: 8 })
      }
      .width('100%')

      Text(I18n.t('rewind_desc'))
        .fontSize(13)
        .fontColor('rgba(255, 255, 255, 0.7)')
        .margin({ top: 8 })
        .width('100%')
    }
    .width('100%')
    .padding(16)
    .margin({ left: 16, right: 16, top: 16 })
    .backgroundColor('rgba(255, 255, 255, 0.15)')
    .borderRadius(12)
  }

  /**
   * 构建内存使用量显示卡片
   * Requirements: 1.9
   */
  @Builder
  buildMemoryUsageCard() {
    Column() {
      Row() {
        SymbolGlyph($r('sys.symbol.rectangle_stack'))
          .fontSize(20)
          .fontColor(['rgba(255, 255, 255, 0.7)'])

        Text(I18n.t('estimated_memory'))
          .fontSize(14)
          .fontColor('#FFFFFF')
          .fontWeight(FontWeight.Medium)
          .margin({ left: 8 })

        Blank()

        Text(this.enableRewind ? I18n.tf1('approx_mb', 'value', this.estimatedMemoryMB) : I18n.t('not_enabled'))
          .fontSize(14)
          .fontColor(this.enableRewind ?
            (this.estimatedMemoryMB > 500 ? '#FFD700' : '#FFFFFF') :
            'rgba(255, 255, 255, 0.5)')
          .fontWeight(FontWeight.Medium)
      }
      .width('100%')

      if (this.enableRewind) {
        // 内存使用进度条
        Column() {
          Progress({
            value: Math.min(this.estimatedMemoryMB, 1024),
            total: 1024,
            type: ProgressType.Linear
          })
            .width('100%')
            .height(8)
            .color(this.estimatedMemoryMB > 500 ? '#FFD700' : '#4A8080')
            .backgroundColor('rgba(255, 255, 255, 0.2)')
            .borderRadius(4)

          Row() {
            Text('0 MB')
              .fontSize(FONT_SIZE_MIN)
              .fontColor('rgba(255, 255, 255, 0.5)')

            Blank()

            Text('1024 MB')
              .fontSize(FONT_SIZE_MIN)
              .fontColor('rgba(255, 255, 255, 0.5)')
          }
          .width('100%')
          .margin({ top: 4 })
        }
        .width('100%')
        .margin({ top: 12 })

        // 计算详情
        Text(I18n.tf1('saved_frames', 'count', Math.ceil(this.rewindWindow / this.rewindPeriod)))
          .fontSize(FONT_SIZE_MIN)
          .fontColor('rgba(255, 255, 255, 0.7)')
          .margin({ top: 8 })
          .width('100%')

        if (this.estimatedMemoryMB > 500) {
          Row() {
            SymbolGlyph($r('sys.symbol.exclamationmark_triangle'))
              .fontSize(14)
              .fontColor(['#FFD700'])

            Text(I18n.t('high_memory_warning'))
              .fontSize(FONT_SIZE_MIN)
              .fontColor('#FFD700')
              .margin({ left: 4 })
          }
          .width('100%')
          .margin({ top: 8 })
        }
      }
    }
    .width('100%')
    .padding(16)
    .margin({ left: 16, right: 16, top: 16 })
    .backgroundColor('rgba(255, 255, 255, 0.15)')
    .borderRadius(12)
    .opacity(this.enableRewind ? 1.0 : 0.6)
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
