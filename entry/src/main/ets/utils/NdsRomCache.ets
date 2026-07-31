/**
 * melonDS HarmonyOS Port - NDS ROM 缓存管理器
 *
 * 参考安卓 NdsRomCache.kt 实现，负责管理解压后的 ROM 文件缓存。
 * 支持缓存大小限制、自动清理旧缓存、缓存文件的存取等功能。
 *
 * Requirements: 2.4, 2.5, 2.6, 2.7
 * - 2.4: THE Settings_Page SHALL display a max ROM cache size slider with 7 levels
 * - 2.5: WHEN the cache size slider changes, THE Settings_Page SHALL display the corresponding size value
 * - 2.6: THE Settings_Page SHALL display a clear ROM cache button with current cache size shown
 * - 2.7: WHEN the user taps clear cache, THE Settings_Manager SHALL delete all cached ROM files and update the displayed size
 */

import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SettingsManager } from './SettingsManager';
import { DownloadDirManager } from './DownloadDirManager';
import { romCacheSizeToBytes } from '../types/SettingsOptions';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_NdsRomCache';

/** ROM 缓存目录名 */
const ROMS_CACHE_DIR = 'extracted_roms';

/** 临时文件名 */
const TEMP_FILE_NAME = 'temp';

/**
 * 缓存大小单位类
 */
export class SizeUnit {
  private bytes: number;

  constructor(bytes: number) {
    this.bytes = bytes;
  }

  /**
   * 获取字节数
   */
  getBytes(): number {
    return this.bytes;
  }

  /**
   * 加法运算
   */
  add(other: SizeUnit | number): SizeUnit {
    if (typeof other === 'number') {
      return new SizeUnit(this.bytes + other);
    }
    return new SizeUnit(this.bytes + other.bytes);
  }

  /**
   * 减法运算
   */
  subtract(other: SizeUnit | number): SizeUnit {
    if (typeof other === 'number') {
      return new SizeUnit(this.bytes - other);
    }
    return new SizeUnit(this.bytes - other.bytes);
  }

  /**
   * 比较大小
   */
  greaterThan(other: SizeUnit): boolean {
    return this.bytes > other.bytes;
  }

  /**
   * 比较大小
   */
  greaterThanOrEqual(other: SizeUnit): boolean {
    return this.bytes >= other.bytes;
  }

  /**
   * 格式化为可读字符串
   */
  format(): string {
    if (this.bytes < 1024) {
      return `${this.bytes} B`;
    } else if (this.bytes < 1024 * 1024) {
      return `${(this.bytes / 1024).toFixed(1)} KB`;
    } else if (this.bytes < 1024 * 1024 * 1024) {
      return `${(this.bytes / (1024 * 1024)).toFixed(1)} MB`;
    } else {
      return `${(this.bytes / (1024 * 1024 * 1024)).toFixed(1)} GB`;
    }
  }

  /**
   * 创建字节单位
   */
  static bytes(value: number): SizeUnit {
    return new SizeUnit(value);
  }

  /**
   * 创建 MB 单位
   */
  static megabytes(value: number): SizeUnit {
    return new SizeUnit(value * 1024 * 1024);
  }

  /**
   * 创建 GB 单位
   */
  static gigabytes(value: number): SizeUnit {
    return new SizeUnit(value * 1024 * 1024 * 1024);
  }
}

/**
 * ROM 提取器接口
 * 用于从压缩文件中提取 ROM 内容
 */
export interface RomExtractor {
  /**
   * 获取解压后 ROM 文件的大小
   */
  getExtractedRomFileSize(): SizeUnit;

  /**
   * 将 ROM 文件保存到指定的文件描述符
   * @param fd 文件描述符
   * @returns 是否成功
   */
  saveRomFile(fd: number): boolean;
}

/**
 * 缓存变化监听器类型
 */
export type CacheChangeListener = () => void;

/**
 * 缓存文件信息
 */
interface CachedFileInfo {
  path: string;
  size: number;
  lastModified: number;
}

/**
 * NDS ROM 缓存管理器
 * 单例模式，负责管理解压后的 ROM 文件缓存
 */
export class NdsRomCache {
  private static instance: NdsRomCache | null = null;
  private context: common.UIAbilityContext | null = null;
  private settingsManager: SettingsManager;
  private downloadDirManager: DownloadDirManager;
  private cacheChangeListeners: CacheChangeListener[] = [];
  private initialized: boolean = false;

  private constructor() {
    this.settingsManager = SettingsManager.getInstance();
    this.downloadDirManager = DownloadDirManager.getInstance();
  }

  /**
   * 获取单例实例
   */
  static getInstance(): NdsRomCache {
    if (!NdsRomCache.instance) {
      NdsRomCache.instance = new NdsRomCache();
    }
    return NdsRomCache.instance;
  }

  /**
   * 初始化缓存管理器
   * @param context 应用上下文
   */
  async initialize(context: common.UIAbilityContext): Promise<boolean> {
    if (this.initialized) {
      return true;
    }

    this.context = context;
    this.initialized = true;

    // 确保缓存目录存在
    try {
      const cacheDir = this.getCacheDir();
      if (cacheDir) {
        try {
          const stat = fileIo.statSync(cacheDir);
          if (!stat.isDirectory()) {
            fileIo.mkdirSync(cacheDir);
          }
        } catch {
          fileIo.mkdirSync(cacheDir);
        }
        hilog.info(DOMAIN, TAG, 'NdsRomCache initialized, cacheDir: %{public}s', cacheDir);
      } else {
        hilog.warn(DOMAIN, TAG, 'NdsRomCache initialized but download dir not available yet');
      }
      return true;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize NdsRomCache: %{public}s', (err as Error).message);
      return false;
    }
  }

  /**
   * 获取缓存目录路径
   * 使用外部下载目录（与游戏 ROM 读取位置一致），子目录名与安卓保持一致
   * 路径: Download/{bundleName}/extracted_roms/
   */
  private getCacheDir(): string | null {
    const downloadDir = this.downloadDirManager.getDownloadDirPath();
    if (!downloadDir) {
      hilog.warn(DOMAIN, TAG, 'Download directory not initialized, cannot get cache dir');
      return null;
    }
    return `${downloadDir}/${ROMS_CACHE_DIR}`;
  }

  /**
   * 添加缓存变化监听器
   */
  addCacheChangeListener(listener: CacheChangeListener): void {
    this.cacheChangeListeners.push(listener);
  }

  /**
   * 移除缓存变化监听器
   */
  removeCacheChangeListener(listener: CacheChangeListener): void {
    const index = this.cacheChangeListeners.indexOf(listener);
    if (index >= 0) {
      this.cacheChangeListeners.splice(index, 1);
    }
  }

  /**
   * 通知缓存变化
   */
  private notifyCacheChanged(): void {
    for (const listener of this.cacheChangeListeners) {
      try {
        listener();
      } catch (err) {
        hilog.error(DOMAIN, TAG, 'Cache change listener error: %{public}s', (err as Error).message);
      }
    }
  }

  /**
   * 获取当前缓存大小
   * Requirements: 2.5, 2.6
   */
  getCacheSize(): SizeUnit {
    return this.calculateCacheSize();
  }

  /**
   * 异步获取缓存大小
   */
  async getCacheSizeAsync(): Promise<SizeUnit> {
    return this.calculateCacheSize();
  }

  /**
   * 清除所有缓存
   * Requirements: 2.7
   * @returns 是否成功
   */
  clearCache(): boolean {
    const cacheDir = this.getCacheDir();
    if (!cacheDir) {
      return false;
    }

    try {
      const result = this.deleteDirectoryRecursively(cacheDir);
      this.notifyCacheChanged();
      hilog.info(DOMAIN, TAG, 'Cache cleared, result: %{public}s', result.toString());
      return result;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to clear cache: %{public}s', (err as Error).message);
      return false;
    }
  }

  /**
   * 异步清除缓存
   */
  async clearCacheAsync(): Promise<boolean> {
    return this.clearCache();
  }

  /**
   * 获取缓存的 ROM 文件路径
   * @param romUri ROM 的 URI（用于生成哈希）
   * @param forUse 是否用于使用（会更新最后修改时间）
   * @returns 缓存文件路径，如果不存在则返回 null
   */
  getCachedRomFile(romUri: string, forUse: boolean = false): string | null {
    const romHash = this.hashCode(romUri).toString();
    const cacheDir = this.getCacheDir();

    if (!cacheDir) {
      return null;
    }

    try {
      const stat = fileIo.statSync(cacheDir);
      if (!stat.isDirectory()) {
        return null;
      }
    } catch {
      return null;
    }

    const romFilePath = `${cacheDir}/${romHash}`;

    try {
      const stat = fileIo.statSync(romFilePath);
      if (stat.isFile()) {
        if (forUse) {
          // 更新最后修改时间，用于 LRU 清理策略
          this.touchFile(romFilePath);
        }
        return romFilePath;
      }
    } catch {
      // 文件不存在
    }

    return null;
  }

  /**
   * 缓存 ROM 文件
   * @param romUri ROM 的 URI
   * @param romExtractor ROM 提取器
   */
  cacheRom(romUri: string, romExtractor: RomExtractor): void {
    const cacheDir = this.getCacheDir();
    if (!cacheDir) {
      throw new Error('Cache directory not available - download directory not initialized');
    }

    // 确保缓存目录存在
    try {
      const stat = fileIo.statSync(cacheDir);
      if (!stat.isDirectory()) {
        fileIo.mkdirSync(cacheDir);
      }
    } catch {
      fileIo.mkdirSync(cacheDir);
    }

    const tempFilePath = `${cacheDir}/${TEMP_FILE_NAME}`;

    try {
      const romFileSize = romExtractor.getExtractedRomFileSize();
      this.freeCacheSpaceIfRequired(romFileSize);

      // 创建临时文件
      const file = fileIo.openSync(tempFilePath,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);

      try {
        const success = romExtractor.saveRomFile(file.fd);

        if (success) {
          const romHash = this.hashCode(romUri).toString();
          const cachedFilePath = `${cacheDir}/${romHash}`;

          // 关闭文件后重命名
          fileIo.closeSync(file);
          fileIo.renameSync(tempFilePath, cachedFilePath);

          this.notifyCacheChanged();
          hilog.info(DOMAIN, TAG, 'ROM cached successfully: %{public}s', romHash);
        } else {
          fileIo.closeSync(file);
          this.deleteFile(tempFilePath);
        }
      } catch (err) {
        fileIo.closeSync(file);
        this.deleteFile(tempFilePath);
        throw (err instanceof Error) ? err : new Error(String(err));
      }
    } catch (err) {
      this.deleteFile(tempFilePath);
      throw (err instanceof Error) ? err : new Error(String(err));
    }
  }

  /**
   * 获取最大缓存大小设置
   * Requirements: 2.4
   */
  async getMaxCacheSize(): Promise<SizeUnit> {
    const sizeIndex = await this.settingsManager.get<number>('rom_cache_max_size', 3);
    const bytes = romCacheSizeToBytes(sizeIndex);
    return SizeUnit.bytes(bytes);
  }

  /**
   * 同步获取最大缓存大小
   */
  getMaxCacheSizeSync(): SizeUnit {
    const sizeIndex = this.settingsManager.getSync<number>('rom_cache_max_size', 3);
    const bytes = romCacheSizeToBytes(sizeIndex);
    return SizeUnit.bytes(bytes);
  }

  /**
   * 计算当前缓存大小
   */
  private calculateCacheSize(): SizeUnit {
    const cacheDir = this.getCacheDir();
    if (!cacheDir) {
      return SizeUnit.bytes(0);
    }

    try {
      const files = this.listFiles(cacheDir);
      let totalSize = 0;

      for (const file of files) {
        totalSize += file.size;
      }

      return SizeUnit.bytes(totalSize);
    } catch {
      return SizeUnit.bytes(0);
    }
  }

  /**
   * 如果需要，释放缓存空间
   * @param requiredSize 需要的空间大小
   */
  private freeCacheSpaceIfRequired(requiredSize: SizeUnit): void {
    const currentCacheSize = this.calculateCacheSize();
    const maxCacheSize = this.getMaxCacheSizeSync();

    const requiredCacheSize = currentCacheSize.add(requiredSize);
    if (requiredCacheSize.greaterThan(maxCacheSize)) {
      const sizeToFree = requiredCacheSize.subtract(maxCacheSize);
      this.freeCacheSpace(sizeToFree);
    }
  }

  /**
   * 释放指定大小的缓存空间
   * 使用 LRU 策略，优先删除最久未使用的文件
   * @param sizeToFree 需要释放的空间大小
   */
  private freeCacheSpace(sizeToFree: SizeUnit): void {
    const cacheDir = this.getCacheDir();
    if (!cacheDir) {
      return;
    }

    // 获取所有缓存文件，按最后修改时间排序（最旧的在前）
    const files = this.listFiles(cacheDir);
    files.sort((a, b) => a.lastModified - b.lastModified);

    let freedBytes = SizeUnit.bytes(0);

    for (const file of files) {
      // 跳过临时文件
      if (file.path.endsWith(TEMP_FILE_NAME)) {
        continue;
      }

      freedBytes = freedBytes.add(file.size);
      this.deleteFile(file.path);

      hilog.info(DOMAIN, TAG, 'Freed cache file: %{public}s, size: %{public}d',
        file.path, file.size);

      if (freedBytes.greaterThanOrEqual(sizeToFree)) {
        break;
      }
    }

    hilog.info(DOMAIN, TAG, 'Freed %{public}s of cache space', freedBytes.format());
  }

  /**
   * 列出目录中的所有文件
   */
  private listFiles(dirPath: string): CachedFileInfo[] {
    const files: CachedFileInfo[] = [];

    try {
      const entries = fileIo.listFileSync(dirPath);

      for (const entry of entries) {
        const fullPath = `${dirPath}/${entry}`;
        try {
          const stat = fileIo.statSync(fullPath);
          if (stat.isFile()) {
            files.push({
              path: fullPath,
              size: stat.size,
              lastModified: stat.mtime
            });
          }
        } catch {
          // 跳过无法访问的文件
        }
      }
    } catch {
      // 目录不存在或无法访问
    }

    return files;
  }

  /**
   * 删除文件
   */
  private deleteFile(filePath: string): boolean {
    try {
      fileIo.unlinkSync(filePath);
      return true;
    } catch {
      return false;
    }
  }

  /**
   * 递归删除目录
   */
  private deleteDirectoryRecursively(dirPath: string): boolean {
    try {
      const stat = fileIo.statSync(dirPath);
      if (!stat.isDirectory()) {
        fileIo.unlinkSync(dirPath);
        return true;
      }

      const entries = fileIo.listFileSync(dirPath);

      for (const entry of entries) {
        const fullPath = `${dirPath}/${entry}`;
        this.deleteDirectoryRecursively(fullPath);
      }

      fileIo.rmdirSync(dirPath);
      return true;
    } catch {
      return false;
    }
  }

  /**
   * 更新文件的最后修改时间
   */
  private touchFile(filePath: string): void {
    try {
      // 通过打开并关闭文件来更新访问时间
      const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_WRITE);
      fileIo.closeSync(file);
    } catch {
      // 忽略错误
    }
  }

  /**
   * 计算字符串的哈希码
   * 与 Java 的 String.hashCode() 兼容
   */
  private hashCode(str: string): number {
    let hash = 0;
    if (str.length === 0) {
      return hash;
    }

    for (let i = 0; i < str.length; i++) {
      const char = str.charCodeAt(i);
      hash = ((hash << 5) - hash) + char;
      hash = hash & hash; // Convert to 32bit integer
    }

    return hash;
  }
}
