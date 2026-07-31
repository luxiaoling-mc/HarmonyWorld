/**
 * AchievementListPanel - 成就列表面板
 *
 * 对齐 Android: AchievementListDialog + AchievementList
 * 在暂停菜单中内嵌展示当前游戏的成就列表，按分类分组显示。
 *
 * 分类 (对齐 Android AchievementBucketUiModel.Bucket):
 * - 已解锁 (Unlocked)
 * - 未解锁 (Locked)
 *
 * 每个成就显示: 标题、描述、分值、解锁状态图标
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { RAManager, RALoadState } from '../../utils/RAManager';
import { RAAchievementData } from '../../utils/RAApiClient';
import { I18n } from '../../utils/I18nManager';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import {
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  TEXT_SUCCESS,
  FONT_SIZE_BODY,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  BUTTON_HEIGHT_MD,
  BUTTON_BG_SECONDARY,
  BUTTON_BORDER_RADIUS,
  DIALOG_PADDING,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT, DSI_BUTTON_RADIUS,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_AchievementListPanel';

/** 成就分类 */
enum AchievementBucket {
  UNLOCKED,
  LOCKED,
}

/** 带解锁状态的成就数据 */
interface AchievementItem {
  data: RAAchievementData;
  isUnlocked: boolean;
}

@Component
export struct AchievementListPanel {
  /** 是否处于硬核模式 */
  @Prop isHardcoreMode: boolean = false;

  /** 未登录时点击跳转到成就设置页 */
  onNavigateToSettings: () => void = () => {};

  @State private loadState: string = 'loading'; // 'loading' | 'ready' | 'error' | 'no_game' | 'logged_out'
  @State private gameTitle: string = '';
  @State private achievements: AchievementItem[] = [];
  @State private unlockedCount: number = 0;
  @State private totalCount: number = 0;
  @State private totalPoints: number = 0;
  @State private earnedPoints: number = 0;

  aboutToAppear(): void {
    this.loadAchievements();
  }

  private loadAchievements(): void {
    const raManager = RAManager.getInstance();

    if (!raManager.isAuthenticated()) {
      this.loadState = 'logged_out';
      return;
    }

    const session = raManager.getCurrentSession();
    if (!session || !session.gameData) {
      const state = raManager.getLoadState();
      if (state === RALoadState.GAME_NOT_FOUND) {
        this.loadState = 'no_game';
      } else if (state === RALoadState.ERROR) {
        this.loadState = 'error';
      } else {
        this.loadState = 'no_game';
      }
      return;
    }

    const gameData = session.gameData;
    const unlockedIds = session.unlockedAchievementIds;

    this.gameTitle = gameData.title;

    // 只显示 CORE 成就 (type === 3)，对齐 Android: AchievementSet.Type.CORE
    const coreAchievements = gameData.achievements.filter((a: RAAchievementData) => a.type === 3);

    const items: AchievementItem[] = [];
    let earnedPts = 0;
    let totalPts = 0;
    let unlocked = 0;

    for (const ach of coreAchievements) {
      const isUnlocked = unlockedIds.includes(ach.id);
      const item: AchievementItem = { data: ach, isUnlocked: isUnlocked };
      items.push(item);
      totalPts += ach.points;
      if (isUnlocked) {
        earnedPts += ach.points;
        unlocked++;
      }
    }

    // 排序: 已解锁在后，未解锁在前 (对齐 Android bucket 顺序: Locked → Unlocked)
    items.sort((a: AchievementItem, b: AchievementItem): number => {
      if (a.isUnlocked === b.isUnlocked) return 0;
      return a.isUnlocked ? 1 : -1;
    });

    this.achievements = items;
    this.unlockedCount = unlocked;
    this.totalCount = coreAchievements.length;
    this.totalPoints = totalPts;
    this.earnedPoints = earnedPts;
    this.loadState = 'ready';

    hilog.info(DOMAIN, TAG, 'Loaded %{public}d achievements (%{public}d unlocked)', this.totalCount, this.unlockedCount);
  }

  build() {
    Column() {
      if (this.loadState === 'loading') {
        this.buildLoading()
      } else if (this.loadState === 'ready') {
        this.buildContent()
      } else if (this.loadState === 'logged_out') {
        this.buildLoggedOut()
      } else if (this.loadState === 'no_game') {
        this.buildMessage(I18n.t('ra_game_not_found'))
      } else {
        this.buildError()
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildLoading() {
    Column() {
      LoadingProgress()
        .width(40).height(40)
        .color(TEXT_PRIMARY)
      Text(I18n.t('loading'))
        .fontSize(FONT_SIZE_SETTING_DESC)
        .fontColor(TEXT_SECONDARY)
        .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  buildLoggedOut() {
    Column() {
      Text(CupertinoIcons.rosette)
        .fontFamily('CupertinoIcons')
        .fontSize(40)
        .fontColor(TEXT_DISABLED)
      Text(I18n.t('ra_not_logged_in'))
        .fontSize(FONT_SIZE_BODY)
        .fontColor(TEXT_SECONDARY)
        .margin({ top: 12 })
        .textAlign(TextAlign.Center)

      // 跳转到成就设置页登录
      Text(I18n.t('ra_go_login'))
        .fontSize(FONT_SIZE_SETTING_TITLE)
        .fontWeight(FontWeight.Medium)
        .fontColor(TEXT_PRIMARY)
        .height(BUTTON_HEIGHT_MD)
        .padding({ left: DIALOG_PADDING, right: DIALOG_PADDING })
        .backgroundColor(BUTTON_BG_SECONDARY)
        .borderRadius(DSI_BUTTON_RADIUS)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .margin({ top: 16 })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.onNavigateToSettings();
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(DIALOG_PADDING)
  }

  @Builder
  buildMessage(message: string) {
    Column() {
      Text(CupertinoIcons.rosette)
        .fontFamily('CupertinoIcons')
        .fontSize(40)
        .fontColor(TEXT_DISABLED)
      Text(message)
        .fontSize(FONT_SIZE_BODY)
        .fontColor(TEXT_SECONDARY)
        .margin({ top: 12 })
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(DIALOG_PADDING)
  }

  @Builder
  buildError() {
    Column() {
      Text(I18n.t('ra_load_error'))
        .fontSize(FONT_SIZE_BODY)
        .fontColor(TEXT_SECONDARY)
        .textAlign(TextAlign.Center)

      Text(I18n.t('retry'))
        .fontSize(FONT_SIZE_SETTING_TITLE)
        .fontWeight(FontWeight.Medium)
        .fontColor(TEXT_PRIMARY)
        .height(BUTTON_HEIGHT_MD)
        .padding({ left: DIALOG_PADDING, right: DIALOG_PADDING })
        .backgroundColor(BUTTON_BG_SECONDARY)
        .borderRadius(DSI_BUTTON_RADIUS)
        .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
        .margin({ top: 16 })
        .onClick(() => {
          SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
          this.loadState = 'loading';
          this.loadAchievements();
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(DIALOG_PADDING)
  }

  @Builder
  buildContent() {
    Column() {
      // 标题 + 进度摘要
      Column() {
        Text(I18n.t('achievements'))
          .fontSize(FONT_SIZE_BODY)
          .fontWeight(FontWeight.Bold)
          .fontColor(TEXT_PRIMARY)
          .width('100%')
          .textAlign(TextAlign.Center)

        // 进度条
        Row() {
          Text(`${this.unlockedCount}/${this.totalCount}`)
            .fontSize(FONT_SIZE_MIN)
            .fontColor(TEXT_SECONDARY)

          Progress({ value: this.unlockedCount, total: this.totalCount, type: ProgressType.Linear })
            .layoutWeight(1)
            .height(6)
            .margin({ left: 8, right: 8 })
            .color(TEXT_SUCCESS)
            .backgroundColor(BUTTON_BG_SECONDARY)

          Text(`${this.earnedPoints}/${this.totalPoints} pts`)
            .fontSize(FONT_SIZE_MIN)
            .fontColor(TEXT_SECONDARY)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8 })
        .alignItems(VerticalAlign.Center)

        if (this.isHardcoreMode) {
          Text(I18n.t('ra_hardcore_active'))
            .fontSize(FONT_SIZE_MIN)
            .fontColor('#FF9800')
            .margin({ top: 4 })
        }
      }
      .width('100%')
      .padding({ bottom: 8 })

      // 成就列表
      List() {
        // 未解锁分组标题
        if (this.achievements.some((a: AchievementItem) => !a.isUnlocked)) {
          ListItem() {
            this.buildBucketHeader(I18n.t('ra_locked'), this.totalCount - this.unlockedCount)
          }

          ForEach(
            this.achievements.filter((a: AchievementItem) => !a.isUnlocked),
            (item: AchievementItem) => {
              ListItem() {
                this.buildAchievementItem(item)
              }
            },
            (item: AchievementItem) => `locked_${item.data.id}`
          )
        }

        // 已解锁分组标题
        if (this.unlockedCount > 0) {
          ListItem() {
            this.buildBucketHeader(I18n.t('ra_unlocked'), this.unlockedCount)
          }

          ForEach(
            this.achievements.filter((a: AchievementItem) => a.isUnlocked),
            (item: AchievementItem) => {
              ListItem() {
                this.buildAchievementItem(item)
              }
            },
            (item: AchievementItem) => `unlocked_${item.data.id}`
          )
        }
      }
      .width('100%')
      .layoutWeight(1)
      .divider({ strokeWidth: 0 })
      .scrollBar(BarState.Auto)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildBucketHeader(title: string, count: number) {
    Row() {
      Text(title)
        .fontSize(FONT_SIZE_SETTING_TITLE)
        .fontWeight(FontWeight.Bold)
        .fontColor(TEXT_PRIMARY)

      Text(` (${count})`)
        .fontSize(FONT_SIZE_SETTING_DESC)
        .fontColor(TEXT_SECONDARY)
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 12, bottom: 4 })
  }

  @Builder
  buildAchievementItem(item: AchievementItem) {
    Row() {
      // 解锁状态图标
      Column() {
        Text(item.isUnlocked ? CupertinoIcons.checkmark_circle : CupertinoIcons.circle)
          .fontFamily('CupertinoIcons')
          .fontSize(24)
          .fontColor(item.isUnlocked ? TEXT_SUCCESS : TEXT_DISABLED)
      }
      .width(36)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      // 成就信息
      Column() {
        Row() {
          Text(item.data.title)
            .fontSize(FONT_SIZE_SETTING_TITLE)
            .fontColor(item.isUnlocked ? TEXT_PRIMARY : TEXT_SECONDARY)
            .fontWeight(FontWeight.Medium)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text(`${item.data.points} pts`)
            .fontSize(FONT_SIZE_MIN)
            .fontColor(item.isUnlocked ? TEXT_SUCCESS : TEXT_DISABLED)
            .margin({ left: 8 })
        }
        .width('100%')

        Text(item.data.description)
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(item.isUnlocked ? TEXT_SECONDARY : TEXT_DISABLED)
          .margin({ top: 2 })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .layoutWeight(1)
      .margin({ left: 8 })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .backgroundColor('rgba(0, 0, 0, 0.15)')
    .margin({ bottom: 2 })
  }
}
