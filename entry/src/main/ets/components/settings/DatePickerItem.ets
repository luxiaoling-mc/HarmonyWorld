/**
 * melonDS HarmonyOS Port - 日期选择设置项组件
 *
 * 可复用的日期选择类型设置项组件，支持月份和日期选择。
 * 使用弹窗方式展示日期选择器。
 *
 * Requirements: 15.9 (Date picker type with date selection dialog)
 */

import {
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_WARNING,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  DIALOG_PADDING,
  FONT_SIZE_BODY,
  TITLE_BAR_BUTTON_BG,
  DIALOG_CLOSE_BUTTON_SIZE, DIALOG_CLOSE_BUTTON_HEIGHT, DIALOG_CLOSE_BUTTON_RADIUS,
  OPACITY_DISABLED,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import { NDSThemeColors } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';

import { I18n } from '../../utils/I18nManager';

/**
 * 日期选择设置项组件
 */
@Component
export struct DatePickerItem {
  /** 设置项标题 */
  @Prop title: string = '';
  /** 设置项描述（可选） */
  @Prop description: string = '';
  /** 当前选中的月份 (1-12) */
  @Prop month: number = 1;
  /** 当前选中的日期 (1-31) */
  @Prop day: number = 1;
  /** 是否禁用 */
  @Prop disabled: boolean = false;
  /** 是否需要重启生效 */
  @Prop requiresRestart: boolean = false;
  /** 主题颜色 */
  @Prop themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#808080'
  };
  /** 选择回调（返回选中的月份和日期） */
  onSelect: (month: number, day: number) => void = () => {};

  /** 控制弹窗显示 */
  @State private showDialog: boolean = false;
  /** 临时选中的月份 */
  @State private tempMonth: number = 1;
  /** 临时选中的日期 */
  @State private tempDay: number = 1;

  /** 月份名称 - 动态获取 */
  private getMonthNames(): string[] {
    return [
      I18n.t('month_1'), I18n.t('month_2'), I18n.t('month_3'),
      I18n.t('month_4'), I18n.t('month_5'), I18n.t('month_6'),
      I18n.t('month_7'), I18n.t('month_8'), I18n.t('month_9'),
      I18n.t('month_10'), I18n.t('month_11'), I18n.t('month_12')
    ];
  }

  aboutToAppear(): void {
    this.tempMonth = this.month;
    this.tempDay = this.day;
  }

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  @Styles
  pressedStyle(): void {
    .opacity(0.7)
  }

  @Styles
  normalStyle(): void {
    .opacity(1.0)
  }

  build() {
    Row() {
      Column() {
        Row() {
          Text(this.title)
            .fontSize(FONT_SIZE_SETTING_TITLE)
            .fontColor(this.disabled ? TEXT_DISABLED : TEXT_PRIMARY)
            .fontWeight(FontWeight.Medium)

          if (this.requiresRestart) {
            Text('*')
              .fontSize(FONT_SIZE_SETTING_DESC)
              .fontColor(TEXT_WARNING)
              .margin({ left: 4 })
          }
        }
        .width('100%')

        if (this.description.length > 0) {
          Text(this.description)
            .fontSize(FONT_SIZE_SETTING_DESC)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 4 })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // 显示当前选中的日期
      Text(this.formatDate(this.month, this.day))
        .fontSize(FONT_SIZE_SETTING_DESC)
        .fontColor(TEXT_SECONDARY)
        .margin({ left: 12 })

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(FONT_SIZE_SETTING_TITLE)
        .fontColor([TEXT_SECONDARY])
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: SETTING_ITEM_PADDING.top,
      bottom: SETTING_ITEM_PADDING.bottom
    })
    .backgroundColor(SETTING_ITEM_BG)
    .opacity(this.disabled ? OPACITY_DISABLED : 1.0)
    .enabled(!this.disabled)
    .stateStyles({
      pressed: this.pressedStyle,
      normal: this.normalStyle,
    })
    .onFocus(() => {
      SoundEffectManager.getInstance().play(SoundEffect.FOCUS);
    })
    .onClick(() => {
      if (!this.disabled) {
        SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
        this.tempMonth = this.month;
        this.tempDay = this.day;
        this.showDialog = true;
      }
    })
    .bindSheet($$this.showDialog, this.DatePickerDialog(), {
      height: SheetSize.FIT_CONTENT,
      showClose: false,
      backgroundColor: Color.Transparent,
      onDisappear: () => {
        this.showDialog = false;
      }
    })
  }

  /**
   * 日期选择弹窗内容
   */
  @Builder
  private DatePickerDialog() {
    Column() {
      // 标题行
      Row() {
        Text(this.title)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)

        Blank()

        Button({ type: ButtonType.Normal }) {
          Text(CupertinoIcons.xmark)
            .fontFamily('CupertinoIcons')
            .fontSize(FONT_SIZE_BODY)
            .fontColor(TEXT_SECONDARY)
        }
        .width(DIALOG_CLOSE_BUTTON_SIZE).height(DIALOG_CLOSE_BUTTON_HEIGHT)
        .borderRadius(DIALOG_CLOSE_BUTTON_RADIUS)
        .backgroundColor(TITLE_BAR_BUTTON_BG)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            this.showDialog = false;
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 20, bottom: 8 })

      // 月份选择
      Row() {
        Text(I18n.t('month'))
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor(TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width(60)

        Select(this.buildMonthOptions())
          .selected(this.tempMonth - 1)
          .value(this.getMonthNames()[this.tempMonth - 1])
          .font({ size: FONT_SIZE_SETTING_DESC })
          .fontColor(TEXT_PRIMARY)
          .selectedOptionFont({ size: FONT_SIZE_SETTING_DESC })
          .optionFont({ size: FONT_SIZE_SETTING_DESC })
          .layoutWeight(1)
          .onSelect((index: number) => {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.tempMonth = index + 1;
            // 调整日期以适应新月份的天数
            const maxDay = this.getDaysInMonth(this.tempMonth);
            if (this.tempDay > maxDay) {
              this.tempDay = maxDay;
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16 })

      // 日期选择
      Row() {
        Text(I18n.t('date'))
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontColor(TEXT_PRIMARY)
          .fontWeight(FontWeight.Medium)
          .width(60)

        Select(this.buildDayOptions())
          .selected(this.tempDay - 1)
          .value(I18n.tf1('day_fmt', 'day', this.tempDay))
          .font({ size: FONT_SIZE_SETTING_DESC })
          .fontColor(TEXT_PRIMARY)
          .selectedOptionFont({ size: FONT_SIZE_SETTING_DESC })
          .optionFont({ size: FONT_SIZE_SETTING_DESC })
          .layoutWeight(1)
          .onSelect((index: number) => {
            SoundEffectManager.getInstance().play(SoundEffect.SELECT);
            this.tempDay = index + 1;
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16 })

      // 确认按钮
      Row() {
        Text(I18n.t('confirm'))
          .fontSize(FONT_SIZE_SETTING_TITLE)
          .fontWeight(FontWeight.Medium)
          .fontColor(TEXT_PRIMARY)
      }
      .width('90%')
      .height(44)
      .justifyContent(FlexAlign.Center)
      .backgroundColor('rgba(0, 0, 0, 0.25)')
      .borderRadius(DSI_BUTTON_RADIUS)
      .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
      .margin({ top: 24, bottom: 16 })
      .onClick(() => {
        SoundEffectManager.getInstance().play(SoundEffect.CONFIRM);
        this.onSelect(this.tempMonth, this.tempDay);
        this.showDialog = false;
      })
    }
    .width('100%')
    .padding({ bottom: DIALOG_PADDING })
    .linearGradient({
      angle: 180,
      colors: [
        [this.hexToNumber(this.themeColors.gradientStart), 0.0],
        [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
        [this.hexToNumber(this.themeColors.accent), 1.0]
      ]
    })
  }

  /**
   * 构建月份选项
   */
  private buildMonthOptions(): SelectOption[] {
    return this.getMonthNames().map((name): SelectOption => ({
      value: name
    }));
  }

  /**
   * 构建日期选项（根据当前月份）
   */
  private buildDayOptions(): SelectOption[] {
    const days = this.getDaysInMonth(this.tempMonth);
    const options: SelectOption[] = [];
    for (let i = 1; i <= days; i++) {
      options.push({ value: I18n.tf1('day_fmt', 'day', i) });
    }
    return options;
  }

  /**
   * 获取指定月份的天数
   */
  private getDaysInMonth(month: number): number {
    // 使用非闰年的天数（DS固件生日不考虑年份）
    const daysInMonth = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return daysInMonth[month - 1] || 31;
  }

  /**
   * 格式化日期显示
   */
  private formatDate(month: number, day: number): string {
    return I18n.tf2('date_month_day_fmt', 'month', this.getMonthNames()[month - 1], 'day', day);
  }
}

/**
 * Select 选项接口（本地定义以避免循环依赖）
 */
interface SelectOption {
  value: string;
}
