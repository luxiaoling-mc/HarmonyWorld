/**
 * 游戏管理器
 * 管理最近游戏列表和所有游戏列表
 */
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';
import { RomParser, RomMetadata, RomRegion, getRegionInfo, RegionInfo } from './RomParser';
import { I18n } from './I18nManager';

// 重新导出 RomRegion 供外部使用
export { RomRegion } from './RomParser';

const TAG = '[GameManager]';
const PREFERENCES_NAME = 'melonds_games';
const KEY_RECENT_GAMES = 'recent_games';
const KEY_GAME_METADATA = 'game_metadata';
const MAX_RECENT_GAMES = 20;

// 支持的 ROM 文件扩展名（仅限可直接加载的 NDS ROM 格式，对齐 Android Api24RomFileProcessorFactory）
// GBA ROM 不在游戏列表中显示，仅作为 GBA 插槽（Slot-2）配置使用
const SUPPORTED_EXTENSIONS_ONS = ['0.txt', '00.txt', 'nscr_sec.dat', 'nscript.dat', 'onscript.nt2', 'onscript.nt3'];
const SUPPORTED_EXTENSIONS_XSYS4 = ['AliceStart.ini', 'System40.ini'];
const SUPPORTED_EXTENSIONS_RM2K = ['RPG_RT.ini'];
const SUPPORTED_EXTENSIONS_MKXPZ = ['Game.rgssad', 'Game.rgss2a', 'Game.rgss3a'];

/**
 * 游戏信息接口
 */
export interface GameInfo {
  uri: string;           // 文件 URI
  path: string;          // 文件路径
  name: string;          // 游戏名称（不含扩展名）
  fileName: string;      // 完整文件名
  lastPlayed: number;    // 最后游玩时间戳
  playCount: number;     // 游玩次数
  engine: string;        // 引擎名称
  // ROM 元数据
  gameCode?: string;     // 游戏 ID (如 AMCE)
  gameTitle?: string;    // 游戏短标题
  gameName?: string;     // 完整游戏名称
  region?: RomRegion;    // 区域
  developer?: string;    // 开发商
  isDsiWareTitle?: boolean; // 是否为 DSiWare 游戏
  hasIcon?: boolean;     // 是否有图标
}

/**
 * 缓存的元数据（用于持久化存储，不包含图标像素数据）
 */
interface CachedMetadata {
  gameCode: string;
  gameTitle: string;
  gameName: string;
  region: RomRegion;
  developer: string;
  isDsiWareTitle: boolean;  // 是否为 DSiWare 游戏
  hasIcon: boolean;
  iconBase64?: string;   // 图标的 base64 编码
}

export class GameManager {
  private static instance: GameManager | null = null;
  private context: common.UIAbilityContext | null = null;
  private dataPreferences: preferences.Preferences | null = null;
  private recentGames: GameInfo[] = [];
  private initialized: boolean = false;
  // 元数据缓存 (path -> metadata)
  private metadataCache: Map<string, CachedMetadata> = new Map();
  // 图标缓存 (path -> PixelMap)
  private iconCache: Map<string, image.PixelMap> = new Map();

  private constructor() {}

  public static getInstance(): GameManager {
    if (!GameManager.instance) {
      GameManager.instance = new GameManager();
    }
    return GameManager.instance;
  }

  /**
   * 初始化管理器
   */
  public async init(context: common.UIAbilityContext): Promise<void> {
    if (this.initialized) {
      return;
    }

    this.context = context;

    try {
      this.dataPreferences = await preferences.getPreferences(context, PREFERENCES_NAME);
      await this.loadRecentGames();
      await this.loadMetadataCache();
      this.initialized = true;
      console.info(`${TAG} Initialized successfully, recent games: ${this.recentGames.length}`);
    } catch (err) {
      console.error(`${TAG} Init failed: ${(err as Error).message}`);
    }
  }

  /**
   * 加载最近游戏列表
   */
  private async loadRecentGames(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      const json = await this.dataPreferences.get(KEY_RECENT_GAMES, '[]') as string;
      this.recentGames = JSON.parse(json) as GameInfo[];
      console.info(`${TAG} Loaded ${this.recentGames.length} recent games`);
    } catch (err) {
      console.error(`${TAG} Load recent games failed: ${(err as Error).message}`);
      this.recentGames = [];
    }
  }

  /**
   * 刷新最近游戏的元数据
   * 用于更新旧数据中缺失的元数据
   */
  public async refreshRecentGamesMetadata(): Promise<void> {
    let updated = false;

    for (let i = 0; i < this.recentGames.length; i++) {
      const game = this.recentGames[i];
      // 如果没有 gameCode，说明缺少元数据，需要刷新
      if (!game.gameCode) {
        const metadata = await this.getGameMetadata(game.path);
        if (metadata) {
          game.gameCode = metadata.gameCode;
          game.gameTitle = metadata.gameTitle;
          game.gameName = metadata.gameName;
          game.region = metadata.region;
          game.developer = metadata.developer;
          game.hasIcon = metadata.hasIcon;
          // 更新显示名称
          if (metadata.gameName) {
            game.name = metadata.gameName;
          }
          updated = true;
          console.info(`${TAG} Refreshed metadata for: ${game.path}`);
        }
      }
    }

    if (updated) {
      await this.saveRecentGames();
    }
  }

  /**
   * 保存最近游戏列表
   */
  private async saveRecentGames(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      await this.dataPreferences.put(KEY_RECENT_GAMES, JSON.stringify(this.recentGames));
      await this.dataPreferences.flush();
      console.info(`${TAG} Saved ${this.recentGames.length} recent games`);
    } catch (err) {
      console.error(`${TAG} Save recent games failed: ${(err as Error).message}`);
    }
  }

  /**
   * 加载元数据缓存
   */
  private async loadMetadataCache(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      const json = await this.dataPreferences.get(KEY_GAME_METADATA, '{}') as string;
      const data = JSON.parse(json) as Record<string, CachedMetadata>;
      this.metadataCache = new Map(Object.entries(data));
      console.info(`${TAG} Loaded ${this.metadataCache.size} cached metadata`);
    } catch (err) {
      console.error(`${TAG} Load metadata cache failed: ${(err as Error).message}`);
      this.metadataCache = new Map();
    }
  }

  /**
   * 保存元数据缓存
   */
  private async saveMetadataCache(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      const data: Record<string, CachedMetadata> = {};
      this.metadataCache.forEach((value, key) => {
        data[key] = value;
      });
      await this.dataPreferences.put(KEY_GAME_METADATA, JSON.stringify(data));
      await this.dataPreferences.flush();
      console.info(`${TAG} Saved ${this.metadataCache.size} metadata entries`);
    } catch (err) {
      console.error(`${TAG} Save metadata cache failed: ${(err as Error).message}`);
    }
  }

  /**
   * 获取游戏元数据（优先从缓存读取，否则解析 ROM）
   */
  public async getGameMetadata(path: string): Promise<CachedMetadata | null> {
    // 检查缓存
    const cached = this.metadataCache.get(path);
    if (cached) {
      return cached;
    }

    // 解析 ROM
    const metadata = await RomParser.parseRom(path);
    if (!metadata) {
      return null;
    }

    // 转换为缓存格式
    const cachedMeta: CachedMetadata = {
      gameCode: metadata.gameCode,
      gameTitle: metadata.gameTitle,
      gameName: metadata.gameName,
      region: metadata.region,
      developer: metadata.developer,
      isDsiWareTitle: metadata.isDsiWareTitle,
      hasIcon: metadata.iconPixels !== null
    };

    // 如果有图标，转换为 base64 并缓存
    if (metadata.iconPixels) {
      cachedMeta.iconBase64 = this.uint8ArrayToBase64(metadata.iconPixels);
    }

    // 保存到缓存
    this.metadataCache.set(path, cachedMeta);
    await this.saveMetadataCache();

    return cachedMeta;
  }

  /**
   * 获取游戏图标 PixelMap
   */
  public async getGameIcon(path: string): Promise<image.PixelMap | null> {
    // 检查图标缓存
    const cachedIcon = this.iconCache.get(path);
    if (cachedIcon) {
      return cachedIcon;
    }

    // 从目录读取图标
    const iconPath = `${path}/icon.png`;
    try {
      const file = fileIo.openSync(iconPath, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(iconPath);
      const buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
      fileIo.closeSync(file);
      const imageSource = image.createImageSource(buffer);
      const opts: image.InitializationOptions = {
        size: { width: 32, height: 32 },
        srcPixelFormat: image.PixelMapFormat.RGBA_8888,
        pixelFormat: image.PixelMapFormat.RGBA_8888,
        alphaType: image.AlphaType.UNPREMUL
      };
      const pixelMap = await imageSource.createPixelMap(opts);
      this.iconCache.set(path, pixelMap);
      return pixelMap;
    } catch {
    }

    // 获取元数据
    const metadata = this.metadataCache.get(path);
    if (!metadata || !metadata.iconBase64) {
      // 尝试解析 ROM
      const romMeta = await RomParser.parseRom(path);
      if (romMeta && romMeta.iconPixels) {
        const pixelMap = await RomParser.createIconPixelMap(romMeta.iconPixels);
        if (pixelMap) {
          this.iconCache.set(path, pixelMap);
          return pixelMap;
        }
      }
      return null;
    }

    // 从 base64 恢复图标
    const iconPixels = this.base64ToUint8Array(metadata.iconBase64);
    const pixelMap = await RomParser.createIconPixelMap(iconPixels);
    if (pixelMap) {
      this.iconCache.set(path, pixelMap);
    }
    return pixelMap;
  }

  /**
   * Uint8Array 转 Base64
   * 使用鸿蒙 util.Base64Helper
   */
  private uint8ArrayToBase64(data: Uint8Array): string {
    const base64Helper = new util.Base64Helper();
    return base64Helper.encodeToStringSync(data);
  }

  /**
   * Base64 转 Uint8Array
   * 使用鸿蒙 util.Base64Helper
   */
  private base64ToUint8Array(base64: string): Uint8Array {
    const base64Helper = new util.Base64Helper();
    return base64Helper.decodeSync(base64);
  }

  /**
   * 获取区域信息
   */
  public getRegionInfo(region: RomRegion): RegionInfo {
    return getRegionInfo(region);
  }

  /**
   * 添加游戏到最近列表
   */
  public async addToRecentGames(uri: string, path: string, engine: string): Promise<void> {
    const fileName = this.extractFileName(path);
    const name = this.extractGameName(fileName);

    // 查找是否已存在
    const existingIndex = this.recentGames.findIndex(game => game.uri === uri || game.path === path);

    if (existingIndex >= 0) {
      // 更新已存在的记录
      const existing = this.recentGames[existingIndex];
      existing.lastPlayed = Date.now();
      existing.playCount += 1;
      // 移到列表开头
      this.recentGames.splice(existingIndex, 1);
      this.recentGames.unshift(existing);
    } else {
      // 获取元数据
      const metadata = await this.getGameMetadata(path);

      // 添加新记录
      const newGame: GameInfo = {
        uri: uri,
        path: path,
        name: metadata?.gameName || name,
        fileName: fileName,
        engine: engine,
        lastPlayed: Date.now(),
        playCount: 1,
        gameCode: metadata?.gameCode,
        gameTitle: metadata?.gameTitle,
        gameName: metadata?.gameName,
        region: metadata?.region,
        developer: metadata?.developer,
        isDsiWareTitle: metadata?.isDsiWareTitle,
        hasIcon: metadata?.hasIcon
      };
      this.recentGames.unshift(newGame);
    }

    // 限制列表长度
    if (this.recentGames.length > MAX_RECENT_GAMES) {
      this.recentGames = this.recentGames.slice(0, MAX_RECENT_GAMES);
    }

    await this.saveRecentGames();
  }

  /**
   * 从最近列表移除游戏
   */
  public async removeFromRecentGames(uri: string): Promise<void> {
    this.recentGames = this.recentGames.filter(game => game.uri !== uri);
    await this.saveRecentGames();
  }

  /**
   * 获取最近游戏列表
   */
  public getRecentGames(): GameInfo[] {
    return [...this.recentGames];
  }

  /**
   * 清空最近游戏列表
   */
  public async clearRecentGames(): Promise<void> {
    this.recentGames = [];
    await this.saveRecentGames();
  }

  /**
   * 扫描目录获取游戏列表
   */
  public async scanDirectory(dirPath: string): Promise<GameInfo[]> {
    const games: GameInfo[] = [];

    try {
      const files = fileIo.listFileSync(dirPath);

      for (const fileName of files) {
        const filePath = `${dirPath}/${fileName}`;
        const stat = fileIo.statSync(filePath)
        if (stat.isDirectory())
        {
          if(this.isSupportedONS(filePath))
          {
            games.push({
              uri: '',
              path: filePath,
              name: fileName,
              fileName: fileName,
              engine: "ons",
              lastPlayed: 0,
              playCount: 0,
              gameCode: "",
              gameTitle: "",
              gameName: "",
              region: RomRegion.CHINA,
              developer: "",
              isDsiWareTitle: true,
              hasIcon: this.hasIconFile(filePath)
            });
          }
          else if(this.isSupportedXSystem4(filePath))
          {
            games.push({
              uri: '',
              path: filePath,
              name: fileName,
              fileName: fileName,
              engine: "xsys4",
              lastPlayed: 0,
              playCount: 0,
              gameCode: "",
              gameTitle: "",
              gameName: "",
              region: RomRegion.CHINA,
              developer: "",
              isDsiWareTitle: true,
              hasIcon: this.hasIconFile(filePath)
            });
          }
          else if(this.isSupportedRM2K(filePath))
          {
            games.push({
              uri: '',
              path: filePath,
              name: fileName,
              fileName: fileName,
              engine: "rm2k",
              lastPlayed: 0,
              playCount: 0,
              gameCode: "",
              gameTitle: "",
              gameName: "",
              region: RomRegion.CHINA,
              developer: "",
              isDsiWareTitle: true,
              hasIcon: this.hasIconFile(filePath)
            });
          }
          else if(this.isSupportedMKXPZ(filePath))
          {
            games.push({
              uri: '',
              path: filePath,
              name: fileName,
              fileName: fileName,
              engine: "mkxpz",
              lastPlayed: 0,
              playCount: 0,
              gameCode: "",
              gameTitle: "",
              gameName: "",
              region: RomRegion.CHINA,
              developer: "",
              isDsiWareTitle: true,
              hasIcon: this.hasIconFile(filePath)
            });
          }
        }
      }
      console.info(`${TAG} Scanned ${games.length} games from ${dirPath}`);
    } catch (err) {
      console.error(`${TAG} Scan directory failed: ${(err as Error).message}`);
    }

    return games;
  }

  /**
   * 检查文件是否是支持的 ROM
   */
  private isSupportedONS(fileName: string): boolean {
    try {
      const files = fileIo.listFileSync(fileName);
      const fileSet = new Set(files.map(f => f.toLowerCase()));
      return SUPPORTED_EXTENSIONS_ONS.some(ext => fileSet.has(ext.toLowerCase()));
    } catch {
      return false;
    }
  }
  private isSupportedXSystem4(fileName: string): boolean {
    try {
      const files = fileIo.listFileSync(fileName);
      const fileSet = new Set(files.map(f => f.toLowerCase()));
      return SUPPORTED_EXTENSIONS_XSYS4.some(ext => fileSet.has(ext.toLowerCase()));
    } catch {
      return false;
    }
  }
  private isSupportedRM2K(fileName: string): boolean {
    try {
      const files = fileIo.listFileSync(fileName);
      const fileSet = new Set(files.map(f => f.toLowerCase()));
      return SUPPORTED_EXTENSIONS_RM2K.some(ext => fileSet.has(ext.toLowerCase()));
    } catch {
      return false;
    }
  }
  private isSupportedMKXPZ(fileName: string): boolean {
    try {
      const files = fileIo.listFileSync(fileName);
      const fileSet = new Set(files.map(f => f.toLowerCase()));
      return SUPPORTED_EXTENSIONS_MKXPZ.some(ext => fileSet.has(ext.toLowerCase()));
    } catch {
      return false;
    }
  }

  /**
   * 检查目录下是否有图标文件 icon.png
   */
  private hasIconFile(filePath: string): boolean {
    try {
      const iconPath = `${filePath}/icon.png`;
      fileIo.accessSync(iconPath);
      return true;
    } catch (err) {
      return false;
    }
  }

  /**
   * 从路径提取文件名
   */
  private extractFileName(path: string): string {
    const parts = path.split('/');
    return parts[parts.length - 1] || path;
  }

  /**
   * 从文件名提取游戏名称（去除扩展名）
   */
  private extractGameName(fileName: string): string {
    const dotIndex = fileName.lastIndexOf('.');
    return dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
  }

  /**
   * 格式化最后游玩时间
   */
  public formatLastPlayed(timestamp: number): string {
    if (timestamp === 0) return I18n.t('never_played');

    const date = new Date(timestamp);
    const now = new Date();
    const diffMs = now.getTime() - date.getTime();
    const diffDays = Math.floor(diffMs / (1000 * 60 * 60 * 24));

    if (diffDays === 0) {
      return I18n.t('today');
    } else if (diffDays === 1) {
      return I18n.t('yesterday');
    } else if (diffDays < 7) {
      return I18n.tf1('days_ago_fmt', 'days', diffDays);
    } else {
      return `${date.getMonth() + 1}/${date.getDate()}`;
    }
  }
}
