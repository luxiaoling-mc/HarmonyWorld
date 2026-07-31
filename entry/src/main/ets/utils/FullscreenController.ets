/**
 * melonDS HarmonyOS Port - 全屏控制器
 *
 * 负责管理应用的全屏显示状态。
 * 使用单例模式确保全局唯一实例。
 *
 * Requirements: 1.1, 1.2, 1.5, 1.6, 1.7
 */
import { window } from '@kit.ArkUI';

const TAG = '[FullscreenController]';

/**
 * 全屏控制器类
 * 实现单例模式，负责应用全屏显示状态的管理
 */
export class FullscreenController {
  private static instance: FullscreenController | null = null;
  private windowClass: window.Window | null = null;
  private isFullscreen: boolean = false;
  private initialized: boolean = false;

  /**
   * 私有构造函数，防止外部实例化
   */
  private constructor() {}

  /**
   * 获取单例实例
   * @returns FullscreenController 实例
   */
  public static getInstance(): FullscreenController {
    if (!FullscreenController.instance) {
      FullscreenController.instance = new FullscreenController();
    }
    return FullscreenController.instance;
  }

  /**
   * 初始化全屏控制器（在 onWindowStageCreate 中调用）
   * @param windowStage WindowStage 实例
   * @returns Promise<void>
   *
   * Requirements: 1.6, 1.7
   */
  public async init(windowStage: window.WindowStage): Promise<void> {
    if (this.initialized) {
      console.info(`${TAG} Already initialized`);
      return;
    }

    try {
      // Requirements: 1.7 - 使用 window.getMainWindow() 获取窗口实例
      this.windowClass = await windowStage.getMainWindow();
      this.initialized = true;
      console.info(`${TAG} Initialized successfully`);
    } catch (err) {
      // Requirements: 1.5 - 如果全屏模式请求失败，记录错误并继续正常运行
      console.error(`${TAG} Failed to get main window: ${(err as Error).message}`);
      this.windowClass = null;
      this.initialized = true;
    }
  }

  /**
   * 启用全屏模式
   * @returns Promise<boolean> 是否成功启用全屏
   *
   * Requirements: 1.1, 1.2
   */
  public async enableFullscreen(): Promise<boolean> {
    if (!this.windowClass) {
      console.error(`${TAG} Window not initialized, cannot enable fullscreen`);
      return false;
    }

    try {
      // Requirements: 1.1 - 调用 window.setWindowLayoutFullScreen(true)
      await this.windowClass.setWindowLayoutFullScreen(true);
      console.info(`${TAG} setWindowLayoutFullScreen(true) succeeded`);

      // Requirements: 1.2 - 调用 window.setWindowSystemBarEnable([])
      await this.windowClass.setWindowSystemBarEnable([]);
      console.info(`${TAG} setWindowSystemBarEnable([]) succeeded`);

      this.isFullscreen = true;
      console.info(`${TAG} Fullscreen mode enabled`);
      return true;
    } catch (err) {
      // Requirements: 1.5 - 如果全屏模式请求失败，记录错误并继续正常运行
      console.error(`${TAG} Failed to enable fullscreen: ${(err as Error).message}`);
      return false;
    }
  }

  /**
   * 禁用全屏模式
   * @returns Promise<boolean> 是否成功禁用全屏
   */
  public async disableFullscreen(): Promise<boolean> {
    if (!this.windowClass) {
      console.error(`${TAG} Window not initialized, cannot disable fullscreen`);
      return false;
    }

    try {
      // 恢复正常窗口模式
      await this.windowClass.setWindowLayoutFullScreen(false);
      console.info(`${TAG} setWindowLayoutFullScreen(false) succeeded`);

      // 恢复状态栏和导航栏
      await this.windowClass.setWindowSystemBarEnable(['status', 'navigation']);
      console.info(`${TAG} setWindowSystemBarEnable(["status", "navigation"]) succeeded`);

      this.isFullscreen = false;
      console.info(`${TAG} Fullscreen mode disabled`);
      return true;
    } catch (err) {
      console.error(`${TAG} Failed to disable fullscreen: ${(err as Error).message}`);
      return false;
    }
  }

  /**
   * 切换全屏模式
   * @returns Promise<boolean> 切换后的全屏状态
   */
  public async toggleFullscreen(): Promise<boolean> {
    if (this.isFullscreen) {
      await this.disableFullscreen();
    } else {
      await this.enableFullscreen();
    }
    return this.isFullscreen;
  }

  /**
   * 获取当前全屏状态
   * @returns 是否处于全屏模式
   */
  public isFullscreenEnabled(): boolean {
    return this.isFullscreen;
  }

  /**
   * 检查是否已初始化
   * @returns 是否已初始化
   */
  public isInitialized(): boolean {
    return this.initialized;
  }
}
