/**
 * RetroAchievements 管理器
 *
 * 对齐 Android: EmulatorManager.setupRetroAchievements() + RetroAchievementsViewModel
 * 协调 ROM 哈希计算 → API 查询 → Native 层加载 的完整流程
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { MelonDSNative, RANativeAchievement, RANativeLeaderboard } from '../types/MelonDSNative';
import { getRAApiClient, RAApiClient, RAGameData, RAUserAuth } from './RAApiClient';
import { computeRAGameHash } from './RAGameHasher';
import { SettingsManager } from './SettingsManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RAManager';

/** 成就加载状态 */
export enum RALoadState {
  IDLE,
  COMPUTING_HASH,
  FETCHING_DATA,
  LOADING_RUNTIME,
  READY,
  ERROR,
  NOT_AUTHENTICATED,
  GAME_NOT_FOUND,
}

/** 当前游戏的 RA 会话数据 */
export interface RASessionData {
  gameHash: string;
  gameId: number;
  gameData: RAGameData | null;
  unlockedAchievementIds: number[];
  isHardcore: boolean;
}

export interface RAManagerLoginResult {
  success: boolean;
  error: string;
}

export class RAManager {
  private static instance: RAManager | null = null;
  private apiClient: RAApiClient;
  private settingsManager: SettingsManager;
  private currentSession: RASessionData | null = null;
  private heartbeatTimer: number = -1;
  private loadState: RALoadState = RALoadState.IDLE;

  private constructor() {
    this.apiClient = getRAApiClient();
    this.settingsManager = SettingsManager.getInstance();
  }

  static getInstance(): RAManager {
    if (!RAManager.instance) {
      RAManager.instance = new RAManager();
    }
    return RAManager.instance;
  }

  getLoadState(): RALoadState {
    return this.loadState;
  }

  getCurrentSession(): RASessionData | null {
    return this.currentSession;
  }

  /**
   * 初始化认证状态 (从持久化存储恢复)
   */
  async initAuth(): Promise<void> {
    const username = await this.settingsManager.get<string>('ra_username', '');
    const token = await this.settingsManager.get<string>('ra_token', '');
    if (username.length > 0 && token.length > 0) {
      const auth: RAUserAuth = { username: username, token: token };
      this.apiClient.setAuth(auth);
      hilog.info(DOMAIN, TAG, 'Auth restored for user: %{public}s', username);
    }
  }

  /**
   * 登录
   */
  async login(username: string, password: string): Promise<RAManagerLoginResult> {
    const result = await this.apiClient.login(username, password);
    if (result.success) {
      await this.settingsManager.set('ra_username', username);
      await this.settingsManager.set('ra_token', result.token);
    }
    const loginResult: RAManagerLoginResult = { success: result.success, error: result.error };
    return loginResult;
  }

  /**
   * 登出
   */
  async logout(): Promise<void> {
    this.stopHeartbeat();
    this.unloadCurrentGame();
    this.apiClient.setAuth(null);
    await this.settingsManager.set('ra_username', '');
    await this.settingsManager.set('ra_token', '');
    // 对齐 Android: retroAchievementsDao.deleteAllAchievementUserData()
    // 清除所有缓存数据 (哈希缓存、游戏数据缓存、离线队列)
    await this.settingsManager.set('ra_hash_cache', '{}');
    await this.settingsManager.set('ra_gamedata_cache', '{}');
    await this.settingsManager.set(RAManager.PENDING_KEY, '[]');
    this.apiClient.clearCaches();
    hilog.info(DOMAIN, TAG, 'Logged out, all caches cleared');
  }

  isAuthenticated(): boolean {
    return this.apiClient.isAuthenticated();
  }

  /**
   * ROM 加载后调用: 计算哈希 → 查询 API → 加载到 Native 运行时
   *
   * 对齐 Android: EmulatorManager.setupRetroAchievements()
   *
   * @param romPath ROM 文件的沙箱路径
   */
  async onRomLoaded(romPath: string): Promise<void> {
    if (!this.apiClient.isAuthenticated()) {
      this.loadState = RALoadState.NOT_AUTHENTICATED;
      hilog.info(DOMAIN, TAG, 'Not authenticated, skipping RA setup');
      return;
    }

    try {
      // 1. 计算 ROM 哈希
      this.loadState = RALoadState.COMPUTING_HASH;
      const gameHash = await computeRAGameHash(romPath);
      if (gameHash.length === 0) {
        this.loadState = RALoadState.ERROR;
        hilog.error(DOMAIN, TAG, 'Failed to compute ROM hash');
        return;
      }

      // 2. 查询游戏 ID
      this.loadState = RALoadState.FETCHING_DATA;
      const gameId = await this.apiClient.getGameIdFromHash(gameHash);
      if (gameId === null || gameId === 0) {
        this.loadState = RALoadState.GAME_NOT_FOUND;
        hilog.info(DOMAIN, TAG, 'Game not found in RA database for hash: %{public}s', gameHash);
        return;
      }

      // 3. 获取游戏成就数据
      const gameData = await this.apiClient.getGameData(gameId);
      if (!gameData) {
        this.loadState = RALoadState.ERROR;
        hilog.error(DOMAIN, TAG, 'Failed to fetch game data for ID: %{public}d', gameId);
        return;
      }

      // 4. 获取用户已解锁成就
      const isHardcore = await this.settingsManager.get<boolean>('ra_hardcore_enabled', false);
      const unlockedIds = await this.apiClient.getUserUnlockedAchievements(gameId, isHardcore);

      // 5. 过滤出未解锁的 CORE 成就，加载到 Native 运行时
      this.loadState = RALoadState.LOADING_RUNTIME;
      const lockedAchievements: RANativeAchievement[] = [];
      for (const ach of gameData.achievements) {
        if (ach.type === 3 && !unlockedIds.includes(ach.id)) {
          const nativeAch: RANativeAchievement = { id: ach.id, memoryAddress: ach.memAddr };
          lockedAchievements.push(nativeAch);
        }
      }

      const leaderboards: RANativeLeaderboard[] = [];
      for (const lb of gameData.leaderboards) {
        if (!lb.hidden) {
          const nativeLb: RANativeLeaderboard = { id: lb.id, memoryAddress: lb.mem, format: lb.format };
          leaderboards.push(nativeLb);
        }
      }

      // 对齐 Android: AndroidEmulatorManager.setupRetroAchievements()
      // 仅在 ra_rich_presence 设置启用时传递 richPresence 脚本
      // 硬核模式下强制启用 rich presence (对齐 Android RetroAchievementsPreferencesFragment)
      const richPresenceEnabled = await this.settingsManager.get<boolean>('ra_rich_presence', true);
      const effectiveRichPresence = (richPresenceEnabled || isHardcore) && gameData.richPresencePatch.length > 0
        ? gameData.richPresencePatch : undefined;

      MelonDSNative.setupAchievements(lockedAchievements, leaderboards, effectiveRichPresence);

      // 6. 保存会话数据
      const sessionData: RASessionData = {
        gameHash: gameHash,
        gameId: gameId,
        gameData: gameData,
        unlockedAchievementIds: unlockedIds,
        isHardcore: isHardcore,
      };
      this.currentSession = sessionData;

      this.loadState = RALoadState.READY;
      hilog.info(DOMAIN, TAG,
        'RA setup complete: game=%{public}s, achievements=%{public}d (locked=%{public}d), leaderboards=%{public}d',
        gameData.title, gameData.achievements.length, lockedAchievements.length, leaderboards.length);

      // 7. 启动会话和心跳
      await this.apiClient.startSession(gameId);
      this.startHeartbeat();

      // 8. 对齐 Android: 尝试提交之前失败的成就
      await this.submitPendingAchievements();

    } catch (err) {
      this.loadState = RALoadState.ERROR;
      hilog.error(DOMAIN, TAG, 'RA setup failed: %{public}s', (err as Error).message);
    }
  }

  /**
   * 卸载当前游戏的 RA 数据
   */
  unloadCurrentGame(): void {
    this.stopHeartbeat();
    if (this.currentSession) {
      try {
        MelonDSNative.unloadRetroAchievementsData();
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'unloadRetroAchievementsData failed: %{public}s', (err as Error).message);
      }
      this.currentSession = null;
    }
    this.loadState = RALoadState.IDLE;
  }

  /**
   * 成就触发回调 (从 Native 层)
   * 对齐 Android: EmulatorManager 中的 onAchievementTriggered
   */
  async onAchievementTriggered(achievementId: number): Promise<void> {
    if (!this.currentSession) return;
    hilog.info(DOMAIN, TAG, 'Achievement triggered: %{public}d', achievementId);

    // 提交到服务器
    const result = await this.apiClient.awardAchievement(achievementId, this.currentSession.isHardcore);
    if (result.success) {
      this.currentSession.unlockedAchievementIds.push(achievementId);
      hilog.info(DOMAIN, TAG, 'Achievement awarded: %{public}d, score=%{public}d', achievementId, result.score);
    } else {
      // 对齐 Android WorkManager: 离线队列，网络恢复后重试
      hilog.warn(DOMAIN, TAG, 'Failed to award achievement %{public}d, queuing for later', achievementId);
      await this.enqueuePendingAchievement(achievementId, this.currentSession.isHardcore);
    }
  }

  /**
   * 排行榜完成回调
   */
  async onLeaderboardCompleted(leaderboardId: number, value: number): Promise<void> {
    if (!this.currentSession) return;
    await this.apiClient.submitLeaderboardEntry(leaderboardId, value);
  }

  /**
   * 启动心跳定时器 (每 2 分钟)
   * 对齐 Android: session heartbeat
   */
  private startHeartbeat(): void {
    this.stopHeartbeat();
    this.heartbeatTimer = setInterval(async () => {
      if (!this.currentSession) return;
      let richPresence: string | undefined;
      // 对齐 Android: 检查 ra_rich_presence 设置，硬核模式下强制启用
      const rpEnabled = await this.settingsManager.get<boolean>('ra_rich_presence', true);
      const isHardcore = this.currentSession.isHardcore;
      if (rpEnabled || isHardcore) {
        try {
          richPresence = MelonDSNative.getRichPresenceStatus();
        } catch (_err) {
          // ignore
        }
      }
      await this.apiClient.sendPing(this.currentSession.gameId, richPresence);
      // 对齐 Android: 心跳时顺便尝试提交离线队列
      await this.submitPendingAchievements();
    }, 120000) as Object as number;
  }

  private stopHeartbeat(): void {
    if (this.heartbeatTimer >= 0) {
      clearInterval(this.heartbeatTimer);
      this.heartbeatTimer = -1;
    }
  }

  // ============================================================================
  // 离线成就提交队列 (对齐 Android WorkManager + RAPendingAchievementSubmission)
  // ============================================================================

  /** 待提交成就数据 */
  private static readonly PENDING_KEY = 'ra_pending_achievements';

  /**
   * 将失败的成就提交加入离线队列
   */
  private async enqueuePendingAchievement(achievementId: number, isHardcore: boolean): Promise<void> {
    try {
      const pendingJson = await this.settingsManager.get<string>(RAManager.PENDING_KEY, '[]');
      const pending: PendingAchievement[] = JSON.parse(pendingJson) as PendingAchievement[];
      // 避免重复
      if (!pending.some((p: PendingAchievement) => p.id === achievementId)) {
        const pendingItem: PendingAchievement = { id: achievementId, hardcore: isHardcore, timestamp: Date.now() };
        pending.push(pendingItem);
        await this.settingsManager.set(RAManager.PENDING_KEY, JSON.stringify(pending));
        hilog.info(DOMAIN, TAG, 'Enqueued pending achievement: %{public}d (total=%{public}d)', achievementId, pending.length);
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to enqueue pending achievement: %{public}s', (err as Error).message);
    }
  }

  /**
   * 提交所有待处理的成就
   * 对齐 Android: RetroAchievementsSubmissionWorker.doWork()
   * 在心跳定时器中定期尝试，或在 onRomLoaded 成功后调用
   */
  async submitPendingAchievements(): Promise<void> {
    try {
      const pendingJson = await this.settingsManager.get<string>(RAManager.PENDING_KEY, '[]');
      const pending: PendingAchievement[] = JSON.parse(pendingJson) as PendingAchievement[];
      if (pending.length === 0) return;

      hilog.info(DOMAIN, TAG, 'Submitting %{public}d pending achievements', pending.length);
      const remaining: PendingAchievement[] = [];

      for (const item of pending) {
        const result = await this.apiClient.awardAchievement(item.id, item.hardcore);
        if (result.success) {
          hilog.info(DOMAIN, TAG, 'Pending achievement %{public}d submitted successfully', item.id);
        } else {
          remaining.push(item);
        }
      }

      await this.settingsManager.set(RAManager.PENDING_KEY, JSON.stringify(remaining));
      if (remaining.length > 0) {
        hilog.warn(DOMAIN, TAG, '%{public}d pending achievements still remaining', remaining.length);
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'submitPendingAchievements failed: %{public}s', (err as Error).message);
    }
  }
}

/** 离线队列中的待提交成就 */
interface PendingAchievement {
  id: number;
  hardcore: boolean;
  timestamp: number;
}
