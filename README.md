# FlClash Personal

基于 [FlClash](https://github.com/concord-net/FlClash)（Concord 内核）的 Android 客户端，围绕仪表盘信息展示、流量统计可视化与移动端交互体验进行扩展。项目延续 FlClash 的设计语言与架构，在此基础上加入方形国旗、液态玻璃出站滑块、双波形流量背景、逻辑路由地图/地球、扇形刻度流量统计、滚动数字动效、可折叠胶囊导航、请求页快速筛选与工具页全局搜索。

当前版本基于 **FlClash v0.9.6**，面向 **Android ARM64** 设备发布。本项目为独立维护的非官方衍生版本。

[下载最新版本](https://github.com/boie57/FlClash-Personal/releases/latest) · [版本记录](https://github.com/boie57/FlClash-Personal/releases) · [上游项目](https://github.com/concord-net/FlClash)

## 新增特性

### 仪表盘与方形国旗

默认采用 4 卡片布局（运行状态、出站与流量、逻辑路由、流量统计）。状态卡沿用经典信息结构，通过本地内置方形国旗展示出口 IP 所属国家或地区，显示时无需联网获取；无法匹配时回退为国家或地区代码。

### 液态玻璃出站卡片与双波形流量

出站模式与实时网络速度整合于同一卡片，规则、全局、直连通过液态玻璃分段滑块点按或拖动切换；实时上传、下载两条柔化曲线铺满卡片背景并随流量平滑滚动。

### 逻辑路由地图与地球视图

通过本地地图展示本机、代理节点与目标服务器之间的逻辑路径，并提供本机 IP、节点名称与目标域名摘要。点按右上角地图图标可在平面地图与灰色地球之间切换，地球模式自动展开卡片，详情页支持拖动旋转。右上角提供独立隐私开关，一键以星号遮蔽路由摘要。

地理位置依据连接数据与本地信息估算，仅表示逻辑路由，不代表物理线路追踪或服务器真实位置。

### 扇形刻度流量统计与二级详情

仪表盘流量统计卡片以扇形刻度直观展示用量分布，支持独立切换日、周、月周期而不与详情页联动冲突。点击进入二级流量详情，可按应用、规则与域名分组查看用量，并直观展示域名维度的代理与直连流量占比。关键读数配备错峰模糊滚动数字动画。

### 导航栏样式与液态交互

在「主题 → 导航栏样式」中可选择悬浮、固定或胶囊。胶囊导航栏采用无色半透明外观，随滚动以弹簧形变收成左侧或右侧圆钮，点按即可展开；悬浮与固定样式统一液态滑动切换反馈。

### Android 请求页与工具页搜索

- **请求页**：顶栏采用液态玻璃分段切换，新增弹簧展开的内联搜索栏以及快速筛选气泡，支持按状态、去向（含拦截）及四态运算符滑块快速组合条件。
- **工具页**：右上角新增全局搜索入口，覆盖工具与设置项快速定位。

### 应用内更新

应用仅通过本仓库获取正式版更新，可在「关于」页面检查新版本、查看分组更新说明并下载安装包。下载流程包含 SHA-256 校验，安装由 Android 系统确认，无需 GitHub 账号或令牌。「关于 → 更多」提供本项目及上游 FlClash 的入口。

## 下载与安装

前往 [Releases](https://github.com/boie57/FlClash-Personal/releases/latest)，下载名称以 `android-arm64.apk` 结尾的安装包。

- **首次安装**：适用于 Android ARM64 设备，可与官方版同时安装。
- **已有个人版**：建议先导出配置备份，再直接覆盖安装，无需卸载。应用名称为 FlClash，包名为 `com.follow.clash.flagtest`。
- **应用内升级**：已安装 `v0.9.5-personal.1` 及后续个人版的用户，可直接在「关于 → 检查更新」中获取本仓库发布的更新。

## 版本维护

`personal` 分支用于维护本项目，Release 标签中的 `personal.N` 仅作为仓库修订标识，应用内版本号显示为上游版本号；更新渠道固定为正式版。上游发布新基线版本后，本项目会在完成适配、验证与构建后发布对应版本。

完整源码及固定版本的子模块源码随 Release 提供，附件名称为 `FlClash-v<版本>-source.zip`。GitHub 自动生成的 Source code ZIP 不包含子模块的完整内容。

## 从源码构建

准备 Flutter 3.50、Dart 3.14、Go 1.27、Rust、JDK 17、Android SDK 37 和 NDK 28.2，并初始化仓库指定的子模块（`concord` 与 `plugins/prism_ui`）。在项目根目录运行：

```powershell
.\tool\build_personal_android.ps1 -BuildNumber 2026121601 -ReleaseTag v0.9.6-personal.1
```

构建参数见 [个人版构建脚本](tool/build_personal_android.ps1)。

## 来源与许可

本项目基于 FlClash，按仓库中的 [GPL-3.0 许可证](LICENSE) 提供源码及修改。上游项目介绍见 [UPSTREAM_README.md](UPSTREAM_README.md)。Concord 核心、Prism UI 及其他组件的来源与许可随源码提供。

国旗资源来源于 [离歌图标库](https://github.com/lige47/lige_icon) 和 [country-flags](https://github.com/hampusborgos/country-flags)，地图数据来源于 [Natural Earth](https://www.naturalearthdata.com/)。详细来源与授权记录见 [国旗资源说明](assets/images/flags/NOTICE.txt) 和 [地图资源说明](assets/data/routing/NOTICE.md)。
