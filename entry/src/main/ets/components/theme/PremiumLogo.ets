/**
 * melonDS HarmonyOS Port - 高级 Logo 动效组件
 *
 * 为主页 AppBar 的 Logo 增加动效，打造会员尊贵感
 * 参考 PPSSPP Gold 版本的高级视觉效果
 *
 * 动效包括：
 * 1. 光晕呼吸效果 (Glow Pulse) - 柔和的外发光脉动
 * 2. 流光扫过效果 (Shimmer) - 从左到右的高光扫过
 * 3. 微妙的缩放呼吸 - 轻微的大小变化
 * 4. 渐变边框光效 - 旋转的渐变边框
 * 5. 星光闪烁效果 - 随机位置的小星光
 */

import { NDSThemeColors } from '../../types/ThemeTypes';

/** 动画帧间隔（毫秒），约 60 FPS */
const ANIMATION_FRAME_INTERVAL: number = 16;

/** 星光点数据 */
interface StarPoint {
  x: number;
  y: number;
  size: number;
  phase: number;
  speed: number;
}

/**
 * 高级 Logo 动效组件
 */
@Component
export struct PremiumLogo {
  /** Logo 图片资源 */
  @Prop logoResource: Resource = $r('app.media.foreground');
  /** Logo 尺寸 */
  @Prop logoSize: number = 40;
  /** 主题颜色 */
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  /** 是否启用动效 */
  @Prop enableAnimation: boolean = true;
  /** 是否启用流光效果 */
  @Prop enableShimmer: boolean = true;
  /** 是否启用光晕效果 */
  @Prop enableGlow: boolean = true;
  /** 是否启用呼吸缩放 */
  @Prop enableBreathing: boolean = true;
  /** 是否启用边框光效 */
  @Prop enableBorderGlow: boolean = true;

  /** 动画时间 */
  @State private time: number = 0;
  /** 光晕透明度 */
  @State private glowOpacity: number = 0.3;
  /** 流光位置 (0-1) */
  @State private shimmerPosition: number = -0.3;
  /** 呼吸缩放比例 */
  @State private breathScale: number = 1.0;
  /** 边框旋转角度 */
  @State private borderRotation: number = 0;
  /** Canvas 尺寸 */
  @State private canvasSize: number = 0;
  /** 星光点数组 */
  private starPoints: StarPoint[] = [];

  /** Canvas 渲染设置 */
  private canvasSettings: RenderingContextSettings = new RenderingContextSettings(true);
  /** Canvas 渲染上下文 - 用于流光和星光效果 */
  private shimmerContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.canvasSettings);
  /** 动画定时器 ID */
  private animationTimerId: number = 0;
  /** 是否正在动画 */
  private isAnimating: boolean = false;
  /** 上一帧时间 */
  private lastFrameTime: number = 0;
  /** 星光是否已初始化 */
  private starsInitialized: boolean = false;

  aboutToAppear(): void {
    this.initStarPoints();
    if (this.enableAnimation) {
      this.startAnimation();
    }
  }

  aboutToDisappear(): void {
    this.stopAnimation();
  }

  /**
   * 启动动画
   */
  private startAnimation(): void {
    if (this.isAnimating) return;
    this.isAnimating = true;
    this.lastFrameTime = Date.now();

    this.animationTimerId = setInterval(() => {
      this.updateAnimation();
    }, ANIMATION_FRAME_INTERVAL);
  }

  /**
   * 停止动画
   */
  private stopAnimation(): void {
    this.isAnimating = false;
    if (this.animationTimerId !== 0) {
      clearInterval(this.animationTimerId);
      this.animationTimerId = 0;
    }
  }

  /**
   * 初始化星光点
   */
  private initStarPoints(): void {
    if (this.starsInitialized) return;
    this.starsInitialized = true;

    // 创建 5 个随机星光点
    for (let i = 0; i < 5; i++) {
      this.starPoints.push({
        x: Math.random(),
        y: Math.random(),
        size: 1 + Math.random() * 2,
        phase: Math.random() * Math.PI * 2,
        speed: 0.5 + Math.random() * 1.5
      });
    }
  }

  /**
   * 更新动画状态
   */
  private updateAnimation(): void {
    const now = Date.now();
    const deltaTime = (now - this.lastFrameTime) / 1000;
    this.lastFrameTime = now;
    this.time += deltaTime;

    // 更新光晕呼吸效果 (周期约 3 秒)
    if (this.enableGlow) {
      const glowPhase = Math.sin(this.time * 2.1) * 0.5 + 0.5;
      this.glowOpacity = 0.2 + glowPhase * 0.4;
    }

    // 更新流光位置 (周期约 4 秒)
    if (this.enableShimmer) {
      this.shimmerPosition = ((this.time * 0.25) % 1.6) - 0.3;
      this.drawShimmer();
    }

    // 更新呼吸缩放 (周期约 4 秒，非常微妙)
    if (this.enableBreathing) {
      const breathPhase = Math.sin(this.time * 1.57) * 0.5 + 0.5;
      this.breathScale = 1.0 + breathPhase * 0.03;
    }

    // 更新边框旋转 (缓慢旋转)
    if (this.enableBorderGlow) {
      this.borderRotation = (this.time * 30) % 360;
    }
  }

  /**
   * 绘制流光效果
   */
  private drawShimmer(): void {
    if (this.canvasSize === 0) return;

    const ctx = this.shimmerContext;
    const size = this.canvasSize;

    // 清除画布
    ctx.clearRect(0, 0, size, size);

    // 计算流光位置
    const shimmerX = this.shimmerPosition * size;
    const shimmerWidth = size * 0.4;

    // 创建流光渐变
    const gradient = ctx.createLinearGradient(shimmerX, 0, shimmerX + shimmerWidth, 0);
    gradient.addColorStop(0, 'rgba(255, 255, 255, 0)');
    gradient.addColorStop(0.3, 'rgba(255, 255, 255, 0.15)');
    gradient.addColorStop(0.5, 'rgba(255, 255, 255, 0.35)');
    gradient.addColorStop(0.7, 'rgba(255, 255, 255, 0.15)');
    gradient.addColorStop(1, 'rgba(255, 255, 255, 0)');

    // 绘制圆形遮罩内的流光
    ctx.save();
    ctx.beginPath();
    ctx.arc(size / 2, size / 2, size / 2 - 2, 0, Math.PI * 2);
    ctx.clip();

    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, size, size);

    // 绘制星光点
    this.drawStars(ctx, size);

    ctx.restore();
  }

  /**
   * 绘制星光闪烁效果
   */
  private drawStars(ctx: CanvasRenderingContext2D, size: number): void {
    for (const star of this.starPoints) {
      // 计算星光亮度（闪烁效果）
      const brightness = Math.sin(this.time * star.speed + star.phase) * 0.5 + 0.5;
      const alpha = brightness * 0.8;

      if (alpha < 0.1) continue;

      const x = star.x * size;
      const y = star.y * size;
      const starSize = star.size * (0.8 + brightness * 0.4);

      // 绘制星光（十字形）
      ctx.fillStyle = `rgba(255, 255, 255, ${alpha})`;

      // 中心点
      ctx.beginPath();
      ctx.arc(x, y, starSize * 0.5, 0, Math.PI * 2);
      ctx.fill();

      // 水平光芒
      ctx.fillRect(x - starSize * 1.5, y - 0.5, starSize * 3, 1);

      // 垂直光芒
      ctx.fillRect(x - 0.5, y - starSize * 1.5, 1, starSize * 3);
    }
  }

  /**
   * 获取光晕颜色
   */
  private getGlowColor(): string {
    // 使用主题的 primary 颜色作为光晕基色
    return this.themeColors.primary;
  }

  /**
   * 获取边框渐变颜色
   */
  private getBorderGradientColors(): [ResourceColor, number][] {
    const primary = this.hexToNumber(this.themeColors.primary);
    const accent = this.hexToNumber(this.themeColors.accent);
    const gradientStart = this.hexToNumber(this.themeColors.gradientStart);

    return [
      [primary, 0.0],
      [accent, 0.33],
      [gradientStart, 0.66],
      [primary, 1.0]
    ];
  }

  /**
   * 十六进制颜色转数字
   */
  private hexToNumber(hexColor: string): number {
    const hex = hexColor.startsWith('#') ? hexColor.slice(1) : hexColor;
    return parseInt(hex, 16);
  }

  build() {
    Stack() {
      // 层 1: 外发光效果
      if (this.enableGlow) {
        Column()
          .width(this.logoSize + 16)
          .height(this.logoSize + 16)
          .borderRadius((this.logoSize + 16) / 2)
          .backgroundColor('transparent')
          .shadow({
            radius: 20,
            color: this.getGlowColor(),
            offsetX: 0,
            offsetY: 0
          })
          .opacity(this.glowOpacity)
      }

      // 层 2: 旋转渐变边框
      if (this.enableBorderGlow) {
        Column()
          .width(this.logoSize + 6)
          .height(this.logoSize + 6)
          .borderRadius((this.logoSize + 6) / 2)
          .linearGradient({
            angle: this.borderRotation,
            colors: this.getBorderGradientColors()
          })
          .opacity(0.6)
      }

      // 层 3: 内部背景（遮盖边框中心）
      Column()
        .width(this.logoSize + 2)
        .height(this.logoSize + 2)
        .borderRadius((this.logoSize + 2) / 2)
        .backgroundColor('rgba(0, 0, 0, 0.3)')

      // 层 4: Logo 图片（带呼吸缩放）
      Image(this.logoResource)
        .width(this.logoSize)
        .height(this.logoSize)
        .objectFit(ImageFit.Contain)
        .scale({ x: this.breathScale, y: this.breathScale })

      // 层 5: 流光效果 Canvas
      if (this.enableShimmer) {
        Canvas(this.shimmerContext)
          .width(this.logoSize)
          .height(this.logoSize)
          .onReady(() => {
            this.drawShimmer();
          })
          .onAreaChange((_oldValue: Area, newValue: Area) => {
            this.canvasSize = newValue.width as number;
            this.drawShimmer();
          })
      }
    }
    .width(this.logoSize + 16)
    .height(this.logoSize + 16)
    .alignContent(Alignment.Center)
  }
}
