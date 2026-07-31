/*
 * Copyright (c) 2023 Huawei Device Co., Ltd.
 * Licensed under the Apache License,Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import AbilityConstant from '@ohos.app.ability.AbilityConstant'
import hilog from '@ohos.hilog'
import UIAbility from '@ohos.app.ability.UIAbility'
import Want from '@ohos.app.ability.Want'
import window from '@ohos.window'
import { UIContext } from '@kit.ArkUI'
import { FullscreenController } from '../utils/FullscreenController';
import { I18n } from '../utils/I18nManager';
import { ConfigurationConstant } from '@kit.AbilityKit'

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private i18nReady: Promise<void> = Promise.resolve();
  storage:LocalStorage = new LocalStorage()
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, 'testTag', '%{public}s', 'Ability onCreate')

    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');

    // Initialize i18n language from persisted settings (pass context for resourceManager)
    // 保存 promise 以便 onWindowStageCreate 等待完成后再加载页面
    this.i18nReady = I18n.init(this.context).then(() => {
      hilog.info(DOMAIN, 'testTag', 'I18n initialized, language: %{public}s', I18n.getLanguage());
    }).catch((err: Error) => {
      hilog.warn(DOMAIN, 'testTag', 'I18n init failed: %{public}s', err.message);
    });
  }

  onDestroy(): void {
    hilog.info(0x0000, 'testTag', '%{public}s', 'Ability onDestroy')
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(0x0000, 'testTag', '%{public}s', 'Ability onWindowStageCreate')

    // Requirements 1.6, 1.7: Initialize FullscreenController in onWindowStageCreate
    const fullscreenController = FullscreenController.getInstance();
    fullscreenController.init(windowStage).then(() => {
      // Requirements 1.1, 1.2: Enable fullscreen mode on app launch
      fullscreenController.enableFullscreen().then((success) => {
        if (success) {
          hilog.info(DOMAIN, 'testTag', 'Fullscreen mode enabled successfully');
        } else {
          // Requirements 1.5: Log error and continue normally if fullscreen fails
          hilog.warn(DOMAIN, 'testTag', 'Failed to enable fullscreen mode, continuing normally');
        }
      });
    }).catch((err: Error) => {
      // Requirements 1.5: Log error and continue normally if initialization fails
      hilog.error(DOMAIN, 'testTag', 'Failed to initialize FullscreenController: %{public}s', err.message);
    });

    // 对齐 Android: RomListActivity 无 screenOrientation 限制，默认跟随系统
    // 设置 AUTO_ROTATION 允许自由旋转，支持横竖屏
    windowStage.getMainWindow().then((win) => {
      win.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED).then(() => {
        hilog.info(DOMAIN, 'testTag', 'Window orientation set to AUTO_ROTATION');
      }).catch((err: Error) => {
        hilog.warn(DOMAIN, 'testTag', 'Failed to set orientation: %{public}s', err.message);
      });
    }).catch((err: Error) => {
      hilog.warn(DOMAIN, 'testTag', 'Failed to get main window for orientation: %{public}s', err.message);
    });

    // 等待 I18n 初始化完成后再加载页面，确保首屏渲染使用正确的语言
    this.i18nReady.then(() => {
      windowStage.loadContent('pages/Index', this.storage, (err, data) => {
        if (err.code) {
          hilog.error(0x0000, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err) ?? '')
          return
        }
        let widowClass:window.Window = windowStage.getMainWindowSync()
        let uiContext:UIContext = widowClass.getUIContext()
        let windowId:number = widowClass.getWindowProperties().id
        this.storage.setOrCreate("uiContext", uiContext)
        this.storage.setOrCreate("windowId", windowId)
        hilog.info(0x0000, 'testTag', 'Succeeded in loading the content. Data: %{public}s', JSON.stringify(data) ?? '')
      })
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(0x0000, 'testTag', '%{public}s', 'Ability onWindowStageDestroy')
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(0x0000, 'testTag', '%{public}s', 'Ability onForeground')
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(0x0000, 'testTag', '%{public}s', 'Ability onBackground')
  }
}
