/**
 * melonDS HarmonyOS Port - 背景音乐管理器
 *
 * 使用 AVPlayer 播放应用背景音乐（循环播放）。
 * 进入游戏时自动暂停，回到应用时自动恢复。
 * 支持开关和音量控制，设置持久化到 SettingsManager。
 *
 * 参考鸿蒙官方文档: using-avplayer-for-playback.md
 */

import { media } from '@kit.MediaKit';
import { audio } from '@kit.AudioKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SettingsManager } from './SettingsManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_BGM';

/** 背景音乐文件在 rawfile 中的路径 */
const BGM_RAW_FILE = 'assets/audio/bg.mp3';

export class BackgroundMusicManager {
  private static instance: BackgroundMusicManager | null = null;
  private avPlayer: media.AVPlayer | null = null;
  private initialized: boolean = false;
  private initializing: boolean = false;
  private settingsManager: SettingsManager = SettingsManager.getInstance();
  /** 是否因进入游戏而被暂停（区分用户主动关闭） */
  private pausedForGame: boolean = false;
  private contextRef: Context | null = null;

  private constructor() {}

  public static getInstance(): BackgroundMusicManager {
    if (!BackgroundMusicManager.instance) {
      BackgroundMusicManager.instance = new BackgroundMusicManager();
    }
    return BackgroundMusicManager.instance;
  }

  /**
   * 初始化 AVPlayer 并加载背景音乐资源
   * 需要在 context 可用后调用
   */
  public async initialize(context: Context): Promise<void> {
    if (this.initialized || this.initializing) return;
    this.initializing = true;
    this.contextRef = context;

    try {
      this.avPlayer = await media.createAVPlayer();

      // 设置音频渲染信息：使用 MUSIC 流类型
      this.avPlayer.audioRendererInfo = {
        usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
        rendererFlags: 0
      };

      // 使用 Promise 等待 AVPlayer 完成 prepared 状态，确保状态机顺序正确
      // 鸿蒙 AVPlayer 状态机: idle → fdSrc → initialized → prepare() → prepared
      // fdSrc 赋值后异步转到 initialized，必须在 stateChange 回调中调用 prepare()
      await new Promise<void>((resolve, reject) => {
        this.avPlayer!.on('stateChange', async (state: string) => {
          hilog.info(DOMAIN, TAG, 'AVPlayer state: %{public}s', state);
          try {
            if (state === 'initialized') {
              // initialized 状态：可以调用 prepare
              await this.avPlayer!.prepare();
            } else if (state === 'prepared') {
              // prepared 状态：设置循环、音量，自动播放
              this.avPlayer!.loop = true;
              this.applyVolume();
              this.initialized = true;
              this.initializing = false;
              hilog.info(DOMAIN, TAG, 'BackgroundMusicManager initialized');

              const enabled = this.settingsManager.getSync<boolean>('bgm_enabled', true);
              if (enabled) {
                await this.avPlayer!.play();
                hilog.info(DOMAIN, TAG, 'BGM started playing');
              }
              resolve();
            } else if (state === 'completed') {
              // loop=true 时不应触发，但作为保险
              if (this.avPlayer && this.avPlayer.loop) {
                await this.avPlayer.play();
              }
            } else if (state === 'error') {
              reject(new Error('AVPlayer entered error state'));
            }
          } catch (err) {
            hilog.error(DOMAIN, TAG, 'stateChange handler error: %{public}s', (err as Error).message);
            reject(err);
          }
        });

        this.avPlayer!.on('error', (err) => {
          hilog.error(DOMAIN, TAG, 'AVPlayer error: %{public}d %{public}s', err.code, err.message);
          reject(err);
        });

        // 设置 fdSrc 触发状态转换: idle → initialized
        const resourceManager = context.resourceManager;
        resourceManager.getRawFd(BGM_RAW_FILE).then((fd) => {
          this.avPlayer!.fdSrc = {
            fd: fd.fd,
            offset: fd.offset,
            length: fd.length
          };
        }).catch((err: Error) => {
          reject(err);
        });
      });
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize BGM: %{public}s', (err as Error).message);
    } finally {
      this.initializing = false;
    }
  }

  /**
   * 应用当前音量设置到 AVPlayer
   * 在用户设置值基础上乘以 0.5 衰减系数，使音量范围更精细、最大音量更柔和
   */
  private applyVolume(): void {
    if (!this.avPlayer) return;
    const volumePercent = this.settingsManager.getSync<number>('bgm_volume', 20);
    const vol = (volumePercent / 100.0) * 0.25;
    this.avPlayer.setVolume(vol);
    hilog.debug(DOMAIN, TAG, 'BGM volume set to: %{public}d%% (actual: %{public}f)', volumePercent, vol);
  }

  /**
   * 开始播放（如果已启用）
   */
  public async play(): Promise<void> {
    if (!this.initialized || !this.avPlayer) return;
    const enabled = this.settingsManager.getSync<boolean>('bgm_enabled', true);
    if (!enabled) return;

    try {
      this.applyVolume();
      await this.avPlayer.play();
      this.pausedForGame = false;
      hilog.info(DOMAIN, TAG, 'BGM play');
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'BGM play failed: %{public}s', (err as Error).message);
    }
  }

  /**
   * 暂停播放
   */
  public async pause(): Promise<void> {
    if (!this.initialized || !this.avPlayer) return;
    try {
      await this.avPlayer.pause();
      hilog.info(DOMAIN, TAG, 'BGM paused');
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'BGM pause failed: %{public}s', (err as Error).message);
    }
  }

  /**
   * 进入游戏时暂停背景音乐
   */
  public async pauseForGame(): Promise<void> {
    if (!this.initialized || !this.avPlayer) return;
    const enabled = this.settingsManager.getSync<boolean>('bgm_enabled', true);
    if (!enabled) return;

    this.pausedForGame = true;
    await this.pause();
    hilog.info(DOMAIN, TAG, 'BGM paused for game');
  }

  /**
   * 从游戏返回时恢复背景音乐
   */
  public async resumeFromGame(): Promise<void> {
    if (!this.initialized || !this.avPlayer) return;
    if (!this.pausedForGame) return;

    this.pausedForGame = false;
    await this.play();
    hilog.info(DOMAIN, TAG, 'BGM resumed from game');
  }

  /**
   * 更新启用状态
   */
  public async setEnabled(enabled: boolean): Promise<void> {
    if (!this.initialized || !this.avPlayer) return;
    if (enabled) {
      await this.play();
    } else {
      await this.pause();
    }
  }

  /**
   * 更新音量（0-100）
   * 在用户设置值基础上乘以 0.5 衰减系数
   */
  public setVolume(volumePercent: number): void {
    if (!this.avPlayer) return;
    const vol = (volumePercent / 100.0) * 0.25;
    this.avPlayer.setVolume(vol);
    hilog.debug(DOMAIN, TAG, 'BGM volume updated: %{public}d%% (actual: %{public}f)', volumePercent, vol);
  }

  /**
   * 释放资源
   */
  public async release(): Promise<void> {
    if (this.avPlayer) {
      try {
        await this.avPlayer.release();
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'Failed to release AVPlayer: %{public}s', (err as Error).message);
      }
      this.avPlayer = null;
    }
    this.initialized = false;
    this.pausedForGame = false;
  }
}
