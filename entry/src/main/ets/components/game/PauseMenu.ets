/**
 * PauseMenu - 暂停菜单组件
 *
 * 游戏运行时可呼出的功能菜单，使用 Stack 叠加层实现半透明背景弹窗。
 * 宽屏 (>=640vp) 时左右分栏：左侧菜单 + 右侧统一存档列表。
 * 窄屏 (<640vp) 时单列居中，点击"存档管理"展开内嵌存档区域。
 *
 * 存档列表参考 ppsspp 排版：
 * 从左到右依次是：槽位编号、封面图、操作区域
 * 操作区域上下排版：上面是 保存/载入 按钮，下面是时间和大小信息
 * 空槽位时：封面图显示占位背景，不显示载入按钮，不显示时间/大小信息
 *
 * Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.9, 5.10
 */

import { PauseMenuOption } from '../../types/PauseMenuTypes';
import { SaveStateSlot } from '../../types/SaveStateTypes';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { CheatPanel } from './CheatPanel';
import { AchievementListPanel } from './AchievementListPanel';
import { I18n } from '../../utils/I18nManager';
import { fileUri } from '@kit.CoreFileKit';
import { darken, lighten, hexToRgba } from './NdsCartridgeItem';
import {
  OVERLAY_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_DANGER,
  FONT_SIZE_DIALOG_TITLE,
  FONT_SIZE_BUTTON,
  FONT_SIZE_BODY,
  FONT_SIZE_MIN,
  WIDE_SCREEN_BREAKPOINT,
  ICON_SIZE_DIALOG_BUTTON,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
  DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

/** 宽屏模式下的菜单项（不含保存/加载，由右侧存档区承担） */
interface MenuItemConfig {
  option: PauseMenuOption;
  label: string;
  icon: string;
}

/** 宽屏模式下的菜单项（不含保存/加载，由右侧存档区承担） */
function getWideMenuItems(): MenuItemConfig[] {
  return [
    { option: PauseMenuOption.RESUME, label: I18n.t('resume'), icon: CupertinoIcons.play },
    { option: PauseMenuOption.SAVE_STATE, label: I18n.t('save_manager'), icon: CupertinoIcons.square_and_arrow_down },
    { option: PauseMenuOption.CHEATS, label: I18n.t('cheats'), icon: CupertinoIcons.hand_raised },
    { option: PauseMenuOption.VIEW_ACHIEVEMENTS, label: I18n.t('achievements'), icon: CupertinoIcons.rosette },
    { option: PauseMenuOption.SETTINGS, label: I18n.t('settings'), icon: CupertinoIcons.settings },
    { option: PauseMenuOption.RESET, label: I18n.t('reset'), icon: CupertinoIcons.refresh },
    { option: PauseMenuOption.EXIT, label: I18n.t('exit'), icon: CupertinoIcons.xmark },
  ];
}

/** 窄屏模式下的菜单项（存档管理替代原来的保存/加载两项） */
function getNarrowMenuItems(): MenuItemConfig[] {
  return [
    { option: PauseMenuOption.RESUME, label: I18n.t('resume'), icon: CupertinoIcons.play },
    { option: PauseMenuOption.SAVE_STATE, label: I18n.t('save_manager'), icon: CupertinoIcons.square_and_arrow_down },
    { option: PauseMenuOption.CHEATS, label: I18n.t('cheats'), icon: CupertinoIcons.hand_raised },
    { option: PauseMenuOption.VIEW_ACHIEVEMENTS, label: I18n.t('achievements'), icon: CupertinoIcons.rosette },
    { option: PauseMenuOption.SETTINGS, label: I18n.t('settings'), icon: CupertinoIcons.settings },
    { option: PauseMenuOption.RESET, label: I18n.t('reset'), icon: CupertinoIcons.refresh },
    { option: PauseMenuOption.EXIT, label: I18n.t('exit'), icon: CupertinoIcons.xmark },
  ];
}

/** 格式化时间戳为可读日期时间字符串 */
function formatTimestamp(timestamp: number): string {
  const date = new Date(timestamp);
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  const hours = String(date.getHours()).padStart(2, '0');
  const minutes = String(date.getMinutes()).padStart(2, '0');
  return `${year}-${month}-${day} ${hours}:${minutes}`;
}

/** 格式化文件大小为可读字符串 */
function formatFileSize(bytes: number): string {
  if (bytes >= 1024 * 1024) {
    return `${Math.floor(bytes / (1024 * 1024))}MB`;
  } else if (bytes >= 1024) {
    return `${Math.floor(bytes / 1024)}KB`;
  }
  return `${bytes}B`;
}

/**
 * 将文件绝对路径转换为 Image 组件可用的 file:// URI
 */
function toImageUri(path: string): string {
  if (!path) return '';
  try {
    if (path.startsWith('/storage/Users/')) {
      return 'file://docs' + path;
    }
    return fileUri.getUriFromPath(path);
  } catch (_e) {
    return path;
  }
}

@Component
export struct PauseMenu {
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };
  /** 屏幕宽度 (vp)，用于判断宽屏/窄屏布局 */
  @Prop screenWidth: number = 0;
  /** 存档槽位列表 */
  @Prop saveStateSlots: SaveStateSlot[] = [];
  /** 当前游戏的 gameCode */
  @Prop gameCode: string = '';
  /** 当前游戏的 ROM header checksum */
  @Prop gameChecksum: string = '';
  /** 是否处于 RA 硬核模式 */
  @Prop isHardcoreMode: boolean = false;
  /** 金手指总开关是否启用 */
  @Prop cheatsEnabled: boolean = false;

  onOptionSelected: (option: PauseMenuOption) => void = () => {};
  onSlotSelected: (slot: SaveStateSlot, mode: string) => void = () => {};
  onSlotDetailRequested: (slot: SaveStateSlot) => void = () => {};
  onCheatsChanged: () => void = () => {};
  onNavigateToAchievementSettings: () => void = () => {};
  onDismiss: () => void = () => {};

  /** 窄屏模式下是否展开存档列表 */
  @State narrowShowSlots: boolean = false;
  /** 窄屏模式下是否展开金手指面板 */
  @State narrowShowCheats: boolean = false;
  /** 窄屏模式下是否展开成就面板 */
  @State narrowShowAchievements: boolean = false;
  /** 宽屏模式下右侧面板: 'slots' | 'cheats' | 'achievements' */
  @State wideRightPanel: string = 'slots';

  /** 宽屏存档列表 Scroller */
  private wideListScroller: Scroller = new Scroller();
  /** 窄屏存档列表 Scroller */
  private narrowListScroller: Scroller = new Scroller();

  /**
   * 获取自动滚动目标索引：第一个空槽位，用 ScrollAlign.END 让它刚好出现在列表底部。
   * 这样屏幕上可见的是最后几个已有存档 + 1 个空槽位。
   * 全部为空或存档很少时返回 0，不滚动。
   */
  private getScrollTargetIndex(): number {
    for (let i = 0; i < this.saveStateSlots.length; i++) {
      if (!this.saveStateSlots[i].exists) {
        return i;
      }
    }
    // 全部占满，滚动到最后一个
    return this.saveStateSlots.length - 1;
  }

  /** 是否为宽屏分栏模式 */
  private isWideScreen(): boolean {
    return this.screenWidth >= WIDE_SCREEN_BREAKPOINT;
  }

  /** hex 转数值，用于 linearGradient */
  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  /** 根据主题颜色生成面板背景色 (90% 不透明度) */
  private getPanelBgColor(): string {
    return '#E6' + this.themeColors.gradientEnd.slice(1);
  }

  /** 根据主题颜色生成列表项背景色 (25% 不透明度) */
  private getSlotItemBgColor(): string {
    return '#40' + this.themeColors.primary.slice(1);
  }

  build() {
    Stack() {
      // 半透明背景遮罩 - 淡入淡出
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(OVERLAY_BG)
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.BACK);
          this.onDismiss();
        })
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))

      if (this.isWideScreen()) {
        this.buildWideLayout()
      } else {
        this.buildNarrowLayout()
      }
    }
    .width('100%')
    .height('100%')
    .hitTestBehavior(HitTestMode.Default)
  }

  // ========================================================================
  // 宽屏分栏布局
  // ========================================================================

  /** 是否为紧凑宽屏（宽度 < 720vp 但 >= WIDE_SCREEN_BREAKPOINT） */
  private isCompactWide(): boolean {
    return this.screenWidth < 720;
  }

  @Builder
  buildWideLayout() {
    // DS 双线边框 — 外框
    Column() {
      Row() {
        // 左侧：菜单列表
        this.buildWideMenuPanel()

        // 右侧：统一存档列表
        this.buildWideSlotPanel()
      }
      .width('100%')
      .height('100%')
      .borderRadius(14)
      .clip(true)
      // 内框边线
      .border({
        width: 1,
        color: hexToRgba(lighten(this.themeColors.primary, 0.2), 0.2)
      })
    }
    .width('90%')
    .constraintSize({ maxWidth: 780 })
    .height('95%')
    .padding(3)
    .borderRadius(16)
    .clip(true)
    .backgroundColor(darken(this.themeColors.gradientEnd, 0.25))
    // 外框边线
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
    .transition(
      TransitionEffect.OPACITY
        .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 }))
        .animation({ duration: 250, curve: Curve.EaseOut })
    )
  }

  @Builder
  buildWideMenuPanel() {
    Column() {
      // 菜单选项 — DS 系统菜单风格按钮（ppsspp 风格间距）
      ForEach(getWideMenuItems().filter((i: MenuItemConfig) => i.option !== PauseMenuOption.CHEATS || this.cheatsEnabled), (item: MenuItemConfig) => {
        Row() {
          Text(item.icon)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_BUTTON)
            .fontColor(item.option === PauseMenuOption.EXIT ? TEXT_DANGER : TEXT_PRIMARY)
            .width(32)
            .textAlign(TextAlign.Center)

          Text(item.label)
            .fontSize(FONT_SIZE_BUTTON)
            .fontWeight(FontWeight.Medium)
            .fontColor(item.option === PauseMenuOption.EXIT ? TEXT_DANGER : TEXT_PRIMARY)
            .margin({ left: 8 })
        }
        .width('100%')
        .height(42)
        .padding({ left: 8, right: 12 })
        .borderRadius(DSI_BUTTON_RADIUS)
        .backgroundColor(
          (item.option === PauseMenuOption.CHEATS && this.wideRightPanel === 'cheats')
            ? 'rgba(255, 255, 255, 0.18)'
            : (item.option === PauseMenuOption.SAVE_STATE && this.wideRightPanel === 'slots')
              ? 'rgba(255, 255, 255, 0.18)'
              : (item.option === PauseMenuOption.VIEW_ACHIEVEMENTS && this.wideRightPanel === 'achievements')
                ? 'rgba(255, 255, 255, 0.18)' : 'rgba(0, 0, 0, 0.2)'
        )
        // DS 按钮立体感
        .border({
          width: 1,
          color: {
            top: DSI_BORDER_TOP,
            bottom: DSI_BORDER_BOTTOM,
            left: DSI_BORDER_LEFT,
            right: DSI_BORDER_RIGHT
          }
        })
        .margin(item.option === PauseMenuOption.RESUME
          ? { bottom: 16 }
          : (item.option === PauseMenuOption.EXIT
            ? { top: 12 }
            : { bottom: 4 }))
        .alignItems(VerticalAlign.Center)
        .onFocus(() => {
          SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
        })
        .onClick(() => {
          if (item.option === PauseMenuOption.CHEATS) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.wideRightPanel = this.wideRightPanel === 'cheats' ? 'slots' : 'cheats';
          } else if (item.option === PauseMenuOption.SAVE_STATE) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.wideRightPanel = 'slots';
          } else if (item.option === PauseMenuOption.EXIT || item.option === PauseMenuOption.RESUME) {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.onOptionSelected(item.option);
          } else if (item.option === PauseMenuOption.VIEW_ACHIEVEMENTS) {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.wideRightPanel = this.wideRightPanel === 'achievements' ? 'slots' : 'achievements';
          } else if (item.option === PauseMenuOption.SETTINGS) {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.onOptionSelected(item.option);
          } else {
            SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
            this.onOptionSelected(item.option);
          }
        })
      })
    }
    .width(this.isCompactWide() ? 170 : 220)
    .height('100%')
    .padding({ top: 20, bottom: 14, left: 16, right: 12 })
    .linearGradient({
      angle: 180,
      colors: [
        [this.hexToNumber(this.themeColors.gradientStart), 0.0],
        [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
        [this.hexToNumber(this.themeColors.accent), 1.0]
      ]
    })
  }

  @Builder
  buildWideSlotPanel() {
    Column() {
      if (this.wideRightPanel === 'cheats') {
        // 金手指面板
        CheatPanel({
          gameCode: this.gameCode,
          checksum: this.gameChecksum,
          isHardcoreMode: this.isHardcoreMode,
          onCheatsChanged: () => { this.onCheatsChanged(); }
        })
          .layoutWeight(1)
      } else if (this.wideRightPanel === 'achievements') {
        // 成就列表面板
        AchievementListPanel({
          isHardcoreMode: this.isHardcoreMode,
          onNavigateToSettings: () => { this.onNavigateToAchievementSettings(); }
        })
          .layoutWeight(1)
      } else {
        // 统一存档槽位列表
        List({ scroller: this.wideListScroller }) {
          ForEach(this.saveStateSlots, (slot: SaveStateSlot) => {
            ListItem() {
              this.buildSlotItem(slot, true)
            }
            .margin({ bottom: 6 })
          })
        }
        .width('100%')
        .layoutWeight(1)
        .divider({ strokeWidth: 0 })
        .scrollBar(BarState.Auto)
        .onAppear(() => {
          const idx = this.getScrollTargetIndex();
          if (idx > 0) {
            this.wideListScroller.scrollToIndex(idx, true, ScrollAlign.END);
          }
        })
      }
    }
    .layoutWeight(1)
    .height('100%')
    .padding({ top: 16, bottom: 14, left: 12, right: 16 })
    .backgroundColor(this.getPanelBgColor())
  }

  // ========================================================================
  // 窄屏单列布局
  // ========================================================================

  @Builder
  buildNarrowLayout() {
    // DS 双线边框 — 外框
    Column() {
      Scroll() {
        Column() {
          // 菜单选项列表 — DS 风格按钮（ppsspp 风格间距）
          ForEach(getNarrowMenuItems().filter((i: MenuItemConfig) => i.option !== PauseMenuOption.CHEATS || this.cheatsEnabled), (item: MenuItemConfig) => {
            // 菜单按钮
            Row() {
              Text(item.icon)
                .fontFamily('CupertinoIcons')
                .fontSize(ICON_SIZE_DIALOG_BUTTON)
                .fontColor(item.option === PauseMenuOption.EXIT ? TEXT_DANGER : TEXT_PRIMARY)
                .width(32)
                .textAlign(TextAlign.Center)

              Text(item.label)
                .fontSize(FONT_SIZE_BUTTON)
                .fontWeight(FontWeight.Medium)
                .fontColor(item.option === PauseMenuOption.EXIT ? TEXT_DANGER : TEXT_PRIMARY)
                .margin({ left: 8 })
                .layoutWeight(1)

              // 存档管理项显示展开箭头
              if (item.option === PauseMenuOption.SAVE_STATE) {
                Text(this.narrowShowSlots ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down)
                  .fontFamily('CupertinoIcons')
                  .fontSize(ICON_SIZE_DIALOG_BUTTON)
                  .fontColor(TEXT_SECONDARY)
              }

              // 金手指项显示展开箭头
              if (item.option === PauseMenuOption.CHEATS) {
                Text(this.narrowShowCheats ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down)
                  .fontFamily('CupertinoIcons')
                  .fontSize(ICON_SIZE_DIALOG_BUTTON)
                  .fontColor(TEXT_SECONDARY)
              }

              // 成就项显示展开箭头
              if (item.option === PauseMenuOption.VIEW_ACHIEVEMENTS) {
                Text(this.narrowShowAchievements ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down)
                  .fontFamily('CupertinoIcons')
                  .fontSize(ICON_SIZE_DIALOG_BUTTON)
                  .fontColor(TEXT_SECONDARY)
              }
            }
            .width('100%')
            .height(42)
            .padding({ left: 8, right: 12 })
            .borderRadius(DSI_BUTTON_RADIUS)
            .backgroundColor(
              (item.option === PauseMenuOption.SAVE_STATE && this.narrowShowSlots)
                ? 'rgba(255, 255, 255, 0.18)'
                : (item.option === PauseMenuOption.CHEATS && this.narrowShowCheats)
                  ? 'rgba(255, 255, 255, 0.18)'
                  : (item.option === PauseMenuOption.VIEW_ACHIEVEMENTS && this.narrowShowAchievements)
                    ? 'rgba(255, 255, 255, 0.18)' : 'rgba(0, 0, 0, 0.2)'
            )
            // DS 按钮立体感
            .border({
              width: 1,
              color: {
                top: DSI_BORDER_TOP,
                bottom: DSI_BORDER_BOTTOM,
                left: DSI_BORDER_LEFT,
                right: DSI_BORDER_RIGHT
              }
            })
            .margin(item.option === PauseMenuOption.RESUME
              ? { bottom: 16 }
              : (item.option === PauseMenuOption.EXIT
                ? { top: 12 }
                : { bottom: 4 }))
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.handleNarrowMenuClick(item.option);
            })

            // 展开的存档列表（紧跟在存档管理按钮下方）
            if (item.option === PauseMenuOption.SAVE_STATE && this.narrowShowSlots) {
              this.buildNarrowSlotList()
            }

            // 展开的金手指面板（紧跟在金手指按钮下方）
            if (item.option === PauseMenuOption.CHEATS && this.narrowShowCheats) {
              Column() {
                CheatPanel({
                  gameCode: this.gameCode,
                  checksum: this.gameChecksum,
                  isHardcoreMode: this.isHardcoreMode,
                  onCheatsChanged: () => { this.onCheatsChanged(); }
                })
              }
              .width('100%')
              .constraintSize({ maxHeight: 400 })
              .padding({ left: 4, right: 4, top: 6, bottom: 6 })
            }

            // 展开的成就面板（紧跟在成就按钮下方）
            if (item.option === PauseMenuOption.VIEW_ACHIEVEMENTS && this.narrowShowAchievements) {
              Column() {
                AchievementListPanel({
                  isHardcoreMode: this.isHardcoreMode,
                  onNavigateToSettings: () => { this.onNavigateToAchievementSettings(); }
                })
              }
              .width('100%')
              .constraintSize({ maxHeight: 400 })
              .padding({ left: 4, right: 4, top: 6, bottom: 6 })
            }
          })
        }
        .width('100%')
        .padding({ top: 16, bottom: 14 })
      }
      .width('100%')
      .constraintSize({ maxHeight: '100%' })
      .scrollBar(BarState.Off)
      .borderRadius(14)
      .clip(true)
      .linearGradient({
        angle: 180,
        colors: [
          [this.hexToNumber(this.themeColors.gradientStart), 0.0],
          [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
          [this.hexToNumber(this.themeColors.accent), 1.0]
        ]
      })
      // 内框边线
      .border({
        width: 1,
        color: hexToRgba(lighten(this.themeColors.primary, 0.2), 0.2)
      })
    }
    .width('90%')
    .constraintSize({ maxWidth: 400, maxHeight: '90%' })
    .padding(3)
    .borderRadius(16)
    .clip(true)
    .backgroundColor(darken(this.themeColors.gradientEnd, 0.25))
    // 外框边线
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
    .transition(
      TransitionEffect.OPACITY
        .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 }))
        .animation({ duration: 250, curve: Curve.EaseOut })
    )
  }

  /** 窄屏模式下菜单点击处理 */
  private handleNarrowMenuClick(option: PauseMenuOption): void {
    if (option === PauseMenuOption.SAVE_STATE) {
      SoundEffectManager.getInstance().play(SoundEffect.SELECT);
      this.narrowShowSlots = !this.narrowShowSlots;
      if (this.narrowShowSlots) {
        this.narrowShowCheats = false;
        this.narrowShowAchievements = false;
      }
    } else if (option === PauseMenuOption.CHEATS) {
      SoundEffectManager.getInstance().play(SoundEffect.SELECT);
      this.narrowShowCheats = !this.narrowShowCheats;
      if (this.narrowShowCheats) {
        this.narrowShowSlots = false;
        this.narrowShowAchievements = false;
      }
    } else if (option === PauseMenuOption.EXIT || option === PauseMenuOption.RESUME) {
      SoundEffectManager.getInstance().play(SoundEffect.BACK);
      this.onOptionSelected(option);
    } else if (option === PauseMenuOption.VIEW_ACHIEVEMENTS) {
      SoundEffectManager.getInstance().play(SoundEffect.SELECT);
      this.narrowShowAchievements = !this.narrowShowAchievements;
      if (this.narrowShowAchievements) {
        this.narrowShowSlots = false;
        this.narrowShowCheats = false;
      }
    } else if (option === PauseMenuOption.SETTINGS) {
      SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
      this.onOptionSelected(option);
    } else {
      SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
      this.onOptionSelected(option);
    }
  }

  @Builder
  buildNarrowSlotList() {
    List({ scroller: this.narrowListScroller }) {
      ForEach(this.saveStateSlots, (slot: SaveStateSlot) => {
        ListItem() {
          this.buildSlotItem(slot, false)
        }
      })
    }
    .width('100%')
    .height(440)
    .padding({ left: 4, right: 4, top: 6, bottom: 6 })
    .divider({ strokeWidth: 0 })
    .scrollBar(BarState.Auto)
    .onAppear(() => {
      const idx = this.getScrollTargetIndex();
      if (idx > 0) {
        this.narrowListScroller.scrollToIndex(idx, true, ScrollAlign.END);
      }
    })
  }

  // ========================================================================
  // 共享：存档槽位项 (ppsspp 风格)
  // 布局: [槽位编号] [封面图] [操作区域]
  // 操作区域: 上方按钮行(保存/载入) + 下方信息行(时间 + 大小)
  // ========================================================================

  @Builder
  buildSlotItem(slot: SaveStateSlot, isWide: boolean) {
    Row() {
      // 1. 槽位编号
      // 紧凑宽屏(isWide && isCompactWide)时使用更小尺寸
      Text(`${slot.index}`)
        .fontSize((isWide && this.isCompactWide()) ? 18 : (isWide ? 20 : 18))
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)
        .width((isWide && this.isCompactWide()) ? 28 : (isWide ? 36 : 30))
        .textAlign(TextAlign.Center)
        .flexShrink(0)

      // 2. 封面图 — 固定高度，宽度按 8:3 比例自适应
      if (slot.exists && slot.screenshotPath !== undefined && slot.screenshotPath !== '') {
        Image(toImageUri(slot.screenshotPath))
          .height((isWide && this.isCompactWide()) ? 60 : (isWide ? 72 : 64))
          .aspectRatio(8 / 3)
          .objectFit(ImageFit.Contain)
          .backgroundColor('rgba(0, 0, 0, 0.3)')
          .margin({ left: 8 })
          .flexShrink(0)
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.onSlotDetailRequested(slot);
          })
      } else {
        // 空槽位占位背景
        Column() {
          Text(CupertinoIcons.doc)
            .fontFamily('CupertinoIcons')
            .fontSize(ICON_SIZE_DIALOG_BUTTON)
            .fontColor(TEXT_DISABLED)
        }
        .height((isWide && this.isCompactWide()) ? 60 : (isWide ? 72 : 64))
        .aspectRatio(8 / 3)
        .backgroundColor('rgba(0, 0, 0, 0.2)')
        .margin({ left: 8 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .flexShrink(0)
      }

      // 3. 操作区域
      Column() {
        // 上方：按钮行 — 紧凑宽屏使用短文案和小 padding
        Row() {
          // 保存按钮（始终显示）
          Text((isWide && this.isCompactWide()) ? I18n.t('save') : (isWide ? I18n.t('save_state') : I18n.t('save')))
            .fontSize((isWide && !this.isCompactWide()) ? FONT_SIZE_BODY : FONT_SIZE_MIN)
            .fontColor(TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)
            .padding((isWide && !this.isCompactWide())
              ? { left: 16, right: 16, top: 8, bottom: 8 }
              : { left: 10, right: 10, top: 6, bottom: 6 })
            .backgroundColor('rgba(255, 255, 255, 0.15)')
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
              this.onSlotSelected(slot, 'save');
            })

          // 载入按钮（仅有存档时显示）
          if (slot.exists) {
            Text((isWide && this.isCompactWide()) ? I18n.t('load') : (isWide ? I18n.t('load_state') : I18n.t('load')))
              .fontSize((isWide && !this.isCompactWide()) ? FONT_SIZE_BODY : FONT_SIZE_MIN)
              .fontColor(TEXT_PRIMARY)
              .fontWeight(FontWeight.Medium)
              .padding((isWide && !this.isCompactWide())
                ? { left: 16, right: 16, top: 8, bottom: 8 }
                : { left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor('rgba(255, 255, 255, 0.15)')
              .borderRadius(DSI_BUTTON_RADIUS)
              .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
              .margin({ left: (isWide && this.isCompactWide()) ? 8 : (isWide ? 16 : 10) })
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
                this.onSlotSelected(slot, 'load');
              })
          }
        }

        // 下方：时间 + 大小信息（仅有存档时显示）
        if (slot.exists && slot.timestamp !== undefined) {
          Text(formatTimestamp(slot.timestamp) +
            ((slot.fileSize !== undefined && slot.fileSize > 0) ? `（${formatFileSize(slot.fileSize)}）` : ''))
            .fontSize(FONT_SIZE_MIN)
            .fontColor(TEXT_SECONDARY)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.None })
            .margin({ top: 4 })
        }
      }
      .layoutWeight(1)
      .margin({ left: (isWide && this.isCompactWide()) ? 8 : 10 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .constraintSize({ minHeight: (isWide && this.isCompactWide()) ? 72 : (isWide ? 80 : 72) })
    .padding({
      left: (isWide && this.isCompactWide()) ? 6 : (isWide ? 10 : 8),
      right: (isWide && this.isCompactWide()) ? 6 : (isWide ? 10 : 8),
      top: 4,
      bottom: 4
    })
    .backgroundColor(this.getSlotItemBgColor())
    .margin({ bottom: isWide ? 0 : 4 })
    .alignItems(VerticalAlign.Center)
  }
}
