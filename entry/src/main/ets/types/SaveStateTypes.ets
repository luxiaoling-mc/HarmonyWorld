/**
 * 存档槽位类型定义
 *
 * 定义存档系统所需的接口，包括存档槽位信息和存档操作结果。
 *
 * Requirements: 6.1, 6.2
 */

/** 存档槽位信息 */
export interface SaveStateSlot {
  index: number            // 槽位索引 0-99
  exists: boolean          // 是否有存档
  timestamp?: number       // 存档时间戳（毫秒）
  screenshotPath?: string  // 截图文件路径 (.bmp)
  fileSize?: number        // 存档文件大小（字节）
}

/** 存档操作结果 */
export interface SaveStateResult {
  success: boolean
  slot: number
  errorMessage?: string
}
