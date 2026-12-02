# FlClash Personal

基于 [FlClash](https://github.com/chen08209/FlClash) 的 Android 客户端，围绕仪表盘信息展示与日常操作体验进行扩展。项目采用 FlClash 的设计语言与功能架构，在此基础上加入国旗展示、实时流量波形、逻辑路由地图和滚动交互。

当前版本基于 **FlClash v0.9.5**，面向 **Android ARM64** 设备发布。本项目为独立维护的非官方衍生版本。

[下载最新版本](https://github.com/boie57/FlClash-Personal/releases/latest) · [版本记录](https://github.com/boie57/FlClash-Personal/releases) · [上游项目](https://github.com/chen08209/FlClash)

## 新增特性

### 国旗与刷新动效

仪表盘通过国旗展示出口 IP 所属国家或地区，采用原比例、圆角图像与柔和扫光刷新动效。国旗资源随安装包本地提供，显示时无需联网获取；无法匹配时回退为国家或地区代码。

### 双波形流量卡片

出站模式与网络速度整合于同一卡片，集中展示实时上传、下载速度及累计流量。青绿与蓝色的两条无填充曲线由实际流量数据驱动，在模式按钮背景后方延展；规则、全局、直连可直接切换。

### 逻辑路由地图

通过本地地图展示本机、代理节点与目标服务器之间的逻辑路径，并提供本机 IP、节点名称和目标域名摘要。点击卡片可查看代理链路、连接流量、协议、匹配规则及连接时间等可用信息。点地图图标可在平面地图和灰色地球之间切换，地球模式会展开卡片，详情页支持拖动旋转。

地理位置依据连接数据与本地信息估算，缺失时显示已有信息。地图表示逻辑路由，不代表物理线路追踪或服务器真实位置。

### 路由隐私开关

路由卡片右上角提供独立的可见性开关，一键将本机 IP、代理节点和目标域名摘要替换为星号，适用于截图和公开展示。相关 IP 信息同时遵循应用原有的隐藏 IP 设置。

### 导航栏样式

在「主题 → 导航栏样式」中可以选择悬浮、固定或胶囊。胶囊随滚动收成圆形，可设在左侧或右侧，点按圆钮即可展开。固定样式在滚动时始终显示，顶部标题和操作按钮也保持可见。

### 应用内更新

应用仅通过本仓库获取正式版更新，可在“关于”页面检查新版本、查看更新说明并下载安装包。下载流程包含 SHA-256 校验，安装由 Android 系统确认，无需 GitHub 账号或令牌。「关于 → 更多」提供本项目及上游 FlClash 的入口。

## 界面预览

| 浅色模式 | 深色模式 |
| --- | --- |
| ![浅色仪表盘](https://github.com/boie57/FlClash-Personal/releases/download/v0.9.5-personal.1/FlClash-v0.9.5-light.png) | ![深色仪表盘](https://github.com/boie57/FlClash-Personal/releases/download/v0.9.5-personal.1/FlClash-v0.9.5-dark.png) |

路由地图对比：[浅色](https://github.com/boie57/FlClash-Personal/releases/download/v0.9.5-personal.3/route-globe-sizing-light.png) · [深色](https://github.com/boie57/FlClash-Personal/releases/download/v0.9.5-personal.3/route-globe-sizing-dark.png)

## 下载与安装

前往 [Releases](https://github.com/boie57/FlClash-Personal/releases/latest)，下载名称以 `android-arm64.apk` 结尾的安装包。

- **首次安装**：适用于 Android ARM64 设备，可与官方版同时安装。
- **已有个人版**：建议先导出配置备份，再直接覆盖安装，无需卸载。应用名称为 FlClash，包名为 `com.follow.clash.flagtest`。
- **从旧版升级**：首次接入本仓库更新源，需要手动安装 v0.9.5 个人版或后续版本；之后可在应用内获取本仓库发布的更新。

## 版本维护

`personal` 分支用于维护本项目，Release 标签中的 `personal.N` 仅作为仓库修订标识，应用内版本号显示为上游版本号；更新渠道固定为正式版。官方发布更新后，本项目会在完成适配、验证与构建后发布对应版本；上游同步与个人版发布分别维护。

完整源码及固定版本的子模块源码随 Release 提供，附件名称为 `FlClash-<版本>-source.zip`。GitHub 自动生成的 Source code ZIP 不包含子模块的完整内容。

## 从源码构建

准备 Flutter 3.50.1、Dart 3.14、Go 1.27.1、Rust、JDK 17、Android SDK 37 和 NDK 28.2，并初始化仓库指定的子模块。在项目根目录运行：

```powershell
.\tool\build_personal_android.ps1 -ReleaseTag v0.9.5-personal.3
```

构建参数见 [个人版构建脚本](tool/build_personal_android.ps1)。

## 来源与许可

本项目基于 FlClash，按仓库中的 [GPL-3.0 许可证](LICENSE) 提供源码及修改。上游项目介绍见 [UPSTREAM_README.md](UPSTREAM_README.md)。Mihomo 核心、Prism UI 及其他组件的来源与许可随源码提供。

国旗资源来源于 [离歌图标库](https://github.com/lige47/lige_icon) 和 [country-flags](https://github.com/hampusborgos/country-flags)，地图数据来源于 [Natural Earth](https://www.naturalearthdata.com/)。详细来源与授权记录见 [国旗资源说明](assets/images/flags/NOTICE.txt) 和 [地图资源说明](assets/data/routing/NOTICE.md)。
