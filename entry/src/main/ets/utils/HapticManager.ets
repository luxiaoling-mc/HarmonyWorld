/**
 * melonDS HarmonyOS Port - 按键震动管理器
 *
 * 全局单例，为所有 UI 点击和游戏虚拟按键提供统一的震动反馈。
 * 参考 PPSSPP 鸿蒙版的 vibrator 实现。
 *
 * 使用方式: HapticManager.getInstance().trigger()
 * 需要在 module.json5 中声明 ohos.permission.VIBRATE 权限。
 */

import { vibrator } from '@kit.SensorServiceKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SettingsManager } from './SettingsManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_Haptic';

export class HapticManager {
  private static instance: HapticManager | null = null;
  private settingsManager: SettingsManager = SettingsManager.getInstance();

  private constructor() {}

  public static getInstance(): HapticManager {
    if (!HapticManager.instance) {
      HapticManager.instance = new HapticManager();
    }
    return HapticManager.instance;
  }

  /**
   * 触发震动反馈
   *
   * 读取 input_haptic_enabled 和 input_haptic_strength 设置，
   * 将强度 (1-100) 映射为震动时长 (5-50ms)。
   */
  public trigger(): void {
    const enabled = this.settingsManager.getSync<boolean>('input_haptic_enabled', true);
    if (!enabled) return;

    try {
      const strength = this.settingsManager.getSync<number>('input_haptic_strength', 70);
      const duration = Math.round(5 + (strength / 100) * 45);
      vibrator.startVibration({
        type: 'time',
        duration: duration
      }, {
        id: 0,
        usage: 'touch'
      }).catch((err: Error) => {
        hilog.debug(DOMAIN, TAG, 'Vibration failed: %{public}s', err.message);
      });
    } catch (err) {
      hilog.debug(DOMAIN, TAG, 'Vibration error: %{public}s', (err as Error).message);
    }
  }
}
