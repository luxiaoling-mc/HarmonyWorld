/**
 * 文件管理器辅助工具
 *
 * 注意：根据鸿蒙官方文档研究，系统没有提供直接打开文件管理器到指定目录的标准 API。
 * 官方推荐使用 DocumentViewPicker 来浏览和选择文件/目录。
 *
 * 由于 ACTION_VIEW_DATA 会被第三方应用（如 WPS）拦截，本工具类直接使用
 * DocumentViewPicker 作为打开目录的方式。
 *
 * 参考文档：
 * - @ohos.file.picker (选择器)
 */
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { picker } from '@kit.CoreFileKit';
import { I18n } from './I18nManager';

const TAG = '[FileManagerHelper]';

/**
 * 打开目录结果
 */
export interface OpenFolderResult {
  success: boolean;
  message: string;
  /** 用户选择的文件 URI（如果有） */
  selectedUri?: string;
}

/**
 * 文件管理器辅助类
 */
export class FileManagerHelper {
  private static instance: FileManagerHelper | null = null;

  private constructor() {}

  public static getInstance(): FileManagerHelper {
    if (!FileManagerHelper.instance) {
      FileManagerHelper.instance = new FileManagerHelper();
    }
    return FileManagerHelper.instance;
  }

  /**
   * 使用 DocumentViewPicker 打开指定目录
   *
   * 由于鸿蒙系统没有提供标准的"打开文件夹到系统文件管理器"API，
   * 且 ACTION_VIEW_DATA 会被第三方应用拦截，本方法直接使用
   * DocumentViewPicker 打开目录，这是官方推荐的方式。
   *
   * @param context UIAbilityContext 上下文
   * @param dirUri 目录的 URI 路径（格式：file://path/to/directory）
   * @param fileSuffixFilters 可选的文件后缀过滤列表，不传则显示所有文件
   * @returns 打开结果，如果用户选择了文件，selectedUri 会包含选中的文件 URI
   */
  public async openFolder(context: common.UIAbilityContext, dirUri: string,
    fileSuffixFilters?: string[]): Promise<OpenFolderResult> {
    if (!context) {
      console.error(`${TAG} Context is null`);
      return {
        success: false,
        message: I18n.t('context_not_init')
      };
    }

    if (!dirUri) {
      console.error(`${TAG} Directory URI is empty`);
      return {
        success: false,
        message: I18n.t('dir_path_empty')
      };
    }

    // 确保 URI 格式正确
    const formattedUri = this.formatUri(dirUri);
    console.info(`${TAG} Opening folder with DocumentViewPicker: ${formattedUri}`);

    try {
      const documentPicker = new picker.DocumentViewPicker(context);
      const documentSelectOptions = new picker.DocumentSelectOptions();

      // 设置默认打开的目录
      documentSelectOptions.defaultFilePathUri = formattedUri;
      // 设置文件过滤（有传入则使用，否则不过滤）
      if (fileSuffixFilters && fileSuffixFilters.length > 0) {
        documentSelectOptions.fileSuffixFilters = fileSuffixFilters;
      }

      const result = await documentPicker.select(documentSelectOptions);
      console.info(`${TAG} DocumentViewPicker result: ${result.length} files selected`);

      if (result && result.length > 0) {
        return {
          success: true,
          message: I18n.t('user_selected_file'),
          selectedUri: result[0]
        };
      }

      return {
        success: true,
        message: I18n.t('dir_opened')
      };
    } catch (error) {
      const bizError = error as BusinessError;
      console.error(`${TAG} Failed to open DocumentViewPicker: ${bizError.message}, code: ${bizError.code}`);

      return {
        success: false,
        message: I18n.tf1('open_dir_failed_fmt', 'error', bizError.message)
      };
    }
  }

  /**
   * 使用系统文件管理器打开指定路径的目录
   *
   * @param context UIAbilityContext 上下文
   * @param dirPath 目录的文件系统路径
   * @returns 打开结果
   */
  public async openFolderByPath(context: common.UIAbilityContext, dirPath: string): Promise<OpenFolderResult> {
    if (!dirPath) {
      return {
        success: false,
        message: I18n.t('dir_path_empty')
      };
    }

    // 将文件系统路径转换为 URI 格式
    const uri = `file://${dirPath}`;
    return this.openFolder(context, uri);
  }

  /**
   * 格式化目录 URI
   * 确保 URI 以 file:// 开头，并且以 / 结尾（表示目录）
   */
  private formatUri(uri: string): string {
    let formattedUri = uri;

    // 确保以 file:// 开头
    if (!formattedUri.startsWith('file://')) {
      if (formattedUri.startsWith('/')) {
        formattedUri = `file://${formattedUri}`;
      }
    }

    // 确保目录 URI 以 / 结尾，这样系统才能识别为目录而非文件
    if (!formattedUri.endsWith('/')) {
      formattedUri = formattedUri + '/';
    }

    return formattedUri;
  }
}
