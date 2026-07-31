/**
 * Cupertino Icons for HarmonyOS
 * 移植自 Flutter 的 Cupertino Icon 字体
 *
 * 使用方法：
 * 1. 在应用启动时调用 CupertinoIcons.registerFont(uiContext)
 * 2. 在组件中使用：
 *    Text(CupertinoIcons.settings)
 *      .fontFamily('CupertinoIcons')
 *      .fontSize(24)
 */

import { UIContext } from '@kit.ArkUI';

export class CupertinoIcons {
  // 根据 Flutter CupertinoIcons 1.0.0+ 的实际映射
  // 参考: https://api.flutter.dev/flutter/cupertino/CupertinoIcons-class.html
  
  // 常用图标
  static readonly settings: string = '\uF411'; // gear / settings
  static readonly gear: string = '\uF43C'; // gear_alt (八齿齿轮)
  static readonly search: string = '\uF4A5'; // 搜索图标 (magnifier loop)
  static readonly add: string = '\uF489'; // plus / 添加图标
  static readonly plus: string = '\uF489'; // 同 add
  static readonly add_circled: string = '\uF48A'; // plus_circle
  static readonly plus_circle: string = '\uF48A'; // 同 add_circled
  
  // 导航图标
  static readonly back: string = '\uF3CF'; // chevron_back
  static readonly chevron_back: string = '\uF3CF'; // 返回箭头
  static readonly forward: string = '\uF3D1'; // chevron_forward
  static readonly chevron_forward: string = '\uF3D1'; // 前进箭头
  static readonly chevron_left: string = '\uF3D2'; // 左箭头
  static readonly chevron_right: string = '\uF3D3'; // 右箭头
  static readonly chevron_up: string = '\uF5E5'; // 上箭头
  static readonly chevron_down: string = '\uF5D5'; // 下箭头
  
  // 文件和文件夹
  static readonly folder: string = '\uF434'; // 文件夹图标
  static readonly folder_open: string = '\uF38A'; // 打开的文件夹
  static readonly folder_fill: string = '\uF435'; // 填充文件夹
  static readonly doc: string = '\uF62D'; // 文档图标
  static readonly doc_text: string = '\uF638'; // 文本文档
  
  // 媒体控制
  static readonly play: string = '\uF487'; // 播放图标
  static readonly pause: string = '\uF477'; // 暂停图标
  static readonly stop: string = '\uF828'; // 停止图标
  
  // 布局视图图标 - 使用 Flutter 标准码点
  // 注意：这些码点来自 cupertino_icons 1.0.0+ 官方文档
  // 参考: https://api.flutter.dev/flutter/cupertino/CupertinoIcons-class.html
  static readonly list_bullet: string = '\uF6E8'; // 列表视图 (正确码点)
  static readonly square_grid_2x2: string = '\uF804'; // 2x2网格视图 (正确码点)
  static readonly square_grid_2x2_fill: string = '\uF805'; // 2x2网格填充
  static readonly square_grid_3x2: string = '\uF806'; // 3x2网格
  static readonly square_grid_3x2_fill: string = '\uF807'; // 3x2网格填充
  static readonly square_grid_4x3_fill: string = '\uF808'; // 4x3网格填充
  
  // 备选布局图标
  static readonly list_dash: string = '\uF6EB'; // 列表图标备选
  static readonly rectangle_grid_2x2: string = '\uF7AC'; // 矩形网格
  static readonly circle_grid_3x3: string = '\uF5EC'; // 圆形网格
  static readonly square_split_2x2: string = '\uF813'; // 分割网格
  static readonly square_fill_on_square_fill: string = '\uF803'; // 方块填充
  
  // 其他常用图标
  static readonly home: string = '\uF447'; // 主页图标
  static readonly refresh: string = '\uF49A'; // 刷新图标 (arrow_clockwise)
  static readonly arrow_clockwise: string = '\uF49A'; // 刷新图标
  static readonly arrow_counterclockwise: string = '\uF21C'; // 撤销/回退图标 (restart)
  static readonly delete: string = '\uF4C4'; // 删除图标
  static readonly trash: string = '\uF4C4'; // 删除图标 (同 delete)
  static readonly clear: string = '\uF404'; // 清除图标
  static readonly close: string = '\uF406'; // 关闭图标
  static readonly xmark: string = '\uF404'; // 叉号图标 (正确码点)
  static readonly info: string = '\uF44C'; // 信息图标
  static readonly info_circle: string = '\uF44C'; // 信息圆圈图标
  static readonly checkmark: string = '\uF3FD'; // 对勾图标
  static readonly checkmark_circle: string = '\uF3FE'; // 对勾圆圈 (checkmark.circle)
  static readonly circle: string = '\uF617'; // 空心圆圈 (circle)
  static readonly ellipsis: string = '\uF46A'; // 省略号 (水平三点)
  static readonly ellipsis_vertical: string = '\uF8DA'; // 省略号 (垂直三点)
  static readonly game_controller: string = '\uF43A'; // 游戏手柄
  static readonly hand_raised: string = '\uF6B1'; // 举起的手 (金手指)
  static readonly clock: string = '\uF4BE'; // 时钟图标
  static readonly calendar: string = '\uF5B0'; // 日历图标
  static readonly question_circle: string = '\uF78F'; // 问号圆圈图标
  static readonly exclamationmark_triangle: string = '\uF660'; // 警告三角图标
  
  // 交换/切换图标
  static readonly arrow_up_arrow_down: string = '\uF51F'; // 上下箭头交换 (线条风格)
  
  // 上传/下载图标 - 使用 Flutter cupertino_icons 1.0.0+ 官方码点
  static readonly arrow_up_circle: string = '\uF526'; // 上传图标 (arrow.up.circle)
  static readonly arrow_up_circle_fill: string = '\uF527'; // 上传填充图标
  static readonly arrow_down_circle: string = '\uF4EB'; // 下载图标
  static readonly arrow_down_circle_fill: string = '\uF4EC'; // 下载填充图标
  static readonly square_and_arrow_up: string = '\uF4CA'; // 分享/上传图标 (square_arrow_up)
  static readonly square_and_arrow_down: string = '\uF7F9'; // 下载图标 (square_arrow_down)
  
  // 复制/剪贴板图标
  static readonly doc_on_doc: string = '\uF634'; // 复制图标
  static readonly doc_on_clipboard: string = '\uF632'; // 剪贴板图标
  
  // 媒体图标
  static readonly video_camera: string = '\uF4CC'; // 摄像机 (videocam)
  static readonly volume_up: string = '\uF3BA'; // 扬声器 (speaker_3_fill)
  static readonly music_note: string = '\uF46B'; // 音符
  static readonly photo: string = '\uF767'; // 图片 (photo)
  
  // 成就/奖杯图标
  static readonly rosette: string = '\uF7C4'; // 奖章 (rosette)
  static readonly star: string = '\uF81F'; // 星星
  static readonly star_fill: string = '\uF822'; // 填充星星
  
  // 实验/金手指图标
  static readonly lab_flask: string = '\uF430'; // 烧瓶
  static readonly lab_flask_solid: string = '\uF431'; // 填充烧瓶
  
  // 网络图标
  static readonly wifi: string = '\uF89B'; // WiFi 图标
  
  // 邮件图标
  static readonly mail: string = '\uF422'; // 邮件图标 (envelope)
  
  // 闪电/电源图标
  static readonly bolt: string = '\uF593'; // 闪电 (bolt)
  static readonly bolt_fill: string = '\uF598'; // 填充闪电
  
  // 太阳/亮度图标
  static readonly sun_max: string = '\uF4B6'; // 太阳 (brightness)
  static readonly sun_max_fill: string = '\uF4B7'; // 填充太阳

  // 禁止/无 图标 (对齐 Android ic_block: 圆圈+斜线)
  // 注意: 不使用 CupertinoIcons 字体，直接用 Unicode 字符 U+2298 (CIRCLED DIVISION SLASH)
  static readonly circle_slash: string = '\u2298';
  
  /**
   * 注册 CupertinoIcons 字体
   * 需要在应用启动时调用一次
   * 
   * @param uiContext - UI上下文对象
   */
  static registerFont(uiContext: UIContext): void {
    try {
      const font = uiContext.getFont();
      font.registerFont({
        familyName: 'CupertinoIcons',
        familySrc: $rawfile('CupertinoIcons.ttf')
      });
    } catch (error) {
      console.error('Failed to register CupertinoIcons font:', JSON.stringify(error));
    }
  }
}
