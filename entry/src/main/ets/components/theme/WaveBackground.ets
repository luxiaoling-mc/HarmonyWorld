/**
 * melonDS HarmonyOS Port - 波浪背景动画组件
 *
 * 参考 PPSSPP 的 WaveAnimation 实现，在背景上渲染双层动态波浪效果。
 * 优化版本：使用 Path 绘制而非大量矩形，大幅提升性能。
 *
 * Requirements: 5.3, 5.4, 5.6, 5.7, 9.1, 9.2, 9.3, 9.4, 9.6
 */

import { NDSThemeColors } from '../../types/ThemeTypes';

/** 动画帧间隔（毫秒），约 30 FPS */
const ANIMATION_FRAME_INTERVAL: number = 33;
/** 颜色过渡持续时间（毫秒） */
const COLOR_TRANSITION_DURATION: number = 300;

/**
 * 波浪背景动画组件
 * 参考 PPSSPP 的 WaveAnimation 实现双层波浪效果
 */
@Component
export struct WaveBackground {
  /** 主题颜色 */
  @Prop @Watch('onThemeColorsChange') themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  /** 是否播放动画 */
  @Prop @Watch('onIsPlayingChange') isPlaying: boolean = true;
  /** 动画速度 */
  @Prop speed: number = 1.0;

  /** 动画时间（秒） */
  @State private time: number = 0;
  /** Canvas 宽度 */
  @State private canvasWidth: number = 0;
  /** Canvas 高度 */
  @State private canvasHeight: number = 0;

  /** Canvas 渲染设置 */
  private canvasSettings: RenderingContextSettings = new RenderingContextSettings(true);
  /** Canvas 渲染上下文 */
  private canvasContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.canvasSettings);
  /** 动画帧 ID */
  private animationFrameId: number = 0;
  /** 动画是否运行中 */
  private isAnimating: boolean = false;
  /** 上一次的主题颜色 */
  private previousColors: NDSThemeColors | null = null;
  /** 颜色过渡开始时间 */
  private colorTransitionStartTime: number = 0;
  /** 是否正在进行颜色过渡 */
  private isColorTransitioning: boolean = false;
  /** 应用是否在前台 */
  private isAppInForeground: boolean = true;
  /** 上一帧时间戳 */
  private lastFrameTime: number = 0;

  start(): void {
    if (this.isAnimating) return;
    this.isAnimating = true;
    this.lastFrameTime = Date.now();
    this.scheduleNextFrame();
  }

  stop(): void {
    this.isAnimating = false;
    if (this.animationFrameId !== 0) {
      clearInterval(this.animationFrameId);
      this.animationFrameId = 0;
    }
  }

  private scheduleNextFrame(): void {
    if (this.animationFrameId !== 0) {
      clearInterval(this.animationFrameId);
    }
    this.animationFrameId = setInterval(() => {
      this.animate();
    }, ANIMATION_FRAME_INTERVAL);
  }

  pauseForBackground(): void {
    this.isAppInForeground = false;
    this.stop();
  }

  resumeFromBackground(): void {
    this.isAppInForeground = true;
    if (this.isPlaying) this.start();
  }

  transitionToColors(newColors: NDSThemeColors): void {
    this.previousColors = {
      primary: this.themeColors.primary,
      gradientStart: this.themeColors.gradientStart,
      gradientEnd: this.themeColors.gradientEnd,
      accent: this.themeColors.accent
    };
    this.colorTransitionStartTime = Date.now();
    this.isColorTransitioning = true;
  }

  private getCurrentRenderColors(): NDSThemeColors {
    if (!this.isColorTransitioning || !this.previousColors) {
      return this.themeColors;
    }
    const elapsed = Date.now() - this.colorTransitionStartTime;
    const progress = Math.min(elapsed / COLOR_TRANSITION_DURATION, 1);
    const easedProgress = 1 - Math.pow(1 - progress, 3);

    if (progress >= 1) {
      this.isColorTransitioning = false;
      this.previousColors = null;
      return this.themeColors;
    }

    return {
      primary: this.interpolateColor(this.previousColors.primary, this.themeColors.primary, easedProgress),
      gradientStart: this.interpolateColor(this.previousColors.gradientStart, this.themeColors.gradientStart, easedProgress),
      gradientEnd: this.interpolateColor(this.previousColors.gradientEnd, this.themeColors.gradientEnd, easedProgress),
      accent: this.interpolateColor(this.previousColors.accent, this.themeColors.accent, easedProgress)
    };
  }

  onIsPlayingChange(): void {
    if (this.isPlaying && this.isAppInForeground) {
      this.start();
    } else {
      this.stop();
    }
  }

  onThemeColorsChange(): void {
    if (this.isAnimating && !this.isColorTransitioning) {
      this.transitionToColors(this.themeColors);
    }
    if (!this.isAnimating) {
      this.drawWaves();
    }
  }

  private animate(): void {
    if (!this.isAnimating || !this.isPlaying || !this.isAppInForeground) {
      this.stop();
      return;
    }
    const now = Date.now();
    const deltaTime = (now - this.lastFrameTime) / 1000;
    this.lastFrameTime = now;
    this.time += deltaTime * this.speed;
    this.drawWaves();
  }

  /**
   * 绘制波浪 - 优化版本
   * 使用 Path 绘制波浪轮廓，而非大量矩形
   */
  private drawWaves(): void {
    if (this.canvasWidth === 0 || this.canvasHeight === 0) return;

    const ctx = this.canvasContext;
    const t = this.time;
    const w = this.canvasWidth;
    const h = this.canvasHeight;

    const renderColors = this.getCurrentRenderColors();

    // 清除画布
    ctx.clearRect(0, 0, w, h);

    // 使用较大的步长以提升性能（每 4 像素一个点）
    const step = 4;

    // 绘制两层波浪
    this.drawWavePath(ctx, t, w, h, step, renderColors, 0);
    this.drawWavePath(ctx, t, w, h, step, renderColors, 1);
  }

  /**
   * 使用 Path 绘制单层波浪
   */
  private drawWavePath(
    ctx: CanvasRenderingContext2D,
    t: number,
    w: number,
    h: number,
    step: number,
    colors: NDSThemeColors,
    waveIndex: number
  ): void {
    ctx.beginPath();

    // 从左下角开始
    ctx.moveTo(0, h);

    // 计算波浪路径点
    let firstY = 0;
    for (let x = 0; x <= w; x += step) {
      const i = x * 1280 / w;
      let waveY: number;

      if (waveIndex === 0) {
        waveY = Math.sin(i * 0.005 + t * 0.8) * 0.05 +
                Math.sin(i * 0.002 + t * 0.25) * 0.02 +
                Math.sin(i * 0.001 + t * 0.3) * 0.03 +
                0.625;
      } else {
        waveY = Math.sin(i * 0.0044 + t * 0.4) * 0.07 +
                Math.sin(i * 0.003 + t * 0.1) * 0.02 +
                Math.sin(i * 0.001 + t * 0.3) * 0.01 +
                0.625;
      }

      const y = waveY * h;
      if (x === 0) firstY = y;
      ctx.lineTo(x, y);
    }

    // 连接到右下角并闭合
    ctx.lineTo(w, h);
    ctx.closePath();

    // 创建渐变填充
    const gradient = ctx.createLinearGradient(0, firstY, 0, h);
    const alpha = 0.2;
    gradient.addColorStop(0, this.hexToRgba(colors.gradientStart, alpha));
    gradient.addColorStop(1, this.hexToRgba(colors.gradientEnd, alpha * 0.3));

    ctx.fillStyle = gradient;
    ctx.fill();
  }

  private hexToRgba(hex: string, alpha: number): string {
    const r = parseInt(hex.slice(1, 3), 16);
    const g = parseInt(hex.slice(3, 5), 16);
    const b = parseInt(hex.slice(5, 7), 16);
    return `rgba(${r}, ${g}, ${b}, ${alpha})`;
  }

  private interpolateColor(color1: string, color2: string, ratio: number): string {
    const r1 = parseInt(color1.slice(1, 3), 16);
    const g1 = parseInt(color1.slice(3, 5), 16);
    const b1 = parseInt(color1.slice(5, 7), 16);
    const r2 = parseInt(color2.slice(1, 3), 16);
    const g2 = parseInt(color2.slice(3, 5), 16);
    const b2 = parseInt(color2.slice(5, 7), 16);

    const r = Math.round(r1 + (r2 - r1) * ratio);
    const g = Math.round(g1 + (g2 - g1) * ratio);
    const b = Math.round(b1 + (b2 - b1) * ratio);

    const toHex = (n: number): string => {
      const hex = Math.max(0, Math.min(255, n)).toString(16);
      return hex.length === 1 ? '0' + hex : hex;
    };
    return `#${toHex(r)}${toHex(g)}${toHex(b)}`;
  }

  private hexToNumber(hexColor: string): number {
    const hex = hexColor.startsWith('#') ? hexColor.slice(1) : hexColor;
    return parseInt(hex, 16);
  }

  aboutToAppear(): void {}

  aboutToDisappear(): void {
    this.stop();
  }

  build() {
    Stack() {
      // 渐变背景层
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: [
            [this.hexToNumber(this.themeColors.gradientStart), 0.0],
            [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
            [this.hexToNumber(this.themeColors.accent), 1.0]
          ]
        })

      // Canvas 波浪动画层
      Canvas(this.canvasContext)
        .width('100%')
        .height('100%')
        .onReady(() => {
          if (this.isPlaying) this.start();
        })
        .onAreaChange((_oldValue: Area, newValue: Area) => {
          this.canvasWidth = newValue.width as number;
          this.canvasHeight = newValue.height as number;
          this.drawWaves();
        })
    }
    .width('100%')
    .height('100%')
  }
}
