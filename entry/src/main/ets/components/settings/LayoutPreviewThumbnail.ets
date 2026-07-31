/**
 * 布局预览缩略图组件
 *
 * 在布局列表中显示每个布局的横屏/竖屏预览，
 * 展示两个 NDS 屏幕 (上屏/下屏) 以及方向键和 ABXY 按钮的大小和位置关系。
 * 其他虚拟按钮因缩略图尺寸过小而省略。
 *
 * - 横竖屏比例使用当前设备的实际屏幕比例
 * - 设备区域使用黑色背景 + 同色边框
 * - 上屏蓝色 (#772299FF / #2288FF)、下屏红色 (#77FF4444 / #FF4444)，与编辑器一致
 * - 方向键和 ABXY 使用实际 PNG 图片资源 ($rawfile)，透明度跟随布局配置
 */

import { display } from '@kit.ArkUI';
import {
  LayoutConfiguration, LayoutComponent, PositionedLayoutComponent,
  Orientation, keyToVariant,
} from '../../types/LayoutTypes';
import { LayoutConfigManager } from '../../utils/LayoutConfigManager';
import { FONT_SIZE_MIN } from '../../types/UIConstants';
import { I18n } from '../../utils/I18nManager';

/** 预览用的屏幕矩形 (归一化到 0~1 范围) */
class PreviewRect {
  x: number = 0;
  y: number = 0;
  w: number = 0;
  h: number = 0;
}

/** 一个方向的预览数据 */
class OrientationPreview {
  topScreen: PreviewRect | null = null;
  bottomScreen: PreviewRect | null = null;
  dpad: PreviewRect | null = null;
  buttons: PreviewRect | null = null;
}

/** 从布局配置中提取的组件预览数据 */
class ComponentsResult {
  top: PreviewRect | null = null;
  bottom: PreviewRect | null = null;
  dpad: PreviewRect | null = null;
  buttons: PreviewRect | null = null;
}

/** 设备外框内边距 (vp) */
const DEVICE_PADDING = 3;

@Component
export struct LayoutPreviewThumbnail {
  /** 布局配置 (null 表示内置默认布局) */
  layout: LayoutConfiguration | null = null;
  /** 预览区域高度 */
  previewHeight: number = 100;
  /** 外部变更触发器 — 父组件递增此值以触发预览重新计算 */
  @Prop @Watch('onTriggerChanged') updateTrigger: number = 0;

  @State portraitPreview: OrientationPreview = new OrientationPreview();
  @State landscapePreview: OrientationPreview = new OrientationPreview();
  /** 设备屏幕宽高比 (短边/长边)，用于竖屏；横屏取倒数 */
  @State devicePortraitRatio: number = 9 / 16;
  /** 设备短边 vp 尺寸 */
  private deviceShortSideVp: number = 360;
  /** 设备长边 vp 尺寸 */
  private deviceLongSideVp: number = 800;

  aboutToAppear(): void {
    this.detectDeviceRatio();
    this.recomputePreviews();
  }

  private onTriggerChanged(): void {
    this.recomputePreviews();
  }

  private recomputePreviews(): void {
    this.portraitPreview = this.computePreview(Orientation.PORTRAIT, this.deviceShortSideVp, this.deviceLongSideVp);
    this.landscapePreview = this.computePreview(Orientation.LANDSCAPE, this.deviceLongSideVp, this.deviceShortSideVp);
  }

  private detectDeviceRatio(): void {
    try {
      const d = display.getDefaultDisplaySync();
      const w = Math.min(d.width, d.height); // 短边 px
      const h = Math.max(d.width, d.height); // 长边 px
      if (h > 0) {
        this.devicePortraitRatio = w / h;
      }
      const density = d.densityPixels > 0 ? d.densityPixels : 3;
      this.deviceShortSideVp = Math.round(w / density);
      this.deviceLongSideVp = Math.round(h / density);
    } catch (_e) {
      this.devicePortraitRatio = 9 / 16;
      this.deviceShortSideVp = 360;
      this.deviceLongSideVp = 800;
    }
  }

  build() {
    Row({ space: 16 }) {
      this.PreviewBox(I18n.t('preview_portrait'), Orientation.PORTRAIT)
      this.PreviewBox(I18n.t('preview_landscape'), Orientation.LANDSCAPE)
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  PreviewBox(label: string, orientation: Orientation) {
    Column({ space: 4 }) {
      Text(label)
        .fontSize(FONT_SIZE_MIN)
        .fontColor('rgba(255,255,255,0.5)')

      // 设备外框: 黑色背景 + 同色边框 + 圆角
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .borderRadius(6)
          .backgroundColor('#1A1A1A')
          .border({ width: 2, color: '#1A1A1A', style: BorderStyle.Solid })

        if (orientation === Orientation.PORTRAIT) {
          this.ScreenPair(this.portraitPreview,
            this.getInnerW(Orientation.PORTRAIT), this.getInnerH())
        } else {
          this.ScreenPair(this.landscapePreview,
            this.getInnerW(Orientation.LANDSCAPE), this.getInnerH())
        }
      }
      .width(this.getContainerW(orientation))
      .height(this.previewHeight)
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  ScreenPair(preview: OrientationPreview, iw: number, ih: number) {
    // 上屏 — 蓝色 (与编辑器一致: bg=#772299FF, border=#2288FF)
    if (preview.topScreen) {
      Column()
        .width(preview.topScreen.w * iw)
        .height(preview.topScreen.h * ih)
        .position({
          x: DEVICE_PADDING + preview.topScreen.x * iw,
          y: DEVICE_PADDING + preview.topScreen.y * ih
        })
        .borderRadius(2)
        .backgroundColor('#772299FF')
        .border({ width: 1, color: '#2288FF', style: BorderStyle.Solid })

      // 上屏标签
      Text(I18n.t('screen_top'))
        .fontSize(FONT_SIZE_MIN)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFFCC')
        .position({
          x: DEVICE_PADDING + preview.topScreen.x * iw + preview.topScreen.w * iw / 2 - 6,
          y: DEVICE_PADDING + preview.topScreen.y * ih + preview.topScreen.h * ih / 2 - 8
        })
    }

    // 下屏 — 红色 (与编辑器一致: bg=#77FF4444, border=#FF4444)
    if (preview.bottomScreen) {
      Column()
        .width(preview.bottomScreen.w * iw)
        .height(preview.bottomScreen.h * ih)
        .position({
          x: DEVICE_PADDING + preview.bottomScreen.x * iw,
          y: DEVICE_PADDING + preview.bottomScreen.y * ih
        })
        .borderRadius(2)
        .backgroundColor('#77FF4444')
        .border({ width: 1, color: '#FF4444', style: BorderStyle.Solid })

      // 下屏标签
      Text(I18n.t('screen_bottom'))
        .fontSize(FONT_SIZE_MIN)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFFCC')
        .position({
          x: DEVICE_PADDING + preview.bottomScreen.x * iw + preview.bottomScreen.w * iw / 2 - 6,
          y: DEVICE_PADDING + preview.bottomScreen.y * ih + preview.bottomScreen.h * ih / 2 - 8
        })
    }

    // 方向键 — 十字形
    if (preview.dpad) {
      this.DpadPreview(preview.dpad, iw, ih)
    }

    // ABXY — 菱形四点
    if (preview.buttons) {
      this.ButtonsPreview(preview.buttons, iw, ih)
    }
  }

  @Builder
  DpadPreview(rect: PreviewRect, iw: number, ih: number) {
    // 按钮是正方形，用宽度维度计算边长以保持比例
    Image($rawfile('keypad.png'))
      .width(rect.w * iw)
      .height(rect.w * iw)
      .objectFit(ImageFit.Fill)
      .position({
        x: DEVICE_PADDING + rect.x * iw,
        y: DEVICE_PADDING + rect.y * ih
      })
      .opacity(this.getButtonOpacity())
  }

  @Builder
  ButtonsPreview(rect: PreviewRect, iw: number, ih: number) {
    // 按钮是正方形，用宽度维度计算边长以保持比例
    Image($rawfile('buttons.png'))
      .width(rect.w * iw)
      .height(rect.w * iw)
      .objectFit(ImageFit.Fill)
      .position({
        x: DEVICE_PADDING + rect.x * iw,
        y: DEVICE_PADDING + rect.y * ih
      })
      .opacity(this.getButtonOpacity())
  }

  /** 获取按钮透明度: 使用布局配置的自定义透明度，否则默认 0.7 */
  private getButtonOpacity(): number {
    if (this.layout && this.layout.useCustomOpacity) {
      return this.layout.opacity / 100;
    }
    return 0.7;
  }

  /** 外框总宽度 (含 padding) */
  private getContainerW(orientation: Orientation): number {
    if (orientation === Orientation.PORTRAIT) {
      return this.previewHeight * this.devicePortraitRatio + DEVICE_PADDING * 2;
    }
    return this.previewHeight / this.devicePortraitRatio + DEVICE_PADDING * 2;
  }

  /** 内部可用宽度 (去掉 padding) */
  private getInnerW(orientation: Orientation): number {
    if (orientation === Orientation.PORTRAIT) {
      return this.previewHeight * this.devicePortraitRatio;
    }
    return this.previewHeight / this.devicePortraitRatio;
  }

  /** 内部可用高度 (去掉 padding) */
  private getInnerH(): number {
    return this.previewHeight - DEVICE_PADDING * 2;
  }

  /**
   * 计算指定方向的屏幕预览数据 (归一化到 0~1)
   */
  private computePreview(orientation: Orientation, refW: number, refH: number): OrientationPreview {
    const manager = LayoutConfigManager.getInstance();
    let topRect: PreviewRect | null = null;
    let bottomRect: PreviewRect | null = null;
    let dpadRect: PreviewRect | null = null;
    let buttonsRect: PreviewRect | null = null;

    let hasCustomVariant = false;

    if (this.layout) {
      const saved = this.findComponentsFromConfig(this.layout, orientation);
      if (saved) {
        hasCustomVariant = true;
        topRect = saved.top;
        bottomRect = saved.bottom;
        dpadRect = saved.dpad;
        buttonsRect = saved.buttons;
      }
    }

    // 仅在没有自定义变体数据时使用默认布局（内置默认布局或该方向未保存过）
    if (!hasCustomVariant) {
      const defaults = orientation === Orientation.LANDSCAPE
        ? manager.buildDefaultLandscapeLayout(refW, refH)
        : manager.buildDefaultPortraitLayout(refW, refH);

      for (const comp of defaults) {
        const r = new PreviewRect();
        r.x = comp.rect.x / refW;
        r.y = comp.rect.y / refH;
        r.w = comp.rect.width / refW;
        r.h = comp.rect.height / refH;

        if (comp.component === LayoutComponent.TOP_SCREEN) {
          topRect = r;
        } else if (comp.component === LayoutComponent.BOTTOM_SCREEN) {
          bottomRect = r;
        } else if (comp.component === LayoutComponent.DPAD) {
          dpadRect = r;
        } else if (comp.component === LayoutComponent.BUTTONS) {
          buttonsRect = r;
        }
      }
    }

    const result = new OrientationPreview();
    result.topScreen = topRect;
    result.bottomScreen = bottomRect;
    result.dpad = dpadRect;
    result.buttons = buttonsRect;
    return result;
  }

  /**
   * 从布局配置的已保存变体中提取屏幕和按钮位置
   */
  private findComponentsFromConfig(
    config: LayoutConfiguration,
    orientation: Orientation,
  ): ComponentsResult | null {
    const keys = Object.keys(config.layoutVariants);
    let matchedComponents: PositionedLayoutComponent[] | null = null;
    let matchedW = 0;
    let matchedH = 0;

    for (const key of keys) {
      const variant = keyToVariant(key);
      if (variant && variant.orientation === orientation) {
        matchedComponents = config.layoutVariants[key].components;
        matchedW = variant.width;
        matchedH = variant.height;
        break;
      }
    }

    if (!matchedComponents || matchedW === 0 || matchedH === 0) return null;

    let topRect: PreviewRect | null = null;
    let bottomRect: PreviewRect | null = null;
    let dpadRect: PreviewRect | null = null;
    let buttonsRect: PreviewRect | null = null;

    for (const comp of matchedComponents) {
      const r = new PreviewRect();
      r.x = comp.rect.x / matchedW;
      r.y = comp.rect.y / matchedH;
      r.w = comp.rect.width / matchedW;
      r.h = comp.rect.height / matchedH;

      if (comp.component === LayoutComponent.TOP_SCREEN) {
        topRect = r;
      } else if (comp.component === LayoutComponent.BOTTOM_SCREEN) {
        bottomRect = r;
      } else if (comp.component === LayoutComponent.DPAD) {
        dpadRect = r;
      } else if (comp.component === LayoutComponent.BUTTONS) {
        buttonsRect = r;
      }
    }

    if (topRect && bottomRect) {
      const result = new ComponentsResult();
      result.top = topRect;
      result.bottom = bottomRect;
      result.dpad = dpadRect;
      result.buttons = buttonsRect;
      return result;
    }
    // 即使只有一个屏幕也返回结果，让 computePreview 单独补全缺失的屏幕
    if (topRect || bottomRect || dpadRect || buttonsRect) {
      const result = new ComponentsResult();
      if (topRect) result.top = topRect;
      if (bottomRect) result.bottom = bottomRect;
      result.dpad = dpadRect;
      result.buttons = buttonsRect;
      return result;
    }
    return null;
  }
}
