/**
 * 持久化 URI 管理器
 * 管理用户选择的外部文件的持久化访问权限
 * 参考 PPSSPP 实现
 */
import { fileShare } from '@kit.CoreFileKit';
import { fileUri } from '@kit.CoreFileKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';

const TAG = '[PersistedUriManager]';
const PREFERENCES_NAME = 'persisted_uris';
const KEY_FILE_URIS = 'file_uris';

export interface PersistedUri {
  uri: string;           // 原始 URI
  path: string;          // 转换后的路径
  displayName: string;   // 显示名称
  addTime: number;       // 添加时间
}

export class PersistedUriManager {
  private static instance: PersistedUriManager | null = null;
  private context: common.UIAbilityContext | null = null;
  private dataPreferences: preferences.Preferences | null = null;
  private fileUris: PersistedUri[] = [];
  private initialized: boolean = false;

  private constructor() {}

  public static getInstance(): PersistedUriManager {
    if (!PersistedUriManager.instance) {
      PersistedUriManager.instance = new PersistedUriManager();
    }
    return PersistedUriManager.instance;
  }

  /**
   * 初始化管理器
   */
  public async init(context: common.UIAbilityContext): Promise<void> {
    if (this.initialized) {
      return;
    }

    this.context = context;

    try {
      this.dataPreferences = await preferences.getPreferences(context, PREFERENCES_NAME);
      await this.loadPersistedUris();
      await this.activateAllPermissions();
      this.initialized = true;
      console.info(`${TAG} Initialized successfully, files: ${this.fileUris.length}`);
    } catch (err) {
      console.error(`${TAG} Init failed: ${(err as Error).message}`);
    }
  }

  /**
   * 检查设备是否支持持久化权限
   */
  public static isSupported(): boolean {
    return canIUse('SystemCapability.FileManagement.AppFileService.FolderAuthorization');
  }

  /**
   * 从存储加载已持久化的 URI
   */
  private async loadPersistedUris(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      const fileJson = await this.dataPreferences.get(KEY_FILE_URIS, '[]') as string;
      this.fileUris = JSON.parse(fileJson) as PersistedUri[];
      console.info(`${TAG} Loaded ${this.fileUris.length} files`);
    } catch (err) {
      console.error(`${TAG} Load failed: ${(err as Error).message}`);
      this.fileUris = [];
    }
  }

  /**
   * 保存 URI 到存储
   */
  private async savePersistedUris(): Promise<void> {
    if (!this.dataPreferences) return;

    try {
      await this.dataPreferences.put(KEY_FILE_URIS, JSON.stringify(this.fileUris));
      await this.dataPreferences.flush();
      console.info(`${TAG} Saved ${this.fileUris.length} files`);
    } catch (err) {
      console.error(`${TAG} Save failed: ${(err as Error).message}`);
    }
  }

  /**
   * 激活所有已保存的权限
   */
  public async activateAllPermissions(): Promise<void> {
    if (!PersistedUriManager.isSupported()) {
      console.warn(`${TAG} Device does not support folder authorization`);
      return;
    }

    if (this.fileUris.length === 0) {
      return;
    }

    const policies: fileShare.PolicyInfo[] = this.fileUris.map((item: PersistedUri): fileShare.PolicyInfo => {
      const policy: fileShare.PolicyInfo = {
        uri: item.uri,
        operationMode: fileShare.OperationMode.READ_MODE,
      };
      return policy;
    });

    try {
      await fileShare.activatePermission(policies);
      console.info(`${TAG} Activated ${policies.length} permissions`);
    } catch (err) {
      const error = err as BusinessError<Array<fileShare.PolicyErrorResult>>;
      console.error(`${TAG} Activate failed: ${error.message}, code: ${error.code}`);

      if (error.code === 13900001 && error.data) {
        for (const result of error.data) {
          console.error(`${TAG} Failed URI: ${result.uri}, reason: ${result.message}`);
          if (result.code === fileShare.PolicyErrorCode.PERMISSION_NOT_PERSISTED) {
            this.removeUri(result.uri);
          }
        }
        await this.savePersistedUris();
      }
    }
  }

  /**
   * 持久化文件权限
   */
  public async persistFilePermission(uri: string): Promise<PersistedUri | null> {
    if (!PersistedUriManager.isSupported()) {
      console.error(`${TAG} Device does not support folder authorization`);
      return null;
    }

    const existing = this.fileUris.find(item => item.uri === uri);
    if (existing) {
      console.info(`${TAG} File already persisted: ${uri}`);
      return existing;
    }

    try {
      const policyInfo: fileShare.PolicyInfo = {
        uri: uri,
        operationMode: fileShare.OperationMode.READ_MODE,
      };

      await fileShare.persistPermission([policyInfo]);
      await fileShare.activatePermission([policyInfo]);

      const path = this.uriToPath(uri);
      const displayName = this.getDisplayName(uri, path);

      const persistedUri: PersistedUri = {
        uri: uri,
        path: path,
        displayName: displayName,
        addTime: Date.now(),
      };

      this.fileUris.push(persistedUri);
      await this.savePersistedUris();

      console.info(`${TAG} File persisted: ${displayName} -> ${path}`);
      return persistedUri;
    } catch (err) {
      const error = err as BusinessError<Array<fileShare.PolicyErrorResult>>;
      console.error(`${TAG} Persist file failed: ${error.message}, code: ${error.code}`);
      return null;
    }
  }

  /**
   * 移除持久化权限
   */
  public async revokePermission(uri: string): Promise<boolean> {
    if (!PersistedUriManager.isSupported()) {
      return false;
    }

    try {
      const policyInfo: fileShare.PolicyInfo = {
        uri: uri,
        operationMode: fileShare.OperationMode.READ_MODE,
      };

      await fileShare.revokePermission([policyInfo]);
      this.removeUri(uri);
      await this.savePersistedUris();

      console.info(`${TAG} Revoked permission: ${uri}`);
      return true;
    } catch (err) {
      console.error(`${TAG} Revoke failed: ${(err as Error).message}`);
      return false;
    }
  }

  /**
   * 从列表中移除 URI
   */
  private removeUri(uri: string): void {
    this.fileUris = this.fileUris.filter(item => item.uri !== uri);
  }

  /**
   * 获取所有持久化的文件
   */
  public getPersistedFiles(): PersistedUri[] {
    return [...this.fileUris];
  }

  /**
   * URI 转换为路径
   */
  private uriToPath(uri: string): string {
    try {
      const fileUriObject = new fileUri.FileUri(uri);
      const path = fileUriObject.path;
      console.info(`${TAG} URI to path: ${uri} -> ${path}`);
      return path;
    } catch (err) {
      console.error(`${TAG} URI to path failed: ${(err as Error).message}`);
      return this.parseUriToPath(uri);
    }
  }

  /**
   * 简单解析 URI 到路径（备用方案）
   */
  private parseUriToPath(uri: string): string {
    if (uri.startsWith('file://docs/')) {
      return '/' + uri.substring('file://docs/'.length);
    }
    if (uri.startsWith('file://')) {
      const parts = uri.substring('file://'.length).split('/');
      if (parts.length > 1) {
        return '/' + parts.slice(1).join('/');
      }
    }
    return uri;
  }

  /**
   * 获取显示名称
   */
  private getDisplayName(uri: string, path: string): string {
    const parts = path.split('/').filter(p => p.length > 0);
    if (parts.length > 0) {
      return parts[parts.length - 1];
    }
    return uri;
  }

  /**
   * 检查 URI 是否已持久化
   */
  public isUriPersisted(uri: string): boolean {
    return this.fileUris.some(item => item.uri === uri);
  }

  /**
   * 获取 URI 对应的路径
   */
  public getPathForUri(uri: string): string | null {
    const file = this.fileUris.find(item => item.uri === uri);
    if (file) return file.path;
    return null;
  }
}
