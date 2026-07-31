/**
 * melonDS HarmonyOS Port - 按键音效管理器
 *
 * 使用 SoundPool 播放 UI 按键音效，贴近 NDS 硬件风格。
 * 支持音效开关和音量控制。
 */

import { media } from '@kit.MediaKit';
import { audio } from '@kit.AudioKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SettingsManager } from './SettingsManager';
import { HapticManager } from './HapticManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_SFX';

/** 音效类型枚举 */
export enum SoundEffect {
  /** 操作成功 / 确定按钮 */
  CONFIRM = 'confirm',
  /** 返回 / 关闭 */
  BACK = 'back',
  /** Tab 切换 / 多选项选择 */
  SELECT = 'select',
  /** 开关开启 */
  TOGGLE_ON = 'toggle_on',
  /** 开关关闭 */
  TOGGLE_OFF = 'toggle_off',
  /** 普通点击 */
  DECIDE = 'decide',
  /** 焦点切换 */
  FOCUS = 'focus',
  /** 操作失败 */
  FAIL = 'fail',
}

/** 音效文件映射 — NDS 风格 mp3 资源 */
const SFX_FILES: Record<string, string> = {
  [SoundEffect.CONFIRM]: 'assets/audio/confirm.mp3',
  [SoundEffect.BACK]: 'assets/audio/back.mp3',
  [SoundEffect.SELECT]: 'assets/audio/select.mp3',
  [SoundEffect.TOGGLE_ON]: 'assets/audio/on.mp3',
  [SoundEffect.TOGGLE_OFF]: 'assets/audio/off.mp3',
  [SoundEffect.DECIDE]: 'assets/audio/decide.mp3',
  [SoundEffect.FOCUS]: 'assets/audio/scroll.mp3',
  [SoundEffect.FAIL]: 'assets/audio/fail.mp3',
};


export class SoundEffectManager {
  private static instance: SoundEffectManager | null = null;
  private soundPool: media.SoundPool | null = null;
  private soundIds: Map<string, number> = new Map();
  private initialized: boolean = false;
  private initializing: boolean = false;
  private settingsManager: SettingsManager = SettingsManager.getInstance();

  private constructor() {}

  public static getInstance(): SoundEffectManager {
    if (!SoundEffectManager.instance) {
      SoundEffectManager.instance = new SoundEffectManager();
    }
    return SoundEffectManager.instance;
  }

  /**
   * 初始化 SoundPool 并预加载所有音效
   * 需要在 context 可用后调用（如 aboutToAppear）
   */
  public async initialize(context: Context): Promise<void> {
    if (this.initialized || this.initializing) return;
    this.initializing = true;

    try {
      const audioRendererInfo: audio.AudioRendererInfo = {
        usage: audio.StreamUsage.STREAM_USAGE_GAME,
        rendererFlags: 0
      };

      this.soundPool = await media.createSoundPool(8, audioRendererInfo);

      const resourceManager = context.resourceManager;
      const keys = Object.keys(SFX_FILES);
      for (let i = 0; i < keys.length; i++) {
        const key = keys[i];
        const fileName = SFX_FILES[key];
        try {
          const fd = await resourceManager.getRawFd(fileName);
          const soundId = await this.soundPool.load(fd.fd, fd.offset, fd.length);
          this.soundIds.set(key, soundId);
          hilog.debug(DOMAIN, TAG, 'Loaded SFX: %{public}s -> id %{public}d', key, soundId);
        } catch (err) {
          hilog.warn(DOMAIN, TAG, 'Failed to load SFX %{public}s: %{public}s', key, (err as Error).message);
        }
      }

      this.initialized = true;
      hilog.info(DOMAIN, TAG, 'SoundEffectManager initialized, %{public}d sounds loaded', this.soundIds.size);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize SoundPool: %{public}s', (err as Error).message);
    } finally {
      this.initializing = false;
    }
  }

  /**
   * 播放指定音效
   */
  public play(effect: SoundEffect): void {
    // 触发按键震动反馈
    HapticManager.getInstance().trigger();

    if (!this.initialized || !this.soundPool) return;

    const enabled = this.settingsManager.getSync<boolean>('sfx_enabled', true);
    if (!enabled) return;

    const soundId = this.soundIds.get(effect);
    if (soundId === undefined) return;

    const volumePercent = this.settingsManager.getSync<number>('sfx_volume', 30);
    const volume = volumePercent / 100.0;

    const playParams: media.PlayParameters = {
      loop: 0,
      rate: audio.AudioRendererRate.RENDER_RATE_NORMAL,
      leftVolume: volume,
      rightVolume: volume,
      priority: 0
    };

    this.soundPool.play(soundId, playParams).catch((err: Error) => {
      hilog.warn(DOMAIN, TAG, 'Failed to play SFX %{public}s: %{public}s', effect, err.message);
    });
  }

  /** 释放资源 */
  public async release(): Promise<void> {
    if (this.soundPool) {
      try {
        await this.soundPool.release();
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'Failed to release SoundPool: %{public}s', (err as Error).message);
      }
      this.soundPool = null;
    }
    this.soundIds.clear();
    this.initialized = false;
  }
}