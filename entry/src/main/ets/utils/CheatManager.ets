/**
 * 金手指管理器
 *
 * 职责：
 * - 在线获取金手指（从 CDN 下载，永久缓存到本地）
 * - 本地 cheats.xml 解析与匹配
 * - 合并在线 + 本地两个来源
 * - 启用/禁用状态持久化
 * - 同步到 Native AREngine
 */

import http from '@ohos.net.http';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { util } from '@kit.ArkTS';
import { MelonDSNative } from '../types/MelonDSNative';
import { DownloadDirManager } from './DownloadDirManager';
import {
  parseCheatXml,
  findGameCheats,
  CheatItem,
  CheatFolder,
  GameCheats,
} from './CheatXmlParser';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_CheatManager';
const CDN_BASE_URL = 'https://cdn.superedu.app/NdsCheats';

/** 金手指来源 */
export type CheatSource = 'online' | 'local';

/** 合并后的展示模型 */
export interface MergedCheatFolder {
  name: string;
  source: CheatSource;
  cheats: CheatItem[];
}

/** 启用状态持久化结构 */
interface EnabledState {
  enabled: string[]; // "folderName/cheatName" 列表
}

export { CheatItem, CheatFolder, GameCheats } from './CheatXmlParser';

export class CheatManager {
  private static instance: CheatManager | null = null;

  private constructor() {}

  static getInstance(): CheatManager {
    if (!CheatManager.instance) {
      CheatManager.instance = new CheatManager();
    }
    return CheatManager.instance;
  }

  // ========================================================================
  // 路径工具
  // ========================================================================

  /** 获取 cheats 根目录: {downloadDir}/cheats/ */
  private getCheatsDir(): string {
    const downloadDir = DownloadDirManager.getInstance().getDownloadDirPath();
    if (!downloadDir) return '';
    return `${downloadDir}/cheats`;
  }

  /** 在线缓存文件路径: {cheatsDir}/{gameCode}.{checksum}.xml */
  private getOnlineCachePath(gameCode: string, checksum: string): string {
    return `${this.getCheatsDir()}/${gameCode}.${checksum}.xml`;
  }

  /** 本地导入的 cheats.xml 路径 */
  private getLocalCheatsXmlPath(): string {
    return `${this.getCheatsDir()}/cheats.xml`;
  }

  /** 启用状态文件路径: {cheatsDir}/{gameCode}_{checksum}_enabled.json */
  private getEnabledStatePath(gameCode: string, checksum: string): string {
    return `${this.getCheatsDir()}/${gameCode}_${checksum}_enabled.json`;
  }

  /** 确保 cheats 目录存在 */
  private ensureCheatsDir(): boolean {
    const dir = this.getCheatsDir();
    if (!dir) return false;
    try {
      if (!fileIo.accessSync(dir)) {
        fileIo.mkdirSync(dir, true);
      }
      return true;
    } catch (_e) {
      try {
        fileIo.mkdirSync(dir, true);
        return true;
      } catch (err) {
        hilog.error(DOMAIN, TAG, 'Failed to create cheats dir: %{public}s', (err as Error).message);
        return false;
      }
    }
  }

  // ========================================================================
  // 在线获取
  // ========================================================================

  /**
   * 从 CDN 获取在线金手指，永久缓存到本地。
   * 如果本地缓存已存在则直接读取，不再请求网络。
   */
  async fetchOnlineCheats(gameCode: string, checksum: string): Promise<GameCheats | null> {
    if (!gameCode || !checksum) return null;
    if (!this.ensureCheatsDir()) return null;

    const cachePath = this.getOnlineCachePath(gameCode, checksum);

    // 检查本地缓存
    try {
      if (fileIo.accessSync(cachePath)) {
        const content = this.readFileContent(cachePath);
        if (content) {
          const games = parseCheatXml(content);
          // 按 checksum 精确匹配
          for (const g of games) {
            if (g.gameCode === gameCode && g.checksum.toUpperCase() === checksum.toUpperCase()) {
              hilog.info(DOMAIN, TAG, 'Online cache hit: %{public}s.%{public}s', gameCode, checksum);
              return g;
            }
          }
          // 缓存文件存在但没匹配到（不应该发生），返回第一个
          if (games.length > 0) return games[0];
        }
      }
    } catch (_e) {
      // 缓存不存在，继续请求网络
    }

    // 请求 CDN
    const url = `${CDN_BASE_URL}/${gameCode}.${checksum}.xml`;
    hilog.info(DOMAIN, TAG, 'Fetching online cheats: %{public}s', url);

    try {
      const xmlContent = await this.httpGetText(url);
      if (!xmlContent) return null;

      // 写入缓存
      this.writeFileContent(cachePath, xmlContent);

      const games = parseCheatXml(xmlContent);
      for (const g of games) {
        if (g.gameCode === gameCode && g.checksum.toUpperCase() === checksum.toUpperCase()) {
          hilog.info(DOMAIN, TAG, 'Online cheats fetched: %{public}s, %{public}d folders',
            g.gameName, g.folders.length);
          return g;
        }
      }
      if (games.length > 0) return games[0];
      return null;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Failed to fetch online cheats: %{public}s', (err as Error).message);
      return null;
    }
  }

  /**
   * 刷新在线金手指：删除缓存后重新请求
   */
  async refreshOnlineCheats(gameCode: string, checksum: string): Promise<GameCheats | null> {
    const cachePath = this.getOnlineCachePath(gameCode, checksum);
    try {
      fileIo.unlinkSync(cachePath);
    } catch (_e) { /* 文件不存在也没关系 */ }
    return this.fetchOnlineCheats(gameCode, checksum);
  }

  // ========================================================================
  // 本地 XML 解析
  // ========================================================================

  /**
   * 从用户导入的本地 cheats.xml 中查找匹配当前游戏的金手指
   */
  parseLocalCheats(gameCode: string, checksum: string): GameCheats | null {
    const localPath = this.getLocalCheatsXmlPath();
    try {
      if (!fileIo.accessSync(localPath)) return null;
    } catch (_e) {
      return null;
    }

    const content = this.readFileContent(localPath);
    if (!content) return null;

    const result = findGameCheats(content, gameCode, checksum);
    if (result) {
      hilog.info(DOMAIN, TAG, 'Local cheats found: %{public}s, %{public}d folders',
        result.gameName, result.folders.length);
    }
    return result;
  }

  /**
   * 检查本地 cheats.xml 是否存在
   */
  hasLocalCheatsXml(): boolean {
    try {
      return fileIo.accessSync(this.getLocalCheatsXmlPath());
    } catch (_e) {
      return false;
    }
  }

  /**
   * 删除本地 cheats.xml
   */
  deleteLocalCheatsXml(): void {
    try {
      fileIo.unlinkSync(this.getLocalCheatsXmlPath());
    } catch (_e) { /* ignore */ }
  }

  /**
   * 清除所有在线缓存
   */
  clearAllOnlineCache(): void {
    const dir = this.getCheatsDir();
    if (!dir) return;
    try {
      const entries = fileIo.listFileSync(dir);
      for (const entry of entries) {
        // 只删除在线缓存文件（格式: XXXX.XXXXXXXX.xml，不是 cheats.xml 也不是 _enabled.json）
        if (entry.endsWith('.xml') && entry !== 'cheats.xml' && entry.indexOf('.') !== entry.lastIndexOf('.')) {
          try {
            fileIo.unlinkSync(`${dir}/${entry}`);
          } catch (_e) { /* ignore */ }
        }
      }
      hilog.info(DOMAIN, TAG, 'All online cache cleared');
    } catch (_e) { /* ignore */ }
  }

  // ========================================================================
  // 合并与状态管理
  // ========================================================================

  /**
   * 获取当前游戏的合并金手指列表（在线 + 本地）
   * 并恢复启用状态
   */
  async getCheatsForGame(gameCode: string, checksum: string): Promise<MergedCheatFolder[]> {
    const result: MergedCheatFolder[] = [];

    // 并行获取在线和本地
    const results = await Promise.all([
      this.fetchOnlineCheats(gameCode, checksum),
      Promise.resolve(this.parseLocalCheats(gameCode, checksum)),
    ]);
    const onlineCheats = results[0];
    const localCheats = results[1];

    // 在线源
    if (onlineCheats) {
      for (const folder of onlineCheats.folders) {
        const cheats: CheatItem[] = [];
        for (const c of folder.cheats) {
          const item: CheatItem = { name: c.name, description: c.description, codes: c.codes, enabled: false };
          cheats.push(item);
        }
        const merged: MergedCheatFolder = {
          name: folder.name,
          source: 'online',
          cheats: cheats,
        };
        result.push(merged);
      }
    }

    // 本地源
    if (localCheats) {
      for (const folder of localCheats.folders) {
        const cheats: CheatItem[] = [];
        for (const c of folder.cheats) {
          const item: CheatItem = { name: c.name, description: c.description, codes: c.codes, enabled: false };
          cheats.push(item);
        }
        const merged: MergedCheatFolder = {
          name: folder.name,
          source: 'local',
          cheats: cheats,
        };
        result.push(merged);
      }
    }

    // 恢复启用状态
    const enabledSet = this.loadEnabledState(gameCode, checksum);
    for (const folder of result) {
      for (const cheat of folder.cheats) {
        const key = `${folder.name}/${cheat.name}`;
        cheat.enabled = enabledSet.has(key);
      }
    }

    hilog.info(DOMAIN, TAG, 'Merged cheats: %{public}d folders for %{public}s.%{public}s',
      result.length, gameCode, checksum);
    return result;
  }

  /**
   * 切换金手指启用状态并持久化
   */
  toggleCheat(gameCode: string, checksum: string, folderName: string, cheatName: string, enabled: boolean,
    folders: MergedCheatFolder[]): void {
    // 更新内存中的状态
    for (const folder of folders) {
      if (folder.name === folderName) {
        for (const cheat of folder.cheats) {
          if (cheat.name === cheatName) {
            cheat.enabled = enabled;
            break;
          }
        }
        break;
      }
    }

    // 持久化
    this.saveEnabledState(gameCode, checksum, folders);
  }

  // ========================================================================
  // 启用状态持久化
  // ========================================================================

  private loadEnabledState(gameCode: string, checksum: string): Set<string> {
    const path = this.getEnabledStatePath(gameCode, checksum);
    try {
      if (!fileIo.accessSync(path)) return new Set<string>();
      const content = this.readFileContent(path);
      if (!content) return new Set<string>();
      const state = JSON.parse(content) as EnabledState;
      return new Set<string>(state.enabled || []);
    } catch (_e) {
      return new Set<string>();
    }
  }

  saveEnabledState(gameCode: string, checksum: string, folders: MergedCheatFolder[]): void {
    if (!this.ensureCheatsDir()) return;
    const enabled: string[] = [];
    for (const folder of folders) {
      for (const cheat of folder.cheats) {
        if (cheat.enabled) {
          enabled.push(`${folder.name}/${cheat.name}`);
        }
      }
    }
    const state: EnabledState = { enabled };
    const path = this.getEnabledStatePath(gameCode, checksum);
    this.writeFileContent(path, JSON.stringify(state));
  }

  // ========================================================================
  // Native 同步
  // ========================================================================

  /**
   * 将启用的金手指同步到 Native AREngine
   * 对齐 Android: CheatsActivity -> MelonEmulator.setCodeList()
   */
  syncToNative(folders: MergedCheatFolder[]): void {
    const nativeCheats: Array<Array<number>> = [];

    for (const folder of folders) {
      for (const cheat of folder.cheats) {
        if (!cheat.enabled) continue;

        const codes: number[] = [];
        // 对齐 Android: 按空格拆分，每个 8 位 hex 转 u32
        const parts = cheat.codes.trim().split(/\s+/);
        for (const hex of parts) {
          if (/^[0-9A-Fa-f]{8}$/.test(hex)) {
            codes.push(parseInt(hex, 16) >>> 0);
          }
        }
        if (codes.length > 0) {
          nativeCheats.push(codes);
        }
      }
    }

    if (nativeCheats.length > 0) {
      MelonDSNative.loadCheats(nativeCheats);
      hilog.info(DOMAIN, TAG, 'Synced %{public}d cheats to native', nativeCheats.length);
    } else {
      MelonDSNative.clearCheats();
      hilog.info(DOMAIN, TAG, 'No enabled cheats, cleared native');
    }
  }

  // ========================================================================
  // 文件 I/O 工具
  // ========================================================================

  private readFileContent(path: string): string | null {
    try {
      const file = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
      try {
        const stat = fileIo.statSync(file.fd);
        const buf = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buf);
        // 使用 TextDecoder 处理 UTF-8
        const decoder = new util.TextDecoder('utf-8');
        return decoder.decodeToString(new Uint8Array(buf));
      } finally {
        fileIo.closeSync(file);
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Read file failed [%{public}s]: %{public}s', path, (err as Error).message);
      return null;
    }
  }

  private writeFileContent(path: string, content: string): void {
    try {
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, content);
      } finally {
        fileIo.closeSync(file);
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Write file failed [%{public}s]: %{public}s', path, (err as Error).message);
    }
  }

  private async httpGetText(url: string): Promise<string | null> {
    const httpRequest = http.createHttp();
    try {
      const resp = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 15000,
      });
      httpRequest.destroy();
      if (resp.responseCode === 404) {
        hilog.info(DOMAIN, TAG, 'HTTP 404: %{public}s', url);
        return null;
      }
      if (resp.responseCode !== 200) {
        throw new Error(`HTTP ${resp.responseCode}`);
      }
      return resp.result as string;
    } catch (err) {
      httpRequest.destroy();
      throw err as Error;
    }
  }

  /**
   * 导入 cheats.xml 文件到本地
   * @param sourceUri 文件选择器返回的 URI
   */
  importLocalCheatsXml(sourceUri: string): boolean {
    if (!this.ensureCheatsDir()) return false;
    const destPath = this.getLocalCheatsXmlPath();
    try {
      const srcFile = fileIo.openSync(sourceUri, fileIo.OpenMode.READ_ONLY);
      try {
        const stat = fileIo.statSync(srcFile.fd);
        const buf = new ArrayBuffer(stat.size);
        fileIo.readSync(srcFile.fd, buf);
        fileIo.closeSync(srcFile);

        const destFile = fileIo.openSync(destPath,
          fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        try {
          fileIo.writeSync(destFile.fd, buf);
        } finally {
          fileIo.closeSync(destFile);
        }
        hilog.info(DOMAIN, TAG, 'Imported cheats.xml (%{public}d bytes)', stat.size);
        return true;
      } catch (err) {
        fileIo.closeSync(srcFile);
        throw err as Error;
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Import failed: %{public}s', (err as Error).message);
      return false;
    }
  }
}
