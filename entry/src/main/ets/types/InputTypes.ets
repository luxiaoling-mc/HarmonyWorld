/**
 * 输入类型定义
 *
 * 定义输入映射系统所需的类型、枚举和接口。
 * 包括前端动作、输入目标、按键映射和手柄映射配置。
 *
 * Requirements: 3.4, 4.3
 */

/** 前端动作枚举 */
export enum FrontendAction {
  PAUSE = 'pause',
  FAST_FORWARD = 'fast_forward',
  RESET = 'reset',
  SWAP_SCREENS = 'swap_screens',
  QUICK_SAVE = 'quick_save',
  QUICK_LOAD = 'quick_load',
  TOGGLE_SOFT_INPUT = 'toggle_soft_input',
  TOGGLE_LID = 'toggle_lid',
  TOGGLE_MICROPHONE = 'toggle_microphone',
  REWIND = 'rewind'
}

/** 输入目标：NDS 按键或前端动作 */
export class NdsKeyInputTarget {
  readonly type: 'nds_key' = 'nds_key'
  readonly key: number

  constructor(key: number) {
    this.key = key
  }
}

export class FrontendActionInputTarget {
  readonly type: 'frontend_action' = 'frontend_action'
  readonly action: FrontendAction

  constructor(action: FrontendAction) {
    this.action = action
  }
}

export type InputTarget = NdsKeyInputTarget | FrontendActionInputTarget

/** 键盘按键映射条目 */
export class KeyMappingEntry {
  readonly keyCode: number
  readonly target: InputTarget

  constructor(keyCode: number, target: InputTarget) {
    this.keyCode = keyCode
    this.target = target
  }
}

/** 手柄按键映射条目 */
export class GamepadMappingEntry {
  readonly buttonCode: number
  readonly target: InputTarget

  constructor(buttonCode: number, target: InputTarget) {
    this.buttonCode = buttonCode
    this.target = target
  }
}

/** 手柄轴映射配置 */
export interface AxisMappingConfig {
  deadZone: number  // 0.0 - 1.0，默认 0.5
}

/**
 * 摇杆轴映射条目
 * 将手柄摇杆轴映射到 NDS D-Pad 方向或前端动作
 */
export class StickAxisMapping {
  /**
   * 轴 ID (参考 ppsspp ohos_input.cpp MapAxisId / ohos_gamepad.cpp)
   * 左摇杆: 0=X, 1=Y
   * 右摇杆 (Game Controller Kit): 11=Z, 14=RZ
   * 右摇杆 (通用轴 API): 12=RX, 13=RY
   * D-Pad 轴: 15=HAT_X, 16=HAT_Y
   * 扳机: 17=LTrigger, 18=RTrigger
   */
  readonly axisId: number
  /** 正方向映射的 NDS 按键 (如 RIGHT=4, DOWN=7) */
  readonly positiveTarget: InputTarget
  /** 负方向映射的 NDS 按键 (如 LEFT=5, UP=6) */
  readonly negativeTarget: InputTarget

  constructor(axisId: number, positiveTarget: InputTarget, negativeTarget: InputTarget) {
    this.axisId = axisId
    this.positiveTarget = positiveTarget
    this.negativeTarget = negativeTarget
  }
}

/** 完整输入配置 */
export interface InputConfiguration {
  keyMappings: KeyMappingEntry[]
  gamepadMappings: GamepadMappingEntry[]
  stickMappings: StickAxisMapping[]
  axisConfig: AxisMappingConfig
}

/**
 * 默认键盘映射
 *
 * 参考 ppsspp ohos_input.cpp InitKeyCodeMap() 和 Android InputProcessor
 * HarmonyOS KeyCode (@ohos.multimodalInput.keyCode) 2000+ 范围
 * NDSKey: A=0, B=1, SELECT=2, START=3, RIGHT=4, LEFT=5, UP=6, DOWN=7, R=8, L=9, X=10, Y=11
 *
 * Requirements: 3.4, 4.3
 */
export const DEFAULT_KEY_MAPPINGS: KeyMappingEntry[] = [
  // NDS 按键 (参考 ppsspp 键盘默认映射)
  new KeyMappingEntry(2042, new NdsKeyInputTarget(0)),   // KEYCODE_Z -> A
  new KeyMappingEntry(2040, new NdsKeyInputTarget(1)),   // KEYCODE_X -> B
  new KeyMappingEntry(2017, new NdsKeyInputTarget(11)),  // KEYCODE_A -> Y
  new KeyMappingEntry(2035, new NdsKeyInputTarget(10)),  // KEYCODE_S -> X
  new KeyMappingEntry(2033, new NdsKeyInputTarget(9)),   // KEYCODE_Q -> L
  new KeyMappingEntry(2039, new NdsKeyInputTarget(8)),   // KEYCODE_W -> R
  new KeyMappingEntry(2054, new NdsKeyInputTarget(3)),   // KEYCODE_ENTER -> START
  new KeyMappingEntry(2048, new NdsKeyInputTarget(2)),   // KEYCODE_SHIFT_RIGHT -> SELECT
  new KeyMappingEntry(2012, new NdsKeyInputTarget(6)),   // KEYCODE_DPAD_UP -> UP
  new KeyMappingEntry(2013, new NdsKeyInputTarget(7)),   // KEYCODE_DPAD_DOWN -> DOWN
  new KeyMappingEntry(2014, new NdsKeyInputTarget(5)),   // KEYCODE_DPAD_LEFT -> LEFT
  new KeyMappingEntry(2015, new NdsKeyInputTarget(4)),   // KEYCODE_DPAD_RIGHT -> RIGHT
  // 左摇杆键盘映射 IJKL (参考 ppsspp defaultQwertyKeyboardKeyMap: VIRTKEY_AXIS_Y_MAX/MIN/X_MIN/MAX)
  // NDS 无模拟摇杆，映射到 D-Pad 方向，提供左手方向键替代
  new KeyMappingEntry(2025, new NdsKeyInputTarget(6)),   // KEYCODE_I -> UP
  new KeyMappingEntry(2027, new NdsKeyInputTarget(7)),   // KEYCODE_K -> DOWN
  new KeyMappingEntry(2026, new NdsKeyInputTarget(5)),   // KEYCODE_J -> LEFT
  new KeyMappingEntry(2028, new NdsKeyInputTarget(4)),   // KEYCODE_L -> RIGHT
  // 模拟控制 (前端动作)
  new KeyMappingEntry(2070, new FrontendActionInputTarget(FrontendAction.PAUSE)),              // KEYCODE_ESCAPE -> 暂停
  new KeyMappingEntry(2049, new FrontendActionInputTarget(FrontendAction.FAST_FORWARD)),       // KEYCODE_TAB -> 快进
  new KeyMappingEntry(2031, new FrontendActionInputTarget(FrontendAction.TOGGLE_LID)),         // KEYCODE_O -> 翻盖 (原 L 键让给摇杆映射)
  new KeyMappingEntry(2029, new FrontendActionInputTarget(FrontendAction.TOGGLE_MICROPHONE)),  // KEYCODE_M -> 麦克风
  new KeyMappingEntry(2093, new FrontendActionInputTarget(FrontendAction.RESET)),              // KEYCODE_F4 -> 重置 (避免误触)
  new KeyMappingEntry(2095, new FrontendActionInputTarget(FrontendAction.SWAP_SCREENS)),       // KEYCODE_F6 -> 交换屏幕
  new KeyMappingEntry(2094, new FrontendActionInputTarget(FrontendAction.QUICK_SAVE)),         // KEYCODE_F5 -> 快速存档
  new KeyMappingEntry(2098, new FrontendActionInputTarget(FrontendAction.QUICK_LOAD)),         // KEYCODE_F9 -> 快速读档
  new KeyMappingEntry(2055, new FrontendActionInputTarget(FrontendAction.REWIND)),             // KEYCODE_Backspace -> 倒带
]

/**
 * 默认手柄映射
 *
 * 参考 ppsspp ohos_gamepad.cpp 按键码映射 (基于实际测试，非官方文档)
 * 按键值: ButtonA=2301, ButtonB=2302, ButtonX=2304, ButtonY=2305
 * 肩键: L1=2307, R1=2308, L2=2309, R2=2310
 * 特殊按键 (ppsspp 实测):
 *   2311 = Select/Back/View (官方文档错误标记为 ButtonHome)
 *   2312 = Start/Menu/Options
 *   2313 = Xbox/PS/Home 按钮 (官方文档未列出)
 * 摇杆按下: L3=2314, R3=2315
 *
 * Requirements: 3.4, 4.3
 */
export const DEFAULT_GAMEPAD_MAPPINGS: GamepadMappingEntry[] = [
  // NDS 按键
  new GamepadMappingEntry(2301, new NdsKeyInputTarget(0)),   // KEYCODE_BUTTON_A -> A
  new GamepadMappingEntry(2302, new NdsKeyInputTarget(1)),   // KEYCODE_BUTTON_B -> B
  new GamepadMappingEntry(2304, new NdsKeyInputTarget(10)),  // KEYCODE_BUTTON_X -> X
  new GamepadMappingEntry(2305, new NdsKeyInputTarget(11)),  // KEYCODE_BUTTON_Y -> Y
  new GamepadMappingEntry(2307, new NdsKeyInputTarget(9)),   // KEYCODE_BUTTON_L1 (LeftShoulder) -> L
  new GamepadMappingEntry(2308, new NdsKeyInputTarget(8)),   // KEYCODE_BUTTON_R1 (RightShoulder) -> R
  new GamepadMappingEntry(2312, new NdsKeyInputTarget(3)),   // KEYCODE_BUTTON_START (Menu) -> START
  new GamepadMappingEntry(2311, new NdsKeyInputTarget(2)),   // Select/Back/View (ppsspp 实测) -> SELECT
  new GamepadMappingEntry(2012, new NdsKeyInputTarget(6)),   // KEYCODE_DPAD_UP -> UP
  new GamepadMappingEntry(2013, new NdsKeyInputTarget(7)),   // KEYCODE_DPAD_DOWN -> DOWN
  new GamepadMappingEntry(2014, new NdsKeyInputTarget(5)),   // KEYCODE_DPAD_LEFT -> LEFT
  new GamepadMappingEntry(2015, new NdsKeyInputTarget(4)),   // KEYCODE_DPAD_RIGHT -> RIGHT
  // 模拟控制 (前端动作)
  new GamepadMappingEntry(2309, new FrontendActionInputTarget(FrontendAction.TOGGLE_LID)),    // L2 -> 翻盖 (低频操作)
  new GamepadMappingEntry(2310, new FrontendActionInputTarget(FrontendAction.SWAP_SCREENS)),  // R2 -> 交换屏幕 (低频操作)
  new GamepadMappingEntry(2314, new FrontendActionInputTarget(FrontendAction.QUICK_SAVE)),    // L3 (左摇杆按下) -> 快速存档
  new GamepadMappingEntry(2315, new FrontendActionInputTarget(FrontendAction.QUICK_LOAD)),    // R3 (右摇杆按下) -> 快速读档
  new GamepadMappingEntry(2313, new FrontendActionInputTarget(FrontendAction.PAUSE)),         // Home/Mode (ppsspp 实测) -> 暂停
]

/**
 * 默认摇杆轴映射
 *
 * 参考 ppsspp defaultPadMapOHOS (KeyMapDefaults.cpp):
 *   左摇杆: 0=X, 1=Y → D-Pad
 *   右摇杆 (Game Controller Kit): 11=Z, 14=RZ → D-Pad
 *   D-Pad HAT 轴: 15=HAT_X, 16=HAT_Y → D-Pad (部分手柄通过轴而非按键报告方向键)
 *
 * Y 轴方向: 正值=下, 负值=上 (与 ppsspp 一致)
 */
export const DEFAULT_STICK_MAPPINGS: StickAxisMapping[] = [
  // 左摇杆 -> D-Pad
  new StickAxisMapping(0, new NdsKeyInputTarget(4), new NdsKeyInputTarget(5)),   // 左摇杆X: 正=RIGHT, 负=LEFT
  new StickAxisMapping(1, new NdsKeyInputTarget(7), new NdsKeyInputTarget(6)),   // 左摇杆Y: 正=DOWN, 负=UP
  // 右摇杆 -> D-Pad (Game Controller Kit: Z/RZ 轴)
  new StickAxisMapping(11, new NdsKeyInputTarget(4), new NdsKeyInputTarget(5)),  // 右摇杆X(Z): 正=RIGHT, 负=LEFT
  new StickAxisMapping(14, new NdsKeyInputTarget(7), new NdsKeyInputTarget(6)),  // 右摇杆Y(RZ): 正=DOWN, 负=UP
  // D-Pad HAT 轴不再在此配置，由 GamepadManager 转换为 D-Pad 按键事件 (buttonCode 2012-2015)
  // 与 gamepadMappings 联动，用户清空方向键手柄绑定后 HAT 轴也不再生效
]
