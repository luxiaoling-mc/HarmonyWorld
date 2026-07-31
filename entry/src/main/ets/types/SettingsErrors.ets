/**
 * melonDS HarmonyOS Port - 设置错误码定义
 *
 * 本文件定义设置系统的错误码枚举和错误处理相关类型。
 *
 * Requirements: 15.1-15.13 (Settings Item components error handling)
 */

import { I18n } from '../utils/I18nManager';

// ============================================================================
// 错误码枚举
// ============================================================================

/**
 * 设置系统错误码枚举
 */
export enum SettingsErrorCode {
  SUCCESS = 0,
  ERR_PREFERENCES_INIT_FAILED = 100,
  ERR_PREFERENCES_READ_FAILED = 101,
  ERR_PREFERENCES_WRITE_FAILED = 102,
  ERR_STORAGE_QUOTA_EXCEEDED = 103,
  ERR_PREFERENCES_FLUSH_FAILED = 104,
  ERR_INVALID_VALUE_TYPE = 200,
  ERR_VALUE_OUT_OF_RANGE = 201,
  ERR_INVALID_FORMAT = 202,
  ERR_UNKNOWN_SETTING_KEY = 203,
  ERR_NICKNAME_TOO_LONG = 204,
  ERR_MESSAGE_TOO_LONG = 205,
  ERR_INVALID_MAC_ADDRESS = 206,
  ERR_VOLUME_OUT_OF_RANGE = 207,
  ERR_REWIND_PERIOD_OUT_OF_RANGE = 208,
  ERR_REWIND_WINDOW_OUT_OF_RANGE = 209,
  ERR_NAPI_CALL_FAILED = 300,
  ERR_NATIVE_REJECTION = 301,
  ERR_SYNC_TIMEOUT = 302,
  ERR_BATCH_SYNC_PARTIAL_FAILED = 303,
  ERR_NATIVE_NOT_INITIALIZED = 304,
  ERR_PERMISSION_DENIED = 400,
  ERR_FILE_NOT_FOUND = 401,
  ERR_INVALID_FILE_FORMAT = 402,
  ERR_EXPORT_FAILED = 403,
  ERR_IMPORT_FAILED = 404,
  ERR_DIRECTORY_NOT_FOUND = 405,
  ERR_DIRECTORY_CREATE_FAILED = 406,
  ERR_BIOS_FILE_MISSING = 407,
  ERR_CHEATS_PARSE_FAILED = 408,
  ERR_INVALID_LAYOUT_FILE = 409,
  ERR_URI_PERMISSION_PERSIST_FAILED = 410
}

// ============================================================================
// 错误接口定义
// ============================================================================

export interface SettingsError {
  code: SettingsErrorCode
  message: string
  key?: string
  value?: boolean | number | string | string[]
  details?: string
}

export type SettingsErrorCallback = (error: SettingsError) => void

export interface SettingsResult<T = void> {
  success: boolean
  error?: SettingsError
  data?: T
}

// ============================================================================
// 错误消息映射 - 使用 Map 替代对象字面量
// ============================================================================

function createErrorKeysMap(): Map<SettingsErrorCode, string> {
  const map = new Map<SettingsErrorCode, string>()
  map.set(SettingsErrorCode.SUCCESS, 'err_success')
  map.set(SettingsErrorCode.ERR_PREFERENCES_INIT_FAILED, 'err_prefs_init')
  map.set(SettingsErrorCode.ERR_PREFERENCES_READ_FAILED, 'err_prefs_read')
  map.set(SettingsErrorCode.ERR_PREFERENCES_WRITE_FAILED, 'err_prefs_write')
  map.set(SettingsErrorCode.ERR_STORAGE_QUOTA_EXCEEDED, 'err_storage_quota')
  map.set(SettingsErrorCode.ERR_PREFERENCES_FLUSH_FAILED, 'err_prefs_flush')
  map.set(SettingsErrorCode.ERR_INVALID_VALUE_TYPE, 'err_invalid_type')
  map.set(SettingsErrorCode.ERR_VALUE_OUT_OF_RANGE, 'err_out_of_range')
  map.set(SettingsErrorCode.ERR_INVALID_FORMAT, 'err_invalid_format')
  map.set(SettingsErrorCode.ERR_UNKNOWN_SETTING_KEY, 'err_unknown_key')
  map.set(SettingsErrorCode.ERR_NICKNAME_TOO_LONG, 'err_nickname_long')
  map.set(SettingsErrorCode.ERR_MESSAGE_TOO_LONG, 'err_message_long')
  map.set(SettingsErrorCode.ERR_INVALID_MAC_ADDRESS, 'err_mac_invalid')
  map.set(SettingsErrorCode.ERR_VOLUME_OUT_OF_RANGE, 'err_volume_range')
  map.set(SettingsErrorCode.ERR_REWIND_PERIOD_OUT_OF_RANGE, 'err_rewind_period_range')
  map.set(SettingsErrorCode.ERR_REWIND_WINDOW_OUT_OF_RANGE, 'err_rewind_window_range')
  map.set(SettingsErrorCode.ERR_NAPI_CALL_FAILED, 'err_napi_call')
  map.set(SettingsErrorCode.ERR_NATIVE_REJECTION, 'err_native_rejection')
  map.set(SettingsErrorCode.ERR_SYNC_TIMEOUT, 'err_sync_timeout')
  map.set(SettingsErrorCode.ERR_BATCH_SYNC_PARTIAL_FAILED, 'err_batch_partial')
  map.set(SettingsErrorCode.ERR_NATIVE_NOT_INITIALIZED, 'err_native_not_init')
  map.set(SettingsErrorCode.ERR_PERMISSION_DENIED, 'err_permission_denied')
  map.set(SettingsErrorCode.ERR_FILE_NOT_FOUND, 'err_file_not_found')
  map.set(SettingsErrorCode.ERR_INVALID_FILE_FORMAT, 'err_file_format')
  map.set(SettingsErrorCode.ERR_EXPORT_FAILED, 'err_export')
  map.set(SettingsErrorCode.ERR_IMPORT_FAILED, 'err_import')
  map.set(SettingsErrorCode.ERR_DIRECTORY_NOT_FOUND, 'err_dir_not_found')
  map.set(SettingsErrorCode.ERR_DIRECTORY_CREATE_FAILED, 'err_dir_create')
  map.set(SettingsErrorCode.ERR_BIOS_FILE_MISSING, 'err_bios_missing')
  map.set(SettingsErrorCode.ERR_CHEATS_PARSE_FAILED, 'err_cheats_parse')
  map.set(SettingsErrorCode.ERR_INVALID_LAYOUT_FILE, 'err_layout_invalid')
  map.set(SettingsErrorCode.ERR_URI_PERMISSION_PERSIST_FAILED, 'err_uri_persist')
  return map
}

const ERROR_KEYS_MAP: Map<SettingsErrorCode, string> = createErrorKeysMap()

export function getErrorMessage(code: SettingsErrorCode): string {
  const key = ERROR_KEYS_MAP.get(code)
  return key !== undefined ? I18n.t(key) : I18n.t('unknown_error')
}

// ============================================================================
// 辅助函数
// ============================================================================

export function createSettingsError(
  code: SettingsErrorCode,
  key?: string,
  value?: boolean | number | string | string[],
  details?: string
): SettingsError {
  const result: SettingsError = {
    code: code,
    message: getErrorMessage(code)
  }
  if (key !== undefined) {
    result.key = key
  }
  if (value !== undefined) {
    result.value = value
  }
  if (details !== undefined) {
    result.details = details
  }
  return result
}

export function createSuccessResult<T>(data?: T): SettingsResult<T> {
  const result: SettingsResult<T> = {
    success: true
  }
  if (data !== undefined) {
    result.data = data
  }
  return result
}

export function createErrorResult<T>(
  code: SettingsErrorCode,
  key?: string,
  value?: boolean | number | string | string[],
  details?: string
): SettingsResult<T> {
  const result: SettingsResult<T> = {
    success: false,
    error: createSettingsError(code, key, value, details)
  }
  return result
}

export function isStorageError(code: SettingsErrorCode): boolean {
  return code >= 100 && code < 200
}

export function isValidationError(code: SettingsErrorCode): boolean {
  return code >= 200 && code < 300
}

export function isSyncError(code: SettingsErrorCode): boolean {
  return code >= 300 && code < 400
}

export function isFileOperationError(code: SettingsErrorCode): boolean {
  return code >= 400 && code < 500
}

export function getErrorDisplayMessage(error: SettingsError): string {
  let message = error.message
  if (error.key !== undefined) {
    message += I18n.tf1('setting_key_fmt', 'key', error.key)
  }
  if (error.details !== undefined) {
    message += `: ${error.details}`
  }
  return message
}
