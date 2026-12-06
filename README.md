# DSH Lite

DSH Lite 是基于 [DSH Go v1.6.1](https://github.com/ccch1mneyyy/dsh-Go/tree/v1.6.1) 的 Android ARM64 轻量衍生版，由 **Suinners_jiujiu** 维护。原项目作者为 **ccch1mneyyy**。

Lite 使用独立的 Android 包名 `org.dshlite.internal`，可和原版并存。它保留本机、远程主机和网页版入口，默认收起酒馆、宠物等娱乐入口。Android 内测版使用蓝白鲸尾图标。

## 源码与构建

本分支公开内测开发源码。一次性定时任务的日期和时间选择器仍待真机复验。此分支当前没有配套发布的 APK。

构建 Android Lite 时，先按[上游构建说明](README.upstream.zh-CN.md)准备 Flutter、Android 工具链和运行时输入。Lite 专用入口是 [tooling/build_lite_engine_layout_apk.py](tooling/build_lite_engine_layout_apk.py)。该脚本在 Git 工作区以外的源码副本中应用 Lite 品牌、资源和布局改动，再构建 ARM64 APK。

## 项目来源与许可

上游版本提交为 [f990e06](https://github.com/ccch1mneyyy/dsh-Go/commit/f990e06943f21288b2527e2ce1895068e2ac4ac4)。源码沿用[项目许可证](LICENSE)，SDK、示例和第三方组件按各自声明使用。原项目的品牌及角色素材适用[单独的素材说明](ASSETS.md)。第三方组件信息见[第三方声明](THIRD_PARTY_NOTICES.md)。
