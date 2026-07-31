/**
 * melonDS HarmonyOS Port - 单个游戏配置管理器
 *
 * 对齐 Android RomConfig / RomDetailsViewModel，管理每个游戏的独立配置。
 * 配置项：启动系统、麦克风来源、控制器布局、GBA 插槽、自定义名称
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = '[RomConfigManager]';
const PREFERENCES_NAME = 'melonds_rom_configs';

/**
 * 运行时主机类型 - 对齐 Android RuntimeConsoleType
 */
export enum RuntimeConsoleType {
  DEFAULT = 0,
  DS = 1,
  DSi = 2
}

/**
 * 运行时麦克风来源 - 对齐 Android RuntimeMicSource
 */
export enum RuntimeMicSource {
  DEFAULT = 0,
  NONE = 1,
  BLOW = 2,
  DEVICE = 3
}

/**
 * GBA 插槽类型 - 对齐 Android RomGbaSlotConfig
 */
export enum GbaSlotType {
  NONE = 0,
  GBA_ROM = 1,
  RUMBLE_PAK = 2,
  MEMORY_EXPANSION = 3
}

/**
 * 单个游戏配置 - 对齐 Android RomConfig
 */
export interface RomConfig {
  /** 运行时主机类型 */
  runtimeConsoleType: RuntimeConsoleType;
  /** 运行时麦克风来源 */
  runtimeMicSource: RuntimeMicSource;
  /** 控制器布局 ID (null 表示使用全局布局) */
  layoutId: string | null;
  /** GBA 插槽类型 */
  gbaSlotType: GbaSlotType;
  /** GBA ROM 路径 */
  gbaRomPath: string | null;
  /** GBA 存档路径 */
  gbaSavePath: string | null;
  /** 自定义显示名称 */
  customName: string | null;
}

/**
 * 创建默认配置
 */
export function defaultRomConfig(): RomConfig {
  return {
    runtimeConsoleType: RuntimeConsoleType.DEFAULT,
    runtimeMicSource: RuntimeMicSource.DEFAULT,
    layoutId: null,
    gbaSlotType: GbaSlotType.NONE,
    gbaRomPath: null,
    gbaSavePath: null,
    customName: null
  };
}

/**
 * 单个游戏配置管理器
 */
export class RomConfigManager {
  private static instance: RomConfigManager | null = null;
  private dataPreferences: preferences.Preferences | null = null;
  private initialized: boolean = false;
  // 内存缓存: romPath -> RomConfig
  private configCache: Map<string, RomConfig> = new Map();

  private constructor() {}

  public static getInstance(): RomConfigManager {
    if (!RomConfigManager.instance) {
      RomConfigManager.instance = new RomConfigManager();
    }
    return RomConfigManager.instance;
  }

  /**
   * 初始化管理器
   */
  public async init(context: common.UIAbilityContext): Promise<void> {
    if (this.initialized) return;
    try {
      this.dataPreferences = preferences.getPreferencesSync(context, { name: PREFERENCES_NAME });
      await this.loadAllConfigs();
      this.initialized = true;
      hilog.info(0x0000, TAG, 'RomConfigManager initialized, %{public}d configs loaded', this.configCache.size);
    } catch (error) {
      hilog.error(0x0000, TAG, 'Failed to init RomConfigManager: %{public}s', JSON.stringify(error));
    }
  }

  /**
   * 获取游戏配置，不存在则返回默认配置
   */
  public getConfig(romPath: string): RomConfig {
    return this.configCache.get(romPath) ?? defaultRomConfig();
  }

  /**
   * 保存游戏配置
   */
  public async saveConfig(romPath: string, config: RomConfig): Promise<void> {
    this.configCache.set(romPath, config);
    await this.persistConfigs();
  }

  /**
   * 更新游戏配置的某个字段
   */
  public async updateConfig(romPath: string, updater: (config: RomConfig) => RomConfig): Promise<RomConfig> {
    const current = this.getConfig(romPath);
    const updated = updater(current);
    await this.saveConfig(romPath, updated);
    return updated;
  }

  /**
   * 删除游戏配置
   */
  public async deleteConfig(romPath: string): Promise<void> {
    this.configCache.delete(romPath);
    await this.persistConfigs();
  }

  /**
   * 获取游戏的自定义显示名称
   */
  public getCustomName(romPath: string): string | null {
    return this.configCache.get(romPath)?.customName ?? null;
  }

  private async loadAllConfigs(): Promise<void> {
    if (!this.dataPreferences) return;
    try {
      const raw = this.dataPreferences.getSync('all_configs', '{}') as string;
      const parsed = JSON.parse(raw) as Record<string, RomConfig>;
      this.configCache.clear();
      for (const key of Object.keys(parsed)) {
        const val = parsed[key];
        // 确保字段完整（兼容旧版本数据）
        this.configCache.set(key, {
          runtimeConsoleType: val.runtimeConsoleType ?? RuntimeConsoleType.DEFAULT,
          runtimeMicSource: val.runtimeMicSource ?? RuntimeMicSource.DEFAULT,
          layoutId: val.layoutId ?? null,
          gbaSlotType: val.gbaSlotType ?? GbaSlotType.NONE,
          gbaRomPath: val.gbaRomPath ?? null,
          gbaSavePath: val.gbaSavePath ?? null,
          customName: val.customName ?? null
        });
      }
    } catch (error) {
      hilog.error(0x0000, TAG, 'Failed to load configs: %{public}s', JSON.stringify(error));
    }
  }

  private async persistConfigs(): Promise<void> {
    if (!this.dataPreferences) return;
    try {
      const obj: Record<string, RomConfig> = {};
      this.configCache.forEach((value: RomConfig, key: string) => {
        obj[key] = value;
      });
      this.dataPreferences.putSync('all_configs', JSON.stringify(obj));
      await this.dataPreferences.flush();
    } catch (error) {
      hilog.error(0x0000, TAG, 'Failed to persist configs: %{public}s', JSON.stringify(error));
    }
  }
}
