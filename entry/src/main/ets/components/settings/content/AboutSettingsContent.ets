/**
 * 关于设置内容组件 - 从 AboutSettings 页面提取的可滚动设置内容
 */

import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { systemShare } from '@kit.ShareKit';
import { bundleManager } from '@kit.AbilityKit';
import { CupertinoIcons } from '../../../utils/CupertinoIcons';
import { SoundEffectManager, SoundEffect } from '../../../utils/SoundEffectManager';
import {
  TEXT_PRIMARY,
  TEXT_SECONDARY,
  TEXT_DISABLED,
  FONT_SIZE_SETTING_TITLE,
  FONT_SIZE_SETTING_DESC,
  FONT_SIZE_MIN,
  SETTING_ITEM_PADDING,
  SETTING_ITEM_BG,
} from '../../../types/UIConstants';
import { I18n } from '../../../utils/I18nManager';

const DOMAIN = 0x0000;
const TAG = 'MelonDS_AboutSettingsContent';

interface AboutLinkItem {
  icon: string;
  title: string;
  action: string;
  value: string;
}

@Component
export struct AboutSettingsContent {
  @State private versionName: string = '';

  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

  private getLinkItems(): AboutLinkItem[] {
    return [
      {
        icon: CupertinoIcons.doc_text,
        title: I18n.t('privacy_policy'),
        action: 'url',
        value: 'https://agreement-drcn.hispace.dbankcloud.cn/index.html?lang=zh&agreementId=1894419688423740736'
      },
      {
        icon: CupertinoIcons.doc,
        title: I18n.t('user_agreement'),
        action: 'url',
        value: 'https://www.superedu.app/agreement/nds'
      },
      {
        icon: CupertinoIcons.lab_flask,
        title: I18n.t('view_source'),
        action: 'url',
        value: 'https://github.com/richshaw2015/nds'
      },
      {
        icon: CupertinoIcons.mail,
        title: I18n.t('contact_email'),
        action: 'email',
        value: 'nds@superedu.app'
      },
      {
        icon: CupertinoIcons.square_and_arrow_up,
        title: I18n.t('share_app'),
        action: 'share',
        value: I18n.t('share_text')
      }
    ];
  }

  aboutToAppear(): void {
    this.loadVersionInfo();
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

  @Builder
  buildSectionHeader(title: string) {
    Text(title)
      .fontSize(14)
      .fontColor('rgba(255, 255, 255, 0.7)')
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 8 })
  }

  build() {
    Scroll() {
      Column() {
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

          Text(I18n.tf1('version_fmt', 'version', this.versionName || '1.0.0'))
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

        Text(I18n.t('links_services'))
          .fontSize(FONT_SIZE_SETTING_DESC)
          .fontColor(TEXT_SECONDARY)
          .fontWeight(FontWeight.Medium)
          .width('100%')
          .padding({ left: 16, right: 16, top: 16, bottom: 8 })

        Column() {
          ForEach(this.getLinkItems(), (item: AboutLinkItem, index: number) => {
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

            if (index < this.getLinkItems().length - 1) {
              Row()
                .width('100%')
                .height(1)
                .backgroundColor($r('sys.color.ohos_id_color_list_separator'))
                .margin({ left: 16 })
            }
          }, (item: AboutLinkItem) => item.title)
        }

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
}
