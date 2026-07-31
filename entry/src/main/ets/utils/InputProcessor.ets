/**
 * InputProcessor - 输入处理器模块
 *
 * 负责将外部设备（键盘、手柄）的输入事件映射为 NDS 按键或前端动作。
 * 支持可配置的按键映射和手柄映射，以及摇杆轴值到 D-Pad 方向的转换。
 *
 * Requirements: 3.2, 3.3, 3.7, 4.1, 4.2, 4.4
 */

import { KeyMappingEntry, GamepadMappingEntry, InputTarget, FrontendAction, StickAxisMapping, NdsKeyInputTarget, FrontendActionInputTarget } from '../types/InputTypes'

/**
 * 输入处理结果
 */
export interface ProcessResult {
  type: 'nds_key' | 'frontend_action'
  ndsKey?: number
  frontendAction?: FrontendAction
  isDown: boolean
}

/**
 * NDS 按键常量，用于轴值到 D-Pad 方向的映射
 * A=0, B=1, SELECT=2, START=3, RIGHT=4, LEFT=5, UP=6, DOWN=7, R=8, L=9, X=10, Y=11
 */
const NDSKEY_RIGHT: number = 4
const NDSKEY_LEFT: number = 5
const NDSKEY_UP: number = 6
const NDSKEY_DOWN: number = 7

/**
 * InputProcessor 类
 *
 * 处理键盘和手柄输入事件，根据配置的映射关系将输入转换为
 * NDS 按键事件或前端动作。
 */
export class InputProcessor {
  private keyMappings: KeyMappingEntry[] = []
  private gamepadMappings: GamepadMappingEntry[] = []
  private stickMappings: StickAxisMapping[] = []
  private axisDeadZone: number = 0.5

  /** 追踪轴状态以避免重复触发: axisId -> 上次方向 (-1, 0, 1) */
  private axisStates: Map<number, number> = new Map()

  /**
   * 处理键盘按键事件
   *
   * 根据 keyMappings 查找 keyCode 对应的 InputTarget，
   * 返回 ProcessResult 或 null（未找到映射时）。
   *
   * @param keyCode 键盘按键码
   * @param isDown 是否为按下事件
   * @returns ProcessResult 或 null
   */
  processKeyEvent(keyCode: number, isDown: boolean): ProcessResult | null {
    const mapping = this.keyMappings.find((m: KeyMappingEntry) => m.keyCode === keyCode)
    if (!mapping) {
      return null
    }
    return this.createResultFromTarget(mapping.target, isDown)
  }

  /**
   * 处理手柄按键事件
   *
   * 根据 gamepadMappings 查找 buttonCode 对应的 InputTarget，
   * 返回 ProcessResult 或 null（未找到映射时）。
   *
   * @param buttonCode 手柄按键码
   * @param isDown 是否为按下事件
   * @returns ProcessResult 或 null
   */
  processGamepadButton(buttonCode: number, isDown: boolean): ProcessResult | null {
    const mapping = this.gamepadMappings.find((m: GamepadMappingEntry) => m.buttonCode === buttonCode)
    if (!mapping) {
      return null
    }
    return this.createResultFromTarget(mapping.target, isDown)
  }

  /**
   * 处理手柄摇杆轴事件
   *
   * 将轴值根据 deadZone 转换为 D-Pad 方向输入。
   * 追踪轴状态以避免重复触发相同方向的事件。
   *
   * axisId 0 = 水平轴: 正值 -> RIGHT (key 4), 负值 -> LEFT (key 5)
   * axisId 1 = 垂直轴: 正值 -> DOWN (key 7), 负值 -> UP (key 6)
   *
   * @param axisId 轴 ID (0=水平, 1=垂直)
   * @param value 轴值 (-1.0 到 1.0)
   * @returns ProcessResult 数组（可能包含释放旧方向 + 按下新方向）
   */
  processGamepadAxis(axisId: number, value: number): ProcessResult[] {
    const results: ProcessResult[] = []

    // 确定当前方向: -1=负方向, 0=中立, 1=正方向
    let currentDirection: number = 0
    if (value >= this.axisDeadZone) {
      currentDirection = 1
    } else if (value <= -this.axisDeadZone) {
      currentDirection = -1
    }

    // 获取上次方向
    const previousDirection: number = this.axisStates.get(axisId) ?? 0

    // 方向未变化时不触发事件
    if (currentDirection === previousDirection) {
      return results
    }

    // 更新轴状态
    this.axisStates.set(axisId, currentDirection)

    // 查找 stickMappings 中是否有该轴的配置
    const stickMapping = this.stickMappings.find((m: StickAxisMapping) => m.axisId === axisId)

    // 没有映射配置时，不产生任何事件（用户可能已清空该轴的映射）
    if (!stickMapping) {
      return results
    }

    // 获取正/负方向的目标
    const positiveTarget: InputTarget = stickMapping.positiveTarget
    const negativeTarget: InputTarget = stickMapping.negativeTarget

    // 释放旧方向
    if (previousDirection === 1) {
      results.push(this.createResultFromTarget(positiveTarget, false))
    } else if (previousDirection === -1) {
      results.push(this.createResultFromTarget(negativeTarget, false))
    }

    // 按下新方向
    if (currentDirection === 1) {
      results.push(this.createResultFromTarget(positiveTarget, true))
    } else if (currentDirection === -1) {
      results.push(this.createResultFromTarget(negativeTarget, true))
    }

    return results
  }

  /**
   * 更新键盘按键映射配置
   * @param mappings 新的键盘映射配置
   */
  updateKeyMappings(mappings: KeyMappingEntry[]): void {
    this.keyMappings = mappings
  }

  /**
   * 更新手柄按键映射配置
   * @param mappings 新的手柄映射配置
   */
  updateGamepadMappings(mappings: GamepadMappingEntry[]): void {
    this.gamepadMappings = mappings
  }

  /**
   * 更新摇杆轴映射配置
   * @param mappings 新的摇杆映射配置
   */
  updateStickMappings(mappings: StickAxisMapping[]): void {
    this.stickMappings = mappings
  }

  /**
   * 设置摇杆轴死区阈值
   * @param deadZone 死区阈值 (0.0 - 1.0)
   */
  setAxisDeadZone(deadZone: number): void {
    this.axisDeadZone = deadZone
  }

  /**
   * 获取当前轴死区阈值（用于测试）
   */
  getAxisDeadZone(): number {
    return this.axisDeadZone
  }

  /**
   * 重置所有轴状态为中立位置
   * 在手柄断开连接时调用
   */
  resetAxisStates(): void {
    this.axisStates.clear()
  }

  /**
   * 根据 InputTarget 创建 ProcessResult
   */
  private createResultFromTarget(target: InputTarget, isDown: boolean): ProcessResult {
    if (target.type === 'nds_key') {
      return {
        type: 'nds_key',
        ndsKey: target.key,
        isDown: isDown
      }
    } else {
      return {
        type: 'frontend_action',
        frontendAction: target.action,
        isDown: isDown
      }
    }
  }
}
