// utils/BiosValidator.ets
import { fileIo } from '@kit.CoreFileKit';

export enum BiosFileStatus {
  PRESENT = 'present',
  MISSING = 'missing',
  INVALID_SIZE = 'invalid_size'
}

export enum BiosValidationStatus {
  VALID = 'valid',
  INVALID = 'invalid',
  UNSET = 'unset'
}

export interface BiosFileResult {
  fileName: string;
  status: BiosFileStatus;
  expectedSize?: number[];
  actualSize?: number;
}

export interface BiosValidationResult {
  consoleType: 'ds' | 'dsi';
  status: BiosValidationStatus;
  files: BiosFileResult[];
}

export class BiosValidator {
  // DS 所需文件及期望大小
  private static readonly DS_REQUIRED_FILES: Array<[string, number[]]> = [
    ['bios7.bin', [0x4000]],           // 16KB
    ['bios9.bin', [0x1000]],           // 4KB
    ['firmware.bin', [0x20000, 0x40000, 0x80000]]  // 128KB/256KB/512KB
  ];

  // DSi 所需文件（与Android一致，文件名相同，大小不同）
  private static readonly DSI_REQUIRED_FILES: Array<[string, number[]]> = [
    ['bios7.bin', [0x10000]],          // 64KB
    ['bios9.bin', [0x10000]],          // 64KB
    ['firmware.bin', [0x20000, 0x40000, 0x80000]],
    ['nand.bin', []]                    // 大小不固定
  ];

  /**
   * 验证 DS BIOS 目录
   */
  static validateDsDirectory(dirPath: string): BiosValidationResult {
    if (!dirPath) {
      return { consoleType: 'ds', status: BiosValidationStatus.UNSET, files: [] };
    }
    return BiosValidator.validateDirectory('ds', dirPath, BiosValidator.DS_REQUIRED_FILES);
  }

  /**
   * 验证 DSi BIOS 目录
   */
  static validateDsiDirectory(dirPath: string): BiosValidationResult {
    if (!dirPath) {
      return { consoleType: 'dsi', status: BiosValidationStatus.UNSET, files: [] };
    }
    return BiosValidator.validateDirectory('dsi', dirPath, BiosValidator.DSI_REQUIRED_FILES);
  }

  private static validateDirectory(
    consoleType: 'ds' | 'dsi',
    dirPath: string,
    requiredFiles: Array<[string, number[]]>
  ): BiosValidationResult {
    const files: BiosFileResult[] = [];
    let allValid = true;

    for (let i = 0; i < requiredFiles.length; i++) {
      const entry = requiredFiles[i];
      const fileName = entry[0];
      const expectedSizes = entry[1];
      const filePath = dirPath.endsWith('/') ? dirPath + fileName : dirPath + '/' + fileName;
      const result = BiosValidator.checkFile(filePath, fileName, expectedSizes);
      files.push(result);
      if (result.status !== BiosFileStatus.PRESENT) {
        allValid = false;
      }
    }

    return {
      consoleType,
      status: allValid ? BiosValidationStatus.VALID : BiosValidationStatus.INVALID,
      files
    };
  }

  private static checkFile(filePath: string, fileName: string, expectedSizes: number[]): BiosFileResult {
    try {
      const stat = fileIo.statSync(filePath);
      if (!stat.isFile()) {
        return { fileName, status: BiosFileStatus.MISSING };
      }
      // 如果没有指定期望大小，只检查存在性
      if (expectedSizes.length === 0) {
        return { fileName, status: BiosFileStatus.PRESENT, actualSize: stat.size };
      }
      // 检查文件大小
      if (expectedSizes.includes(stat.size)) {
        return { fileName, status: BiosFileStatus.PRESENT, expectedSize: expectedSizes, actualSize: stat.size };
      }
      return { fileName, status: BiosFileStatus.INVALID_SIZE, expectedSize: expectedSizes, actualSize: stat.size };
    } catch {
      return { fileName, status: BiosFileStatus.MISSING };
    }
  }
}
