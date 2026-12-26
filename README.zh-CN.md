# Omarchy Mouse Lab

![在 G PRO Wireless 的鼠标图上查看前进、后退和中键](docs/images/assignments-zh-CN.png)

[English](README.md) · [下载发行版](https://github.com/ZhaoPuEE/omarchy-mouse-lab/releases) · [验证记录](research/evidence.md)

**在 Omarchy Linux 上换鼠标，也能沿用熟悉的操作。** 用一套共享配置管理按键、宏、桌面速度和滚轮。每只鼠标单独校准传感器基准，也可以随时切回独立配置。

配置即改即用。关闭 Qt 窗口后，Hyprland 继续执行按键、宏和滚轮规则，无需额外的 Mouse Lab 后台进程。配置只保存在这台电脑上，不写入鼠标板载存储。

## 安装

首个预览版面向 **Omarchy 4.5 与 Hyprland 0.56 的 Lua 配置**。请在 Omarchy 会话中以普通用户执行。安装脚本会备份受影响的文件，重载 Hyprland 并检查错误。备份目录为 `~/.local/state/omarchy-mouse-lab/backups/`。

**直接安装 x86_64 预编译包**。从 [v0.1.1](https://github.com/ZhaoPuEE/omarchy-mouse-lab/releases/tag/v0.1.1) 下载软件包和 `SHA256SUMS` 到同一个目录，在该目录执行下面的命令。

```sh
sha256sum -c SHA256SUMS
sudo pacman -U ./omarchy-mouse-lab-0.1.1-1-x86_64.pkg.tar.zst
omarchy-mouse-lab-setup install
omarchy-mouse-lab bar show
omarchy-mouse-lab
```

**从源码安装**。已安装预编译包的用户可以跳过这一步。

```sh
sudo pacman -S --needed base-devel git qt6-base qt6-declarative qt6-svg qt6-wayland lua python
git clone https://github.com/ZhaoPuEE/omarchy-mouse-lab.git
cd omarchy-mouse-lab
bin/install
omarchy-mouse-lab
```

只想安装到当前用户时，把上面的 `bin/install` 换成 `bin/install-user`。请确认桌面会话的 PATH 包含 `~/.local/bin`。只预览界面时，在源码目录运行 `bin/build` 和 `build/omarchy-mouse-lab demo`。演示配置仅保存在内存中，本文截图均来自演示模式。

## 外观

点击右上角齿轮，在「外观」选择 **跟随系统、浅色或深色**。默认跟随 Omarchy，切换桌面主题时窗口会同步更新。手动选择浅色或深色会立即生效，重启后保留。强调色会根据背景自动调整对比度。

外观单独保存在 `~/.config/omarchy-mouse-lab/appearance`，不修改系统主题，也不会影响任何一只鼠标的配置。

![使用 Catppuccin Latte 主题的浅色界面](docs/images/light-zh-CN.png)

## 换一只鼠标

1. 在顶部选中第一只鼠标。点击图上的圆点或标签，分配按键。新安装默认保留鼠标原始按键行为。
2. 在「灵敏度」填写当前硬件 DPI。若设备返回了传感器读数，可以点「使用读数」。点击彩色圆点启用线性速度，点击上方大数字编辑当前档。
3. 打开底部配置菜单，选择「将当前配置设为共享」。切换到第二只鼠标，填写它自己的基准值，再点「使用共享配置」。
4. 此后修改会同步到关联鼠标。需要单独调整时，选「使用独立副本」。先前保存的旧版三鼠配置在迁移时保持独立。

| 淡绿色 G304 X | 浆果红 A7 Pro |
| --- | --- |
| ![G304 X](docs/images/mint.png) | ![A7 Pro](docs/images/berry.png) |

### 按键、快捷键和宏

![独立按键、组合键和预设](docs/images/shortcuts-zh-CN.png)

- **G5 前进、G4 后退、G3 中键**对应标准鼠标按钮 276、275、274。可以分配单键、F1 至 F12、媒体键或组合键，也可以禁用或恢复默认。
- 选择 Super+C、Super+V 时，程序可以调用 Omarchy 注册的桌面动作。被桌面拦截的快捷键可以手动组合。键盘上的 Fn 只有在硬件上报受支持的键值时才能录入。
- 选择「宏」，填入名称，录制或逐步添加按键，修改间隔，点击「保存并分配」。支持再次编辑和删除。一次点击播放一次，最多 100 步，步间延迟为 65 至 10000 毫秒。按键会发往当前焦点窗口，请勿录制密码，播放时避免切换窗口。
- 空格切换鼠标，Ctrl+Z 撤销，Ctrl+Shift+Z 重做，? 查看快捷键，Q 退出。撤销历史仅在本次会话有效。

### 灵敏度与滚轮

| 灵敏度 | 滚轮 |
| --- | --- |
| ![五色灵敏度档位](docs/images/sensitivity-zh-CN.png) | ![在编号列表中测试滚动速度](docs/images/wheel-zh-CN.png) |

**等效 DPI** 表示桌面速度目标。线性模式以「目标值 ÷ 传感器基准」计算倍率。例如硬件是 800 DPI，想把桌面速度降低四分之一，就把目标填成 600。每份配置支持 1 至 5 档，数值范围为 50 至 50000，各关联鼠标的倍率需保持在 0.05 到 10 之间。

硬件读数未知时，初始基准为 800。按过硬件 DPI 键后请重新核对。使用原始输入的游戏可能不受桌面倍率影响。不同鼠标移动同样距离时的实际差异仍需[物理测量](research/gain.md)。

滚轮页可调整速度和自然滚动，在右侧列表直接试滚。可以单独启用 HopToDesk 窗口反转，切回本机时恢复方向。

## 兼容范围

| 设备 | 当前证据 |
| --- | --- |
| Logitech G PRO Wireless | 在 Omarchy 4.5.0-3、Hyprland 0.56.2 上实测到 2.4 GHz 连接、电量和配置加载。本轮实时 DPI 查询未返回有效值 |
| Logitech G304 X | 已实现专用布局，验证了旧配置迁移。2.4 GHz 物理按键待复测 |
| MCHOSE A7 Pro | 已实现专用布局，验证了旧配置迁移。蓝牙和接收器操作待实测 |
| 其他 USB、蓝牙鼠标 | 实验性支持。需要 Linux 已识别为相对指针，并可匹配 Hyprland 设备名。无法区分有线和接收器时显示 USB |

目前按型号分组，同款双鼠无法分别设置。切换连接方式后名称可能变化，请打开一次程序核对识别结果。配对由系统完成。程序使用现有 Linux 驱动，仅在已有权限时对识别出的部分罗技设备发起 HID++ 读数查询，不申请全局 USB 访问权限。

## 状态栏和维护

```sh
omarchy-mouse-lab devices --json
omarchy-mouse-lab check --json
omarchy-mouse-lab bar show
omarchy-mouse-lab bar hide
OML_LANGUAGE=zh-CN omarchy-mouse-lab
```

- Omarchy Shell 图标左键打开，右键隐藏，可在窗口右上角重新显示。界面可跟随系统主题强调色和语言。想让本应用单独使用中文，可以在 `~/.config/omarchy-mouse-lab/language` 写入 `zh-CN`。
- 本机配置保存在 `~/.config/omarchy-mouse-lab/lab.json`，程序会生成同目录的 `lab.lua`。首次运行安装脚本会导入旧版三鼠配置。
- 运行时文件位于 `~/.config/hypr/oml*.lua`。标准安装会在 `hyprland.lua` 加入带标记的片段。旧版用户沿用已有的子映射和系统按键重映射。自定义配置可能拦截按键，遇到问题先用 `hyprctl configerrors` 检查。非标准加载顺序请参考[安装脚本](bin/omarchy-mouse-lab-setup)。
- **卸载前先运行** `omarchy-mouse-lab-setup remove`。系统包用户再执行 `sudo pacman -R omarchy-mouse-lab`。用户级安装可移除 `~/.local/bin` 下两个同名前缀的程序，以及 `~/.local/share` 中对应的启动器、图标、许可证和集成文件。个人配置和备份会保留。

## 参与验证

运行 `bin/test` 可执行 Qt 配置测试、真实界面的离屏交互测试、Lua 模拟回放、安装回滚和离线计量测试。[研究计划](research/README.md)和[实验模板](research/record.md)列出了实机验证方法。报告问题时请附型号、连接方式、系统版本、预期行为和最短复现步骤，移除序列号、个人宏和完整配置。

独立项目，产品名称只用于标识对应设备，鼠标图片为示意图。主题和翻译代码参考 Omarchy 应用模板。[MIT 许可证](LICENSE)。
