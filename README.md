# FlClash Personal

基于 [官方 FlClash](https://github.com/chen08209/FlClash) 的非官方 Android ARM64 定制。当前基线 **v0.9.5**，个人发布标签 **v0.9.5-personal.1**。应用名仍为 FlClash。

## 下载与安装

[个人版 Releases](https://github.com/boie57/FlClash-Personal/releases) · [本次发布](https://github.com/boie57/FlClash-Personal/releases/tag/v0.9.5-personal.1)

下载 **FlClash-0.9.5-personal.1-android-arm64.apk**。原定制版用户先导出配置备份，再覆盖安装；包名 `com.follow.clash.flagtest` 和原签名保持一致，与官方版分开。完整源码与子模块源码在 Release 的 `FlClash-v0.9.5-source.zip` 附件内。

## 应用内更新

本版本起，更新检查、版本页面和校验下载指向 **boie57/FlClash-Personal**，不需要 GitHub 登录或令牌。使用现有“关于”页更新入口和 SHA-256 校验、Android 安装确认流程。首次接入需手动安装本版本，以后可检查本仓库发布的更新。

`personal.1` 用于区分个人维护发布与继承的官方标签；它不是应用名称，也不会显示 PRE 横幅。APK、校验清单与构建时 RELEASE_TAG 保持一致，后续仍需递增 Android versionCode 并使用相同签名。

## 保留的定制

- 本地国旗、原比例圆角和刷新扫光。
- 紧凑出站模式卡片：实时速度、总计、无填充绿蓝双波形，波形在半透明模式按钮后方可见。
- 本地逻辑路由地图、本机/代理/目标摘要、隐私眼睛与圆角详情。
- 标题与底部导航随滚动隐藏、恢复，底栏先缩小再收起。
- 不增加历史流量统计或后台统计存储。

## 官方更新如何跟进

Fork 是独立源码副本，不会自动同步官方、合并定制或生成 APK。`personal` 分支维护个人版；官方更新后，先检查目标官方 tag 和子模块，再适配、测试、构建并发布个人版。应用内更新跟随本仓库实际发布的 Releases。

原私有存档保留历史版本。个人签名在本地使用，签名私钥、手机订阅和本机配置不放进仓库。继承的自动构建已关闭，发布包由本地维护流程生成。

## 重建

准备 Flutter 3.50.1、Dart 3.14、Go 1.27.1、Rust、JDK17、Android SDK37 和 NDK28.2，初始化官方固定子模块后运行：

```powershell
.\tool\build_personal_android.ps1
```

脚本固定个人包名选择、稳定界面环境、个人更新仓库和 RELEASE_TAG；后续发版同步修改标签与构建号。不要直接使用官方自动发布流程生成个人更新包。

## 来源与许可

保留上游 GPL-3.0 LICENSE、核心与 Prism UI 子模块及资源授权记录。原项目介绍见 [上游 README](UPSTREAM_README.md)。完整源码 ZIP 包含子模块；GitHub 自动 Source code ZIP 不包含子模块完整内容。

国旗资源来源：[离歌图标库](https://github.com/lige47/lige_icon)、[country-flags](https://github.com/hampusborgos/country-flags)；地图使用 [Natural Earth](https://www.naturalearthdata.com/)。详见 assets/images/flags/NOTICE.txt 与 assets/data/routing/NOTICE.md，原始来源与归属记录随源码保留。
