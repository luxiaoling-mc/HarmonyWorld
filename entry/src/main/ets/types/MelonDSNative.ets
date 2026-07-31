/**
 * melonDS HarmonyOS Port - TypeScript 绑定
 *
 * 本文件提供 NAPI 函数的 TypeScript 接口声明和类型安全的调用封装。
 * 模块名: melonds_ohos
 *
 * Requirements: 2.8 - THE NAPI_Bridge SHALL register all exported functions in napi_module descriptor
 */

// 导入原生模块
import { SaveStateSlot } from './SaveStateTypes';
// 注意: 库名必须与 CMakeLists.txt 中 add_library() 定义的名称一致
// CMakeLists.txt: add_library(melonds_ohos SHARED ...) -> libmelonds_ohos.so
import melonds from 'libmelonds_ohos.so';

// ============================================================================
// 枚举定义
// ============================================================================

/**
 * 屏幕布局枚举
 * Requirements: 3.7, 8.1
 */
export enum ScreenLayout {
  /** 上下排列 (默认) */
  VERTICAL = 0,
  /** 左右排列 */
  HORIZONTAL = 1,
  /** 仅显示上屏 */
  TOP_ONLY = 2,
  /** 仅显示下屏 */
  BOTTOM_ONLY = 3
}

/**
 * 触摸动作枚举
 * Requirements: 5.1, 5.5, 5.6
 */
export enum TouchAction {
  /** 触摸按下 */
  DOWN = 0,
  /** 触摸移动 */
  MOVE = 1,
  /** 触摸抬起 */
  UP = 2
}

/**
 * NDS 按键枚举
 * Requirements: 5.3
 */
export enum NDSKey {
  A = 0,
  B = 1,
  SELECT = 2,
  START = 3,
  RIGHT = 4,
  LEFT = 5,
  UP = 6,
  DOWN = 7,
  R = 8,
  L = 9,
  X = 10,
  Y = 11
}

/**
 * ROM 加载结果枚举
 * Requirements: 2.2, 11.1, 11.4
 */
export enum RomLoadResult {
  /** 加载成功 */
  SUCCESS = 0,
  /** GBA ROM 加载失败 */
  GBA_LOAD_FAILED = 1,
  /** NDS ROM 加载失败 */
  NDS_LOAD_FAILED = 2
}

/**
 * MelonDS 错误码枚举
 * Requirements: 7.5, 11.1, 11.2, 11.3
 *
 * 错误码分类:
 * - 100-199: 初始化错误
 * - 200-299: ROM 加载错误
 * - 300-399: 存档错误
 * - 400-499: 运行时错误
 */
export enum MelonDSError {
  /** 成功 */
  SUCCESS = 0,

  // 初始化错误 (100-199)
  /** EGL 上下文创建失败 */
  ERR_INIT_EGL_FAILED = 100,
  /** 音频后端初始化失败 */
  ERR_INIT_AUDIO_FAILED = 101,
  /** 文件系统初始化失败 */
  ERR_INIT_FILESYSTEM_FAILED = 102,

  // ROM 加载错误 (200-299)
  /** ROM 文件未找到 */
  ERR_ROM_NOT_FOUND = 200,
  /** ROM 格式无效 */
  ERR_ROM_INVALID_FORMAT = 201,
  /** ROM 不支持 */
  ERR_ROM_UNSUPPORTED = 202,
  /** ROM 读取失败 */
  ERR_ROM_READ_FAILED = 203,

  // 存档错误 (300-399)
  /** 存档写入失败 */
  ERR_SAVE_WRITE_FAILED = 300,
  /** 存档读取失败 */
  ERR_SAVE_READ_FAILED = 301,
  /** 状态存档无效 */
  ERR_STATE_INVALID = 302,

  // 运行时错误 (400-499)
  /** 模拟器未初始化 */
  ERR_EMULATOR_NOT_INITIALIZED = 400,
  /** 模拟器已在运行 */
  ERR_EMULATOR_ALREADY_RUNNING = 401,
  /** 模拟器未运行 */
  ERR_EMULATOR_NOT_RUNNING = 402
}

// ============================================================================
// 类型定义
// ============================================================================

/**
 * 错误回调函数类型
 * @param errorCode 错误码
 * @param errorMessage 错误消息
 */
export type ErrorCallback = (errorCode: number, errorMessage: string) => void;

/**
 * 配置值类型
 */
export type ConfigValue = number | boolean;

/**
 * 设置配置值类型 (扩展版本，支持更多类型)
 * Requirements: 13.1, 13.2
 */
export type SettingsConfigValue = boolean | number | string | string[];

/**
 * 倒带状态快照
 * 对齐 Android RewindSaveState
 */
export interface RewindState {
  /** 帧号 */
  frame: number;
  /** 距当前帧的时间差 (毫秒) */
  timeDelta: number;
  /** 截图数据 (RGBA ArrayBuffer, 256x384) */
  screenshot?: ArrayBuffer;
  /** 在倒带窗口中的索引 */
  index: number;
}

/**
 * 倒带窗口
 * 对齐 Android RewindWindow
 */
export interface RewindWindowResult {
  /** 当前模拟帧号 */
  currentFrame: number;
  /** 可用的倒带状态列表 (最新在前) */
  states: RewindState[];
}

/**
 * RetroAchievements 成就数据 (NAPI 传输格式)
 */
export interface RANativeAchievement {
  id: number;
  memoryAddress: string;
}

/**
 * RetroAchievements 排行榜数据 (NAPI 传输格式)
 */
export interface RANativeLeaderboard {
  id: number;
  memoryAddress: string;
  format: string;
}

/**
 * RetroAchievements 运行时成就进度 (NAPI 返回格式)
 */
export interface RANativeRuntimeAchievement {
  id: number;
  value: number;
  target: number;
}

/**
 * DSiWare 标题信息 (NAPI 返回格式)
 */
export interface DSiWareTitleNative {
  titleId: number;
  name: string;
  producer: string;
  icon?: ArrayBuffer;
  publicSavSize: number;
  privateSavSize: number;
  appFlags: number;
}

// ============================================================================
// 原生模块接口定义
// ============================================================================

/**
 * MelonDS 原生模块接口
 * 定义所有 NAPI 导出函数的 TypeScript 类型
 */
interface MelonDSNativeModule {
  /**
   * 初始化模拟器
   *
   * @param filesDir 应用数据目录路径
   * @param cacheDir 缓存目录路径
   * @returns 初始化是否成功
   *
   * Requirements: 2.1
   */
  initEmulator(filesDir: string, cacheDir: string): boolean;

  /**
   * 加载 ROM
   *
   * @param romPath ROM 文件路径
   * @param sramPath SRAM 存档路径
   * @param gbaSlotType GBA 插槽类型 (0=None, 1=GBA ROM, 2=Rumble Pak, 3=Memory Expansion)
   * @param gbaRomPath GBA ROM 路径 (gbaSlotType=1 时使用)
   * @param gbaSavePath GBA 存档路径 (gbaSlotType=1 时使用)
   * @returns 加载结果 (RomLoadResult)
   *
   * Requirements: 2.2, 11.1, 11.4
   */
  loadRom(romPath: string, sramPath: string, gbaSlotType?: number, gbaRomPath?: string, gbaSavePath?: string): number;

  /**
   * 从 ROM 文件头提取 GameCode
   *
   * 仅读取 ROM 文件头部 512 字节，不加载完整 ROM。
   * 用于在加载 ROM 前确定 SRAM 存档文件名。
   *
   * @param romPath ROM 文件路径
   * @returns 4 字符 GameCode (如 "IPKE")，自制程序或读取失败返回空字符串
   */
  getGameCodeFromRom(romPath: string): string;

  /**
   * 获取 ROM Header CRC32 校验和
   * 对齐 Android Crc32.compute(romHeader)，无最终 XOR 翻转
   *
   * @param romPath ROM 文件路径
   * @returns 8 位大写 hex 字符串（如 "B126A7EF"），失败返回空字符串
   */
  getRomHeaderChecksum(romPath: string): string;

  /**
   * 开始模拟
   * Requirements: 2.3
   */
  startEmulation(): void;

  /**
   * 暂停模拟
   * Requirements: 2.3, 4.4
   */
  pauseEmulation(): void;

  /**
   * 恢复模拟
   * Requirements: 2.3, 4.5
   */
  resumeEmulation(): void;

  /**
   * 停止模拟
   * Requirements: 2.3
   */
  stopEmulation(): void;

  /**
   * 重置模拟
   * Requirements: 2.3
   */
  resetEmulation(): void;

  /**
   * 发送触摸事件
   *
   * @param x 触摸 X 坐标
   * @param y 触摸 Y 坐标
   * @param action 触摸动作 (TouchAction)
   *
   * Requirements: 2.4, 5.1, 5.5, 5.6
   */
  sendTouchEvent(x: number, y: number, action: number): void;

  /**
   * 发送按键事件
   *
   * @param key 按键码 (NDSKey)
   * @param isDown 是否按下
   *
   * Requirements: 2.4, 5.3
   */
  sendKeyEvent(key: number, isDown: boolean): void;

  /**
   * 保存状态
   *
   * @param slot 存档槽位索引
   * @returns 保存是否成功
   *
   * Requirements: 2.5, 7.3
   */
  saveState(slot: number): boolean;

  /**
   * 加载状态
   *
   * @param slot 存档槽位索引
   * @returns 加载是否成功
   *
   * Requirements: 2.5, 7.4
   */
  loadState(slot: number): boolean;

  /**
   * 设置下载目录路径
   *
   * @param path 下载目录绝对路径
   * @returns 设置是否成功
   */
  setDownloadDir(path: string): boolean;

  /**
   * 获取所有存档槽位信息
   *
   * @returns 槽位信息数组
   */
  getStateSlots(): SaveStateSlot[];

  /**
   * 删除存档槽位
   *
   * @param slot 存档槽位索引 (0-99)
   * @returns 删除是否成功
   */
  deleteState(slot: number): boolean;

  /**
   * 设置配置
   *
   * @param key 配置键
   * @param value 配置值
   * @returns 设置是否成功
   *
   * 支持的配置键:
   * - "screenLayout" (number: 0-3) - 可热更新
   * - "renderScale" (number: 1-3) - 需要重启
   * - "enableFiltering" (boolean) - 可热更新
   * - "audioVolume" (number: 0.0-1.0) - 可热更新
   * - "enableAudio" (boolean) - 可热更新
   * - "audioLatency" (number: ms) - 需要重启
   * - "frameSkip" (number: 0-9) - 可热更新
   * - "enableThreadedRendering" (boolean) - 需要重启
   *
   * Requirements: 2.6, 8.6
   */
  setConfig(key: string, value: ConfigValue): boolean;

  /**
   * 获取配置
   *
   * @param key 配置键
   * @returns 配置值，如果键不存在则返回 undefined
   *
   * Requirements: 2.6
   */
  getConfig(key: string): ConfigValue | undefined;

  /**
   * 注册 XComponent
   *
   * @param xcomponentId XComponent 的 ID 字符串
   * @param context XComponent 上下文对象 (从 onLoad 回调获取)
   * @returns 注册是否成功
   *
   * Requirements: 3.1
   */
  registerXComponent(xcomponentId: string, context: object): boolean;

  /**
   * 设置屏幕布局
   *
   * @param layout 屏幕布局类型 (ScreenLayout)
   * @returns 设置是否成功
   *
   * Requirements: 3.7, 8.1
   */
  setScreenLayout(layout: number): boolean;

  /**
   * 获取屏幕布局
   *
   * @returns 当前屏幕布局类型 (ScreenLayout)
   *
   * Requirements: 3.7, 8.1
   */
  getScreenLayout(): number;

  /**
   * 设置自定义屏幕矩形 (来自布局编辑器)
   * @param topX/topY/topW/topH 上屏矩形 (px)
   * @param botX/botY/botW/botH 下屏矩形 (px)
   */
  setCustomScreenRects(topX: number, topY: number, topW: number, topH: number,
    botX: number, botY: number, botW: number, botH: number): boolean;

  /**
   * 清除自定义屏幕矩形，恢复自动布局计算
   */
  clearCustomScreenRects(): boolean;

  /**
   * 设置背景图片 (RGBA 像素数据)
   * @param pixels RGBA 像素 ArrayBuffer
   * @param width 图片宽度
   * @param height 图片高度
   */
  setBackgroundImage(pixels: ArrayBuffer, width: number, height: number): boolean;

  /**
   * 设置背景显示模式
   * @param mode 0=STRETCH, 1=FIT_CENTER, 2=FIT_TOP, 3=FIT_LEFT, 4=FIT_BOTTOM, 5=FIT_RIGHT
   */
  setBackgroundMode(mode: number): boolean;

  /**
   * 清除背景图片
   */
  clearBackground(): boolean;

  /**
   * 设置错误回调
   *
   * @param callback 错误回调函数
   * @returns 设置是否成功
   *
   * Requirements: 7.5
   */
  setErrorCallback(callback: ErrorCallback): boolean;

  /**
   * 应用所有配置
   *
   * 将当前所有配置值应用到相应模块
   * 仅应用可热更新的配置项
   *
   * Requirements: 8.6
   */
  applyConfig(): void;

  /**
   * 保存配置到文件
   *
   * @returns 保存是否成功
   *
   * Requirements: 8.5
   */
  saveConfig(): boolean;

  /**
   * 检查音频是否可用
   *
   * 当音频初始化失败时，模拟器会继续运行但禁用音频输出
   * 此函数用于检查音频状态并显示相应提示
   *
   * @returns 音频是否可用
   *
   * Requirements: 11.3
   */
  isAudioEnabled(): boolean;

  /**
 * 检查图形系统是否可用
 *
 * 与音频不同，图形系统是必需的，如果初始化失败则模拟器无法运行
 * 此函数用于在启动模拟前检查图形系统状态
 *
 * @returns 图形系统是否可用
 *
 * Requirements: 11.2
 */
  isGraphicsEnabled(): boolean;

  /**
   * 获取当前 FPS
   * @returns 当前帧率
   */
  getCurrentFPS(): number;

  // ============================================================================
  // 设置同步接口 (Settings Menu Port)
  // Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7
  // ============================================================================

  /**
   * 设置配置值 (扩展版本，支持更多类型)
   *
   * @param key 配置键
   * @param value 配置值 (boolean, number, string, 或 string[])
   * @returns 设置是否成功
   *
   * 支持的配置键类型:
   * - boolean: 开关类设置
   * - number: 数值类设置 (整数或浮点数)
   * - string: 字符串类设置 (路径、名称等)
   * - string[]: 字符串数组类设置 (目录列表等)
   *
   * Requirements: 13.1, 13.3, 13.7
   */
  setSettingsConfig(key: string, value: SettingsConfigValue): boolean;

  /**
   * 获取配置值 (扩展版本，支持更多类型)
   *
   * @param key 配置键
   * @returns 配置值，如果键不存在则返回 undefined
   *
   * Requirements: 13.2
   */
  getSettingsConfig(key: string): SettingsConfigValue | undefined;

  /**
   * 批量设置配置值
   *
   * @param configs 配置对象 {key: value, ...}
   * @returns 所有设置是否成功
   *
   * 此函数用于一次性设置多个配置值，减少 NAPI 调用次数
   *
   * Requirements: 13.5
   */
  batchSetSettingsConfig(configs: Record<string, SettingsConfigValue>): boolean;

  /**
   * 获取所有配置值
   *
   * @returns 所有配置的键值对 {key: value, ...}
   *
   * Requirements: 13.4
   */
  getAllSettingsConfig(): Record<string, SettingsConfigValue>;

  /**
   * 验证配置值
   *
   * @param key 配置键
   * @param value 要验证的配置值
   * @returns 配置值是否有效
   *
   * Requirements: 13.7
   */
  validateSettingsConfig(key: string, value: SettingsConfigValue): boolean;

  // ============================================================================
  // 手柄管理接口 (Game UI Port)
  // Requirements: 3.1
  // ============================================================================

  /**
   * 注册手柄事件回调
   *
   * 通过 Game Controller Kit C API 注册手柄按键、轴和连接状态回调。
   * 手柄事件将通过 napi_threadsafe_function 回调到 ETS 层。
   *
   * @param onButton 按键事件回调 (buttonCode: 按键码, isDown: 是否按下)
   * @param onAxis 轴事件回调 (axisId: 轴 ID, value: 轴值 -1.0~1.0)
   * @param onConnection 连接状态回调 (connected: 是否已连接)
   * @returns 注册是否成功
   *
   * Requirements: 3.1
   */
  registerGamepadCallbacks(
    onButton: (buttonCode: number, isDown: boolean) => void,
    onAxis: (axisId: number, value: number) => void,
    onConnection: (connected: boolean) => void
  ): boolean;

  /**
   * 注销手柄事件回调
   *
   * 停止监听手柄事件并释放相关资源。
   *
   * Requirements: 3.1
   */
  unregisterGamepadCallbacks(): void;

  // ============================================================================
  // DSi 模式支持接口
  // ============================================================================

  /**
   * 设置主机类型
   *
   * @param type 主机类型 (0=NDS, 1=DSi)
   * @returns 设置是否成功
   *
   * 注意: 必须在 initEmulator 之前调用
   */
  setConsoleType(type: number): boolean;

  /**
   * 设置 DSi BIOS/NAND 路径
   *
   * @param bios9Path DSi ARM9 BIOS 路径
   * @param bios7Path DSi ARM7 BIOS 路径
   * @param firmwarePath DSi 固件路径
   * @param nandPath DSi NAND 镜像路径
   * @param sdCardPath DSi SD 卡路径 (可选)
   * @returns 设置是否成功
   *
   * 注意: 必须在 initEmulator 之前调用
   */
  setDSiPaths(bios9Path: string, bios7Path: string, firmwarePath: string,
    nandPath: string, sdCardPath?: string): boolean;

  // ============================================================================
  // 倒带接口
  // ============================================================================

  /**
   * 获取倒带窗口
   * 对齐 Android MelonEmulator.getRewindWindow()
   *
   * @returns 倒带窗口对象，包含当前帧号和可用的倒带状态列表
   */
  getRewindWindow(): RewindWindowResult;

  /**
   * 加载倒带状态
   * 对齐 Android MelonEmulator.loadRewindState()
   *
   * @param index 倒带状态在窗口中的索引
   * @returns 加载是否成功
   */
  loadRewindState(index: number): boolean;

  // ============================================================================
  // RetroAchievements 接口
  // ============================================================================

  /**
   * 加载成就和排行榜数据到 rcheevos 运行时
   */
  setupAchievements(achievements: Array<RANativeAchievement>, leaderboards: Array<RANativeLeaderboard>,
    richPresenceScript?: string): boolean;

  /**
   * 卸载所有 RetroAchievements 数据
   */
  unloadRetroAchievementsData(): boolean;

  /**
   * 获取 Rich Presence 状态字符串
   */
  getRichPresenceStatus(): string;

  /**
   * 获取运行时成就进度
   */
  getRuntimeAchievements(): Array<RANativeRuntimeAchievement>;

  /**
   * 注册成就事件回调
   */
  setAchievementCallback(callback: (type: string, id: number, current: number, target: number,
    progress: string) => void): boolean;

  /**
   * 注册排行榜事件回调
   */
  setLeaderboardCallback(callback: (type: string, id: number, value: number,
    formattedValue: string) => void): boolean;

  /**
   * 注册震动事件回调 (Rumble Pak)
   * 对齐 Android: EmulatorEvent.RumbleStart → Vibrator API
   * @param callback 震动回调函数，durationMs>0 表示开始震动，durationMs=0 表示停止
   */
  setRumbleCallback(callback: (durationMs: number) => void): boolean;

  // ============================================================================
  // 金手指 (Cheats) 接口
  // ============================================================================

  /**
   * 加载金手指代码到 AREngine
   * @param cheats 金手指代码数组，每个元素是一组 u32 指令码
   */
  loadCheats(cheats: Array<Array<number>>): boolean;

  /**
   * 清除所有金手指
   */
  clearCheats(): boolean;

  // ============================================================================
  // DSiWare NAND 管理接口
  // ============================================================================

  /**
   * 打开 DSi NAND
   * @returns 0=成功, 1=路径空, 2=BIOS缺失, 3=打开失败
   */
  openNand(): number;

  /**
   * 关闭 DSi NAND
   */
  closeNand(): boolean;

  /**
   * 列出 NAND 中的 DSiWare 标题
   */
  listDSiWareTitles(): Array<DSiWareTitleNative>;

  /**
   * 导入 DSiWare 标题到 NAND
   * @param appPath .app 文件路径
   * @returns 0=成功, 1=文件打开失败, 2=导入失败
   */
  importDSiWareTitle(appPath: string): number;

  /**
   * 删除 DSiWare 标题
   */
  deleteDSiWareTitle(titleId: number): boolean;

  /**
   * 导入 DSiWare 标题数据文件
   * @param fileType 0=public.sav, 1=private.sav, 2=banner.sav
   */
  importDSiWareTitleFile(titleId: number, fileType: number, filePath: string): boolean;

  /**
   * 导出 DSiWare 标题数据文件
   */
  exportDSiWareTitleFile(titleId: number, fileType: number, filePath: string): boolean;

  // ============================================================================
  // 固件启动接口
  // ============================================================================

  /**
   * 启动固件 (不加载 ROM)
   */
  bootFirmware(): boolean;

  /**
   * 设置固件关机回调
   * 当 DS 固件执行关机操作时回调，参数为 StopReason (number)
   */
  setFirmwareStopCallback(callback: ((reason: number) => void) | null): boolean;

  /**
   * 设置是否使用自定义 BIOS
   * 对齐 Android EmulatorConfiguration.useCustomBios
   */
  setUseCustomBios(useCustom: boolean): boolean;

  /**
   * 设置是否显示启动画面
   * 对齐 Android EmulatorConfiguration.showBootScreen
   */
  setShowBootScreen(show: boolean): boolean;

  /**
   * 设置 DS BIOS 路径 (use_custom_bios=true 时使用)
   * 对齐 Android EmulatorConfiguration.dsBios9Uri/dsBios7Uri/dsFirmwareUri
   */
  setDSBiosPaths(bios9Path: string, bios7Path: string, firmwarePath: string): boolean;
}

// ============================================================================
// 类型安全的封装类
// ============================================================================

/**
 * MelonDS 原生模块封装类
 *
 * 提供类型安全的调用封装，包含参数验证和错误处理
 */
export class MelonDSNative {
  private static native: MelonDSNativeModule = melonds as MelonDSNativeModule;

  /**
   * 初始化模拟器
   *
   * @param filesDir 应用数据目录路径
   * @param cacheDir 缓存目录路径
   * @returns 初始化是否成功
   */
  static initEmulator(filesDir: string, cacheDir: string): boolean {
    return MelonDSNative.native.initEmulator(filesDir, cacheDir);
  }

  /**
   * 加载 ROM
   *
   * @param romPath ROM 文件路径
   * @param sramPath SRAM 存档路径
   * @param gbaSlotType GBA 插槽类型 (0=None, 1=GBA ROM, 2=Rumble Pak, 3=Memory Expansion)
   * @param gbaRomPath GBA ROM 路径 (gbaSlotType=1 时使用)
   * @param gbaSavePath GBA 存档路径 (gbaSlotType=1 时使用)
   * @returns 加载结果
   */
  static loadRom(romPath: string, sramPath: string, gbaSlotType?: number, gbaRomPath?: string, gbaSavePath?: string): RomLoadResult {
    return MelonDSNative.native.loadRom(romPath, sramPath, gbaSlotType, gbaRomPath, gbaSavePath) as RomLoadResult;
  }

  /**
   * 从 ROM 文件头提取 GameCode
   *
   * @param romPath ROM 文件路径
   * @returns 4 字符 GameCode，自制程序返回空字符串
   */
  static getGameCodeFromRom(romPath: string): string {
    return MelonDSNative.native.getGameCodeFromRom(romPath);
  }

  /**
   * 获取 ROM Header CRC32 校验和
   * 对齐 Android Crc32.compute(romHeader)
   * @returns 8 位大写 hex 字符串（如 "B126A7EF"），失败返回空字符串
   */
  static getRomHeaderChecksum(romPath: string): string {
    return MelonDSNative.native.getRomHeaderChecksum(romPath);
  }

  /**
   * 开始模拟
   */
  static startEmulation(): void {
    MelonDSNative.native.startEmulation();
  }

  /**
   * 暂停模拟
   */
  static pauseEmulation(): void {
    MelonDSNative.native.pauseEmulation();
  }

  /**
   * 恢复模拟
   */
  static resumeEmulation(): void {
    MelonDSNative.native.resumeEmulation();
  }

  /**
   * 停止模拟
   */
  static stopEmulation(): void {
    MelonDSNative.native.stopEmulation();
  }

  /**
   * 重置模拟
   */
  static resetEmulation(): void {
    MelonDSNative.native.resetEmulation();
  }

  /**
   * 发送触摸事件
   *
   * @param x 触摸 X 坐标
   * @param y 触摸 Y 坐标
   * @param action 触摸动作
   */
  static sendTouchEvent(x: number, y: number, action: TouchAction): void {
    MelonDSNative.native.sendTouchEvent(x, y, action);
  }

  /**
   * 发送按键事件
   *
   * @param key NDS 按键
   * @param isDown 是否按下
   */
  static sendKeyEvent(key: NDSKey, isDown: boolean): void {
    MelonDSNative.native.sendKeyEvent(key, isDown);
  }

  /**
   * 保存状态
   *
   * @param slot 存档槽位索引 (0-9)
   * @returns 保存是否成功
   */
  static saveState(slot: number): boolean {
    return MelonDSNative.native.saveState(slot);
  }

  /**
   * 加载状态
   *
   * @param slot 存档槽位索引 (0-9)
   * @returns 加载是否成功
   */
  static loadState(slot: number): boolean {
    return MelonDSNative.native.loadState(slot);
  }

  /**
   * 设置下载目录路径
   *
   * @param path 下载目录绝对路径
   * @returns 设置是否成功
   */
  static setDownloadDir(path: string): boolean {
    return MelonDSNative.native.setDownloadDir(path);
  }

  /**
   * 获取所有存档槽位信息
   *
   * @returns 槽位信息数组
   */
  static getStateSlots(): SaveStateSlot[] {
    return MelonDSNative.native.getStateSlots();
  }

  /**
   * 删除存档槽位
   *
   * @param slot 存档槽位索引 (0-99)
   * @returns 删除是否成功
   */
  static deleteState(slot: number): boolean {
    return MelonDSNative.native.deleteState(slot);
  }

  /**
   * 设置配置
   *
   * @param key 配置键
   * @param value 配置值
   * @returns 设置是否成功
   */
  static setConfig(key: string, value: ConfigValue): boolean {
    return MelonDSNative.native.setConfig(key, value);
  }

  /**
   * 获取配置
   *
   * @param key 配置键
   * @returns 配置值，如果键不存在则返回 undefined
   */
  static getConfig(key: string): ConfigValue | undefined {
    return MelonDSNative.native.getConfig(key);
  }

  /**
   * 注册 XComponent
   *
   * @param xcomponentId XComponent 的 ID 字符串
   * @param context XComponent 上下文对象
   * @returns 注册是否成功
   */
  static registerXComponent(xcomponentId: string, context: object): boolean {
    return MelonDSNative.native.registerXComponent(xcomponentId, context);
  }

  /**
   * 设置屏幕布局
   *
   * @param layout 屏幕布局
   * @returns 设置是否成功
   */
  static setScreenLayout(layout: ScreenLayout): boolean {
    return MelonDSNative.native.setScreenLayout(layout);
  }

  /**
   * 获取屏幕布局
   *
   * @returns 当前屏幕布局
   */
  static getScreenLayout(): ScreenLayout {
    return MelonDSNative.native.getScreenLayout() as ScreenLayout;
  }

  /**
   * 设置自定义屏幕矩形 (来自布局编辑器, px 单位)
   */
  static setCustomScreenRects(topX: number, topY: number, topW: number, topH: number,
    botX: number, botY: number, botW: number, botH: number): boolean {
    return MelonDSNative.native.setCustomScreenRects(topX, topY, topW, topH, botX, botY, botW, botH);
  }

  /**
   * 清除自定义屏幕矩形，恢复自动布局计算
   */
  static clearCustomScreenRects(): boolean {
    return MelonDSNative.native.clearCustomScreenRects();
  }

  /**
   * 设置背景图片 (RGBA 像素数据, 对齐 Android DSRenderer.setBackground)
   */
  static setBackgroundImage(pixels: ArrayBuffer, width: number, height: number): boolean {
    return MelonDSNative.native.setBackgroundImage(pixels, width, height);
  }

  /**
   * 设置背景显示模式
   */
  static setBackgroundMode(mode: number): boolean {
    return MelonDSNative.native.setBackgroundMode(mode);
  }

  /**
   * 清除背景图片
   */
  static clearBackground(): boolean {
    return MelonDSNative.native.clearBackground();
  }

  /**
   * 设置错误回调
   *
   * @param callback 错误回调函数
   * @returns 设置是否成功
   */
  static setErrorCallback(callback: ErrorCallback): boolean {
    return MelonDSNative.native.setErrorCallback(callback);
  }

  /**
   * 应用所有配置
   */
  static applyConfig(): void {
    MelonDSNative.native.applyConfig();
  }

  /**
   * 保存配置到文件
   *
   * @returns 保存是否成功
   */
  static saveConfig(): boolean {
    return MelonDSNative.native.saveConfig();
  }

  /**
   * 检查音频是否可用
   *
   * 当音频初始化失败时，模拟器会继续运行但禁用音频输出
   * 此函数用于检查音频状态并显示相应提示
   *
   * @returns 音频是否可用
   *
   * Requirements: 11.3
   */
  static isAudioEnabled(): boolean {
    return MelonDSNative.native.isAudioEnabled();
  }

  /**
   * 检查图形系统是否可用
   *
   * 与音频不同，图形系统是必需的，如果初始化失败则模拟器无法运行
   * 此函数用于在启动模拟前检查图形系统状态
   *
   * @returns 图形系统是否可用
   *
   * Requirements: 11.2
   */
  static isGraphicsEnabled(): boolean {
    return MelonDSNative.native.isGraphicsEnabled();
  }

  /**
   * 获取当前 FPS
   * 对齐 Android EmulatorViewModel.currentFps
   * @returns 当前帧率
   */
  static getCurrentFPS(): number {
    return MelonDSNative.native.getCurrentFPS();
  }

  // ============================================================================
  // 设置同步接口 (Settings Menu Port)
  // Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7
  // ============================================================================

  /**
   * 设置配置值 (扩展版本，支持更多类型)
   *
   * @param key 配置键
   * @param value 配置值 (boolean, number, string, 或 string[])
   * @returns 设置是否成功
   *
   * Requirements: 13.1, 13.3, 13.7
   */
  static setSettingsConfig(key: string, value: SettingsConfigValue): boolean {
    return MelonDSNative.native.setSettingsConfig(key, value);
  }

  /**
   * 获取配置值 (扩展版本，支持更多类型)
   *
   * @param key 配置键
   * @returns 配置值，如果键不存在则返回 undefined
   *
   * Requirements: 13.2
   */
  static getSettingsConfig(key: string): SettingsConfigValue | undefined {
    return MelonDSNative.native.getSettingsConfig(key);
  }

  /**
   * 批量设置配置值
   *
   * @param configs 配置对象 {key: value, ...}
   * @returns 所有设置是否成功
   *
   * Requirements: 13.5
   */
  static batchSetSettingsConfig(configs: Record<string, SettingsConfigValue>): boolean {
    return MelonDSNative.native.batchSetSettingsConfig(configs);
  }

  /**
   * 获取所有配置值
   *
   * @returns 所有配置的键值对 {key: value, ...}
   *
   * Requirements: 13.4
   */
  static getAllSettingsConfig(): Record<string, SettingsConfigValue> {
    return MelonDSNative.native.getAllSettingsConfig();
  }

  /**
   * 验证配置值
   *
   * @param key 配置键
   * @param value 要验证的配置值
   * @returns 配置值是否有效
   *
   * Requirements: 13.7
   */
  static validateSettingsConfig(key: string, value: SettingsConfigValue): boolean {
    return MelonDSNative.native.validateSettingsConfig(key, value);
  }

  // ============================================================================
  // 手柄管理接口 (Game UI Port)
  // Requirements: 3.1
  // ============================================================================

  /**
   * 注册手柄事件回调
   *
   * @param onButton 按键事件回调
   * @param onAxis 轴事件回调
   * @param onConnection 连接状态回调
   * @returns 注册是否成功
   */
  static registerGamepadCallbacks(
    onButton: (buttonCode: number, isDown: boolean) => void,
    onAxis: (axisId: number, value: number) => void,
    onConnection: (connected: boolean) => void
  ): boolean {
    return MelonDSNative.native.registerGamepadCallbacks(onButton, onAxis, onConnection);
  }

  /**
   * 注销手柄事件回调
   */
  static unregisterGamepadCallbacks(): void {
    MelonDSNative.native.unregisterGamepadCallbacks();
  }

  // ============================================================================
  // DSi 模式支持接口
  // ============================================================================

  /**
   * 设置主机类型
   *
   * @param type 主机类型 (0=NDS, 1=DSi)
   * @returns 设置是否成功
   */
  static setConsoleType(type: number): boolean {
    return MelonDSNative.native.setConsoleType(type);
  }

  /**
   * 设置 DSi BIOS/NAND 路径
   *
   * @param bios9Path DSi ARM9 BIOS 路径
   * @param bios7Path DSi ARM7 BIOS 路径
   * @param firmwarePath DSi 固件路径
   * @param nandPath DSi NAND 镜像路径
   * @param sdCardPath DSi SD 卡路径 (可选)
   * @returns 设置是否成功
   */
  static setDSiPaths(bios9Path: string, bios7Path: string, firmwarePath: string,
    nandPath: string, sdCardPath?: string): boolean {
    return MelonDSNative.native.setDSiPaths(bios9Path, bios7Path, firmwarePath,
      nandPath, sdCardPath ?? '');
  }

  // ============================================================================
  // 倒带接口
  // ============================================================================

  /**
   * 获取倒带窗口
   * 对齐 Android MelonEmulator.getRewindWindow()
   */
  static getRewindWindow(): RewindWindowResult {
    return MelonDSNative.native.getRewindWindow();
  }

  /**
   * 加载倒带状态
   * 对齐 Android MelonEmulator.loadRewindState()
   */
  static loadRewindState(index: number): boolean {
    return MelonDSNative.native.loadRewindState(index);
  }

  // ============================================================================
  // RetroAchievements
  // ============================================================================

  static setupAchievements(achievements: Array<RANativeAchievement>,
    leaderboards: Array<RANativeLeaderboard>, richPresenceScript?: string): boolean {
    return MelonDSNative.native.setupAchievements(achievements, leaderboards, richPresenceScript);
  }

  static unloadRetroAchievementsData(): boolean {
    return MelonDSNative.native.unloadRetroAchievementsData();
  }

  static getRichPresenceStatus(): string {
    return MelonDSNative.native.getRichPresenceStatus();
  }

  static getRuntimeAchievements(): Array<RANativeRuntimeAchievement> {
    return MelonDSNative.native.getRuntimeAchievements();
  }

  static setAchievementCallback(callback: (type: string, id: number, current: number,
    target: number, progress: string) => void): boolean {
    return MelonDSNative.native.setAchievementCallback(callback);
  }

  static setLeaderboardCallback(callback: (type: string, id: number, value: number,
    formattedValue: string) => void): boolean {
    return MelonDSNative.native.setLeaderboardCallback(callback);
  }

  /**
   * 注册震动事件回调 (Rumble Pak)
   * 对齐 Android: EmulatorEvent.RumbleStart → Vibrator API
   */
  static setRumbleCallback(callback: (durationMs: number) => void): boolean {
    return MelonDSNative.native.setRumbleCallback(callback);
  }

  // ============================================================================
  // 金手指 (Cheats)
  // ============================================================================

  /**
   * 加载金手指代码到 AREngine
   * @param cheats 金手指代码数组，每个元素是一组 u32 指令码
   */
  static loadCheats(cheats: Array<Array<number>>): boolean {
    return MelonDSNative.native.loadCheats(cheats);
  }

  /**
   * 清除所有金手指
   */
  static clearCheats(): boolean {
    return MelonDSNative.native.clearCheats();
  }

  // ============================================================================
  // DSiWare NAND 管理
  // ============================================================================

  static openNand(): number {
    return MelonDSNative.native.openNand();
  }

  static closeNand(): boolean {
    return MelonDSNative.native.closeNand();
  }

  static listDSiWareTitles(): Array<DSiWareTitleNative> {
    return MelonDSNative.native.listDSiWareTitles();
  }

  static importDSiWareTitle(appPath: string): number {
    return MelonDSNative.native.importDSiWareTitle(appPath);
  }

  static deleteDSiWareTitle(titleId: number): boolean {
    return MelonDSNative.native.deleteDSiWareTitle(titleId);
  }

  static importDSiWareTitleFile(titleId: number, fileType: number, filePath: string): boolean {
    return MelonDSNative.native.importDSiWareTitleFile(titleId, fileType, filePath);
  }

  static exportDSiWareTitleFile(titleId: number, fileType: number, filePath: string): boolean {
    return MelonDSNative.native.exportDSiWareTitleFile(titleId, fileType, filePath);
  }

  // ============================================================================
  // 固件启动
  // ============================================================================

  static bootFirmware(): boolean {
    return MelonDSNative.native.bootFirmware();
  }

  /**
   * 设置固件关机回调
   * 当 DS 固件执行关机操作 (PowerOff) 时回调
   */
  static setFirmwareStopCallback(callback: ((reason: number) => void) | null): boolean {
    return MelonDSNative.native.setFirmwareStopCallback(callback);
  }

  /**
   * 设置是否使用自定义 BIOS
   * 对齐 Android EmulatorConfiguration.useCustomBios
   */
  static setUseCustomBios(useCustom: boolean): boolean {
    return MelonDSNative.native.setUseCustomBios(useCustom);
  }

  /**
   * 设置是否显示启动画面
   * 对齐 Android EmulatorConfiguration.showBootScreen
   */
  static setShowBootScreen(show: boolean): boolean {
    return MelonDSNative.native.setShowBootScreen(show);
  }

  /**
   * 设置 DS BIOS 路径 (use_custom_bios=true 时使用)
   */
  static setDSBiosPaths(bios9Path: string, bios7Path: string, firmwarePath: string): boolean {
    return MelonDSNative.native.setDSBiosPaths(bios9Path, bios7Path, firmwarePath);
  }
}

// ============================================================================
// 导出
// ============================================================================

// 导出原生模块实例 (用于直接访问)
export { melonds };

// 默认导出封装类
export default MelonDSNative;
