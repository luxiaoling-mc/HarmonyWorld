/**
 * melonDS HarmonyOS Port - 按键映射设置子页面
 *
 * UI 参考 ppsspp ControlMappingScreen:
 * - 每个映射项显示按键名 + [+] 按钮 + 绑定列表（每行一个绑定 + 删除图标）
 * - 绑定显示格式: kbd.Z / pad1.[A] / pad1.Y HAT-
 * - 分组: 基本按钮、模拟控制、摇杆
 *
 * Requirements: 9.1
 */

import { router } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { SettingsManager } from '../../utils/SettingsManager';
import {
  FONT_SIZE_BODY, FONT_SIZE_SECTION_HEADER, FONT_SIZE_SETTING_DESC,
  FONT_SIZE_PAGE_TITLE, FONT_SIZE_SETTING_TITLE,
  SETTING_ITEM_BG, SETTING_ITEM_PADDING,
  TEXT_PRIMARY, TEXT_SECONDARY,
  TITLE_BAR_BUTTON_BG, TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_PADDING,
  DSI_INLINE_BUTTON_RADIUS,
  SECTION_HEADER_PADDING, LIST_ITEM_BORDER_RADIUS, INPUT_BORDER_RADIUS,
  DIALOG_BG, OVERLAY_BG, DIALOG_BORDER_RADIUS, DIALOG_PADDING, DIALOG_WIDTH_PERCENT,
  WIDE_SCREEN_BREAKPOINT, TEXT_DANGER,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';
import {
  FrontendAction,
  KeyMappingEntry, GamepadMappingEntry, StickAxisMapping,
  NdsKeyInputTarget, FrontendActionInputTarget, InputTarget,
  DEFAULT_KEY_MAPPINGS, DEFAULT_GAMEPAD_MAPPINGS, DEFAULT_STICK_MAPPINGS
} from '../../types/InputTypes';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import { MelonDSNative } from '../../types/MelonDSNative';
import { ConfirmDialog } from '../../components/ConfirmDialog';
import { CupertinoIcons } from '../../utils/CupertinoIcons';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_KeyMappingSettings';

// ============================================================================
// 映射项定义
// ============================================================================

interface MappingItemDef {
  id: string
  name: string
  targetType: string       // 'nds_key' | 'frontend_action'
  targetValue: number | string
  highlight?: boolean      // ABXY 等主要功能按键，名称显示更大
}

/** 基本按钮 (参考 ppsspp "Standard PSP controls") */
function getButtonItems(): MappingItemDef[] {
  return [
    { id: 'up', name: I18n.t('dpad_up'), targetType: 'nds_key', targetValue: 6 },
    { id: 'down', name: I18n.t('dpad_down'), targetType: 'nds_key', targetValue: 7 },
    { id: 'left', name: I18n.t('dpad_left'), targetType: 'nds_key', targetValue: 5 },
    { id: 'right', name: I18n.t('dpad_right'), targetType: 'nds_key', targetValue: 4 },
    { id: 'a', name: 'A', targetType: 'nds_key', targetValue: 0, highlight: true },
    { id: 'b', name: 'B', targetType: 'nds_key', targetValue: 1, highlight: true },
    { id: 'x', name: 'X', targetType: 'nds_key', targetValue: 10, highlight: true },
    { id: 'y', name: 'Y', targetType: 'nds_key', targetValue: 11, highlight: true },
    { id: 'l', name: 'L', targetType: 'nds_key', targetValue: 9 },
    { id: 'r', name: 'R', targetType: 'nds_key', targetValue: 8 },
    { id: 'start', name: 'Start', targetType: 'nds_key', targetValue: 3 },
    { id: 'select', name: 'Select', targetType: 'nds_key', targetValue: 2 },
  ];
}

/** 模拟控制 (参考 ppsspp "Emulator controls") */
function getEmuItems(): MappingItemDef[] {
  return [
    { id: 'pause', name: I18n.t('action_pause'), targetType: 'frontend_action', targetValue: FrontendAction.PAUSE },
    { id: 'fast_forward', name: I18n.t('action_fast_forward'), targetType: 'frontend_action', targetValue: FrontendAction.FAST_FORWARD },
    { id: 'toggle_lid', name: I18n.t('action_toggle_lid'), targetType: 'frontend_action', targetValue: FrontendAction.TOGGLE_LID },
    { id: 'toggle_mic', name: I18n.t('action_mic'), targetType: 'frontend_action', targetValue: FrontendAction.TOGGLE_MICROPHONE },
    { id: 'reset', name: I18n.t('action_reset'), targetType: 'frontend_action', targetValue: FrontendAction.RESET },
    { id: 'swap_screens', name: I18n.t('action_swap_screens'), targetType: 'frontend_action', targetValue: FrontendAction.SWAP_SCREENS },
    { id: 'quick_save', name: I18n.t('action_quick_save'), targetType: 'frontend_action', targetValue: FrontendAction.QUICK_SAVE },
    { id: 'quick_load', name: I18n.t('action_quick_load'), targetType: 'frontend_action', targetValue: FrontendAction.QUICK_LOAD },
    { id: 'rewind', name: I18n.t('action_rewind'), targetType: 'frontend_action', targetValue: FrontendAction.REWIND },
    { id: 'toggle_soft', name: I18n.t('action_toggle_soft'), targetType: 'frontend_action', targetValue: FrontendAction.TOGGLE_SOFT_INPUT },
  ];
}

/**
 * 摇杆方向映射项定义
 * 每项对应一个轴的一个方向，从 stickMappings 读取实际绑定
 * axisId: 轴 ID (0=X, 1=Y, 11=Z, 14=RZ)
 * direction: 'positive' | 'negative'
 *
 * 参考 ppsspp SingleControlMapper:
 * - 每个摇杆方向可以有多个轴绑定 (如左摇杆上 = axisId:1 negative + axisId:14 negative)
 * - 支持自定义目标 (NDS 按键或前端动作)
 * - 支持添加、删除、修改绑定
 */
interface StickItemDef {
  id: string
  name: string
  axisId: number
  direction: string  // 'positive' | 'negative'
}

function getStickItems(): StickItemDef[] {
  return [
    { id: 'ls_up', name: I18n.t('stick_ls_up'), axisId: 1, direction: 'negative' },
    { id: 'ls_down', name: I18n.t('stick_ls_down'), axisId: 1, direction: 'positive' },
    { id: 'ls_left', name: I18n.t('stick_ls_left'), axisId: 0, direction: 'negative' },
    { id: 'ls_right', name: I18n.t('stick_ls_right'), axisId: 0, direction: 'positive' },
    { id: 'rs_up', name: I18n.t('stick_rs_up'), axisId: 14, direction: 'negative' },
    { id: 'rs_down', name: I18n.t('stick_rs_down'), axisId: 14, direction: 'positive' },
    { id: 'rs_left', name: I18n.t('stick_rs_left'), axisId: 11, direction: 'negative' },
    { id: 'rs_right', name: I18n.t('stick_rs_right'), axisId: 11, direction: 'positive' },
  ];
}

/** 摇杆绑定显示条目 (用于 UI) */
interface StickBindingDisplay {
  axisId: number
  direction: string
  displayName: string
  targetName: string
}

/**
 * 可选的 NDS 按键目标列表 (用于摇杆目标选择)
 * 参考 ppsspp: 摇杆方向可映射到任意 PSP 按键
 */
interface TargetOption {
  label: string
  targetType: string
  targetValue: number | string
}

function getNdsTargetOptions(): TargetOption[] {
  return [
    { label: I18n.t('dpad_up'), targetType: 'nds_key', targetValue: 6 },
    { label: I18n.t('dpad_down'), targetType: 'nds_key', targetValue: 7 },
    { label: I18n.t('dpad_left'), targetType: 'nds_key', targetValue: 5 },
    { label: I18n.t('dpad_right'), targetType: 'nds_key', targetValue: 4 },
    { label: 'A', targetType: 'nds_key', targetValue: 0 },
    { label: 'B', targetType: 'nds_key', targetValue: 1 },
    { label: 'X', targetType: 'nds_key', targetValue: 10 },
    { label: 'Y', targetType: 'nds_key', targetValue: 11 },
    { label: 'L', targetType: 'nds_key', targetValue: 9 },
    { label: 'R', targetType: 'nds_key', targetValue: 8 },
    { label: 'Start', targetType: 'nds_key', targetValue: 3 },
    { label: 'Select', targetType: 'nds_key', targetValue: 2 },
    { label: I18n.t('action_pause'), targetType: 'frontend_action', targetValue: FrontendAction.PAUSE },
    { label: I18n.t('action_fast_forward'), targetType: 'frontend_action', targetValue: FrontendAction.FAST_FORWARD },
    { label: I18n.t('action_toggle_lid'), targetType: 'frontend_action', targetValue: FrontendAction.TOGGLE_LID },
    { label: I18n.t('action_mic'), targetType: 'frontend_action', targetValue: FrontendAction.TOGGLE_MICROPHONE },
    { label: I18n.t('action_reset'), targetType: 'frontend_action', targetValue: FrontendAction.RESET },
    { label: I18n.t('action_swap_screens'), targetType: 'frontend_action', targetValue: FrontendAction.SWAP_SCREENS },
    { label: I18n.t('action_quick_save'), targetType: 'frontend_action', targetValue: FrontendAction.QUICK_SAVE },
    { label: I18n.t('action_quick_load'), targetType: 'frontend_action', targetValue: FrontendAction.QUICK_LOAD },
    { label: I18n.t('action_rewind'), targetType: 'frontend_action', targetValue: FrontendAction.REWIND },
    { label: I18n.t('action_toggle_soft'), targetType: 'frontend_action', targetValue: FrontendAction.TOGGLE_SOFT_INPUT },
  ];
}

/**
 * 格式化 InputTarget 为显示名称
 */
function formatTargetName(target: InputTarget): string {
  if (target.type === 'nds_key') {
    const key = (target as NdsKeyInputTarget).key
    const NDS_KEY_NAMES: Record<number, string> = {
      0: 'A', 1: 'B', 2: 'Select', 3: 'Start',
      4: I18n.t('dir_right'), 5: I18n.t('dir_left'), 6: I18n.t('dir_up'), 7: I18n.t('dir_down'),
      8: 'R', 9: 'L', 10: 'X', 11: 'Y'
    }
    return NDS_KEY_NAMES[key] ?? `Key${key}`
  } else {
    const action = (target as FrontendActionInputTarget).action
    const ACTION_NAMES: Record<string, string> = {
      'pause': I18n.t('action_pause'), 'fast_forward': I18n.t('action_fast_forward'), 'reset': I18n.t('action_reset'),
      'swap_screens': I18n.t('action_swap_screens'), 'quick_save': I18n.t('action_quick_save'), 'quick_load': I18n.t('action_quick_load'),
      'toggle_soft_input': I18n.t('action_toggle_soft'), 'toggle_lid': I18n.t('action_toggle_lid'),
      'toggle_microphone': I18n.t('action_mic'), 'rewind': I18n.t('action_rewind')
    }
    return ACTION_NAMES[action] ?? action
  }
}




// ============================================================================
// ppsspp 风格键名 (参考 KeyMap.cpp key_names / GetDeviceName)
// ============================================================================

/**
 * 键盘键码 -> ppsspp 风格名称
 * 格式: kbd.KeyName (参考 ppsspp GetDeviceName="kbd" + key_names)
 */
const KBD_KEY_NAMES: Record<number, string> = {
  // 方向键
  2012: 'Up', 2013: 'Down', 2014: 'Left', 2015: 'Right',
  // 字母
  2017: 'A', 2018: 'B', 2019: 'C', 2020: 'D', 2021: 'E', 2022: 'F',
  2023: 'G', 2024: 'H', 2025: 'I', 2026: 'J', 2027: 'K', 2028: 'L',
  2029: 'M', 2030: 'N', 2031: 'O', 2032: 'P', 2033: 'Q', 2034: 'R',
  2035: 'S', 2036: 'T', 2037: 'U', 2038: 'V', 2039: 'W', 2040: 'X',
  2041: 'Y', 2042: 'Z',
  // 数字
  2000: '0', 2001: '1', 2002: '2', 2003: '3', 2004: '4',
  2005: '5', 2006: '6', 2007: '7', 2008: '8', 2009: '9',
  // 标点
  2043: ',', 2044: '.', 2056: '`', 2057: '-', 2058: '=',
  2059: '[', 2060: ']', 2061: '\\', 2062: ';', 2063: "'",
  2064: '/', 2065: '@', 2066: '+',
  // 功能键
  2049: 'Tab', 2050: 'Space', 2054: 'Enter', 2055: 'Backspace',
  2070: 'Esc', 2071: 'Delete',
  2047: 'LShift', 2048: 'RShift',
  2045: 'LAlt', 2046: 'RAlt', 2072: 'LCtrl', 2073: 'RCtrl',
  2076: 'LMeta', 2077: 'RMeta',
  2067: 'Menu', 2068: 'PgUp', 2069: 'PgDn',
  2074: 'CapsLock', 2075: 'ScrLock',
  2081: 'Home', 2082: 'End', 2083: 'Ins',
  // F 键
  2090: 'F1', 2091: 'F2', 2092: 'F3', 2093: 'F4', 2094: 'F5', 2095: 'F6',
  2096: 'F7', 2097: 'F8', 2098: 'F9', 2099: 'F10', 2100: 'F11', 2101: 'F12',
  // 数字小键盘
  2102: 'NumLock', 2103: 'Num0', 2104: 'Num1', 2105: 'Num2', 2106: 'Num3',
  2107: 'Num4', 2108: 'Num5', 2109: 'Num6', 2110: 'Num7', 2111: 'Num8',
  2112: 'Num9', 2113: 'Num/', 2114: 'Num*', 2115: 'Num-',
  2116: 'Num+', 2117: 'Num.', 2118: 'Num,', 2119: 'NumEnter', 2120: 'Num=',
}

/**
 * 手柄键码 -> ppsspp 风格名称
 * 格式: pad1.KeyName (参考 ppsspp GetDeviceName="pad1" + key_names)
 * 按钮用 [A] 格式，方向键用 Left/Up 格式
 */
const PAD_KEY_NAMES: Record<number, string> = {
  2301: '[A]', 2302: '[B]', 2303: '[C]',
  2304: '[X]', 2305: '[Y]',
  2307: 'L1', 2308: 'R1',
  2309: 'L2', 2310: 'R2',
  2311: 'Select',   // ppsspp 实测: Select/Back/View
  2312: 'Start',    // Menu/Options
  2313: 'Mode',     // Xbox/PS/Home (ppsspp 叫 Mode)
  2314: 'ThumbL', 2315: 'ThumbR',
  // D-Pad (手柄上的方向键也用这些键码)
  2012: 'Up', 2013: 'Down', 2014: 'Left', 2015: 'Right',
}

/** 判断键码是否为手柄按键 */
function isGamepadKeyCode(keyCode: number): boolean {
  return (keyCode >= 2301 && keyCode <= 2315)
}

/** 判断键码是否为 D-Pad 方向键 (键盘和手柄共用) */
function isDpadKeyCode(keyCode: number): boolean {
  return keyCode >= 2012 && keyCode <= 2015
}

/**
 * 格式化绑定显示名称 (ppsspp 风格)
 * 键盘: kbd.Z / kbd.Enter / kbd.Up
 * 手柄: pad1.[A] / pad1.L1 / pad1.Left
 */
function formatBindingName(keyCode: number, isGamepad: boolean): string {
  if (isGamepad) {
    const name = PAD_KEY_NAMES[keyCode]
    return name ? `pad1.${name}` : `pad1.${keyCode}`
  } else {
    // D-Pad 方向键在键盘映射中也可能出现
    if (isDpadKeyCode(keyCode)) {
      const dpadNames: Record<number, string> = { 2012: 'Up', 2013: 'Down', 2014: 'Left', 2015: 'Right' }
      return `kbd.${dpadNames[keyCode] ?? String(keyCode)}`
    }
    const name = KBD_KEY_NAMES[keyCode]
    return name ? `kbd.${name}` : `kbd.${keyCode}`
  }
}


/**
 * 轴 ID -> ppsspp 风格名称
 * 参考 ppsspp KeyCodes.h InputAxis enum + axis_names
 */
const AXIS_NAMES: Record<number, string> = {
  0: 'X', 1: 'Y', 11: 'Z', 14: 'RZ',
  15: 'HAT X', 16: 'HAT Y',
  17: 'LTrigger', 18: 'RTrigger',
  22: 'Gas', 23: 'Brake',
}

/**
 * 格式化轴绑定显示名称 (ppsspp 风格)
 * 格式: pad1.Y Axis+ / pad1.X Axis-
 */
function formatAxisBindingName(axisId: number, direction: string): string {
  const axisName = AXIS_NAMES[axisId] ?? String(axisId)
  const dirSign = direction === 'positive' ? '+' : '-'
  return `pad1.${axisName} Axis${dirSign}`
}


/** 绑定条目：用于 UI 显示 */
interface BindingDisplay {
  keyCode: number
  displayName: string
  isGamepad: boolean
}

/** 查找某个目标的所有绑定 */
function findAllBindings(
  keyMappings: KeyMappingEntry[],
  gamepadMappings: GamepadMappingEntry[],
  targetType: string,
  targetValue: number | string
): BindingDisplay[] {
  const result: BindingDisplay[] = []
  // 键盘绑定
  for (const m of keyMappings) {
    if (targetType === 'nds_key' && m.target.type === 'nds_key' && (m.target as NdsKeyInputTarget).key === targetValue) {
      result.push({ keyCode: m.keyCode, displayName: formatBindingName(m.keyCode, false), isGamepad: false })
    } else if (targetType === 'frontend_action' && m.target.type === 'frontend_action' && (m.target as FrontendActionInputTarget).action === targetValue) {
      result.push({ keyCode: m.keyCode, displayName: formatBindingName(m.keyCode, false), isGamepad: false })
    }
  }
  // 手柄绑定
  for (const m of gamepadMappings) {
    if (targetType === 'nds_key' && m.target.type === 'nds_key' && (m.target as NdsKeyInputTarget).key === targetValue) {
      result.push({ keyCode: m.buttonCode, displayName: formatBindingName(m.buttonCode, true), isGamepad: true })
    } else if (targetType === 'frontend_action' && m.target.type === 'frontend_action' && (m.target as FrontendActionInputTarget).action === targetValue) {
      result.push({ keyCode: m.buttonCode, displayName: formatBindingName(m.buttonCode, true), isGamepad: true })
    }
  }
  return result
}

// ============================================================================
// 页面组件
// ============================================================================

@Entry
@Component
struct KeyMappingSettings {
  @State private isLoading: boolean = true
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0', gradientStart: '#E8E8E8', gradientEnd: '#A0A0A0', accent: '#6B7B8C'
  }
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true

  @State private keyMappings: KeyMappingEntry[] = []
  @State private gamepadMappings: GamepadMappingEntry[] = []
  @State private stickMappings: StickAxisMapping[] = []
  @State private refreshKey: number = 0

  // 宽屏适配 - 对齐 DSiWareManager 的 screenWidth / getListLanes
  @State private screenWidth: number = 0

  private mappingDialogController: CustomDialogController | null = null
  private confirmDialogController: CustomDialogController | null = null
  private settingsManager: SettingsManager = SettingsManager.getInstance()
  private themeManager: ThemeManager = ThemeManager.getInstance()
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null
  private displayCallback: ((displayId: number) => void) | null = null

  aboutToAppear(): void {
    this.themeColors = this.themeManager.getCurrentColors()
    this.themeChangeListener = (_theme: NDSTheme) => {
      this.themeColors = this.themeManager.getCurrentColors()
    }
    this.themeManager.addListener(this.themeChangeListener)

    // 初始化屏幕宽度 & 监听旋转 - 对齐 DSiWareManager
    try {
      const displayInfo = display.getDefaultDisplaySync();
      this.updateScreenWidth(displayInfo);
      this.displayCallback = (_displayId: number) => {
        const info = display.getDefaultDisplaySync();
        this.updateScreenWidth(info);
      };
      display.on('change', this.displayCallback);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'Failed to get display info');
    }

    this.loadSettings()
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener)
      this.themeChangeListener = null
    }
    if (this.displayCallback) {
      try { display.off('change', this.displayCallback); } catch (_) {}
    }
  }

  private updateScreenWidth(displayInfo: display.Display): void {
    const densityPixels = displayInfo.densityPixels || 1;
    this.screenWidth = displayInfo.width / densityPixels;
  }

  /** 宽屏时使用两列布局 - 对齐 DSiWareManager getListLanes() */
  private isWideScreen(): boolean {
    return this.screenWidth >= WIDE_SCREEN_BREAKPOINT;
  }

  private async loadSettings(): Promise<void> {
    try {
      const customJson = await this.settingsManager.get<string>('mapping_custom_json', '')
      if (customJson && customJson.length > 0) {
        this.loadCustomMappings(customJson)
      } else {
        this.resetToDefaults()
      }
      this.isLoading = false
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to load settings: %{public}s', (err as Error).message)
      this.resetToDefaults()
      this.isLoading = false
    }
  }

  private resetToDefaults(): void {
    this.keyMappings = [...DEFAULT_KEY_MAPPINGS]
    this.gamepadMappings = [...DEFAULT_GAMEPAD_MAPPINGS]
    this.stickMappings = [...DEFAULT_STICK_MAPPINGS]
    this.refreshKey++
  }

  private loadCustomMappings(json: string): void {
    try {
      const data = JSON.parse(json) as CustomMappingData
      this.keyMappings = (data.keyMappings ?? []).map((m: SerializedKeyMapping) =>
        new KeyMappingEntry(m.keyCode, m.targetType === 'nds_key'
          ? new NdsKeyInputTarget(m.targetValue as number)
          : new FrontendActionInputTarget(m.targetValue as FrontendAction))
      )
      this.gamepadMappings = (data.gamepadMappings ?? []).map((m: SerializedGamepadMapping) =>
        new GamepadMappingEntry(m.buttonCode, m.targetType === 'nds_key'
          ? new NdsKeyInputTarget(m.targetValue as number)
          : new FrontendActionInputTarget(m.targetValue as FrontendAction))
      )
      // 加载摇杆映射 (如果有保存的数据则使用，否则使用默认值)
      if (data.stickMappings && data.stickMappings.length > 0) {
        this.stickMappings = data.stickMappings.map((m: SerializedStickMapping) =>
          new StickAxisMapping(
            m.axisId,
            m.positiveTargetType === 'nds_key'
              ? new NdsKeyInputTarget(m.positiveTargetValue as number)
              : new FrontendActionInputTarget(m.positiveTargetValue as FrontendAction),
            m.negativeTargetType === 'nds_key'
              ? new NdsKeyInputTarget(m.negativeTargetValue as number)
              : new FrontendActionInputTarget(m.negativeTargetValue as FrontendAction)
          )
        )
      } else {
        this.stickMappings = [...DEFAULT_STICK_MAPPINGS]
      }
      this.refreshKey++
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to parse custom mappings: %{public}s', (err as Error).message)
      this.resetToDefaults()
    }
  }


  private async saveCurrentMappings(): Promise<void> {
    try {
      const serializedKeys: SerializedKeyMapping[] = this.keyMappings.map((m: KeyMappingEntry): SerializedKeyMapping => {
        const entry: SerializedKeyMapping = {
          keyCode: m.keyCode,
          targetType: m.target.type,
          targetValue: m.target.type === 'nds_key'
            ? (m.target as NdsKeyInputTarget).key
            : (m.target as FrontendActionInputTarget).action
        }
        return entry
      })
      const serializedPads: SerializedGamepadMapping[] = this.gamepadMappings.map((m: GamepadMappingEntry): SerializedGamepadMapping => {
        const entry: SerializedGamepadMapping = {
          buttonCode: m.buttonCode,
          targetType: m.target.type,
          targetValue: m.target.type === 'nds_key'
            ? (m.target as NdsKeyInputTarget).key
            : (m.target as FrontendActionInputTarget).action
        }
        return entry
      })
      const serializedSticks: SerializedStickMapping[] = this.stickMappings.map((m: StickAxisMapping): SerializedStickMapping => {
        const entry: SerializedStickMapping = {
          axisId: m.axisId,
          positiveTargetType: m.positiveTarget.type,
          positiveTargetValue: m.positiveTarget.type === 'nds_key'
            ? (m.positiveTarget as NdsKeyInputTarget).key
            : (m.positiveTarget as FrontendActionInputTarget).action,
          negativeTargetType: m.negativeTarget.type,
          negativeTargetValue: m.negativeTarget.type === 'nds_key'
            ? (m.negativeTarget as NdsKeyInputTarget).key
            : (m.negativeTarget as FrontendActionInputTarget).action
        }
        return entry
      })
      const data: CustomMappingData = {
        keyMappings: serializedKeys,
        gamepadMappings: serializedPads,
        stickMappings: serializedSticks
      }
      await this.settingsManager.set('mapping_custom_json', JSON.stringify(data))
      hilog.info(DOMAIN, TAG, 'Mappings saved')
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to save mappings: %{public}s', (err as Error).message)
    }
  }

  /** 添加新绑定 (不移除旧绑定，追加) */
  private addBinding(item: MappingItemDef, keyCode: number, isGamepad: boolean): void {
    const target = item.targetType === 'nds_key'
      ? new NdsKeyInputTarget(item.targetValue as number)
      : new FrontendActionInputTarget(item.targetValue as FrontendAction)
    if (isGamepad) {
      this.gamepadMappings = [...this.gamepadMappings, new GamepadMappingEntry(keyCode, target)]
    } else {
      this.keyMappings = [...this.keyMappings, new KeyMappingEntry(keyCode, target)]
    }
    this.refreshKey++
    this.saveCurrentMappings()
  }

  /** 替换绑定 (移除旧的同设备同目标绑定，添加新的) */
  private replaceBinding(item: MappingItemDef, oldKeyCode: number, newKeyCode: number, isGamepad: boolean): void {
    this.removeBinding(item, oldKeyCode, isGamepad)
    this.addBinding(item, newKeyCode, isGamepad)
  }

  /** 删除单个绑定 */
  private removeBinding(item: MappingItemDef, keyCode: number, isGamepad: boolean): void {
    if (isGamepad) {
      this.gamepadMappings = this.gamepadMappings.filter((m: GamepadMappingEntry) => {
        const matchTarget = item.targetType === 'nds_key' && m.target.type === 'nds_key'
          ? (m.target as NdsKeyInputTarget).key === item.targetValue
          : item.targetType === 'frontend_action' && m.target.type === 'frontend_action'
            ? (m.target as FrontendActionInputTarget).action === item.targetValue
            : false
        return !(matchTarget && m.buttonCode === keyCode)
      })
    } else {
      this.keyMappings = this.keyMappings.filter((m: KeyMappingEntry) => {
        const matchTarget = item.targetType === 'nds_key' && m.target.type === 'nds_key'
          ? (m.target as NdsKeyInputTarget).key === item.targetValue
          : item.targetType === 'frontend_action' && m.target.type === 'frontend_action'
            ? (m.target as FrontendActionInputTarget).action === item.targetValue
            : false
        return !(matchTarget && m.keyCode === keyCode)
      })
    }
    this.refreshKey++
    this.saveCurrentMappings()
  }

  /** 获取某个映射项的所有绑定 (触发响应式更新) */
  private getBindings(item: MappingItemDef): BindingDisplay[] {
    const _ = this.refreshKey
    return findAllBindings(this.keyMappings, this.gamepadMappings, item.targetType, item.targetValue)
  }

  // ============================================================================
  // 摇杆映射操作 (参考 ppsspp SingleControlMapper: OnAdd / OnDelete / OnReplace)
  // ============================================================================

  /** 获取某个摇杆方向的所有绑定 (可能有多个轴映射到同一方向) */
  private getStickBindings(item: StickItemDef): StickBindingDisplay[] {
    const _ = this.refreshKey
    const result: StickBindingDisplay[] = []
    for (const m of this.stickMappings) {
      if (m.axisId === item.axisId) {
        const target = item.direction === 'positive' ? m.positiveTarget : m.negativeTarget
        result.push({
          axisId: m.axisId,
          direction: item.direction,
          displayName: formatAxisBindingName(m.axisId, item.direction),
          targetName: formatTargetName(target)
        })
      }
    }
    return result
  }

  /** 添加新的摇杆轴绑定 */
  private addStickBinding(axisId: number, positiveTarget: InputTarget, negativeTarget: InputTarget): void {
    this.stickMappings = [...this.stickMappings, new StickAxisMapping(axisId, positiveTarget, negativeTarget)]
    this.refreshKey++
    this.saveCurrentMappings()
  }

  /** 删除摇杆轴绑定 */
  private removeStickBinding(axisId: number): void {
    this.stickMappings = this.stickMappings.filter((m: StickAxisMapping) => m.axisId !== axisId)
    this.refreshKey++
    this.saveCurrentMappings()
  }

  /** 修改摇杆方向的目标映射 */
  private changeStickTarget(axisId: number, direction: string, newTarget: InputTarget): void {
    this.stickMappings = this.stickMappings.map((m: StickAxisMapping): StickAxisMapping => {
      if (m.axisId === axisId) {
        if (direction === 'positive') {
          return new StickAxisMapping(m.axisId, newTarget, m.negativeTarget)
        } else {
          return new StickAxisMapping(m.axisId, m.positiveTarget, newTarget)
        }
      }
      return m
    })
    this.refreshKey++
    this.saveCurrentMappings()
  }

  /** 打开摇杆目标选择对话框 */
  private openStickTargetDialog(item: StickItemDef): void {
    this.mappingDialogController = new CustomDialogController({
      builder: StickTargetDialog({
        itemName: item.name,
        themeColors: this.themeColors,
        onTargetSelected: (targetType: string, targetValue: number | string) => {
          const target: InputTarget = targetType === 'nds_key'
            ? new NdsKeyInputTarget(targetValue as number)
            : new FrontendActionInputTarget(targetValue as FrontendAction)
          this.changeStickTarget(item.axisId, item.direction, target)
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: OVERLAY_BG
    })
    this.mappingDialogController.open()
  }

  /** 打开添加摇杆轴绑定对话框 */
  private openAddStickAxisDialog(item: StickItemDef): void {
    // 获取当前方向的默认目标 (从已有绑定推断)
    const existingBindings = this.getStickBindings(item)
    let defaultPositiveTarget: InputTarget = new NdsKeyInputTarget(4) // RIGHT
    let defaultNegativeTarget: InputTarget = new NdsKeyInputTarget(5) // LEFT

    // 从已有同轴绑定推断正/负方向目标
    if (existingBindings.length > 0) {
      const existingMapping = this.stickMappings.find((m: StickAxisMapping) => m.axisId === item.axisId)
      if (existingMapping) {
        defaultPositiveTarget = existingMapping.positiveTarget
        defaultNegativeTarget = existingMapping.negativeTarget
      }
    }

    this.mappingDialogController = new CustomDialogController({
      builder: AddStickAxisDialog({
        itemName: item.name,
        existingAxisIds: this.stickMappings.map((m: StickAxisMapping) => m.axisId),
        themeColors: this.themeColors,
        onAxisSelected: (axisId: number) => {
          this.addStickBinding(axisId, defaultPositiveTarget, defaultNegativeTarget)
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: OVERLAY_BG
    })
    this.mappingDialogController.open()
  }

  /** 打开添加绑定对话框 */
  private openAddDialog(item: MappingItemDef): void {
    this.mappingDialogController = new CustomDialogController({
      builder: KeyMappingDialog({
        itemName: item.name,
        themeColors: this.themeColors,
        onKeyBound: (keyCode: number) => {
          const isGamepad = isGamepadKeyCode(keyCode)
          this.addBinding(item, keyCode, isGamepad)
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: OVERLAY_BG
    })
    this.mappingDialogController.open()
  }

  /** 打开替换绑定对话框 */
  private openReplaceDialog(item: MappingItemDef, oldKeyCode: number, oldIsGamepad: boolean): void {
    this.mappingDialogController = new CustomDialogController({
      builder: KeyMappingDialog({
        itemName: item.name,
        themeColors: this.themeColors,
        onKeyBound: (keyCode: number) => {
          // 替换时保持与旧绑定相同的设备类型
          this.removeBinding(item, oldKeyCode, oldIsGamepad)
          this.addBinding(item, keyCode, oldIsGamepad)
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: OVERLAY_BG
    })
    this.mappingDialogController.open()
  }


  build() {
    Stack() {
      WaveBackground({ themeColors: this.themeColors, isPlaying: this.isWaveAnimationPlaying })

      Column() {
        // 标题栏
        Row() {
          Button({ type: ButtonType.Normal }) {
            SymbolGlyph($r('sys.symbol.arrow_left')).fontSize(ICON_SIZE_DIALOG_TITLE).fontColor(['#FFFFFF'])
          }
          .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
          .borderRadius(TITLE_BAR_BUTTON_RADIUS)
          .backgroundColor(TITLE_BAR_BUTTON_BG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.BACK);
            router.back();
          })

          Text(I18n.t('page_key_mapping'))
            .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
            .margin({ left: 16 })

          Blank()

          // 重置按钮
          Button({ type: ButtonType.Normal }) {
            SymbolGlyph($r('sys.symbol.arrow_counterclockwise')).fontSize(ICON_SIZE_DIALOG_TITLE).fontColor(['#FFFFFF'])
          }
          .width(TITLE_BAR_BUTTON_SIZE).height(TITLE_BAR_BUTTON_HEIGHT)
          .borderRadius(TITLE_BAR_BUTTON_RADIUS)
          .backgroundColor(TITLE_BAR_BUTTON_BG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => {
            SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
            this.confirmDialogController = new CustomDialogController({
              builder: ConfirmDialog({
                themeColors: this.themeColors,
                title: I18n.t('reset_key_mapping'),
                message: I18n.t('reset_key_mapping_msg'),
                titleIcon: CupertinoIcons.arrow_counterclockwise,
                titleIconColor: TEXT_DANGER,
                cancelText: I18n.t('cancel'),
                confirmText: I18n.t('reset'),
                confirmTextColor: TEXT_DANGER,
                confirmIcon: CupertinoIcons.arrow_counterclockwise,
                confirmIconColor: TEXT_DANGER,
                onConfirm: () => {
                  this.resetToDefaults()
                  this.settingsManager.set('mapping_custom_json', '')
                  this.saveCurrentMappings()
                }
              }),
              autoCancel: true,
              alignment: DialogAlignment.Center,
              customStyle: true,
              maskColor: 'rgba(0, 0, 0, 0.6)',
              backgroundBlurStyle: BlurStyle.Regular,
            });
            this.confirmDialogController.open();
          })
        }
        .width('100%')
        .padding({
          left: TITLE_BAR_PADDING.left,
          right: TITLE_BAR_PADDING.right,
          top: TITLE_BAR_PADDING.top,
          bottom: TITLE_BAR_PADDING.bottom
        })

        if (this.isLoading) {
          Column() {
            LoadingProgress().width(48).height(48)
            Text(I18n.t('loading')).fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 8 })
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              // ========== 基本按钮 ==========
              this.buildSectionHeader(I18n.t('section_basic_buttons'))
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(getButtonItems(), (item: MappingItemDef) => {
                  Column() {
                    this.buildMappingRow(item)
                  }.width(this.isWideScreen() ? '50%' : '100%').padding({ left: 6, right: 6 })
                }, (item: MappingItemDef) => `btn_${item.id}_${this.refreshKey}`)
              }.width('100%').padding({ left: 6, right: 6 })

              // ========== 模拟控制 ==========
              this.buildSectionHeader(I18n.t('section_emu_controls'))
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(getEmuItems(), (item: MappingItemDef) => {
                  Column() {
                    this.buildMappingRow(item)
                  }.width(this.isWideScreen() ? '50%' : '100%').padding({ left: 6, right: 6 })
                }, (item: MappingItemDef) => `emu_${item.id}_${this.refreshKey}`)
              }.width('100%').padding({ left: 6, right: 6 })

              // ========== 摇杆 ==========
              this.buildSectionHeader(I18n.t('section_sticks'))
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(getStickItems(), (item: StickItemDef) => {
                  Column() {
                    this.buildStickRow(item)
                  }.width(this.isWideScreen() ? '50%' : '100%').padding({ left: 6, right: 6 })
                }, (item: StickItemDef) => `stick_${item.id}_${this.refreshKey}`)
              }.width('100%').padding({ left: 6, right: 6 })

              Blank().height(24)
            }.width('100%')
          }
          .width('100%').layoutWeight(1)
          .scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%').height('100%')
    }
    .width('100%').height('100%')
  }

  @Builder
  buildSectionHeader(title: string) {
    Text(title)
      .fontSize(FONT_SIZE_SECTION_HEADER)
      .fontColor(TEXT_SECONDARY)
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({
        left: SECTION_HEADER_PADDING.left,
        right: SECTION_HEADER_PADDING.right,
        top: SECTION_HEADER_PADDING.top,
        bottom: SECTION_HEADER_PADDING.bottom
      })
  }


  /**
   * ppsspp 风格映射行
   *
   * 布局:
   * [ButtonName] [+]   kbd.Z                 🗑
   *                     pad1.[A]              🗑
   */
  @Builder
  buildMappingRow(item: MappingItemDef) {
    Row() {
      // 左侧: 按键名 + [+] 按钮，垂直居中
      Column() {
        Text(item.name)
          .fontSize(item.highlight ? 22 : FONT_SIZE_SETTING_TITLE)
          .fontColor(TEXT_PRIMARY)
          .fontWeight(item.highlight ? FontWeight.Bold : FontWeight.Medium)

        // [+] 添加绑定按钮
        Button({ type: ButtonType.Normal }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(20)
            .fontColor(['#FFFFFF'])
        }
        .width(36).height(32)
        .borderRadius(DSI_INLINE_BUTTON_RADIUS)
        .backgroundColor('rgba(74, 128, 128, 0.35)')
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .margin({ top: 8 })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.openAddDialog(item);
        })
      }
      .width(100)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)

      // 右侧: 绑定列表
      Column() {
        if (this.getBindings(item).length === 0) {
          Text(I18n.t('not_mapped'))
            .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
            .height(36)
        }
        ForEach(this.getBindings(item), (b: BindingDisplay) => {
          Row() {
            Text(b.displayName)
              .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#80D0D0')
              .layoutWeight(1)
              .onClick(() => {
                SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
                this.openReplaceDialog(item, b.keyCode, b.isGamepad);
              })

            // 删除按钮
            Button({ type: ButtonType.Normal }) {
              SymbolGlyph($r('sys.symbol.trash'))
                .fontSize(16)
                .fontColor(['rgba(255, 120, 120, 0.9)'])
            }
            .width(32).height(28)
            .borderRadius(DSI_INLINE_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 100, 100, 0.15)')
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.removeBinding(item, b.keyCode, b.isGamepad);
            })
          }
          .width('100%')
          .height(36)
          .alignItems(VerticalAlign.Center)
        }, (b: BindingDisplay) => `${b.isGamepad ? 'g' : 'k'}_${b.keyCode}`)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: SETTING_ITEM_PADDING.top,
      bottom: SETTING_ITEM_PADDING.bottom
    })
    .backgroundColor(SETTING_ITEM_BG)
    .borderRadius(LIST_ITEM_BORDER_RADIUS)
    .margin({ top: 4 })
    .alignItems(VerticalAlign.Center)
  }

  /**
   * 摇杆方向行 (ppsspp 风格，支持自定义/添加/删除)
   *
   * 布局 (与 buildMappingRow 对齐):
   * [左摇杆：上] [+]   pad1.Y Axis-  → 上     🗑
   *                     pad1.RZ Axis- → 上     🗑
   */
  @Builder
  buildStickRow(item: StickItemDef) {
    Row() {
      // 左侧: 方向名 + [+] 添加轴绑定按钮
      Column() {
        Text(item.name)
          .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY).fontWeight(FontWeight.Medium)

        // [+] 添加新轴绑定
        Button({ type: ButtonType.Normal }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(20)
            .fontColor(['#FFFFFF'])
        }
        .width(36).height(32)
        .borderRadius(DSI_INLINE_BUTTON_RADIUS)
        .backgroundColor('rgba(74, 128, 128, 0.35)')
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .margin({ top: 8 })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.openAddStickAxisDialog(item);
        })
      }
      .width(100)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)

      // 右侧: 绑定列表
      Column() {
        if (this.getStickBindings(item).length === 0) {
          Text(I18n.t('not_mapped'))
            .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
            .height(36)
        }
        ForEach(this.getStickBindings(item), (b: StickBindingDisplay) => {
          Row() {
            // 轴绑定名 (如 pad1.Y Axis-)
            Text(b.displayName)
              .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#80D0D0')

            Blank()

            // 删除按钮
            Button({ type: ButtonType.Normal }) {
              SymbolGlyph($r('sys.symbol.trash'))
                .fontSize(16)
                .fontColor(['rgba(255, 120, 120, 0.9)'])
            }
            .width(32).height(28)
            .borderRadius(DSI_INLINE_BUTTON_RADIUS)
            .backgroundColor('rgba(255, 100, 100, 0.15)')
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
              this.removeStickBinding(b.axisId);
            })
          }
          .width('100%')
          .height(36)
          .alignItems(VerticalAlign.Center)
        }, (b: StickBindingDisplay) => `axis_${b.axisId}_${b.direction}`)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding({
      left: SETTING_ITEM_PADDING.left,
      right: SETTING_ITEM_PADDING.right,
      top: SETTING_ITEM_PADDING.top,
      bottom: SETTING_ITEM_PADDING.bottom
    })
    .backgroundColor(SETTING_ITEM_BG)
    .borderRadius(LIST_ITEM_BORDER_RADIUS)
    .margin({ top: 4 })
    .alignItems(VerticalAlign.Center)
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }

}


// ============================================================================
// 按键映射对话框 (参考 ppsspp KeyMappingNewKeyDialog)
// ============================================================================

@CustomDialog
struct KeyMappingDialog {
  controller: CustomDialogController
  itemName: string = ''
  themeColors: NDSThemeColors = {
    primary: '#C0C0C0', gradientStart: '#E8E8E8', gradientEnd: '#A0A0A0', accent: '#808080'
  }
  onKeyBound: (keyCode: number) => void = () => {}

  @State private detectedKeyName: string = ''

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  build() {
    Column() {
      Text(I18n.tf1('map_key', 'name', this.itemName))
        .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
        .width('100%').textAlign(TextAlign.Center)

      Column() {
        Text(I18n.t('press_any_key'))
          .fontSize(FONT_SIZE_BODY).fontColor(TEXT_PRIMARY).fontWeight(FontWeight.Medium)

        if (this.detectedKeyName.length > 0) {
          Text(this.detectedKeyName)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#4A8080').fontWeight(FontWeight.Bold).margin({ top: 12 })
        } else {
          Text(I18n.t('waiting_input'))
            .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 12 })
        }
      }
      .width('100%')
      .padding({
        left: SETTING_ITEM_PADDING.left,
        right: SETTING_ITEM_PADDING.right,
        top: SETTING_ITEM_PADDING.top,
        bottom: SETTING_ITEM_PADDING.bottom
      })
      .backgroundColor('rgba(74, 128, 128, 0.15)')
      .borderRadius(INPUT_BORDER_RADIUS)
      .margin({ top: 16 })
    }
    .width(DIALOG_WIDTH_PERCENT)
    .constraintSize({ maxWidth: 420 })
    .padding(DIALOG_PADDING)
    .borderRadius(DIALOG_BORDER_RADIUS)
    .clip(true)
    .linearGradient({
      angle: 180,
      colors: [
        [this.hexToNumber(this.themeColors.gradientStart), 0.0],
        [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
        [this.hexToNumber(this.themeColors.accent), 1.0]
      ]
    })
    .focusable(true)
    .defaultFocus(true)
    .onKeyEvent((event: KeyEvent) => {
      if (event.type === KeyType.Down) {
        const keyCode = event.keyCode
        if (keyCode < 2000) return // 忽略无效键码
        const isGamepad = isGamepadKeyCode(keyCode)
        this.detectedKeyName = formatBindingName(keyCode, isGamepad)
        this.onKeyBound(keyCode)
        this.controller.close()
        event.stopPropagation()
      }
    })
  }
}

// ============================================================================
// 摇杆目标选择对话框 (参考 ppsspp: 摇杆方向可映射到任意按键)
// ============================================================================

@CustomDialog
struct StickTargetDialog {
  controller: CustomDialogController
  itemName: string = ''
  themeColors: NDSThemeColors = {
    primary: '#C0C0C0', gradientStart: '#E8E8E8', gradientEnd: '#A0A0A0', accent: '#808080'
  }
  onTargetSelected: (targetType: string, targetValue: number | string) => void = () => {}

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  build() {
    Column() {
      Text(I18n.tf1('select_target', 'name', this.itemName))
        .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
        .width('100%').textAlign(TextAlign.Center)

      Scroll() {
        Column() {
          ForEach(getNdsTargetOptions(), (opt: TargetOption) => {
            Row() {
              Text(opt.label)
                .fontSize(FONT_SIZE_SETTING_TITLE).fontColor(TEXT_PRIMARY)
                .layoutWeight(1)
              Text(opt.targetType === 'nds_key' ? I18n.t('target_nds') : I18n.t('target_emu'))
                .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY)
            }
            .width('100%')
            .height(44)
            .padding({ left: 16, right: 16 })
            .backgroundColor('rgba(74, 128, 128, 0.1)')
            .borderRadius(DSI_BUTTON_RADIUS)
            .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
            .margin({ top: 4 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              SoundEffectManager.getInstance().play(SoundEffect.SELECT);
              this.onTargetSelected(opt.targetType, opt.targetValue)
              this.controller.close()
            })
          }, (opt: TargetOption) => `${opt.targetType}_${opt.targetValue}`)
        }.width('100%')
      }
      .constraintSize({ maxHeight: 360 })
      .scrollBar(BarState.Auto)
      .margin({ top: 16 })
    }
    .width(DIALOG_WIDTH_PERCENT)
    .constraintSize({ maxWidth: 420 })
    .padding(DIALOG_PADDING)
    .borderRadius(DIALOG_BORDER_RADIUS)
    .clip(true)
    .linearGradient({
      angle: 180,
      colors: [
        [this.hexToNumber(this.themeColors.gradientStart), 0.0],
        [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
        [this.hexToNumber(this.themeColors.accent), 1.0]
      ]
    })
  }
}

// ============================================================================
// 添加摇杆轴绑定对话框 (与 KeyMappingDialog 统一风格: 按下任意摇杆轴进行绑定)
// ============================================================================

@CustomDialog
struct AddStickAxisDialog {
  controller: CustomDialogController
  itemName: string = ''
  existingAxisIds: number[] = []
  themeColors: NDSThemeColors = {
    primary: '#C0C0C0', gradientStart: '#E8E8E8', gradientEnd: '#A0A0A0', accent: '#808080'
  }
  onAxisSelected: (axisId: number) => void = () => {}

  @State private detectedAxisName: string = ''
  @State private errorHint: string = ''
  private registered: boolean = false
  private bound: boolean = false
  private static readonly AXIS_DEADZONE: number = 0.5

  private hexToNumber(hex: string): number {
    return parseInt(hex.startsWith('#') ? hex.slice(1) : hex, 16);
  }

  aboutToAppear(): void {
    this.registerAxisListener()
  }

  aboutToDisappear(): void {
    this.unregisterAxisListener()
  }

  private registerAxisListener(): void {
    const success = MelonDSNative.registerGamepadCallbacks(
      (_buttonCode: number, _isDown: boolean): void => {
        // 忽略按键事件，只关注轴事件
      },
      (axisId: number, value: number): void => {
        if (this.bound) return
        if (Math.abs(value) < AddStickAxisDialog.AXIS_DEADZONE) return
        // 忽略 HAT 轴
        if (axisId === 15 || axisId === 16) return

        if (this.existingAxisIds.includes(axisId)) {
          this.detectedAxisName = formatAxisBindingName(axisId, value > 0 ? 'positive' : 'negative')
          this.errorHint = I18n.t('axis_already_bound')
          return
        }

        this.bound = true
        this.detectedAxisName = formatAxisBindingName(axisId, value > 0 ? 'positive' : 'negative')
        this.errorHint = ''
        this.onAxisSelected(axisId)
        this.controller.close()
      },
      (_connected: boolean): void => {}
    )
    this.registered = success
  }

  private unregisterAxisListener(): void {
    if (this.registered) {
      MelonDSNative.unregisterGamepadCallbacks()
      this.registered = false
    }
  }

  build() {
    Column() {
      Text(I18n.tf1('map_key', 'name', this.itemName))
        .fontSize(FONT_SIZE_PAGE_TITLE).fontWeight(FontWeight.Bold).fontColor(TEXT_PRIMARY)
        .width('100%').textAlign(TextAlign.Center)

      Column() {
        Text(I18n.t('push_any_stick'))
          .fontSize(FONT_SIZE_BODY).fontColor(TEXT_PRIMARY).fontWeight(FontWeight.Medium)

        if (this.detectedAxisName.length > 0) {
          Text(this.detectedAxisName)
            .fontSize(FONT_SIZE_SETTING_TITLE).fontColor('#4A8080').fontWeight(FontWeight.Bold).margin({ top: 12 })
        } else {
          Text(I18n.t('waiting_input'))
            .fontSize(FONT_SIZE_SETTING_DESC).fontColor(TEXT_SECONDARY).margin({ top: 12 })
        }

        if (this.errorHint.length > 0) {
          Text(this.errorHint)
            .fontSize(FONT_SIZE_SETTING_DESC).fontColor('rgba(255, 120, 120, 0.9)').margin({ top: 8 })
        }
      }
      .width('100%')
      .padding({
        left: SETTING_ITEM_PADDING.left,
        right: SETTING_ITEM_PADDING.right,
        top: SETTING_ITEM_PADDING.top,
        bottom: SETTING_ITEM_PADDING.bottom
      })
      .backgroundColor('rgba(74, 128, 128, 0.15)')
      .borderRadius(INPUT_BORDER_RADIUS)
      .margin({ top: 16 })
    }
    .width(DIALOG_WIDTH_PERCENT)
    .constraintSize({ maxWidth: 420 })
    .padding(DIALOG_PADDING)
    .borderRadius(DIALOG_BORDER_RADIUS)
    .clip(true)
    .linearGradient({
      angle: 180,
      colors: [
        [this.hexToNumber(this.themeColors.gradientStart), 0.0],
        [this.hexToNumber(this.themeColors.gradientEnd), 0.6],
        [this.hexToNumber(this.themeColors.accent), 1.0]
      ]
    })
  }
}

// ============================================================================
// 序列化类型
// ============================================================================

interface SerializedKeyMapping {
  keyCode: number
  targetType: string
  targetValue: number | string
}

interface SerializedGamepadMapping {
  buttonCode: number
  targetType: string
  targetValue: number | string
}

interface SerializedStickMapping {
  axisId: number
  positiveTargetType: string
  positiveTargetValue: number | string
  negativeTargetType: string
  negativeTargetValue: number | string
}

interface CustomMappingData {
  keyMappings: SerializedKeyMapping[]
  gamepadMappings: SerializedGamepadMapping[]
  stickMappings?: SerializedStickMapping[]
}
