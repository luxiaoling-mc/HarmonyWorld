# HarmonyWorld

> [!WARNING]
> 本项目不保证实用性，只是开源库在鸿蒙系统上适配性探索的产物。

基于 SDL2 的 HarmonyOS 通用多媒体开发框架

## 简介

HarmonyWorld 是一个专为 HarmonyOS 设计的通用多媒体开发框架，基于 SDL2 构建，集成了多个开源库和游戏引擎。

本项目源自 [ohos_sdl2](https://gitcode.com/CPF-ApplicationTPC/ohos_sdl2) 的改版与增强。

## 依赖来源

主要依赖来源于官方的 [第三方库适配项目](https://gitcode.com/CPF-ApplicationTPC/tpc_c_cplusplus)，详见 `deps/usr/hpk_build.csv`。

对于未收录的依赖，已自行修改并整合到项目中。

内置的简易操作 UI 来源于 [此项目](https://github.com/richshaw2015/nds)。

## 整合的组件

### SDL2 生态

完整涵盖 SDL2 及其扩展库，支持：

- 图片 (SDL_image)
- 音频 (SDL_mixer)
- 字体 (SDL_ttf)
- 视频 (SDL_kitchensink)
- 更多扩展...

### 集成游戏引擎与解释器

| 组件 | 说明 | 仓库 |
|------|------|------|
| **Onscripter** | NScripter 脚本引擎 | [OnscripterYuri](https://github.com/YuriSizuku/OnscripterYuri) |
| **xsystem4** | System4 引擎 | [xsystem4](https://github.com/nunuhara/xsystem4) |
| **EasyRPG** | RPG Maker 2000/2003 运行时 | [EasyRPG](https://github.com/easyrpg) |
| **tapir** | RGSS 兼容运行时 | [tapir](https://github.com/qnighy/tapir) |
| **mkxp-z** | RPG Maker XP/VX/VXAce 运行时 | [mkxp-z](https://github.com/mkxp-z/mkxp-z) |


## 构建说明

直接使用官方工具DevEco IDE打开即可。

# 许可证

HarmonyWorld 框架本体采用 **Apache-2.0 License**。

本框架集成的第三方组件各自遵循其原始许可证（详见各依赖目录）。使用时请遵守相应许可证要求。