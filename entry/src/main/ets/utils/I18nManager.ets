/**
 * I18nManager - 国际化管理器
 *
 * 混合方案：底层使用 HarmonyOS 官方 resourceManager 从 string.json 读取翻译，
 * 保持 I18n.t() / I18n.tf1() / I18n.tf2() 接口不变，同时支持用户在 app 内手动切换语言。
 *
 * 资源文件位置：
 *   resources/zh/element/string.json  — 中文
 *   resources/en/element/string.json  — 英文
 *   resources/base/element/string.json — 默认（系统级条目）
 *
 * 通过 getOverrideResourceManager 实现不跟随系统语言、由用户手动选择。
 */

import { preferences } from '@kit.ArkData';
import { resourceManager } from '@kit.LocalizationKit';
import { SettingsManager } from './SettingsManager';

export type AppLanguage = 'zh' | 'en';

type I18nListener = (lang: AppLanguage) => void;

/** 语言代码 → resourceManager locale 限定词 */
const LOCALE_MAP: Record<string, string> = {
  'zh': 'zh_CN',
  'en': 'en_US',
};

class I18nManagerClass {
  private static inst: I18nManagerClass | null = null;
  private currentLang: AppLanguage = 'zh';
  private listeners: I18nListener[] = [];

  /** 基础 resourceManager（来自应用 context） */
  private resMgr: resourceManager.ResourceManager | null = null;
  /** 通过 override 配置指定 locale 的 resourceManager */
  private overrideResMgr: resourceManager.ResourceManager | null = null;

  private constructor() {}

  static getInstance(): I18nManagerClass {
    if (!I18nManagerClass.inst) {
      I18nManagerClass.inst = new I18nManagerClass();
    }
    return I18nManagerClass.inst;
  }

  /**
   * 初始化：传入 context 获取 resourceManager，读取用户语言偏好并创建 override。
   * 在 EntryAbility.onCreate() 中调用。
   *
   * 直接从 Preferences 读取 app_language，不依赖 SettingsManager（因为此时 SM 尚未初始化）。
   */
  async init(context?: Context): Promise<void> {
    let lang: string = 'zh';
    try {
      const prefs = await preferences.getPreferences(context!, 'melonds_settings');
      lang = await prefs.get('app_language', 'zh') as string;
    } catch (_e) {
      // Preferences 读取失败，使用默认值
    }
    this.currentLang = (lang === 'en') ? 'en' : 'zh';

    if (context) {
      this.resMgr = context.resourceManager;
      this.rebuildOverride();
    }
  }

  /**
   * 延迟设置 context（适用于页面组件中补充初始化）
   */
  setContext(context: Context): void {
    if (!this.resMgr) {
      this.resMgr = context.resourceManager;
      this.rebuildOverride();
    }
  }

  getLanguage(): AppLanguage {
    return this.currentLang;
  }

  async setLanguage(lang: AppLanguage): Promise<void> {
    if (this.currentLang === lang) return;
    this.currentLang = lang;
    this.rebuildOverride();
    await SettingsManager.getInstance().set('app_language', lang);
    for (const listener of this.listeners) {
      listener(lang);
    }
  }

  /**
   * 获取翻译字符串。
   * 优先使用 resourceManager，fallback 返回 key 本身。
   */
  t(key: string): string {
    const mgr = this.overrideResMgr ?? this.resMgr;
    if (mgr) {
      try {
        return mgr.getStringByNameSync(key);
      } catch (_e) {
        // key 不存在于 string.json 中，返回 key 本身
        return key;
      }
    }
    // resourceManager 尚未初始化，返回 key
    return key;
  }

  /**
   * 模板格式化（1个参数）：替换翻译字符串中的 ${k1} 占位符。
   * 例如: tf1('slot_save_ok', 'index', 3) → "槽位 3 保存成功"
   */
  tf1(key: string, k1: string, v1: string | number): string {
    let result = this.t(key);
    result = result.replace(`\${${k1}}`, String(v1));
    return result;
  }

  /**
   * 模板格式化（2个参数）：替换翻译字符串中的 ${k1} 和 ${k2} 占位符。
   */
  tf2(key: string, k1: string, v1: string | number, k2: string, v2: string | number): string {
    let result = this.t(key);
    result = result.replace(`\${${k1}}`, String(v1));
    result = result.replace(`\${${k2}}`, String(v2));
    return result;
  }

  /**
   * 模板格式化（3个参数）：替换翻译字符串中的 ${k1}、${k2} 和 ${k3} 占位符。
   */
  tf3(key: string, k1: string, v1: string | number, k2: string, v2: string | number, k3: string, v3: string | number): string {
    let result = this.t(key);
    result = result.replace(`\${${k1}}`, String(v1));
    result = result.replace(`\${${k2}}`, String(v2));
    result = result.replace(`\${${k3}}`, String(v3));
    return result;
  }

  addListener(listener: I18nListener): void {
    this.listeners.push(listener);
  }

  removeListener(listener: I18nListener): void {
    const idx = this.listeners.indexOf(listener);
    if (idx >= 0) this.listeners.splice(idx, 1);
  }

  /**
   * 根据当前语言重建 override resourceManager。
   * 使用官方 getOverrideResourceManager API 指定 locale。
   */
  private rebuildOverride(): void {
    if (!this.resMgr) {
      this.overrideResMgr = null;
      return;
    }
    try {
      const locale = LOCALE_MAP[this.currentLang] ?? 'zh_CN';
      const overrideCfg = this.resMgr.getOverrideConfiguration();
      overrideCfg.locale = locale;
      this.overrideResMgr = this.resMgr.getOverrideResourceManager(overrideCfg);
    } catch (_e) {
      // 如果 override API 不可用，直接使用基础 resMgr
      this.overrideResMgr = null;
    }
  }
}

export const I18n = I18nManagerClass.getInstance();
