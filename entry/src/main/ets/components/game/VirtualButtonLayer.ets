/**
 * VirtualButtonLayer - 虚拟按键叠加层组件
 *
 * 完全对齐 Android 版 melonDS 的虚拟按键布局 (DefaultLayoutProvider.kt):
 * - 使用绝对定位 (Stack + position)，精确复刻 Android 的 Rect 坐标系
 * - 竖屏: 两个 NDS 屏幕顶部对齐，L/R/动作按钮在两屏分界线 (y=ndsScreenHeight)
 * - 横屏: L/R/动作按钮在顶部 (y=0)，DPad/ABXY/SELECT/START 在底部
 * - 使用 Android 原版按钮 PNG 图片资源 (通过 $rawfile 加载)
 * - DPad/ABXY 使用分区触摸检测支持对角线按压
 * - 前端动作按钮支持状态切换图标 (对齐 Android ToggleableImageView)
 * - 所有按钮支持按下视觉反馈 (触摸 + 手柄/键盘 externalPressedKeys)
 */

import { NDSKey } from '../../types/MelonDSNative';
import { FrontendAction } from '../../types/InputTypes';
import { PositionedLayoutComponent, LayoutComponent, isScreenComponent } from '../../types/LayoutTypes';
import { I18n } from '../../utils/I18nManager';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { darken, lighten, hexToRgba } from './NdsCartridgeItem';
import {
  OVERLAY_BG,
  TEXT_PRIMARY,
  FONT_SIZE_BUTTON,
  WIDE_SCREEN_BREAKPOINT,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
  DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

// ============================================================================
// 导出类型和纯函数
// ============================================================================

/** 更多菜单项 */
interface MoreMenuItem {
  action: FrontendAction;
  label: string;
  image: string; // rawfile 图片资源名
}

export enum DeviceType {
  PHONE = 'phone',
  TABLET = 'tablet'
}

export interface ButtonSizes {
  largeButtonSize: number
  lrButtonSize: number
  smallButtonSize: number
  spacing: number
  controlAreaHeight: number
}

export function calculateButtonSizes(
  screenWidth: number,
  screenHeight: number,
  deviceType: DeviceType,
  isLandscape: boolean
): ButtonSizes {
  const largeButtonSize = deviceType === DeviceType.TABLET ? 160 : 140;
  const lrButtonSize = deviceType === DeviceType.TABLET ? 56 : 50;
  const smallButtonSize = deviceType === DeviceType.TABLET ? 44 : 40;
  const spacing = deviceType === DeviceType.TABLET ? 6 : 4;
  const controlAreaHeight = isLandscape ? 0 : Math.round(screenHeight * 0.40);
  return { largeButtonSize, lrButtonSize, smallButtonSize, spacing, controlAreaHeight };
}

/** NDS 屏幕宽高比 256:192 */
const NDS_ASPECT = 256 / 192;
/** 按下时的高亮透明度增量 */
const PRESS_HIGHLIGHT_ALPHA = 0.15;

/** 竖屏控制区关键 Y 坐标 */
interface PortraitControlMetrics {
  /** L/R/动作按钮行的 Y 坐标 (紧贴两屏底部) */
  actionRowY: number;
  /** DPad/ABXY 的 Y 坐标 (垂直居中于剩余空间) */
  dpadAbxyY: number;
  /** SELECT/START 的 Y 坐标 */
  selectStartY: number;
}

// ============================================================================
// VirtualButtonLayer 组件
// ============================================================================

@Component
export struct VirtualButtonLayer {
  // --- 外部属性 ---
  @Prop isLandscape: boolean = false;
  @Prop deviceType: DeviceType = DeviceType.PHONE;
  @Prop buttonOpacity: number = 0.7;
  @Prop externalPressedKeys: number[] = [];
  /** 视口宽度 (vp) — 由 GameView 传入 */
  @Prop viewportWidth: number = 0;
  /** 视口高度 (vp) — 由 GameView 传入 */
  @Prop viewportHeight: number = 0;
  /** 上屏顶部偏移 (vp) — 避开摄像头/状态栏安全区域 */
  @Prop screenTopOffset: number = 0;
  /** 两屏间距 (vp) — 模拟 NDS 硬件间隙 */
  @Prop screenGap: number = 0;
  /** 底部偏移 (vp) — 避开导航栏安全区域 */
  @Prop screenBottomOffset: number = 0;
  /** 左侧偏移 (vp) — 横屏时避开挖孔/系统指示器 */
  @Prop screenLeftOffset: number = 0;
  /** 右侧偏移 (vp) — 横屏时避开挖孔/系统指示器 */
  @Prop screenRightOffset: number = 0;

  // --- 自定义布局数据 (来自 LayoutConfigManager) ---
  /** 如果提供，则使用此布局数据渲染按钮，忽略内置硬编码布局 */
  @Prop customLayout: PositionedLayoutComponent[] = [];

  // --- 状态切换属性 ---
  @Prop isSoftInputVisible: boolean = true;
  @Prop isFastForwardEnabled: boolean = false;
  @Prop isMicrophoneEnabled: boolean = false;

  // --- 主题 ---
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };

  // --- 回调 ---
  onKeyDown: (key: NDSKey) => void = () => {};
  onKeyUp: (key: NDSKey) => void = () => {};
  onFrontendAction: (action: FrontendAction) => void = () => {};
  onMenuTap: () => void = () => {};

  // --- 内部状态 ---
  @State pressedKeys: number[] = [];
  /** 更多菜单是否展开 — @Link 双向绑定，父组件可据此控制 hitTestBehavior */
  @Link showMoreMenu: boolean;


  // ---- 辅助方法 ----

  private isPressed(key: NDSKey): boolean {
    return this.pressedKeys.indexOf(key as number) >= 0 ||
      this.externalPressedKeys.indexOf(key as number) >= 0;
  }

  private addPressed(key: NDSKey): void {
    if (this.pressedKeys.indexOf(key as number) < 0) {
      this.pressedKeys = [...this.pressedKeys, key as number];
    }
  }

  private removePressed(key: NDSKey): void {
    const idx = this.pressedKeys.indexOf(key as number);
    if (idx >= 0) {
      const next = this.pressedKeys.slice();
      next.splice(idx, 1);
      this.pressedKeys = next;
    }
  }

  private handleTouch(event: TouchEvent, key: NDSKey): void {
    event.stopPropagation();
    if (event.type === TouchType.Down) {
      this.addPressed(key);
      this.onKeyDown(key);
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.removePressed(key);
      this.onKeyUp(key);
    }
  }

  private handleFrontendTouch(event: TouchEvent, action: FrontendAction): void {
    event.stopPropagation();
    if (event.type === TouchType.Down) {
      this.onFrontendAction(action);
    }
  }

  private getButtonAlpha(key: NDSKey): number {
    return this.isPressed(key) ? Math.min(this.buttonOpacity + PRESS_HIGHLIGHT_ALPHA, 1.0) : this.buttonOpacity;
  }

  private getSizes(): ButtonSizes {
    // 对齐 Android DefaultLayoutProvider: 固定 dp 尺寸，不做动态缩放
    if (this.deviceType === DeviceType.TABLET) {
      return {
        largeButtonSize: 160, lrButtonSize: 56, smallButtonSize: 44,
        spacing: 6, controlAreaHeight: this.isLandscape ? 0 : 280
      };
    } else {
      return {
        largeButtonSize: 140, lrButtonSize: 50, smallButtonSize: 40,
        spacing: 4, controlAreaHeight: this.isLandscape ? 0 : 240
      };
    }
  }

  /**
   * 计算竖屏模式下单个 NDS 屏幕的高度 (vp)
   *
   * 与 native CalculateScreenLayout 保持一致:
   *   availableHeight = viewportHeight - screenTopOffset - screenGap
   *   screenHeight = width / ndsAspect
   *   if (screenHeight * 2 > availableHeight) screenHeight = availableHeight / 2
   */
  private getPortraitNdsScreenHeight(): number {
    const w = this.viewportWidth;
    const h = this.viewportHeight;
    if (w <= 0 || h <= 0) return h / 2;
    const availableH = h - this.screenTopOffset - this.screenGap;
    let ndsH = w / NDS_ASPECT;
    if (ndsH * 2 > availableH) {
      ndsH = availableH / 2;
    }
    return ndsH;
  }


  // ============================================================================
  // DPad - keypad.png + 分区触摸
  // ============================================================================

  @Builder
  DPadImage(areaSize: number) {
    Stack() {
      Image($rawfile('keypad.png'))
        .width(areaSize)
        .height(areaSize)
        .objectFit(ImageFit.Fill)
        .opacity(this.buttonOpacity)

      Column()
        .width(areaSize).height(areaSize / 3)
        .position({ x: 0, y: 0 })
        .backgroundColor(this.isPressed(NDSKey.UP) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.UP); })
      Column()
        .width(areaSize).height(areaSize / 3)
        .position({ x: 0, y: areaSize * 2 / 3 })
        .backgroundColor(this.isPressed(NDSKey.DOWN) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.DOWN); })
      Column()
        .width(areaSize / 3).height(areaSize)
        .position({ x: 0, y: 0 })
        .backgroundColor(this.isPressed(NDSKey.LEFT) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.LEFT); })
      Column()
        .width(areaSize / 3).height(areaSize)
        .position({ x: areaSize * 2 / 3, y: 0 })
        .backgroundColor(this.isPressed(NDSKey.RIGHT) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.RIGHT); })
    }
    .width(areaSize)
    .height(areaSize)
  }

  // ============================================================================
  // ABXY - buttons.png + 分区触摸 (Top=X, Left=Y, Bottom=B, Right=A)
  // ============================================================================

  @Builder
  ABXYImage(areaSize: number) {
    Stack() {
      Image($rawfile('buttons.png'))
        .width(areaSize)
        .height(areaSize)
        .objectFit(ImageFit.Fill)
        .opacity(this.buttonOpacity)

      Column()
        .width(areaSize).height(areaSize / 3)
        .position({ x: 0, y: 0 })
        .backgroundColor(this.isPressed(NDSKey.X) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.X); })
      Column()
        .width(areaSize).height(areaSize / 3)
        .position({ x: 0, y: areaSize * 2 / 3 })
        .backgroundColor(this.isPressed(NDSKey.B) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.B); })
      Column()
        .width(areaSize / 3).height(areaSize)
        .position({ x: 0, y: 0 })
        .backgroundColor(this.isPressed(NDSKey.Y) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.Y); })
      Column()
        .width(areaSize / 3).height(areaSize)
        .position({ x: areaSize * 2 / 3, y: 0 })
        .backgroundColor(this.isPressed(NDSKey.A) ? '#1AFFFFFF' : '#00000000')
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.A); })
    }
    .width(areaSize)
    .height(areaSize)
  }


  // ============================================================================
  // 竖屏布局 — 紧凑型布局，模拟 NDS 硬件效果
  //
  // 布局策略:
  //   - 上屏从 screenTopOffset 开始 (避开摄像头/状态栏)
  //   - 上下屏之间有 screenGap 间距 (模拟 NDS 铰链区域)
  //   - L/R + 动作按钮行紧贴两屏底部
  //   - DPad/ABXY 垂直居中于 "动作按钮行底部" 到 "屏幕底部" 之间
  //   - SELECT/START 位于 DPad/ABXY 下方
  // ============================================================================

  /**
   * 计算竖屏控制区的关键 Y 坐标
   *
   * 对齐 Android DefaultLayoutProvider.buildDefaultPortraitLayout:
   *   - DPad/ABXY: y = height - largeButtonsSize (贴底部)
   *   - SELECT/START: y = height - smallButtonsSize (贴底部)
   *   - L/R + 动作按钮行: y = screenHeight (两屏分界线，即第一个屏幕的底部)
   *
   * 特殊处理: 16:10 等窄屏比例下，动作按钮行可能与底部按钮重叠
   *   - 检测重叠: actionRowY + buttonHeight > dpadAbxyY
   *   - 如果重叠: 将动作按钮行上移到上屏顶部 (screenTopOffset)
   */
  private getPortraitControlMetrics(): PortraitControlMetrics {
    const sizes = this.getSizes();
    const ndsH = this.getPortraitNdsScreenHeight();
    
    // 默认位置: 动作按钮行在两屏分界线 (topOffset + screen1)
    // 对齐 Android: y = screenHeight (第一个屏幕的底部边缘)
    let actionRowY = this.screenTopOffset + ndsH;
    
    // DPad/ABXY 贴底部 (与 Android 一致: y = height - largeButtonsSize)
    const safeBottom = this.viewportHeight - this.screenBottomOffset;
    const dpadAbxyY = safeBottom - sizes.largeButtonSize;
    
    // SELECT/START 贴底部 (与 Android 一致: y = height - smallButtonsSize)
    const selectStartY = safeBottom - sizes.smallButtonSize;
    
    // 检测动作按钮行是否与底部按钮重叠 (留 48vp 间距)
    const minSpacing = 48;
    if (actionRowY + sizes.smallButtonSize + minSpacing > dpadAbxyY) {
      // 重叠: 将动作按钮行上移到上屏顶部
      actionRowY = this.screenTopOffset;
    }
    
    return {
      actionRowY,
      dpadAbxyY,
      selectStartY
    };
  }

  @Builder
  PortraitLayout() {
    Stack() {
      // L 按钮: 紧贴两屏底部左侧
      Image($rawfile('button_l.png'))
        .width(this.getSizes().lrButtonSize)
        .height(this.getSizes().lrButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.L))
        .position({ x: 0, y: this.getPortraitControlMetrics().actionRowY })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.L); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // R 按钮: 紧贴两屏底部右侧
      Image($rawfile('button_r.png'))
        .width(this.getSizes().lrButtonSize)
        .height(this.getSizes().lrButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.R))
        .position({ x: this.viewportWidth - this.getSizes().lrButtonSize, y: this.getPortraitControlMetrics().actionRowY })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.R); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // 动作按钮行: 居中于两屏底部
      // 快速读档
      Image($rawfile('button_quick_load.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 - this.getSizes().smallButtonSize * 2 - this.getSizes().spacing * 1.5,
          y: this.getPortraitControlMetrics().actionRowY
        })
        .onTouch((event: TouchEvent) => { this.handleFrontendTouch(event, FrontendAction.QUICK_LOAD); })

      // 暂停
      Image($rawfile('button_pause.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 - this.getSizes().smallButtonSize - this.getSizes().spacing / 2,
          y: this.getPortraitControlMetrics().actionRowY
        })
        .onTouch((event: TouchEvent) => { this.handleFrontendTouch(event, FrontendAction.PAUSE); })

      // FAST_FORWARD
      Image(this.isFastForwardEnabled ? $rawfile('button_fast_forward.png') : $rawfile('button_fast_forward_disabled.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 + this.getSizes().spacing / 2,
          y: this.getPortraitControlMetrics().actionRowY
        })
        .onTouch((event: TouchEvent) => { this.handleFrontendTouch(event, FrontendAction.FAST_FORWARD); })

      // 更多按钮
      Image($rawfile('button_more.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 + this.getSizes().smallButtonSize + this.getSizes().spacing * 1.5,
          y: this.getPortraitControlMetrics().actionRowY
        })
        .onTouch((event: TouchEvent) => {
          event.stopPropagation();
          if (event.type === TouchType.Down) {
            this.showMoreMenu = !this.showMoreMenu;
          }
        })

      // DPAD: 垂直居中于控制区
      Stack() {
        this.DPadImage(this.getSizes().largeButtonSize)
      }
      .position({ x: 0, y: this.getPortraitControlMetrics().dpadAbxyY })
      .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // ABXY: 垂直居中于控制区
      Stack() {
        this.ABXYImage(this.getSizes().largeButtonSize)
      }
      .position({
        x: this.viewportWidth - this.getSizes().largeButtonSize,
        y: this.getPortraitControlMetrics().dpadAbxyY
      })
      .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // SELECT: DPad/ABXY 下方居中
      Image($rawfile('button_select.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.SELECT))
        .position({
          x: this.viewportWidth / 2 - this.getSizes().smallButtonSize - this.getSizes().spacing / 2,
          y: this.getPortraitControlMetrics().selectStartY
        })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.SELECT); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // START: DPad/ABXY 下方居中
      Image($rawfile('button_start.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.START))
        .position({
          x: this.viewportWidth / 2 + this.getSizes().spacing / 2,
          y: this.getPortraitControlMetrics().selectStartY
        })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.START); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }


  // ============================================================================
  // 横屏布局 — 对齐 Android DefaultLayoutProvider.buildDefaultLandscapeLayout
  //
  // 横屏时 NDS 双屏左右排列 (上屏 66% + 下屏 34%)，虚拟按键叠加在四周:
  //   - 顶部行: L(左上) | 动作按钮(居中) | R(右上)
  //   - 底部行: DPad(左下) | SELECT+START(居中) | ABXY(右下)
  //
  // 安全区域处理:
  //   - 左右: screenLeftOffset / screenRightOffset (挖孔/圆角)
  //   - 底部: screenBottomOffset (导航手势指示器)
  //   - 顶部: 横屏一般无顶部安全区域
  // ============================================================================

  /** 横屏底部大按钮 Y 坐标 (DPad/ABXY) — 对齐 Android: y = height - largeButtonsSize */
  private getLandscapeBottomY(): number {
    return this.viewportHeight - this.getSizes().largeButtonSize;
  }

  /** 横屏底部小按钮 Y 坐标 (SELECT/START) — 对齐 Android: y = height - smallButtonsSize */
  private getLandscapeBottomSmallY(): number {
    return this.viewportHeight - this.getSizes().smallButtonSize;
  }

  @Builder
  LandscapeLayout() {
    Stack() {
      // ---- 顶部行 ----
      // 对齐 Android: L=(0,0), R=(width-lrSize,0), 动作按钮居中 y=0

      // L: 左上角 — 鸿蒙需加 screenLeftOffset 避开挖孔/圆角
      Image($rawfile('button_l.png'))
        .width(this.getSizes().lrButtonSize)
        .height(this.getSizes().lrButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.L))
        .position({ x: this.screenLeftOffset, y: 0 })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.L); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // R: 右上角 — 鸿蒙需减 screenRightOffset 避开挖孔/圆角
      Image($rawfile('button_r.png'))
        .width(this.getSizes().lrButtonSize)
        .height(this.getSizes().lrButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.R))
        .position({ x: this.viewportWidth - this.getSizes().lrButtonSize - this.screenRightOffset, y: 0 })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.R); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // 快速读档: 居中顶部
      Image($rawfile('button_quick_load.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 - this.getSizes().smallButtonSize * 2 - this.getSizes().spacing * 1.5,
          y: 0
        })
        .onTouch((event: TouchEvent) => { this.handleFrontendTouch(event, FrontendAction.QUICK_LOAD); })

      // 暂停: 居中顶部
      Image($rawfile('button_pause.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 - this.getSizes().smallButtonSize - this.getSizes().spacing / 2,
          y: 0
        })
        .onTouch((event: TouchEvent) => { this.handleFrontendTouch(event, FrontendAction.PAUSE); })

      // FAST_FORWARD: 居中顶部
      Image(this.isFastForwardEnabled ? $rawfile('button_fast_forward.png') : $rawfile('button_fast_forward_disabled.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 + this.getSizes().spacing / 2,
          y: 0
        })
        .onTouch((event: TouchEvent) => { this.handleFrontendTouch(event, FrontendAction.FAST_FORWARD); })

      // 更多按钮: 居中顶部
      Image($rawfile('button_more.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.buttonOpacity)
        .position({
          x: this.viewportWidth / 2 + this.getSizes().smallButtonSize + this.getSizes().spacing * 1.5,
          y: 0
        })
        .onTouch((event: TouchEvent) => {
          event.stopPropagation();
          if (event.type === TouchType.Down) {
            this.showMoreMenu = !this.showMoreMenu;
          }
        })

      // ---- 底部行 ----
      // 对齐 Android: DPad=(0, height-largeSize), ABXY=(width-largeSize, height-largeSize)

      // DPAD: 左下角 — 鸿蒙需加 screenLeftOffset 避开挖孔/圆角
      Stack() {
        this.DPadImage(this.getSizes().largeButtonSize)
      }
      .position({ x: this.screenLeftOffset, y: this.getLandscapeBottomY() })
      .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // ABXY: 右下角 — 鸿蒙需减 screenRightOffset 避开挖孔/圆角
      Stack() {
        this.ABXYImage(this.getSizes().largeButtonSize)
      }
      .position({
        x: this.viewportWidth - this.getSizes().largeButtonSize - this.screenRightOffset,
        y: this.getLandscapeBottomY()
      })
      .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // SELECT: 底部居中偏左 — Android: Rect((width-spacing)/2-smallSize, height-smallSize, ...)
      Image($rawfile('button_select.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.SELECT))
        .position({
          x: (this.viewportWidth - this.getSizes().spacing) / 2 - this.getSizes().smallButtonSize,
          y: this.getLandscapeBottomSmallY()
        })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.SELECT); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)

      // START: 底部居中偏右 — Android: Rect((width+spacing)/2, height-smallSize, ...)
      Image($rawfile('button_start.png'))
        .width(this.getSizes().smallButtonSize)
        .height(this.getSizes().smallButtonSize)
        .objectFit(ImageFit.Contain)
        .opacity(this.getButtonAlpha(NDSKey.START))
        .position({
          x: (this.viewportWidth + this.getSizes().spacing) / 2,
          y: this.getLandscapeBottomSmallY()
        })
        .onTouch((event: TouchEvent) => { this.handleTouch(event, NDSKey.START); })
        .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }

  // ---- 更多按钮 & 弹出菜单 ----

  /** 更多按钮中应展示的功能列表 (排除已在当前布局中直接放置的按钮) */
  private getMoreMenuItems(): MoreMenuItem[] {
    // 所有功能按钮候选池 (按优先级排序，图片根据当前状态动态选择)
    const allMoreActions: MoreMenuItem[] = [
      { action: FrontendAction.TOGGLE_SOFT_INPUT, label: I18n.t('comp_toggle_soft_input'),
        image: this.isSoftInputVisible ? 'ic_touch_enabled.png' : 'ic_touch_disabled.png' },
      { action: FrontendAction.QUICK_LOAD, label: I18n.t('comp_quick_load'), image: 'button_quick_load.png' },
      { action: FrontendAction.QUICK_SAVE, label: I18n.t('comp_quick_save'), image: 'button_quick_save.png' },
      { action: FrontendAction.PAUSE, label: I18n.t('comp_pause'), image: 'button_pause.png' },
      { action: FrontendAction.FAST_FORWARD, label: I18n.t('comp_fast_forward'),
        image: this.isFastForwardEnabled ? 'button_fast_forward.png' : 'button_fast_forward_disabled.png' },
      { action: FrontendAction.SWAP_SCREENS, label: I18n.t('comp_swap_screens'), image: 'button_swap_screens.png' },
      { action: FrontendAction.REWIND, label: I18n.t('comp_rewind'), image: 'button_rewind.png' },
      { action: FrontendAction.TOGGLE_LID, label: I18n.t('comp_hinge'), image: 'button_toggle_lid.png' },
      { action: FrontendAction.TOGGLE_MICROPHONE, label: I18n.t('comp_microphone'),
        image: this.isMicrophoneEnabled ? 'button_microphone.png' : 'button_microphone_disabled.png' },
    ];

    // 如果使用自定义布局，过滤掉已直接放置的按钮
    if (this.customLayout.length > 0) {
      const placedComponents = new Set<string>();
      for (const item of this.customLayout) {
        placedComponents.add(item.component);
      }
      return allMoreActions.filter((m: MoreMenuItem) => {
        const comp = this.frontendActionToLayoutComponent(m.action);
        return comp === null || !placedComponents.has(comp);
      });
    }

    // 默认布局: 排除已硬编码直接展示的按钮 (快速读档、暂停、快进)
    const defaultPlaced: string[] = [
      FrontendAction.QUICK_LOAD,
      FrontendAction.PAUSE,
      FrontendAction.FAST_FORWARD,
    ];
    return allMoreActions.filter((m: MoreMenuItem) => {
      return defaultPlaced.indexOf(m.action) < 0;
    });
  }

  /** FrontendAction → LayoutComponent 映射 */
  private frontendActionToLayoutComponent(action: FrontendAction): string | null {
    const map: Record<string, string> = {
      'toggle_soft_input': LayoutComponent.BUTTON_TOGGLE_SOFT_INPUT,
      'quick_load': LayoutComponent.BUTTON_QUICK_LOAD,
      'quick_save': LayoutComponent.BUTTON_QUICK_SAVE,
      'pause': LayoutComponent.BUTTON_PAUSE,
      'fast_forward': LayoutComponent.BUTTON_FAST_FORWARD_TOGGLE,
      'swap_screens': LayoutComponent.BUTTON_SWAP_SCREENS,
      'rewind': LayoutComponent.BUTTON_REWIND,
      'toggle_lid': LayoutComponent.BUTTON_HINGE,
      'toggle_microphone': LayoutComponent.BUTTON_MICROPHONE_TOGGLE,
      'reset': LayoutComponent.BUTTON_RESET,
    };
    return map[action] ?? null;
  }

  @Builder
  MoreButtonBuilder(x: number, y: number, size: number) {
    Image($rawfile('button_more.png'))
      .width(size)
      .height(size)
      .objectFit(ImageFit.Contain)
      .opacity(this.buttonOpacity)
      .position({ x: x, y: y })
      .onTouch((event: TouchEvent) => {
        event.stopPropagation();
        if (event.type === TouchType.Down) {
          this.showMoreMenu = !this.showMoreMenu;
        }
      })
  }

  @Builder
  MoreMenuOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      // 半透明背景遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onTouch((event: TouchEvent) => { event.stopPropagation(); })
        .onClick(() => { this.showMoreMenu = false; })

      // DS 双线边框 — 外框
      Column() {
        // 内框
        Column() {
          if (this.viewportWidth >= WIDE_SCREEN_BREAKPOINT) {
            // 宽屏: 两列网格
            this.MoreMenuGrid()
          } else {
            // 窄屏: 单列列表
            this.MoreMenuList()
          }
        }
        .width('100%')
        .padding(12)
        .borderRadius(12)
        .backgroundColor(this.getMoreMenuPanelBg())
        .border({
          width: 1,
          color: hexToRgba(lighten(this.themeColors.primary, 0.2), 0.2)
        })
      }
      .width(this.viewportWidth >= WIDE_SCREEN_BREAKPOINT ? '60%' : '80%')
      .constraintSize({ maxWidth: this.viewportWidth >= WIDE_SCREEN_BREAKPOINT ? 420 : 280 })
      .padding(3)
      .borderRadius(16)
      .clip(true)
      .backgroundColor(darken(this.themeColors.gradientEnd, 0.25))
      .border({
        width: 1,
        color: {
          top: hexToRgba(lighten(this.themeColors.primary, 0.15), 0.25),
          bottom: hexToRgba(darken(this.themeColors.gradientEnd, 0.35), 0.4),
          left: hexToRgba(lighten(this.themeColors.primary, 0.1), 0.15),
          right: hexToRgba(darken(this.themeColors.gradientEnd, 0.3), 0.3)
        }
      })
      .shadow({
        radius: 16,
        color: 'rgba(0, 0, 0, 0.5)',
        offsetX: 0,
        offsetY: 4
      })
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Default)
  }

  /** 更多菜单 — 单列列表 */
  @Builder
  MoreMenuList() {
    ForEach(this.getMoreMenuItems(), (item: MoreMenuItem) => {
      this.MoreMenuItemRow(item)
    }, (item: MoreMenuItem) => `${item.action}_${item.image}`)
  }

  /** 更多菜单 — 两列网格 (宽屏) */
  @Builder
  MoreMenuGrid() {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
      ForEach(this.getMoreMenuItems(), (item: MoreMenuItem) => {
        Row() {
          Image($rawfile(item.image))
            .width(28)
            .height(28)
            .objectFit(ImageFit.Contain)
            .margin({ right: 8 })
          Text(item.label)
            .fontSize(FONT_SIZE_BUTTON)
            .fontWeight(FontWeight.Medium)
            .fontColor(TEXT_PRIMARY)
            .layoutWeight(1)
        }
        .width('48%')
        .height(42)
        .padding({ left: 8, right: 12 })
        .borderRadius(DSI_BUTTON_RADIUS)
        .backgroundColor('rgba(0, 0, 0, 0.2)')
        .border({
          width: 1,
          color: {
            top: DSI_BORDER_TOP,
            bottom: DSI_BORDER_BOTTOM,
            left: DSI_BORDER_LEFT,
            right: DSI_BORDER_RIGHT
          }
        })
        .margin({ bottom: 4 })
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.showMoreMenu = false;
          this.onFrontendAction(item.action);
        })
      }, (item: MoreMenuItem) => `${item.action}_${item.image}`)
    }
  }

  /** 更多菜单 — 单个菜单项 */
  @Builder
  MoreMenuItemRow(item: MoreMenuItem) {
    Row() {
      Image($rawfile(item.image))
        .width(28)
        .height(28)
        .objectFit(ImageFit.Contain)
        .margin({ right: 8 })
      Text(item.label)
        .fontSize(FONT_SIZE_BUTTON)
        .fontWeight(FontWeight.Medium)
        .fontColor(TEXT_PRIMARY)
        .layoutWeight(1)
    }
    .width('100%')
    .height(42)
    .padding({ left: 8, right: 12 })
    .borderRadius(DSI_BUTTON_RADIUS)
    .backgroundColor('rgba(0, 0, 0, 0.2)')
    .border({
      width: 1,
      color: {
        top: DSI_BORDER_TOP,
        bottom: DSI_BORDER_BOTTOM,
        left: DSI_BORDER_LEFT,
        right: DSI_BORDER_RIGHT
      }
    })
    .margin({ bottom: 4 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.showMoreMenu = false;
      this.onFrontendAction(item.action);
    })
  }

  /** 更多菜单面板背景色 (90% 不透明度的 gradientEnd) */
  private getMoreMenuPanelBg(): string {
    return '#E6' + this.themeColors.gradientEnd.slice(1);
  }

  // ---- 主构建 ----

  build() {
    Stack() {
      if (this.customLayout.length > 0) {
        this.CustomLayoutBuilder()
      } else if (this.isLandscape) {
        this.LandscapeLayout()
      } else {
        this.PortraitLayout()
      }

      // 更多菜单浮层
      if (this.showMoreMenu) {
        this.MoreMenuOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }

  // ============================================================================
  // 自定义布局渲染 — 从 LayoutConfigManager 的 PositionedLayoutComponent[] 渲染
  // ============================================================================

  /** 将 LayoutComponent 映射到 NDSKey */
  private layoutComponentToNDSKey(comp: LayoutComponent): NDSKey | null {
    const map: Record<string, number> = {
      'DPAD': -1, // 特殊处理
      'BUTTONS': -1, // 特殊处理
      'BUTTON_START': NDSKey.START,
      'BUTTON_SELECT': NDSKey.SELECT,
      'BUTTON_L': NDSKey.L,
      'BUTTON_R': NDSKey.R,
    };
    const val = map[comp];
    if (val !== undefined && val >= 0) return val as NDSKey;
    return null;
  }

  /** 将 LayoutComponent 映射到 FrontendAction */
  private layoutComponentToFrontendAction(comp: LayoutComponent): FrontendAction | null {
    const map: Record<string, string> = {
      'BUTTON_HINGE': FrontendAction.TOGGLE_LID,
      'BUTTON_FAST_FORWARD_TOGGLE': FrontendAction.FAST_FORWARD,
      'BUTTON_TOGGLE_SOFT_INPUT': FrontendAction.TOGGLE_SOFT_INPUT,
      'BUTTON_RESET': FrontendAction.RESET,
      'BUTTON_PAUSE': FrontendAction.PAUSE,
      'BUTTON_SWAP_SCREENS': FrontendAction.SWAP_SCREENS,
      'BUTTON_QUICK_SAVE': FrontendAction.QUICK_SAVE,
      'BUTTON_QUICK_LOAD': FrontendAction.QUICK_LOAD,
      'BUTTON_REWIND': FrontendAction.REWIND,
      'BUTTON_MICROPHONE_TOGGLE': FrontendAction.TOGGLE_MICROPHONE,
    };
    const val = map[comp];
    return val ? val as FrontendAction : null;
  }

  /** 获取按钮图片 (处理状态切换) */
  private getButtonImage(comp: LayoutComponent): string {
    if (comp === LayoutComponent.BUTTON_FAST_FORWARD_TOGGLE) {
      return this.isFastForwardEnabled ? 'button_fast_forward.png' : 'button_fast_forward_disabled.png';
    }
    if (comp === LayoutComponent.BUTTON_MICROPHONE_TOGGLE) {
      return this.isMicrophoneEnabled ? 'button_microphone.png' : 'button_microphone_disabled.png';
    }
    if (comp === LayoutComponent.BUTTON_TOGGLE_SOFT_INPUT) {
      return this.isSoftInputVisible ? 'ic_touch_enabled.png' : 'ic_touch_disabled.png';
    }
    const images: Record<string, string> = {
      'DPAD': 'keypad.png',
      'BUTTONS': 'buttons.png',
      'BUTTON_START': 'button_start.png',
      'BUTTON_SELECT': 'button_select.png',
      'BUTTON_L': 'button_l.png',
      'BUTTON_R': 'button_r.png',
      'BUTTON_HINGE': 'button_toggle_lid.png',
      'BUTTON_RESET': 'button_reset.png',
      'BUTTON_PAUSE': 'button_pause.png',
      'BUTTON_SWAP_SCREENS': 'button_swap_screens.png',
      'BUTTON_QUICK_SAVE': 'button_quick_save.png',
      'BUTTON_QUICK_LOAD': 'button_quick_load.png',
      'BUTTON_REWIND': 'button_rewind.png',
    };
    return images[comp] ?? '';
  }

  /** 判断组件是否为系统按钮 (受 isSoftInputVisible 控制) */
  private isSystemButton(comp: LayoutComponent): boolean {
    return comp === LayoutComponent.DPAD || comp === LayoutComponent.BUTTONS ||
      comp === LayoutComponent.BUTTON_L || comp === LayoutComponent.BUTTON_R ||
      comp === LayoutComponent.BUTTON_START || comp === LayoutComponent.BUTTON_SELECT;
  }

  @Builder
  CustomLayoutBuilder() {
    Stack() {
      ForEach(this.customLayout, (item: PositionedLayoutComponent) => {
        if (isScreenComponent(item.component)) {
          // 屏幕组件不渲染按钮
        } else if (item.component === LayoutComponent.DPAD) {
          Stack() {
            this.DPadImage(item.rect.width)
          }
          .position({ x: item.rect.x, y: item.rect.y })
          .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)
        } else if (item.component === LayoutComponent.BUTTONS) {
          Stack() {
            this.ABXYImage(item.rect.width)
          }
          .position({ x: item.rect.x, y: item.rect.y })
          .visibility(this.isSoftInputVisible ? Visibility.Visible : Visibility.Hidden)
        } else if (item.component === LayoutComponent.BUTTON_MORE) {
          // 更多按钮: icon 绘制，始终可见 (不受 isSoftInputVisible 控制)
          this.MoreButtonBuilder(item.rect.x, item.rect.y, item.rect.width)
        } else {
          // 通用按钮渲染
          Image($rawfile(this.getButtonImage(item.component)))
            .width(item.rect.width)
            .height(item.rect.height)
            .objectFit(ImageFit.Contain)
            .opacity(this.layoutComponentToNDSKey(item.component) !== null
              ? this.getButtonAlpha(this.layoutComponentToNDSKey(item.component) as NDSKey)
              : this.buttonOpacity)
            .position({ x: item.rect.x, y: item.rect.y })
            .visibility(this.isSystemButton(item.component) && !this.isSoftInputVisible
              ? Visibility.Hidden : Visibility.Visible)
            .onTouch((event: TouchEvent) => {
              const ndsKey = this.layoutComponentToNDSKey(item.component);
              if (ndsKey !== null) {
                this.handleTouch(event, ndsKey);
              } else {
                const action = this.layoutComponentToFrontendAction(item.component);
                if (action !== null) {
                  this.handleFrontendTouch(event, action);
                }
              }
            })
        }
      }, (item: PositionedLayoutComponent) => `custom_${item.component}_${item.rect.x}_${item.rect.y}_${item.rect.width}_${item.rect.height}`)
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
