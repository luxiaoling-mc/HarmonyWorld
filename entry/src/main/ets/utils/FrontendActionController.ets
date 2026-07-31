/**
 * FrontendActionController - 前端动作控制器
 *
 * 处理模拟器前端动作的执行，包括暂停、快进、重置、交换屏幕、
 * 快速存档/加载、切换虚拟按键等操作。
 *
 * 使用 getter/setter 回调模式与 ArkUI @State 交互，
 * 因为 @State 属性无法通过引用传递。
 *
 * Requirements: 9.1, 9.2, 9.3, 9.4, 9.5
 */

import { FrontendAction } from '../types/InputTypes'

/**
 * GameView 状态引用接口
 *
 * 使用 getter/setter 回调模式访问 GameView 的 @State 属性，
 * 因为 ArkUI @State 不支持按引用传递。
 */
export interface GameViewStateRef {
  getIsPaused(): boolean
  setIsPaused(value: boolean): void
  getIsFastForwardEnabled(): boolean
  setIsFastForwardEnabled(value: boolean): void
  getIsSoftInputVisible(): boolean
  setIsSoftInputVisible(value: boolean): void
  getAreScreensSwapped(): boolean
  setAreScreensSwapped(value: boolean): void
}

export class CallbackGameViewStateRef implements GameViewStateRef {
  private getIsPausedFn: () => boolean
  private setIsPausedFn: (value: boolean) => void
  private getIsFastForwardEnabledFn: () => boolean
  private setIsFastForwardEnabledFn: (value: boolean) => void
  private getIsSoftInputVisibleFn: () => boolean
  private setIsSoftInputVisibleFn: (value: boolean) => void
  private getAreScreensSwappedFn: () => boolean
  private setAreScreensSwappedFn: (value: boolean) => void

  constructor(
    getIsPausedFn: () => boolean,
    setIsPausedFn: (value: boolean) => void,
    getIsFastForwardEnabledFn: () => boolean,
    setIsFastForwardEnabledFn: (value: boolean) => void,
    getIsSoftInputVisibleFn: () => boolean,
    setIsSoftInputVisibleFn: (value: boolean) => void,
    getAreScreensSwappedFn: () => boolean,
    setAreScreensSwappedFn: (value: boolean) => void
  ) {
    this.getIsPausedFn = getIsPausedFn
    this.setIsPausedFn = setIsPausedFn
    this.getIsFastForwardEnabledFn = getIsFastForwardEnabledFn
    this.setIsFastForwardEnabledFn = setIsFastForwardEnabledFn
    this.getIsSoftInputVisibleFn = getIsSoftInputVisibleFn
    this.setIsSoftInputVisibleFn = setIsSoftInputVisibleFn
    this.getAreScreensSwappedFn = getAreScreensSwappedFn
    this.setAreScreensSwappedFn = setAreScreensSwappedFn
  }

  getIsPaused(): boolean {
    return this.getIsPausedFn()
  }

  setIsPaused(value: boolean): void {
    this.setIsPausedFn(value)
  }

  getIsFastForwardEnabled(): boolean {
    return this.getIsFastForwardEnabledFn()
  }

  setIsFastForwardEnabled(value: boolean): void {
    this.setIsFastForwardEnabledFn(value)
  }

  getIsSoftInputVisible(): boolean {
    return this.getIsSoftInputVisibleFn()
  }

  setIsSoftInputVisible(value: boolean): void {
    this.setIsSoftInputVisibleFn(value)
  }

  getAreScreensSwapped(): boolean {
    return this.getAreScreensSwappedFn()
  }

  setAreScreensSwapped(value: boolean): void {
    this.setAreScreensSwappedFn(value)
  }
}

/**
 * 前端动作控制器
 *
 * 根据 FrontendAction 类型执行对应操作并更新 GameView 状态。
 * 切换类动作（FAST_FORWARD、SWAP_SCREENS、TOGGLE_SOFT_INPUT）会翻转对应状态。
 * PAUSE 动作将 isPaused 设为 true。
 * RESET 动作将 isPaused 设为 false（重置后恢复运行）。
 * QUICK_SAVE 和 QUICK_LOAD 由调用方处理实际存档/加载逻辑。
 */
export class FrontendActionController {
  private gameViewState: GameViewStateRef

  constructor(gameViewState: GameViewStateRef) {
    this.gameViewState = gameViewState
  }

  /**
   * 执行前端动作
   *
   * @param action 要执行的前端动作
   */
  execute(action: FrontendAction): void {
    switch (action) {
      case FrontendAction.PAUSE:
        this.gameViewState.setIsPaused(true)
        break

      case FrontendAction.FAST_FORWARD:
        this.gameViewState.setIsFastForwardEnabled(!this.gameViewState.getIsFastForwardEnabled())
        break

      case FrontendAction.RESET:
        this.gameViewState.setIsPaused(false)
        break

      case FrontendAction.SWAP_SCREENS:
        this.gameViewState.setAreScreensSwapped(!this.gameViewState.getAreScreensSwapped())
        break

      case FrontendAction.QUICK_SAVE:
        // Actual save logic handled by caller (GameView)
        break

      case FrontendAction.QUICK_LOAD:
        // Actual load logic handled by caller (GameView)
        break

      case FrontendAction.TOGGLE_SOFT_INPUT:
        this.gameViewState.setIsSoftInputVisible(!this.gameViewState.getIsSoftInputVisible())
        break

      default:
        break
    }
  }
}
