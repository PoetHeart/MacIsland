<p align="center"><strong>简体中文</strong> · <a href="README.en.md">English</a></p>

<h1 align="center"><img src="docs/assets/macisland-header.svg" width="100%" alt="MacIsland · 顶部窗口整理栏与左半屏布局示意图"></h1>

<p align="center">把窗口拖到屏幕顶部即可分屏。菜单栏里，一个图标就能查看电量、Wi-Fi 和音量。</p>

<p align="center">
  <strong><a href="https://github.com/PoetHeart/MacIsland/releases/latest"><img src="docs/assets/macisland-icon.png" width="32" height="32" align="center" alt=""> 下载 Mac 版</a></strong>
  &nbsp; · &nbsp; <a href="https://github.com/PoetHeart/MacIsland/releases">版本记录</a>
  &nbsp; · &nbsp; <a href="https://github.com/PoetHeart/MacIsland/issues">反馈问题</a>
</p>

## 在屏幕顶部整理窗口

把指针移到刘海或屏幕顶部中央，整理栏就会展开。闲置时它完全透明，点击可以直接穿透。没有刘海的外接显示器也能使用。

| 操作 | 效果 |
| --- | --- |
| 拖动窗口标题栏到顶部 | 在「左半屏」「居中」或「右半屏」上松手即可应用布局。松手前可预览位置，移出按钮区或按 `Esc` 可取消。 |
| 悬停后点击布局 | 将当前窗口移到左侧、居中、移到右侧，或铺满屏幕。操作时焦点留在原应用。 |
| 再点一次相同布局 | 同一窗口恢复到调整前的位置和大小。手动移动或缩放后，下次还原会以新位置和大小为准。 |

居中窗口默认占可用宽度和高度的 **60%**，可在设置中调至 **30%–100%**。多显示器环境下，默认优先使用带刘海的屏幕，也可手动指定。

## 从菜单栏查看状态、管理连接

图标会随菜单栏切换深浅色。**外圈弧线**表示电量，闪电和插头分别表示正在充电和已接电源。**中间的 Wi-Fi 图标**显示连接状态和信号强度，斜线表示已关闭。**底部亮点**越多，输出音量越大，叉号表示静音。设计参考了 [Status Trio](https://github.com/lingyired/status-trio) 和 iPhone Duo。

- **左键打开连接面板**，查看状态读数、开关 Wi-Fi，或连接和断开已配对的蓝牙设备。断开鼠标、键盘前会要求确认。选网和输入密码在系统设置中完成。
- **右键打开应用菜单**，可显示或隐藏灵动岛、进入窗口控制授权或退出。设置中可切换中英文、调整悬停延迟、设置登录自启和减少动态效果。

## 安装

1. 前往 [最新发行版](https://github.com/PoetHeart/MacIsland/releases/latest)，下载通用版 DMG。
2. 打开 DMG，把 **MacIsland.app** 拖进 **Applications**，从“应用程序”启动即可。
3. 升级时先从菜单栏右键退出旧版，再拖入新版替换。

系统要求 **macOS 14.0 及以上**（Apple Silicon / Intel 通用构建；目前实机测试主要在 Apple Silicon 上完成，Intel 仅做过编译检查）。

> [!NOTE]
> 当前发布版本只做了本地 ad-hoc 签名，没有 Apple Developer ID 签名和公证，下载后直接打开可能会被 Gatekeeper 拦住。介意的话可以直接用 Xcode 从源码编译；Release 页面也附带了 SHA-256 校验文件。

## 权限和边界

- **基础悬停和状态读取**：不需要任何额外权限。
- **窗口移动和分屏**：需要手动开启**辅助功能**权限（菜单栏右键 →「窗口控制授权…」），不需要录屏权限。部分使用自定义标题栏的应用、有最小尺寸限制的窗口，或者处于独立全屏 Space 里的窗口，受限于系统或应用本身限制可能无法调整。
- **Wi-Fi 与蓝牙**：状态都在本机通过公开 API 读取，不采集声音，也不读取或保存 Wi-Fi 密码。只有你想显示 Wi-Fi 名称时才需要定位权限；蓝牙仅覆盖公开接口可识别和控制的已配对设备，不保证兼容所有 BLE 外设，连接上蓝牙耳机也不代表系统会自动切过去当默认音频输出。

## 从源码运行

项目使用 Swift、SwiftUI 和 AppKit 编写，仅调用 Apple 公开 API，无第三方依赖。

用支持 Icon Composer 的 Xcode（本次构建使用 27.3）打开 `MacIsland.xcodeproj` 即可直接构建运行，也可以在终端用这两个脚本：

- `./Tests/run-checks.sh`：跑一遍回归检查
- `./scripts/release-dmg.sh`：构建通用 `.app` 并生成 DMG 和校验文件

更详细的模块设计和测试说明见 [开发文档](docs/DEVELOPMENT.md)。
