/**
 * RetroAchievements 游戏哈希计算
 *
 * 对齐 Android: RomProcessor.getRomMetadata() 中的 retroAchievementsHash 计算
 * NDS ROM 哈希算法: MD5(header[0x160] + arm9Bootcode + arm7Bootcode + banner[0xA00])
 *
 * 参考: https://docs.retroachievements.org/developer-docs/game-identification.html
 */

import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { buffer } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import fs from '@ohos.file.fs';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_RAGameHasher';

/**
 * 从 4 字节小端序数组读取 32 位整数
 */
function readU32LE(data: Uint8Array, offset: number): number {
  return (data[offset] & 0xFF) |
    ((data[offset + 1] & 0xFF) << 8) |
    ((data[offset + 2] & 0xFF) << 16) |
    ((data[offset + 3] & 0xFF) << 24);
}

/**
 * 计算 NDS ROM 的 RetroAchievements 哈希
 *
 * 算法 (对齐 Android RomProcessor):
 * 1. 读取 ROM header (0x160 字节)
 * 2. 从 header 解析 arm9 offset/size, arm7 offset/size, banner offset
 * 3. 读取 arm9 bootcode, arm7 bootcode, banner (0xA00 字节)
 * 4. 拼接: header + arm9 + arm7 + banner
 * 5. 计算 MD5 哈希
 *
 * @param romPath ROM 文件的沙箱路径
 * @returns 32 字符小写十六进制 MD5 哈希，失败返回空字符串
 */
export async function computeRAGameHash(romPath: string): Promise<string> {
  let file: fs.File | null = null;
  try {
    file = fs.openSync(romPath, fs.OpenMode.READ_ONLY);

    // 1. 读取 header (0x160 = 352 字节)
    const headerSize = 0x160;
    const headerBuf = new ArrayBuffer(headerSize);
    const headerRead = fs.readSync(file.fd, headerBuf, { offset: 0, length: headerSize });
    if (headerRead < headerSize) {
      hilog.error(DOMAIN, TAG, 'ROM too small for header: %{public}d bytes', headerRead);
      return '';
    }
    const header = new Uint8Array(headerBuf);

    // 2. 解析偏移和大小
    const arm9Offset = readU32LE(header, 0x20);
    const arm9Size = readU32LE(header, 0x2C);
    const arm7Offset = readU32LE(header, 0x30);
    const arm7Size = readU32LE(header, 0x3C);
    const bannerOffset = readU32LE(header, 0x68);
    const bannerSize = 0xA00;

    hilog.info(DOMAIN, TAG,
      'ROM hash params: arm9[0x%{public}s+%{public}d] arm7[0x%{public}s+%{public}d] banner[0x%{public}s]',
      arm9Offset.toString(16), arm9Size,
      arm7Offset.toString(16), arm7Size,
      bannerOffset.toString(16));

    // 3. 读取 arm9 bootcode
    const arm9Buf = new ArrayBuffer(arm9Size);
    fs.readSync(file.fd, arm9Buf, { offset: arm9Offset, length: arm9Size });
    const arm9 = new Uint8Array(arm9Buf);

    // 4. 读取 arm7 bootcode
    const arm7Buf = new ArrayBuffer(arm7Size);
    fs.readSync(file.fd, arm7Buf, { offset: arm7Offset, length: arm7Size });
    const arm7 = new Uint8Array(arm7Buf);

    // 5. 读取 banner
    const bannerBuf = new ArrayBuffer(bannerSize);
    fs.readSync(file.fd, bannerBuf, { offset: bannerOffset, length: bannerSize });
    const banner = new Uint8Array(bannerBuf);

    fs.closeSync(file);
    file = null;

    // 6. 拼接数据
    const totalSize = headerSize + arm9Size + arm7Size + bannerSize;
    const hashData = new Uint8Array(totalSize);
    hashData.set(header, 0);
    hashData.set(arm9, headerSize);
    hashData.set(arm7, headerSize + arm9Size);
    hashData.set(banner, headerSize + arm9Size + arm7Size);

    // 7. 计算 MD5
    const md5 = cryptoFramework.createMd('MD5');
    const dataBlob: cryptoFramework.DataBlob = { data: hashData };
    await md5.update(dataBlob);
    const digestBlob = await md5.digest();

    // 8. 转换为 32 字符小写十六进制
    const digestBytes = digestBlob.data;
    let hex = '';
    for (let i = 0; i < digestBytes.length; i++) {
      hex += digestBytes[i].toString(16).padStart(2, '0');
    }

    hilog.info(DOMAIN, TAG, 'ROM hash computed: %{public}s', hex);
    return hex;
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'Failed to compute ROM hash: %{public}s', (err as Error).message);
    if (file !== null) {
      try {
        fs.closeSync(file);
      } catch (_e) {
        // ignore
      }
    }
    return '';
  }
}
