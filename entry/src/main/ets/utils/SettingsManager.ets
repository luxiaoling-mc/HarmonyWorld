/**
 * melonDS HarmonyOS Port - 设置管理器
 *
 * 核心业务逻辑层，负责设置的读取、保存、同步和导出。
 * 使用 @ohos.data.preferences 实现持久化存储。
 *
 * Requirements: 12.1, 12.2, 12.3, 12.4, 12.5
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { I18n } from './I18nManager';
import {
  SettingValue,
  SettingType,
  SETTINGS_DEFINITIONS,
  PREFERENCES_NAME,
  SCHEMA_VERSION_KEY,
  CURRENT_SCHEMA_VERSION,
  getDefaultValue,
  getSettingDefinition
} from '../types/SettingsTypes';
import {
  SettingsErrorCode,
  SettingsResult,
  createSuccessResult,
  createErrorResult
} from '../types/SettingsErrors';
import { MelonDSNative, SettingsConfigValue } from '../types/MelonDSNative';

const TAG = '[SettingsManager]';

/**
 * 设置管理器类
 * 实现单例模式，负责设置的读取、保存和同步
 */
export class SettingsManager {
  private static instance: SettingsManager | null = null;
  private dataPreferences: preferences.Preferences | null = null;
  private context: common.UIAbilityContext | null = null;
  private initialized: boolean = false;
  private settingsCache: Map<string, SettingValue> = new Map();

  /**
   * 私有构造函数，防止外部实例化
   */
  private constructor() {}

  /**
   * 获取单例实例
   * @returns SettingsManager 实例
   */
  public static getInstance(): SettingsManager {
    if (!SettingsManager.instance) {
      SettingsManager.instance = new SettingsManager();
    }
    return SettingsManager.instance;
  }

  /**
   * 初始化设置管理器
   * @param context UIAbilityContext 上下文
   * @returns 初始化是否成功
   */
  public async initialize(context: common.UIAbilityContext): Promise<boolean> {
    if (this.initialized) {
      console.info(`${TAG} Already initialized`);
      return true;
    }

    this.context = context;

    try {
      // 获取 Preferences 实例
      this.dataPreferences = await preferences.getPreferences(context, PREFERENCES_NAME);

      // 检查并处理 schema 版本迁移
      await this.handleSchemaMigration();

      // 加载所有设置到缓存
      await this.loadAllSettings();

      this.initialized = true;
      console.info(`${TAG} Initialized successfully, cached ${this.settingsCache.size} settings`);
      return true;
    } catch (err) {
      console.error(`${TAG} Initialize failed: ${(err as Error).message}`);
      return false;
    }
  }

  /**
   * 检查是否已初始化
   * @returns 是否已初始化
   */
  public isInitialized(): boolean {
    return this.initialized;
  }


  // ============================================================================
  // Schema 版本管理
  // ============================================================================

  /**
   * 处理 schema 版本迁移
   * Requirements: 12.6, 12.7
   */
  private async handleSchemaMigration(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      const storedVersion = await this.dataPreferences.get(SCHEMA_VERSION_KEY, 0) as number;

      if (storedVersion < CURRENT_SCHEMA_VERSION) {
        console.info(`${TAG} Migrating schema from v${storedVersion} to v${CURRENT_SCHEMA_VERSION}`);

        // 执行迁移逻辑
        await this.migrateSchema(storedVersion, CURRENT_SCHEMA_VERSION);

        // 更新版本号
        await this.dataPreferences.put(SCHEMA_VERSION_KEY, CURRENT_SCHEMA_VERSION);
        await this.dataPreferences.flush();

        console.info(`${TAG} Schema migration completed`);
      }
    } catch (err) {
      console.error(`${TAG} Schema migration failed: ${(err as Error).message}`);
    }
  }

  /**
   * 执行 schema 迁移
   * @param fromVersion 源版本
   * @param toVersion 目标版本
   */
  private async migrateSchema(fromVersion: number, toVersion: number): Promise<void> {
    // 版本 0 -> 1: 初始版本，无需迁移
    if (fromVersion === 0 && toVersion >= 1) {
      // 首次安装，设置默认值
      console.info(`${TAG} First install, setting default values`);
    }

    // 未来版本迁移逻辑可以在这里添加
    // if (fromVersion < 2 && toVersion >= 2) { ... }
  }

  // ============================================================================
  // 设置加载
  // ============================================================================

  /**
   * 加载所有设置到缓存
   */
  private async loadAllSettings(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      // 遍历所有定义的设置项
      const keys = Object.keys(SETTINGS_DEFINITIONS);
      for (let i = 0; i < keys.length; i++) {
        const key = keys[i];
        const definition = SETTINGS_DEFINITIONS[key];
        if (definition === undefined) continue;

        const storedValue = await this.loadSingleSetting(key, definition.type);

        if (storedValue !== undefined) {
          this.settingsCache.set(key, storedValue);
        } else {
          // 使用默认值
          this.settingsCache.set(key, definition.defaultValue);
        }
      }

      console.info(`${TAG} Loaded ${this.settingsCache.size} settings to cache`);
    } catch (err) {
      console.error(`${TAG} Load all settings failed: ${(err as Error).message}`);
    }
  }

  /**
   * 加载单个设置值
   * @param key 设置键名
   * @param type 设置类型
   * @returns 设置值或 undefined
   */
  private async loadSingleSetting(key: string, type: SettingType): Promise<SettingValue | undefined> {
    if (!this.dataPreferences) return undefined;

    try {
      const hasKey = await this.dataPreferences.has(key);
      if (!hasKey) {
        return undefined;
      }

      switch (type) {
        case SettingType.BOOLEAN:
          return await this.dataPreferences.get(key, false) as boolean;
        case SettingType.NUMBER:
          return await this.dataPreferences.get(key, 0) as number;
        case SettingType.STRING:
          return await this.dataPreferences.get(key, '') as string;
        case SettingType.ARRAY:
          const jsonStr = await this.dataPreferences.get(key, '[]') as string;
          return JSON.parse(jsonStr) as string[];
        default:
          return undefined;
      }
    } catch (err) {
      console.error(`${TAG} Load setting '${key}' failed: ${(err as Error).message}`);
      return undefined;
    }
  }

  // ============================================================================
  // 设置读取
  // ============================================================================

  /**
   * 获取设置值
   * Requirements: 12.3, 12.5
   *
   * @param key 设置键名
   * @param defaultValue 默认值（如果未提供，使用定义中的默认值）
   * @returns 设置值
   */
  public async get<T extends SettingValue>(key: string, defaultValue?: T): Promise<T> {
    // 优先从缓存获取
    if (this.settingsCache.has(key)) {
      return this.settingsCache.get(key) as T;
    }

    // 获取定义中的默认值
    const definedDefault = getDefaultValue(key);
    const finalDefault = defaultValue !== undefined ? defaultValue : definedDefault;

    // 如果未初始化，直接返回默认值
    if (!this.initialized || !this.dataPreferences) {
      console.warn(`${TAG} Not initialized, returning default for '${key}'`);
      return (finalDefault ?? defaultValue) as T;
    }

    // 从 Preferences 加载
    const definition = getSettingDefinition(key);
    if (definition) {
      const value = await this.loadSingleSetting(key, definition.type);
      if (value !== undefined) {
        this.settingsCache.set(key, value);
        return value as T;
      }
    }

    // 返回默认值
    return (finalDefault ?? defaultValue) as T;
  }

  /**
   * 同步获取设置值（从缓存）
   * @param key 设置键名
   * @param defaultValue 默认值
   * @returns 设置值
   */
  public getSync<T extends SettingValue>(key: string, defaultValue?: T): T {
    if (this.settingsCache.has(key)) {
      return this.settingsCache.get(key) as T;
    }

    const definedDefault = getDefaultValue(key);
    return (definedDefault ?? defaultValue) as T;
  }


  // ============================================================================
  // 设置写入
  // ============================================================================

  /**
   * 设置单个值
   * Requirements: 12.2, 12.4
   *
   * @param key 设置键名
   * @param value 设置值
   * @returns 操作结果
   */
  public async set(key: string, value: SettingValue): Promise<SettingsResult<void>> {
    // 验证设置键是否存在
    const definition = getSettingDefinition(key);
    if (!definition) {
      console.warn(`${TAG} Unknown setting key: ${key}`);
      return createErrorResult(SettingsErrorCode.ERR_UNKNOWN_SETTING_KEY, key, value);
    }

    // 验证值类型
    if (!this.validateValueType(value, definition.type)) {
      console.error(`${TAG} Invalid value type for '${key}': expected ${definition.type}`);
      return createErrorResult(SettingsErrorCode.ERR_INVALID_VALUE_TYPE, key, value);
    }

    // 更新缓存
    this.settingsCache.set(key, value);

    // 如果未初始化，只更新缓存
    if (!this.initialized || !this.dataPreferences) {
      console.warn(`${TAG} Not initialized, only cached '${key}'`);
      return createSuccessResult();
    }

    // 持久化到 Preferences
    try {
      await this.saveSingleSetting(key, value, definition.type);
      console.info(`${TAG} Set '${key}' = ${this.formatValueForLog(value)}`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} Set '${key}' failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_PREFERENCES_WRITE_FAILED, key, value);
    }
  }

  /**
   * 保存单个设置值到 Preferences
   * @param key 设置键名
   * @param value 设置值
   * @param type 设置类型
   */
  private async saveSingleSetting(key: string, value: SettingValue, type: SettingType): Promise<void> {
    if (!this.dataPreferences) {
      throw new Error('Preferences not initialized');
    }

    switch (type) {
      case SettingType.BOOLEAN:
        await this.dataPreferences.put(key, value as boolean);
        break;
      case SettingType.NUMBER:
        await this.dataPreferences.put(key, value as number);
        break;
      case SettingType.STRING:
        await this.dataPreferences.put(key, value as string);
        break;
      case SettingType.ARRAY:
        await this.dataPreferences.put(key, JSON.stringify(value as string[]));
        break;
    }

    await this.dataPreferences.flush();
  }

  /**
   * 批量设置多个值
   * Requirements: 12.2, 12.4
   *
   * @param settings 设置键值对映射
   * @returns 操作结果
   */
  public async batchSet(settings: Map<string, SettingValue>): Promise<SettingsResult<void>> {
    if (settings.size === 0) {
      return createSuccessResult();
    }

    const errors: string[] = [];

    // 先验证所有设置
    const settingsEntries = Array.from(settings.entries());
    for (let i = 0; i < settingsEntries.length; i++) {
      const entry = settingsEntries[i];
      const key = entry[0];
      const value = entry[1];
      const definition = getSettingDefinition(key);
      if (!definition) {
        errors.push(`Unknown key: ${key}`);
        continue;
      }
      if (!this.validateValueType(value, definition.type)) {
        errors.push(`Invalid type for ${key}`);
      }
    }

    if (errors.length > 0) {
      console.error(`${TAG} Batch validation failed: ${errors.join(', ')}`);
      return createErrorResult(
        SettingsErrorCode.ERR_INVALID_VALUE_TYPE,
        undefined,
        undefined,
        errors.join('; ')
      );
    }

    // 更新缓存
    const cacheUpdateEntries = Array.from(settings.entries());
    for (let i = 0; i < cacheUpdateEntries.length; i++) {
      const entry = cacheUpdateEntries[i];
      this.settingsCache.set(entry[0], entry[1]);
    }

    // 如果未初始化，只更新缓存
    if (!this.initialized || !this.dataPreferences) {
      console.warn(`${TAG} Not initialized, only cached ${settings.size} settings`);
      return createSuccessResult();
    }

    // 批量持久化
    try {
      const persistEntries = Array.from(settings.entries());
      for (let i = 0; i < persistEntries.length; i++) {
        const entry = persistEntries[i];
        const key = entry[0];
        const value = entry[1];
        const definition = getSettingDefinition(key);
        if (definition) {
          await this.saveSingleSettingWithoutFlush(key, value, definition.type);
        }
      }

      // 一次性刷新
      await this.dataPreferences.flush();
      console.info(`${TAG} Batch set ${settings.size} settings`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} Batch set failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_PREFERENCES_WRITE_FAILED);
    }
  }

  /**
   * 保存单个设置值（不刷新）
   */
  private async saveSingleSettingWithoutFlush(key: string, value: SettingValue, type: SettingType): Promise<void> {
    if (!this.dataPreferences) {
      throw new Error('Preferences not initialized');
    }

    switch (type) {
      case SettingType.BOOLEAN:
        await this.dataPreferences.put(key, value as boolean);
        break;
      case SettingType.NUMBER:
        await this.dataPreferences.put(key, value as number);
        break;
      case SettingType.STRING:
        await this.dataPreferences.put(key, value as string);
        break;
      case SettingType.ARRAY:
        await this.dataPreferences.put(key, JSON.stringify(value as string[]));
        break;
    }
  }


  // ============================================================================
  // Native 同步方法
  // Requirements: 1.1, 1.2, 1.3, 1.4, 1.5
  // ============================================================================

  /**
   * 同步单个设置到 C++ 层
   * Requirements: 1.1, 1.2, 1.3
   *
   * @param key 设置键名
   * @param value 设置值
   * @returns 操作结果
   */
  public async syncToNative(key: string, value: SettingValue): Promise<SettingsResult<void>> {
    const definition = getSettingDefinition(key);
    if (!definition) {
      console.error(`${TAG} syncToNative: unknown key '${key}'`);
      return createErrorResult(SettingsErrorCode.ERR_UNKNOWN_SETTING_KEY, key, value);
    }
    try {
      const success = MelonDSNative.setSettingsConfig(key, value as SettingsConfigValue);
      if (!success) {
        console.error(`${TAG} syncToNative: NAPI call failed for '${key}'`);
        return createErrorResult(SettingsErrorCode.ERR_NAPI_CALL_FAILED, key, value);
      }
      console.info(`${TAG} syncToNative: '${key}' synced successfully`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} syncToNative: exception for '${key}': ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_NAPI_CALL_FAILED, key, value, (err as Error).message);
    }
  }

  /**
   * 批量同步所有缓存设置到 C++ 层
   * Requirements: 1.2
   *
   * @returns 操作结果
   */
  public async syncAllToNative(): Promise<SettingsResult<void>> {
    try {
      const configs: Record<string, SettingsConfigValue> = {};
      const entries = Array.from(this.settingsCache.entries());
      for (let i = 0; i < entries.length; i++) {
        const key = entries[i][0];
        const value = entries[i][1];
        if (!key.startsWith('_')) {
          configs[key] = value as SettingsConfigValue;
        }
      }
      const success = MelonDSNative.batchSetSettingsConfig(configs);
      if (!success) {
        console.error(`${TAG} syncAllToNative: batch NAPI call failed`);
        return createErrorResult(SettingsErrorCode.ERR_NAPI_CALL_FAILED);
      }
      console.info(`${TAG} syncAllToNative: ${Object.keys(configs).length} settings synced`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} syncAllToNative: exception: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_NAPI_CALL_FAILED, undefined, undefined, (err as Error).message);
    }
  }

  // ============================================================================
  // 验证辅助方法
  // ============================================================================

  /**
   * 验证值类型是否匹配
   * @param value 值
   * @param expectedType 期望类型
   * @returns 是否匹配
   */
  private validateValueType(value: SettingValue, expectedType: SettingType): boolean {
    switch (expectedType) {
      case SettingType.BOOLEAN:
        return typeof value === 'boolean';
      case SettingType.NUMBER:
        return typeof value === 'number';
      case SettingType.STRING:
        return typeof value === 'string';
      case SettingType.ARRAY:
        return Array.isArray(value) && value.every(item => typeof item === 'string');
      default:
        return false;
    }
  }

  /**
   * 格式化值用于日志输出
   * @param value 值
   * @returns 格式化后的字符串
   */
  private formatValueForLog(value: SettingValue): string {
    if (Array.isArray(value)) {
      return `[${value.length} items]`;
    }
    if (typeof value === 'string' && value.length > 50) {
      return `"${value.substring(0, 50)}..."`;
    }
    return JSON.stringify(value);
  }

  // ============================================================================
  // 设置删除和重置
  // ============================================================================

  /**
   * 删除单个设置（恢复为默认值）
   * @param key 设置键名
   * @returns 操作结果
   */
  public async delete(key: string): Promise<SettingsResult<void>> {
    const definition = getSettingDefinition(key);
    if (!definition) {
      return createErrorResult(SettingsErrorCode.ERR_UNKNOWN_SETTING_KEY, key);
    }

    // 恢复缓存为默认值
    this.settingsCache.set(key, definition.defaultValue);

    if (!this.initialized || !this.dataPreferences) {
      return createSuccessResult();
    }

    try {
      await this.dataPreferences.delete(key);
      await this.dataPreferences.flush();
      console.info(`${TAG} Deleted '${key}', reset to default`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} Delete '${key}' failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_PREFERENCES_WRITE_FAILED, key);
    }
  }

  /**
   * 重置所有设置为默认值
   * @returns 操作结果
   */
  public async resetAll(): Promise<SettingsResult<void>> {
    // 重置缓存
    this.settingsCache.clear();
    const keys = Object.keys(SETTINGS_DEFINITIONS);
    for (let i = 0; i < keys.length; i++) {
      const key = keys[i];
      const definition = SETTINGS_DEFINITIONS[key];
      if (definition !== undefined) {
        this.settingsCache.set(key, definition.defaultValue);
      }
    }

    if (!this.initialized || !this.dataPreferences) {
      return createSuccessResult();
    }

    try {
      await this.dataPreferences.clear();
      // 重新设置 schema 版本
      await this.dataPreferences.put(SCHEMA_VERSION_KEY, CURRENT_SCHEMA_VERSION);
      await this.dataPreferences.flush();
      console.info(`${TAG} Reset all settings to defaults`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} Reset all failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_PREFERENCES_WRITE_FAILED);
    }
  }

  // ============================================================================
  // 缓存管理
  // ============================================================================

  /**
   * 获取所有缓存的设置
   * @returns 设置键值对映射
   */
  public getAllCached(): Map<string, SettingValue> {
    return new Map(this.settingsCache);
  }

  /**
   * 检查设置是否存在于缓存中
   * @param key 设置键名
   * @returns 是否存在
   */
  public has(key: string): boolean {
    return this.settingsCache.has(key);
  }

  /**
   * 获取缓存大小
   * @returns 缓存的设置数量
   */
  public getCacheSize(): number {
    return this.settingsCache.size;
  }

  /**
   * 强制刷新缓存（从 Preferences 重新加载）
   * @returns 操作结果
   */
  public async refreshCache(): Promise<SettingsResult<void>> {
    if (!this.initialized || !this.dataPreferences) {
      return createErrorResult(SettingsErrorCode.ERR_PREFERENCES_INIT_FAILED);
    }

    try {
      this.settingsCache.clear();
      await this.loadAllSettings();
      console.info(`${TAG} Cache refreshed, ${this.settingsCache.size} settings`);
      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} Refresh cache failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_PREFERENCES_READ_FAILED);
    }
  }

  // ============================================================================
  // 备份/恢复功能
  // Requirements: 1.11, 1.12, 1.13, 1.14
  // ============================================================================

  /**
   * 导出设置文件的版本号
   */
  private static readonly EXPORT_VERSION: number = 1;

  /**
   * 导出设置文件的魔数标识
   */
  private static readonly EXPORT_MAGIC: string = 'MELONDS_SETTINGS';

  /**
   * 导出设置到文件
   * Requirements: 1.11, 1.12
   *
   * @param fileUri 导出文件的 URI
   * @returns 操作结果
   */
  public async exportSettings(fileUri: string): Promise<SettingsResult<void>> {
    try {
      // 构建导出数据结构
      const exportData: SettingsExportData = {
        magic: SettingsManager.EXPORT_MAGIC,
        version: SettingsManager.EXPORT_VERSION,
        schemaVersion: CURRENT_SCHEMA_VERSION,
        exportTime: Date.now(),
        settings: {}
      };

      // 从缓存中获取所有设置
      const cacheEntries = Array.from(this.settingsCache.entries());
      for (let i = 0; i < cacheEntries.length; i++) {
        const entry = cacheEntries[i];
        const key = entry[0];
        const value = entry[1];
        // 跳过内部键
        if (key.startsWith('_')) {
          continue;
        }
        exportData.settings[key] = value;
      }

      // 序列化为 JSON
      const jsonContent = JSON.stringify(exportData, null, 2);

      // 写入文件
      const file = fileIo.openSync(fileUri, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, jsonContent);
        console.info(`${TAG} Exported ${Object.keys(exportData.settings).length} settings to file`);
      } finally {
        fileIo.closeSync(file);
      }

      return createSuccessResult();
    } catch (err) {
      console.error(`${TAG} Export settings failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_EXPORT_FAILED, undefined, undefined, (err as Error).message);
    }
  }

  /**
   * 从文件导入设置
   * Requirements: 1.13, 1.14
   *
   * @param fileUri 导入文件的 URI
   * @returns 操作结果，包含导入的设置数量
   */
  public async importSettings(fileUri: string): Promise<SettingsResult<number>> {
    try {
      // 读取文件内容
      const file = fileIo.openSync(fileUri, fileIo.OpenMode.READ_ONLY);
      let jsonContent: string;
      try {
        const stat = fileIo.statSync(file.fd);
        const buffer = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buffer);
        jsonContent = String.fromCharCode(...new Uint8Array(buffer));
      } finally {
        fileIo.closeSync(file);
      }

      // 解析 JSON
      let importData: SettingsExportData;
      try {
        importData = JSON.parse(jsonContent) as SettingsExportData;
      } catch (parseErr) {
        console.error(`${TAG} Invalid JSON format: ${(parseErr as Error).message}`);
        return createErrorResult(SettingsErrorCode.ERR_INVALID_FILE_FORMAT, undefined, undefined, I18n.t('err_json_invalid'));
      }

      // 验证文件格式
      if (importData.magic !== SettingsManager.EXPORT_MAGIC) {
        console.error(`${TAG} Invalid file magic: ${importData.magic}`);
        return createErrorResult(SettingsErrorCode.ERR_INVALID_FILE_FORMAT, undefined, undefined, I18n.t('err_not_backup_file'));
      }

      // 检查版本兼容性
      if (importData.version > SettingsManager.EXPORT_VERSION) {
        console.error(`${TAG} Unsupported export version: ${importData.version}`);
        return createErrorResult(SettingsErrorCode.ERR_INVALID_FILE_FORMAT, undefined, undefined, I18n.t('err_version_too_high'));
      }

      // 导入设置
      let importedCount = 0;
      const settingsToImport = new Map<string, SettingValue>();

      const importKeys = Object.keys(importData.settings);
      for (let i = 0; i < importKeys.length; i++) {
        const key = importKeys[i];
        // 验证设置键是否存在于定义中
        const definition = getSettingDefinition(key);
        if (!definition) {
          console.warn(`${TAG} Skipping unknown setting key: ${key}`);
          continue;
        }

        const value = importData.settings[key];

        // 验证值类型
        if (!this.validateValueType(value, definition.type)) {
          console.warn(`${TAG} Skipping invalid value type for '${key}'`);
          continue;
        }

        settingsToImport.set(key, value);
        importedCount++;
      }

      // 批量设置
      if (settingsToImport.size > 0) {
        const result = await this.batchSet(settingsToImport);
        if (!result.success) {
          return createErrorResult(SettingsErrorCode.ERR_IMPORT_FAILED, undefined, undefined, result.error?.message);
        }
      }

      console.info(`${TAG} Imported ${importedCount} settings from file`);
      return createSuccessResult(importedCount);
    } catch (err) {
      console.error(`${TAG} Import settings failed: ${(err as Error).message}`);
      return createErrorResult(SettingsErrorCode.ERR_IMPORT_FAILED, undefined, undefined, (err as Error).message);
    }
  }
}

/**
 * 设置导出数据结构
 * 用于备份/恢复功能
 */
interface SettingsExportData {
  /** 魔数标识 */
  magic: string;
  /** 导出格式版本 */
  version: number;
  /** Schema 版本 */
  schemaVersion: number;
  /** 导出时间戳 */
  exportTime: number;
  /** 设置键值对 */
  settings: Record<string, SettingValue>;
}
