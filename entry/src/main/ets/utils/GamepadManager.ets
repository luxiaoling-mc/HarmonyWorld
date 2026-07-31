/**
 * GamepadManager - 手柄管理模块
 *
 * 封装 Game Controller Kit 的手柄管理逻辑，通过 MelonDSNative NAPI 接口
 * 注册手柄事件回调，将按键和轴事件传递给 InputProcessor 处理，
 * 并管理手柄连接状态以通知 GameView 更新虚拟按键可见性。
 *
 * Requirements: 3.1, 3.2, 3.3, 3.5, 3.6
 */

import { hilog } from '@kit.PerformanceAnalysisKit'
import { MelonDSNative, NDSKey } from '../types/MelonDSNative'
import { FrontendAction } from '../types/InputTypes'
import { InputProcessor, ProcessResult } from './InputProcessor'

const TAG: string = 'GamepadManager'
const DOMAIN: number = 0x0000

/**
 * GamepadManager 类
 *
 * 管理手柄的连接监听、按键/轴事件分发和连接状态。
 * 接收 InputProcessor 实例处理输入映射，通过回调将结果传递给 GameView。
 */
export class GamepadManager {
  private connected: boolean = false
  private inputProcessor: InputProcessor
  private onNdsKeyEvent: (key: NDSKey, isDown: boolean) => void
  private onFrontendActionEvent: (action: FrontendAction) => void
  private onConnectionChanged: (connected: boolean) => void

  constructor(
    inputProcessor: InputProcessor,
    onNdsKeyEvent: (key: NDSKey, isDown: boolean) => void,
    onFrontendActionEvent: (action: FrontendAction) => void,
    onConnectionChanged: (connected: boolean) => void
  ) {
    this.inputProcessor = inputProcessor
    this.onNdsKeyEvent = onNdsKeyEvent
    this.onFrontendActionEvent = onFrontendActionEvent
    this.onConnectionChanged = onConnectionChanged
  }

  /**
   * 手柄是否已连接
   */
  get isConnected(): boolean {
    return this.connected
  }

  /**
   * 开始监听手柄事件
   *
   * 调用 MelonDSNative.registerGamepadCallbacks 注册三个回调：
   * - onButton: 手柄按键事件
   * - onAxis: 手柄轴事件
   * - onConnection: 手柄连接/断开事件
   */
  startListening(): void {
    const success = MelonDSNative.registerGamepadCallbacks(
      (buttonCode: number, isDown: boolean): void => {
        this.handleButtonEvent(buttonCode, isDown)
      },
      (axisId: number, value: number): void => {
        this.handleAxisEvent(axisId, value)
      },
      (connected: boolean): void => {
        this.handleConnectionEvent(connected)
      }
    )

    if (success) {
      hilog.info(DOMAIN, TAG, 'Gamepad callbacks registered successfully')
    } else {
      hilog.error(DOMAIN, TAG, 'Failed to register gamepad callbacks')
    }
  }

  /**
   * 停止监听手柄事件
   */
  stopListening(): void {
    MelonDSNative.unregisterGamepadCallbacks()
    this.inputProcessor.resetAxisStates()
    hilog.info(DOMAIN, TAG, 'Gamepad callbacks unregistered')
  }

  /**
   * 处理手柄按键事件
   */
  private handleButtonEvent(buttonCode: number, isDown: boolean): void {
    const result: ProcessResult | null = this.inputProcessor.processGamepadButton(buttonCode, isDown)
    if (result) {
      this.dispatchResult(result)
    }
  }

  /**
   * 处理手柄轴事件
   *
   * D-Pad HAT 轴 (axisId 15/16) 特殊处理：
   * 部分手柄的 D-Pad 同时通过按键回调 (buttonCode 2012-2015) 和 HAT 轴回调报告。
   * 为保证用户清空"方向键"手柄绑定后 HAT 轴也不再生效，
   * 将 HAT 轴事件转换为等效的 D-Pad buttonCode，走 processGamepadButton 逻辑。
   */
  private handleAxisEvent(axisId: number, value: number): void {
    // D-Pad HAT 轴 → 转换为 D-Pad 按键事件，与 gamepadMappings 联动
    if (axisId === 15 || axisId === 16) {
      this.handleHatAxisAsButton(axisId, value)
      return
    }
    const results: ProcessResult[] = this.inputProcessor.processGamepadAxis(axisId, value)
    for (const result of results) {
      this.dispatchResult(result)
    }
  }

  /** HAT 轴状态追踪: axisId -> 上次方向 (-1, 0, 1) */
  private hatAxisStates: Map<number, number> = new Map()

  /**
   * 将 D-Pad HAT 轴事件转换为 D-Pad 按键事件
   *
   * HAT_X (15): 正值=Right(2015), 负值=Left(2014)
   * HAT_Y (16): 正值=Down(2013), 负值=Up(2012)
   */
  private handleHatAxisAsButton(axisId: number, value: number): void {
    const deadZone = 0.5
    let currentDirection: number = 0
    if (value >= deadZone) {
      currentDirection = 1
    } else if (value <= -deadZone) {
      currentDirection = -1
    }

    const previousDirection: number = this.hatAxisStates.get(axisId) ?? 0
    if (currentDirection === previousDirection) {
      return
    }
    this.hatAxisStates.set(axisId, currentDirection)

    // 确定正/负方向对应的 D-Pad buttonCode
    let positiveButtonCode: number
    let negativeButtonCode: number
    if (axisId === 15) {
      // HAT_X: 正=Right(2015), 负=Left(2014)
      positiveButtonCode = 2015
      negativeButtonCode = 2014
    } else {
      // HAT_Y: 正=Down(2013), 负=Up(2012)
      positiveButtonCode = 2013
      negativeButtonCode = 2012
    }

    // 释放旧方向
    if (previousDirection === 1) {
      this.handleButtonEvent(positiveButtonCode, false)
    } else if (previousDirection === -1) {
      this.handleButtonEvent(negativeButtonCode, false)
    }

    // 按下新方向
    if (currentDirection === 1) {
      this.handleButtonEvent(positiveButtonCode, true)
    } else if (currentDirection === -1) {
      this.handleButtonEvent(negativeButtonCode, true)
    }
  }

  /**
   * 处理手柄连接/断开事件
   */
  private handleConnectionEvent(connected: boolean): void {
    this.connected = connected
    hilog.info(DOMAIN, TAG, `Gamepad ${connected ? 'connected' : 'disconnected'}`)

    if (!connected) {
      this.inputProcessor.resetAxisStates()
      this.hatAxisStates.clear()
    }

    this.onConnectionChanged(connected)
  }

  /**
   * 分发处理结果到对应的回调
   */
  private dispatchResult(result: ProcessResult): void {
    if (result.type === 'nds_key' && result.ndsKey !== undefined) {
      this.onNdsKeyEvent(result.ndsKey as NDSKey, result.isDown)
    } else if (result.type === 'frontend_action' && result.frontendAction !== undefined) {
      if (result.isDown) {
        this.onFrontendActionEvent(result.frontendAction)
      }
    }
  }
}
