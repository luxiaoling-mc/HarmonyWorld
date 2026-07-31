/**
 * melonDS HarmonyOS Port - 关于页面
 *
 * 参考 PPSSPP 首页 Logo 点击展示关于信息的交互模式。
 * 滚动展示应用基本信息，包含隐私政策、用户协议、查看源码、联系邮箱、分享好友等链接入口。
 */

import { router } from '@kit.ArkUI';
import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { systemShare } from '@kit.ShareKit';
import { bundleManager } from '@kit.AbilityKit';
import { WaveBackground } from '../../components/theme/WaveBackground';
import { ThemeManager } from '../../utils/ThemeManager';
import { NDSThemeColors, NDSTheme } from '../../types/ThemeTypes';
import { CupertinoIcons } from '../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../utils/SoundEffectManager';
import { I18n } from '../../utils/I18nManager';
import { PAGE_TRANSITION_DURATION } from '../../utils/PageTransitionHelper';
import {
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  FONT_SIZE_PAGE_TITLE,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
  TITLE_BAR_BUTTON_SIZE, TITLE_BAR_BUTTON_HEIGHT, TITLE_BAR_BUTTON_RADIUS, TITLE_BAR_BUTTON_BG,
  ICON_SIZE_DIALOG_TITLE,
  DSI_BORDER_TOP, DSI_BORDER_BOTTOM, DSI_BORDER_LEFT, DSI_BORDER_RIGHT,
} from '../../types/UIConstants';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_About';

/** 链接项信息 */
interface AboutLinkItem {
  icon: string;
  title: string;
  action: string; // 'url' | 'email' | 'share'
  value: string;
}

@Entry
@Component
struct AboutSettings {
  @State private themeColors: NDSThemeColors = {
    primary: '#C0C0C0',
    gradientStart: '#E8E8E8',
    gradientEnd: '#A0A0A0',
    accent: '#6B7B8C'
  };
  @StorageLink('isWaveAnimationPlaying') isWaveAnimationPlaying: boolean = true;
  @State private versionName: string = '';

  private themeManager: ThemeManager = ThemeManager.getInstance();
  private themeChangeListener: ((theme: NDSTheme) => void) | null = null;
  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  /** 链接列表配置 */
  private linkItems: AboutLinkItem[] = [
    {
      icon: CupertinoIcons.doc_text,
      title: I18n.t('about_privacy_policy'),
      action: 'url',
      value: 'https://agreement-drcn.hispace.dbankcloud.cn/index.html?lang=zh&agreementId=1894419688423740736'
    },
    {
      icon: CupertinoIcons.doc,
      title: I18n.t('about_user_agreement'),
      action: 'url',
      value: 'https://www.superedu.app/agreement/nds'
    },
    {
      icon: CupertinoIcons.lab_flask,
      title: I18n.t('about_source_code'),
      action: 'url',
      value: 'https://github.com/richshaw2015/nds'
    },
    {
      icon: CupertinoIcons.mail,
      title: I18n.t('about_contact_email'),
      action: 'email',
      value: 'nds@superedu.app'
    },
    {
      icon: CupertinoIcons.square_and_arrow_up,
      title: I18n.t('about_share'),
      action: 'share',
      value: I18n.t('about_share_text')
    }
  ];

  async aboutToAppear(): Promise<void> {
    await this.initializeTheme();
    this.loadVersionInfo();
  }

  aboutToDisappear(): void {
    if (this.themeChangeListener) {
      this.themeManager.removeListener(this.themeChangeListener);
      this.themeChangeListener = null;
    }
  }

  private async initializeTheme(): Promise<void> {
    try {
      if (!this.themeManager.isInitialized()) {
        await this.themeManager.init(this.context);
      }
      this.themeColors = this.themeManager.getCurrentColors();
      this.themeChangeListener = (_theme: NDSTheme) => {
        this.themeColors = this.themeManager.getCurrentColors();
      };
      this.themeManager.addListener(this.themeChangeListener);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Failed to initialize theme: %{public}s', JSON.stringify(error));
    }
  }

  private loadVersionInfo(): void {
    try {
      const bundleInfo = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      this.versionName = bundleInfo.versionName;
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'Failed to get version info: %{public}s', JSON.stringify(error));
      this.versionName = '1.0.0';
    }
  }

  private goBack(): void {
    SoundEffectManager.getInstance().play(SoundEffect.BACK);
    router.back();
  }

  private openUrl(url: string): void {
    try {
      const want: Want = {
        action: 'ohos.want.action.viewData',
        uri: url
      };
      this.context.startAbility(want).catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'Failed to open URL: %{public}s', err.message);
      });
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Error opening URL: %{public}s', JSON.stringify(error));
    }
  }

  private sendEmail(email: string): void {
    try {
      const want: Want = {
        action: 'ohos.want.action.sendToData',
        uri: `mailto:${email}`
      };
      this.context.startAbility(want).catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'Failed to open email: %{public}s', err.message);
      });
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Error opening email: %{public}s', JSON.stringify(error));
    }
  }

  private shareText(text: string): void {
    try {
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: 'general.plain-text',
        content: text
      });
      const shareController: systemShare.ShareController = new systemShare.ShareController(shareData);
      shareController.show(this.context, {
        previewMode: systemShare.SharePreviewMode.DETAIL,
        selectionMode: systemShare.SelectionMode.SINGLE
      }).catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'Failed to share: %{public}s', err.message);
      });
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'Error sharing: %{public}s', JSON.stringify(error));
    }
  }

  private handleLinkClick(item: AboutLinkItem): void {
    SoundEffectManager.getInstance().play(SoundEffect.DECIDE);
    switch (item.action) {
      case 'url':
        this.openUrl(item.value);
        break;
      case 'email':
        this.sendEmail(item.value);
        break;
      case 'share':
        this.shareText(item.value);
        break;
      default:
        break;
    }
  }

  build() {
    Stack() {
      WaveBackground({
        themeColors: this.themeColors,
        isPlaying: this.isWaveAnimationPlaying
      })

      Column() {
        // 标题栏
        Row() {
          Button({ type: ButtonType.Normal }) {
            SymbolGlyph($r('sys.symbol.arrow_left'))
              .fontSize(ICON_SIZE_DIALOG_TITLE)
              .fontColor(['#FFFFFF'])
          }
          .width(TITLE_BAR_BUTTON_SIZE)
          .height(TITLE_BAR_BUTTON_HEIGHT)
          .borderRadius(TITLE_BAR_BUTTON_RADIUS)
          .backgroundColor(TITLE_BAR_BUTTON_BG)
          .border({ width: 1, color: { top: DSI_BORDER_TOP, bottom: DSI_BORDER_BOTTOM, left: DSI_BORDER_LEFT, right: DSI_BORDER_RIGHT } })
          .onClick(() => this.goBack())

          Text(I18n.t('page_about'))
            .fontSize(FONT_SIZE_PAGE_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(TEXT_PRIMARY)
            .margin({ left: 16 })

          Blank()
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })

        // 滚动内容
        Scroll() {
          Column() {
            // 应用 Logo 和基本信息
            Column() {
              Image($r('app.media.foreground'))
                .width(88)
                .height(88)
                .objectFit(ImageFit.Contain)

              Text($r('app.string.app_name'))
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor(TEXT_PRIMARY)
                .margin({ top: 12 })

              Text(I18n.tf1('about_version_fmt', 'version', this.versionName || '1.0.0'))
                .fontSize(FONT_SIZE_SETTING_DESC)
                .fontColor(TEXT_SECONDARY)
                .margin({ top: 4 })

              Text(I18n.t('based_on_melonds'))
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_DISABLED)
                .margin({ top: 8 })

              Text(I18n.t('adapted_harmonyos'))
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_DISABLED)
                .margin({ top: 2 })
            }
            .width('100%')
            .padding({ top: 32, bottom: 32 })
            .alignItems(HorizontalAlign.Center)

            // 分组标题
            Text(I18n.t('links_services'))
              .fontSize(FONT_SIZE_SETTING_DESC)
              .fontColor(TEXT_SECONDARY)
              .fontWeight(FontWeight.Medium)
              .width('100%')
              .padding({ left: 16, right: 16, top: 16, bottom: 8 })

            // 链接列表
            Column() {
              ForEach(this.linkItems, (item: AboutLinkItem, index: number) => {
                Row() {
                  Text(item.icon)
                    .fontFamily('CupertinoIcons')
                    .fontSize(22)
                    .fontColor(TEXT_PRIMARY)
                    .margin({ right: 14 })
                    .textAlign(TextAlign.Center)
                    .width(24)

                  Text(item.title)
                    .fontSize(FONT_SIZE_SETTING_TITLE)
                    .fontColor(TEXT_PRIMARY)
                    .fontWeight(FontWeight.Medium)
                    .layoutWeight(1)

                  SymbolGlyph($r('sys.symbol.chevron_right'))
                    .fontSize(FONT_SIZE_SETTING_TITLE)
                    .fontColor([TEXT_SECONDARY])
                }
                .width('100%')
                .padding({
                  left: SETTING_ITEM_PADDING.left,
                  right: SETTING_ITEM_PADDING.right,
                  top: SETTING_ITEM_PADDING.top,
                  bottom: SETTING_ITEM_PADDING.bottom
                })
                .backgroundColor(SETTING_ITEM_BG)
                .onClick(() => this.handleLinkClick(item))

                // 分隔线
                if (index < this.linkItems.length - 1) {
                  Row()
                    .width('100%')
                    .height(1)
                    .backgroundColor($r('sys.color.ohos_id_color_list_separator'))
                    .margin({ left: 16 })
                }
              }, (item: AboutLinkItem) => item.title)
            }

            // 底部版权信息
            Column() {
              Text('melonDS © Arisotura')
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_DISABLED)

              Text('melonDS-android © Rafael Caetano')
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_DISABLED)
                .margin({ top: 4 })

              Text(I18n.t('gpl_notice'))
                .fontSize(FONT_SIZE_MIN)
                .fontColor(TEXT_DISABLED)
                .margin({ top: 8 })
            }
            .width('100%')
            .padding({ top: 32, bottom: 48 })
            .alignItems(HorizontalAlign.Center)
          }
          .width('100%')
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
    PageTransitionEnter({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Push, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Left)
    PageTransitionExit({ type: RouteType.Pop, duration: PAGE_TRANSITION_DURATION }).slide(SlideEffect.Right)
  }
}
