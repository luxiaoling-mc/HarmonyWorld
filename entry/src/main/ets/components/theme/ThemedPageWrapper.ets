/**
 * melonDS HarmonyOS Port - 主题页面包装组件
 *
 * 为页面提供统一的主题背景支持，包括波浪动画背景。
 * 使用此组件可以轻松为任何页面添加主题背景。
 */

import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WaveBackground } from './WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';

const DOMAIN = 0x0000;
const TAG = 'ThemedPageWrapper';

@Component
export struct ThemedPageWrapper {
  /** 页面内容构建器 */
  @BuilderParam content: () => void;

  /** 主题颜色状态 */
  @State themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };

  /** 波浪动画播放状态 */
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;

  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;

  aboutToAppear(): void {
    this.initializeTheme();
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
  }

  /**
   * 初始化主题
   */
  private initializeTheme(): void {
    try {
      this.themeColors = this.themeManager.getCurrentColors();

      this.themeChangeListener = (_theme: NDSTheme) => {
        this.themeColors = this.themeManager.getCurrentColors();
      };
      this.themeManager.addListener(this.themeChangeListener);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize theme: %{public}s', JSON.stringify(error));
    }
  }

  build() {
    Stack() {
      // 波浪背景动画层
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      // 页面内容层
      Column() {
        this.content()
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }
}
