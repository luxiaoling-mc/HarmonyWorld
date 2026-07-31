/**
 * NDS ROM 解析器
 * 从 ROM 文件读取元数据：游戏标题、游戏 ID、区域、图标等
 * 参考 Android 版 RomProcessor.kt 实现
 */
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { buffer } from '@kit.ArkTS';
import { I18n } from './I18nManager';

const TAG = '[RomParser]';

/**
 * ROM 元数据接口
 */
export interface RomMetadata {
  gameTitle: string;      // 游戏短标题 (12 字节，来自 header)
  gameCode: string;       // 游戏 ID (4 字节，如 AMCE)
  makerCode: string;      // 制造商代码 (2 字节)
  region: RomRegion;      // 区域/国家
  gameName: string;       // 完整游戏名称 (来自 banner)
  developer: string;      // 开发商名称
  isDsiWareTitle: boolean; // 是否为 DSiWare 游戏
  iconPixels: Uint8Array | null;  // 32x32 RGBA 图标像素数据
}

/**
 * ROM 区域枚举
 */
export enum RomRegion {
  JAPAN = 'J',
  USA = 'E',
  EUROPE = 'P',
  GERMANY = 'D',
  FRANCE = 'F',
  ITALY = 'I',
  SPAIN = 'S',
  KOREA = 'K',
  CHINA = 'C',
  AUSTRALIA = 'U',
  UNKNOWN = '?'
}

/**
 * 区域信息
 */
export interface RegionInfo {
  code: RomRegion;
  name: string;
  flag: string;  // emoji 国旗
}

/**
 * 获取区域信息
 */
export function getRegionInfo(region: RomRegion): RegionInfo {
  switch (region) {
    case RomRegion.JAPAN:
      return { code: region, name: I18n.t('region_japan'), flag: '🇯🇵' };
    case RomRegion.USA:
      return { code: region, name: I18n.t('region_usa'), flag: '🇺🇸' };
    case RomRegion.EUROPE:
      return { code: region, name: I18n.t('region_europe'), flag: '🇪🇺' };
    case RomRegion.GERMANY:
      return { code: region, name: I18n.t('region_germany'), flag: '🇩🇪' };
    case RomRegion.FRANCE:
      return { code: region, name: I18n.t('region_france'), flag: '🇫🇷' };
    case RomRegion.ITALY:
      return { code: region, name: I18n.t('region_italy'), flag: '🇮🇹' };
    case RomRegion.SPAIN:
      return { code: region, name: I18n.t('region_spain'), flag: '🇪🇸' };
    case RomRegion.KOREA:
      return { code: region, name: I18n.t('region_korea'), flag: '🇰🇷' };
    case RomRegion.CHINA:
      return { code: region, name: I18n.t('region_china'), flag: '🇨🇳' };
    case RomRegion.AUSTRALIA:
      return { code: region, name: I18n.t('region_australia'), flag: '🇦🇺' };
    default:
      return { code: region, name: I18n.t('region_unknown'), flag: '🌐' };
  }
}

/**
 * 从游戏代码推断区域
 */
function getRegionFromGameCode(gameCode: string): RomRegion {
  if (gameCode.length < 4) return RomRegion.UNKNOWN;

  const regionChar = gameCode.charAt(3);
  switch (regionChar) {
    case 'J': return RomRegion.JAPAN;
    case 'E': return RomRegion.USA;
    case 'P': return RomRegion.EUROPE;
    case 'D': return RomRegion.GERMANY;
    case 'F': return RomRegion.FRANCE;
    case 'I': return RomRegion.ITALY;
    case 'S': return RomRegion.SPAIN;
    case 'K': return RomRegion.KOREA;
    case 'C': return RomRegion.CHINA;
    case 'U': return RomRegion.AUSTRALIA;
    default: return RomRegion.UNKNOWN;
  }
}

/**
 * 将小端字节数组转换为整数
 */
function bytesToInt(data: Uint8Array, offset: number): number {
  return (data[offset] & 0xFF) |
    ((data[offset + 1] & 0xFF) << 8) |
    ((data[offset + 2] & 0xFF) << 16) |
    ((data[offset + 3] & 0xFF) << 24);
}

/**
 * 解码 UTF-16LE 字符串 (与 Android 版本一致)
 */
function decodeUtf16Le(data: Uint8Array): string {
  const chars: string[] = [];
  for (let i = 0; i < data.length - 1; i += 2) {
    const code = data[i] | (data[i + 1] << 8);
    if (code === 0) continue;  // 跳过 null 字符，与 Android replace("\u0000", "") 一致
    chars.push(String.fromCharCode(code));
  }
  return chars.join('').trim();
}

/**
 * 解码 ASCII 字符串
 */
function decodeAscii(data: Uint8Array, start: number, length: number): string {
  const chars: string[] = [];
  for (let i = 0; i < length; i++) {
    const code = data[start + i];
    if (code === 0) break;
    chars.push(String.fromCharCode(code));
  }
  return chars.join('').trim();
}

/**
 * 将 5 位颜色值扩展到 8 位 (与 Android 版本一致)
 * 使用 (rawColor << 3) + (rawColor >> 2) 的方式进行精确转换
 */
function expand5to8(value: number): number {
  return ((value << 3) | (value >> 2)) & 0xFF;
}

/**
 * 将 NDS 调色板颜色转换为 ARGB (与 Android 版本一致)
 */
function paletteToArgb(palette: Uint16Array): Int32Array {
  const argb = new Int32Array(16);
  for (let i = 0; i < 16; i++) {
    const color = palette[i];
    // NDS 使用 RGB555 格式，使用与 Android 相同的转换方式
    const r = expand5to8((color >> 0) & 0x1F);
    const g = expand5to8((color >> 5) & 0x1F);
    const b = expand5to8((color >> 10) & 0x1F);
    const a = i === 0 ? 0 : 255;  // 索引 0 是透明色
    // ARGB 格式: 0xAARRGGBB
    argb[i] = (a << 24) | (r << 16) | (g << 8) | b;
  }
  return argb;
}

/**
 * 解码 NDS 图标 tile 数据 (与 Android 版本一致)
 */
function decodeIconTiles(tileData: Uint8Array, palette: Int32Array): Uint8Array {
  const image = new Int32Array(32 * 32);

  for (let ty = 0; ty < 4; ty++) {
    for (let tx = 0; tx < 4; tx++) {
      for (let i = 0; i < 32; i++) {
        const data = tileData[(ty * 4 + tx) * 32 + i];
        const first = (data & 0xF0) >> 4;
        const second = data & 0x0F;

        const outputX = tx * 8 + (i % 4) * 2;
        const outputY = ty * 8 + Math.floor(i / 4);
        const finalPos = outputY * 32 + outputX;

        if (second === 0) {
          image[finalPos] = 0;
        } else {
          image[finalPos] = palette[second];
        }

        if (first === 0) {
          image[finalPos + 1] = 0;
        } else {
          image[finalPos + 1] = palette[first];
        }
      }
    }
  }

  // 将 ARGB 转换为 RGBA 字节数组
  const pixels = new Uint8Array(32 * 32 * 4);
  for (let i = 0; i < image.length; i++) {
    const argbColor = image[i];
    pixels[i * 4] = (argbColor >> 16) & 0xFF;     // R
    pixels[i * 4 + 1] = (argbColor >> 8) & 0xFF;  // G
    pixels[i * 4 + 2] = argbColor & 0xFF;         // B
    pixels[i * 4 + 3] = (argbColor >> 24) & 0xFF; // A
  }

  return pixels;
}

/**
 * DSiWare 类别 ID
 */
const DSIWARE_CATEGORY = 0x00030004;

/**
 * ROM 解析器类
 */
export class RomParser {
  /**
   * 解析 ROM 文件获取元数据
   * @param filePath ROM 文件路径
   * @returns ROM 元数据，解析失败返回 null
   */
  static async parseRom(filePath: string): Promise<RomMetadata | null> {
    let file: fileIo.File | null = null;

    try {
      // 打开文件
      file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);

      // 读取 header (前 0x200 字节)
      const headerBuffer = new ArrayBuffer(0x200);
      const headerRead = fileIo.readSync(file.fd, headerBuffer, { offset: 0 });
      if (headerRead < 0x200) {
        console.error(`${TAG} Failed to read ROM header`);
        return null;
      }
      const header = new Uint8Array(headerBuffer);

      // 解析 header
      const gameTitle = decodeAscii(header, 0x00, 12);
      const gameCode = decodeAscii(header, 0x0C, 4);
      const makerCode = decodeAscii(header, 0x10, 2);
      const region = getRegionFromGameCode(gameCode);

      // 检测 DSiWare 游戏 (与 Android 版本一致)
      let isDsiWareTitle = false;
      if (gameCode.length > 0) {
        const cartCategory = gameCode.charAt(0);
        if (cartCategory === 'H' || cartCategory === 'K') {
          // 读取 offset 0x234 处的类别 ID
          const categoryBuffer = new ArrayBuffer(4);
          const categoryRead = fileIo.readSync(file.fd, categoryBuffer, { offset: 0x234 });
          if (categoryRead >= 4) {
            const categoryData = new Uint8Array(categoryBuffer);
            const categoryId = bytesToInt(categoryData, 0);
            isDsiWareTitle = (categoryId >>> 0) === DSIWARE_CATEGORY;
          }
        }
      }

      // 获取 banner 偏移量
      const bannerOffset = bytesToInt(header, 0x68);
      if (bannerOffset === 0) {
        console.warn(`${TAG} No banner in ROM`);
        return {
          gameTitle,
          gameCode,
          makerCode,
          region,
          gameName: gameTitle,
          developer: '',
          isDsiWareTitle,
          iconPixels: null
        };
      }

      // 读取 banner (0xA00 字节)
      const bannerBuffer = new ArrayBuffer(0xA00);
      const bannerRead = fileIo.readSync(file.fd, bannerBuffer, { offset: bannerOffset });
      if (bannerRead < 0x840) {  // 至少需要读取到英文标题
        console.error(`${TAG} Failed to read ROM banner`);
        return {
          gameTitle,
          gameCode,
          makerCode,
          region,
          gameName: gameTitle,
          developer: '',
          isDsiWareTitle,
          iconPixels: null
        };
      }
      const banner = new Uint8Array(bannerBuffer);

      // 解析图标 (offset 0x20, 512 字节 tile 数据)
      const tileData = banner.slice(0x20, 0x20 + 512);

      // 解析调色板 (offset 0x220, 32 字节 = 16 个 16 位颜色)
      const paletteData = new Uint16Array(16);
      for (let i = 0; i < 16; i++) {
        paletteData[i] = banner[0x220 + i * 2] | (banner[0x220 + i * 2 + 1] << 8);
      }
      const palette = paletteToArgb(paletteData);
      const iconPixels = decodeIconTiles(tileData, palette);

      // 解析游戏标题 (英文标题在 offset 0x340, 256 字节 UTF-16LE)
      const titleData = banner.slice(0x340, 0x340 + 256);
      const fullTitle = decodeUtf16Le(titleData);

      // 分离游戏名称和开发商 (与 Android 版本一致)
      // Android: title = titleString.substringBeforeLast('\n').replace("\n", " ")
      // Android: developer = titleString.substringAfterLast('\n')
      const lastNewlineIndex = fullTitle.lastIndexOf('\n');
      let gameName: string;
      let developer: string;
      if (lastNewlineIndex >= 0) {
        gameName = fullTitle.substring(0, lastNewlineIndex).replace(/\n/g, ' ');
        developer = fullTitle.substring(lastNewlineIndex + 1);
      } else {
        gameName = fullTitle;
        developer = '';
      }

      return {
        gameTitle,
        gameCode,
        makerCode,
        region,
        gameName: gameName || gameTitle,
        developer,
        isDsiWareTitle,
        iconPixels
      };
    } catch (err) {
      console.error(`${TAG} Parse ROM failed: ${(err as Error).message}`);
      return null;
    } finally {
      if (file) {
        fileIo.closeSync(file);
      }
    }
  }

  /**
   * 将图标像素数据转换为 PixelMap
   * @param iconPixels 32x32 RGBA 像素数据
   * @returns PixelMap 对象
   */
  static async createIconPixelMap(iconPixels: Uint8Array): Promise<image.PixelMap | null> {
    try {
      const opts: image.InitializationOptions = {
        size: { width: 32, height: 32 },
        srcPixelFormat: image.PixelMapFormat.RGBA_8888,  // 源数据格式为 RGBA
        pixelFormat: image.PixelMapFormat.RGBA_8888,    // 目标格式也为 RGBA
        alphaType: image.AlphaType.UNPREMUL  // 使用非预乘 alpha
      };

      const pixelMap = await image.createPixelMap(iconPixels.buffer as ArrayBuffer, opts);
      return pixelMap;
    } catch (err) {
      console.error(`${TAG} Create PixelMap failed: ${(err as Error).message}`);
      return null;
    }
  }
}
