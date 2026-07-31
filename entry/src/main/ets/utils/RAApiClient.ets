import http from '@ohos.net.http';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SettingsManager } from './SettingsManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RAApi';
const RA_BASE_URL = 'https://retroachievements.org';
const RA_API_URL = `${RA_BASE_URL}/dorequest.php`;
const HASH_CACHE_TTL_MS = 24 * 60 * 60 * 1000;
const GAME_DATA_CACHE_TTL_MS = 7 * 24 * 60 * 60 * 1000;

interface HashCacheEntry {
  gameId: number;
  timestamp: number;
}

interface GameDataCacheEntry {
  data: RAGameData;
  timestamp: number;
}

export interface RAUserAuth {
  username: string;
  token: string;
}

export interface RALoginResult {
  success: boolean;
  token: string;
  error: string;
}

export interface RAAchievementData {
  id: number;
  title: string;
  description: string;
  points: number;
  badgeName: string;
  memAddr: string;
  type: number;
}

export interface RALeaderboardData {
  id: number;
  title: string;
  description: string;
  mem: string;
  format: string;
  hidden: boolean;
}

export interface RAGameData {
  id: number;
  title: string;
  iconUrl: string;
  richPresencePatch: string;
  achievements: RAAchievementData[];
  leaderboards: RALeaderboardData[];
}

export interface RAAwardResponse {
  success: boolean;
  score: number;
  achievementsRemaining: number;
}

export class RAApiClient {
  private auth: RAUserAuth | null = null;
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  private hashCache: Map<string, HashCacheEntry> = new Map();
  private gameDataCache: Map<number, GameDataCacheEntry> = new Map();
  private hashCacheLoaded: boolean = false;
  private gameDataCacheLoaded: boolean = false;

  setAuth(auth: RAUserAuth | null): void {
    this.auth = auth;
  }

  getAuth(): RAUserAuth | null {
    return this.auth;
  }

  isAuthenticated(): boolean {
    return this.auth !== null && this.auth.token.length > 0;
  }

  /**
   * 清除所有内存缓存
   * 对齐 Android: logout 时清除所有缓存数据
   */
  clearCaches(): void {
    this.hashCache.clear();
    this.gameDataCache.clear();
    this.hashCacheLoaded = false;
    this.gameDataCacheLoaded = false;
  }

  private async loadHashCache(): Promise<void> {
    if (this.hashCacheLoaded) return;
    try {
      const json = await this.settingsManager.get<string>('ra_hash_cache', '{}');
      const parsed = JSON.parse(json) as Record<string, HashCacheEntry>;
      for (const key of Object.keys(parsed)) {
        this.hashCache.set(key, parsed[key]);
      }
      this.hashCacheLoaded = true;
    } catch (_err) {
      this.hashCacheLoaded = true;
    }
  }

  private async saveHashCache(): Promise<void> {
    try {
      const obj: Record<string, HashCacheEntry> = {};
      this.hashCache.forEach((v, k) => {
        obj[k] = v;
      });
      await this.settingsManager.set('ra_hash_cache', JSON.stringify(obj));
    } catch (_err) { /* ignore */ }
  }

  private async loadGameDataCache(): Promise<void> {
    if (this.gameDataCacheLoaded) return;
    try {
      const json = await this.settingsManager.get<string>('ra_gamedata_cache', '{}');
      const parsed = JSON.parse(json) as Record<string, GameDataCacheEntry>;
      for (const key of Object.keys(parsed)) {
        this.gameDataCache.set(Number(key), parsed[key]);
      }
      this.gameDataCacheLoaded = true;
    } catch (_err) {
      this.gameDataCacheLoaded = true;
    }
  }

  private async saveGameDataCache(): Promise<void> {
    try {
      const obj: Record<string, GameDataCacheEntry> = {};
      this.gameDataCache.forEach((v, k) => {
        obj[String(k)] = v;
      });
      await this.settingsManager.set('ra_gamedata_cache', JSON.stringify(obj));
    } catch (_err) { /* ignore */ }
  }

  async login(username: string, password: string): Promise<RALoginResult> {
    try {
      const url = `${RA_API_URL}?r=login&u=${encodeURIComponent(username)}&p=${encodeURIComponent(password)}`;
      const data = await this.httpGet(url);
      if (data.Success && data.Token) {
        const authData: RAUserAuth = { username: username, token: data.Token as string };
        this.auth = authData;
        const okResult: RALoginResult = { success: true, token: data.Token as string, error: '' };
        return okResult;
      }
      const failResult: RALoginResult = { success: false, token: '', error: (data.Error as string) || '' };
      return failResult;
    } catch (err) {
      const errResult: RALoginResult = { success: false, token: '', error: (err as Error).message };
      return errResult;
    }
  }

  async getGameIdFromHash(gameHash: string): Promise<number | null> {
    if (!this.auth) return null;
    await this.loadHashCache();
    const cached = this.hashCache.get(gameHash);
    if (cached && (Date.now() - cached.timestamp) < HASH_CACHE_TTL_MS) {
      hilog.info(DOMAIN, TAG, 'Hash cache hit: %{public}s -> %{public}d', gameHash, cached.gameId);
      return cached.gameId;
    }
    try {
      const url = `${RA_API_URL}?r=gameid&m=${gameHash}`;
      const data = await this.httpGet(url);
      if (data.Success && data.GameID && (data.GameID as number) > 0) {
        const gameId = data.GameID as number;
        const cacheEntry: HashCacheEntry = { gameId: gameId, timestamp: Date.now() };
        this.hashCache.set(gameHash, cacheEntry);
        await this.saveHashCache();
        return gameId;
      }
      return null;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'getGameIdFromHash failed: %{public}s', (err as Error).message);
      if (cached) return cached.gameId;
      return null;
    }
  }

  async getGameData(gameId: number): Promise<RAGameData | null> {
    if (!this.auth) return null;
    await this.loadGameDataCache();
    const cached = this.gameDataCache.get(gameId);
    if (cached && (Date.now() - cached.timestamp) < GAME_DATA_CACHE_TTL_MS) {
      hilog.info(DOMAIN, TAG, 'Game data cache hit: %{public}d (%{public}s)', gameId, cached.data.title);
      return cached.data;
    }
    try {
      const url = `${RA_API_URL}?r=patch&u=${encodeURIComponent(this.auth.username)}&t=${this.auth.token}&g=${gameId}`;
      const data = await this.httpGet(url);
      if (!data.Success || !data.PatchData) return null;
      const patch = data.PatchData as Record<string, Object>;
      const achievements: RAAchievementData[] = [];
      const leaderboards: RALeaderboardData[] = [];
      if (patch.Achievements && Array.isArray(patch.Achievements)) {
        for (const a of (patch.Achievements as Array<Record<string, Object>>)) {
          const achData: RAAchievementData = {
            id: a.ID as number,
            title: (a.Title as string) || '',
            description: (a.Description as string) || '',
            points: (a.Points as number) || 0,
            badgeName: (a.BadgeName as string) || '',
            memAddr: (a.MemAddr as string) || '',
            type: (a.Flags as number) || 3,
          };
          achievements.push(achData);
        }
      }
      if (patch.Leaderboards && Array.isArray(patch.Leaderboards)) {
        for (const lb of (patch.Leaderboards as Array<Record<string, Object>>)) {
          const lbData: RALeaderboardData = {
            id: lb.ID as number,
            title: (lb.Title as string) || '',
            description: (lb.Description as string) || '',
            mem: (lb.Mem as string) || '',
            format: (lb.Format as string) || 'VALUE',
            hidden: lb.Hidden === true || lb.Hidden === 1,
          };
          leaderboards.push(lbData);
        }
      }
      const gameData: RAGameData = {
        id: (patch.ID as number) || gameId,
        title: (patch.Title as string) || '',
        iconUrl: patch.ImageIcon ? `${RA_BASE_URL}${patch.ImageIcon as string}` : '',
        richPresencePatch: (patch.RichPresencePatch as string) || '',
        achievements: achievements,
        leaderboards: leaderboards,
      };
      const gdCacheEntry: GameDataCacheEntry = { data: gameData, timestamp: Date.now() };
      this.gameDataCache.set(gameId, gdCacheEntry);
      await this.saveGameDataCache();
      return gameData;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'getGameData failed: %{public}s', (err as Error).message);
      if (cached) return cached.data;
      return null;
    }
  }

  async getUserUnlockedAchievements(gameId: number, hardcore: boolean): Promise<number[]> {
    if (!this.auth) return [];
    try {
      const hc = hardcore ? 1 : 0;
      const url = `${RA_API_URL}?r=unlocks&u=${encodeURIComponent(this.auth.username)}&t=${this.auth.token}&g=${gameId}&h=${hc}`;
      const data = await this.httpGet(url);
      if (data.Success && Array.isArray(data.UserUnlocks)) {
        return data.UserUnlocks as number[];
      }
      return [];
    } catch (_err) {
      return [];
    }
  }

  async awardAchievement(achievementId: number, hardcore: boolean): Promise<RAAwardResponse> {
    if (!this.auth) {
      const noAuth: RAAwardResponse = { success: false, score: 0, achievementsRemaining: 0 };
      return noAuth;
    }
    try {
      const hc = hardcore ? 1 : 0;
      const url = `${RA_API_URL}?r=awardachievement&u=${encodeURIComponent(this.auth.username)}&t=${this.auth.token}&a=${achievementId}&h=${hc}`;
      const data = await this.httpGet(url);
      const awardResult: RAAwardResponse = {
        success: !!data.Success,
        score: (data.Score as number) || 0,
        achievementsRemaining: (data.AchievementsRemaining as number) || 0,
      };
      return awardResult;
    } catch (_err) {
      const awardFail: RAAwardResponse = { success: false, score: 0, achievementsRemaining: 0 };
      return awardFail;
    }
  }

  async submitLeaderboardEntry(leaderboardId: number, value: number): Promise<boolean> {
    if (!this.auth) return false;
    try {
      const url = `${RA_API_URL}?r=submitlbentry&u=${encodeURIComponent(this.auth.username)}&t=${this.auth.token}&i=${leaderboardId}&s=${value}`;
      const data = await this.httpGet(url);
      return !!data.Success;
    } catch (_err) {
      return false;
    }
  }

  async startSession(gameId: number): Promise<boolean> {
    if (!this.auth) return false;
    try {
      const url = `${RA_API_URL}?r=startsession&u=${encodeURIComponent(this.auth.username)}&t=${this.auth.token}&g=${gameId}`;
      const data = await this.httpGet(url);
      return !!data.Success;
    } catch (_err) {
      return false;
    }
  }

  async sendPing(gameId: number, richPresence?: string): Promise<void> {
    if (!this.auth) return;
    try {
      let url = `${RA_API_URL}?r=ping&u=${encodeURIComponent(this.auth.username)}&t=${this.auth.token}&g=${gameId}`;
      if (richPresence) {
        url += `&m=${encodeURIComponent(richPresence)}`;
      }
      await this.httpGet(url);
    } catch (_err) {
      // heartbeat failure does not affect gameplay
    }
  }

  private async httpGet(url: string): Promise<Record<string, Object>> {
    const httpRequest = http.createHttp();
    try {
      const resp = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 15000,
      });
      httpRequest.destroy();
      if (resp.responseCode !== 200) {
        throw new Error(`HTTP ${resp.responseCode}`);
      }
      return JSON.parse(resp.result as string) as Record<string, Object>;
    } catch (err) {
      httpRequest.destroy();
      throw new Error((err as Error).message);
    }
  }
}

let _raApiClient: RAApiClient | null = null;

export function getRAApiClient(): RAApiClient {
  if (!_raApiClient) {
    _raApiClient = new RAApiClient();
  }
  return _raApiClient;
}
