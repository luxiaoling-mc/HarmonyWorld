/**
 * melonDS HarmonyOS Port - 页面转场动画常量
 *
 * 统一管理页面转场动画参数。
 * ArkTS 的 pageTransition() 是声明式 UI 特殊方法，
 * PageTransitionEnter/Exit 只能在 @Component 的 pageTransition() 内直接使用，
 * 无法抽取到外部函数。因此这里只导出常量，各页面内联引用。
 */

/** 默认转场动画时长 (ms) */
export const PAGE_TRANSITION_DURATION = 300;
