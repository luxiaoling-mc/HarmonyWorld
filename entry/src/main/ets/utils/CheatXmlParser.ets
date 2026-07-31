/**
 * 金手指 XML 解析器
 *
 * 对齐 Android XmlCheatDatabaseSAXHandler 的解析逻辑。
 * 使用状态机逐行解析标准金手指 XML 格式（DeadSkullzJr 格式）。
 *
 * XML 结构:
 *   <codelist>
 *     <game>
 *       <name>...</name>
 *       <gameid>AMCJ B126A7EF</gameid>
 *       <folder>
 *         <name>...</name>
 *         <cheat>
 *           <name>...</name>
 *           <note>...</note>
 *           <codes>...</codes>
 *         </cheat>
 *       </folder>
 *     </game>
 *   </codelist>
 */

import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_CheatXmlParser';

/** 金手指条目 */
export interface CheatItem {
  name: string;
  description: string;
  codes: string;
  enabled: boolean;
}

/** 金手指文件夹 */
export interface CheatFolder {
  name: string;
  cheats: CheatItem[];
}

/** 单个游戏的金手指数据 */
export interface GameCheats {
  gameName: string;
  gameCode: string;
  checksum: string;
  folders: CheatFolder[];
}

/**
 * 状态机 XML 解析器类，对齐 Android XmlCheatDatabaseSAXHandler。
 * ArkTS 不支持嵌套函数，因此使用类方法替代。
 */
class CheatXmlParserState {
  games: GameCheats[] = [];

  // 状态机标志
  inGame: boolean = false;
  inGameName: boolean = false;
  inGameId: boolean = false;
  inFolder: boolean = false;
  inFolderName: boolean = false;
  inCheat: boolean = false;
  inCheatName: boolean = false;
  inCheatNote: boolean = false;
  inCheatCodes: boolean = false;

  // 当前解析数据
  gameName: string = '';
  gameCode: string = '';
  checksum: string = '';
  folderName: string = '';
  cheatName: string = '';
  cheatNote: string = '';
  cheatCodes: string = '';
  textBuf: string = '';

  currentFolderCheats: CheatItem[] = [];
  currentGameFolders: CheatFolder[] = [];

  isCapturingText(): boolean {
    return this.inGameName || this.inGameId || this.inFolderName
      || this.inCheatName || this.inCheatNote || this.inCheatCodes;
  }

  handleStartTag(tag: string): void {
    if (!this.inGame && tag === 'game') {
      this.inGame = true;
      this.gameName = '';
      this.gameCode = '';
      this.checksum = '';
      this.currentGameFolders = [];
      return;
    }

    if (this.inGame && !this.inGameName && !this.inFolder && tag === 'name') {
      if (this.gameName === '') {
        this.inGameName = true;
        this.textBuf = '';
      }
      return;
    }

    if (this.inGame && !this.inGameId && tag === 'gameid') {
      this.inGameId = true;
      this.textBuf = '';
      return;
    }

    if (this.inGame && !this.inFolder && tag === 'folder') {
      this.inFolder = true;
      this.folderName = '';
      this.currentFolderCheats = [];
      return;
    }

    if (this.inFolder && !this.inFolderName && !this.inCheat && tag === 'name') {
      if (this.folderName === '') {
        this.inFolderName = true;
        this.textBuf = '';
      }
      return;
    }

    if (this.inFolder && !this.inCheat && tag === 'cheat') {
      this.inCheat = true;
      this.cheatName = '';
      this.cheatNote = '';
      this.cheatCodes = '';
      return;
    }

    if (this.inCheat && tag === 'name' && this.cheatName === '') {
      this.inCheatName = true;
      this.textBuf = '';
      return;
    }

    if (this.inCheat && tag === 'note' && this.cheatNote === '') {
      this.inCheatNote = true;
      this.textBuf = '';
      return;
    }

    if (this.inCheat && tag === 'codes' && this.cheatCodes === '') {
      this.inCheatCodes = true;
      this.textBuf = '';
      return;
    }
  }

  handleEndTag(tag: string): void {
    if (this.inGameName && tag === 'name') {
      this.gameName = this.textBuf;
      this.inGameName = false;
      return;
    }

    if (this.inGameId && tag === 'gameid') {
      const parts = this.textBuf.trim().split(/\s+/);
      this.gameCode = parts[0] || '';
      this.checksum = parts[1] || '';
      this.inGameId = false;
      return;
    }

    if (this.inFolderName && tag === 'name') {
      this.folderName = this.textBuf;
      this.inFolderName = false;
      return;
    }

    if (this.inCheatName && tag === 'name') {
      this.cheatName = this.textBuf;
      this.inCheatName = false;
      return;
    }

    if (this.inCheatNote && tag === 'note') {
      const noteStr = this.textBuf.trim();
      if (noteStr.length > 0) {
        this.cheatNote = noteStr;
      }
      this.inCheatNote = false;
      return;
    }

    if (this.inCheatCodes && tag === 'codes') {
      this.cheatCodes = this.textBuf;
      this.inCheatCodes = false;
      return;
    }

    // 对齐 Android: </cheat> 时构建 Cheat 对象
    if (this.inCheat && tag === 'cheat') {
      this.inCheat = false;
      if (this.cheatName && this.cheatCodes) {
        const item: CheatItem = {
          name: this.cheatName,
          description: this.cheatNote,
          codes: this.cheatCodes,
          enabled: false,
        };
        this.currentFolderCheats.push(item);
      }
      this.cheatName = '';
      this.cheatNote = '';
      this.cheatCodes = '';
      return;
    }

    // 对齐 Android: </folder> 时构建 CheatFolder
    if (this.inFolder && tag === 'folder') {
      this.inFolder = false;
      if (this.currentFolderCheats.length > 0) {
        const folder: CheatFolder = {
          name: this.folderName,
          cheats: this.currentFolderCheats.slice(),
        };
        this.currentGameFolders.push(folder);
      }
      this.currentFolderCheats = [];
      this.folderName = '';
      return;
    }

    // 对齐 Android: </game> 时构建 Game
    if (this.inGame && tag === 'game') {
      this.inGame = false;
      if (this.currentGameFolders.length > 0 && this.gameCode) {
        const game: GameCheats = {
          gameName: this.gameName,
          gameCode: this.gameCode,
          checksum: this.checksum,
          folders: this.currentGameFolders.slice(),
        };
        this.games.push(game);
      }
      this.currentGameFolders = [];
      this.gameName = '';
      this.gameCode = '';
      this.checksum = '';
      return;
    }
  }
}

/**
 * 解析金手指 XML 内容，提取所有游戏的金手指数据。
 * 对齐 Android XmlCheatDatabaseSAXHandler 的状态机逻辑。
 */
export function parseCheatXml(xmlContent: string): GameCheats[] {
  const state = new CheatXmlParserState();

  const lines = xmlContent.split(/\r?\n/);

  for (const line of lines) {
    let pos = 0;
    const len = line.length;

    while (pos < len) {
      const tagStart = line.indexOf('<', pos);
      if (tagStart < 0) {
        if (state.isCapturingText()) {
          state.textBuf += line.substring(pos);
        }
        break;
      }

      if (tagStart > pos) {
        if (state.isCapturingText()) {
          state.textBuf += line.substring(pos, tagStart);
        }
      }

      const tagEnd = line.indexOf('>', tagStart);
      if (tagEnd < 0) {
        if (state.isCapturingText()) {
          state.textBuf += line.substring(tagStart);
        }
        break;
      }

      const tagContent = line.substring(tagStart + 1, tagEnd);
      pos = tagEnd + 1;

      if (tagContent.startsWith('/')) {
        const tagName = tagContent.substring(1).trim();
        state.handleEndTag(tagName);
      } else if (!tagContent.startsWith('?') && !tagContent.startsWith('!')) {
        const spaceIdx = tagContent.indexOf(' ');
        const tagName = spaceIdx >= 0 ? tagContent.substring(0, spaceIdx) : tagContent;
        state.handleStartTag(tagName);
      }
    }
  }

  hilog.info(DOMAIN, TAG, 'Parsed %{public}d games from XML', state.games.length);
  return state.games;
}

/**
 * 从 XML 内容中查找匹配指定 gameCode + checksum 的游戏金手指。
 * 用于解析本地导入的完整 cheats.xml。
 */
export function findGameCheats(xmlContent: string, targetGameCode: string, targetChecksum: string): GameCheats | null {
  const allGames = parseCheatXml(xmlContent);
  for (const game of allGames) {
    if (game.gameCode === targetGameCode && game.checksum.toUpperCase() === targetChecksum.toUpperCase()) {
      return game;
    }
  }
  return null;
}
