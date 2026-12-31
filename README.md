<div align="center">

# ![ଘ(੭ˊ꒳ˋ)੭✧　Boring NixOS — NixOS · Flake · Niri](docs/images/boring.svg)

[软件列表](#软件列表) · [全新安装](#全新安装) · [修改与回滚](docs/customization.md) · [系统设计](docs/architecture.md)

</div>

## 为什么叫 Boring

每次刚配好桌面，我都觉得这回能用很久。可过一阵子看腻了，又忍不住从配色开始折腾。

这次，我想让系统**无趣一点**。桌面简洁耐看，工具用起来顺手，打开电脑就能专心做手头的事。

以前的配置越写越复杂，维护起来也越来越累。光是折腾 Emacs 就足以让我筋疲力尽。所以在 Boring 里，我简化了配置结构，也把 Emacs 换成了对我来说更省心的编辑器。

我还尝试用 SOPS 和 age 加密管理令牌、代理订阅等个人数据，把它们和通用配置分开。这样我换机器时能复用同一套配置，别人也可以直接装一套干净的系统。

[![Boring 桌面。从左到右是 Neovim 中的快捷键配置、快捷键面板和 btop，底部是 Rofi 启动器。](docs/images/desktop.png)](docs/images/desktop.png)

<sub>普通版桌面（虚拟机） · 3840 × 2160 · 150% 缩放 · 点击截图查看原图</sub>

<details>
<summary>更多截图　·　快速设置与工作区概览</summary>

**Win + T** 打开[快速设置](config/quick-settings/panel.py)，可以管理通知、查看剪贴板历史、打开网络设置。虚拟机里部分硬件控制不可用。

[![左侧是快速设置和 Foot 终端，右侧是用 Nautilus 打开的配置目录。](docs/images/controls.png)](docs/images/controls.png)

**Win + Tab** 打开 niri 概览。第三个工作区里，左侧是 Neovim 分屏打开的配色和主题配置，右侧是 btop。

[![niri 工作区概览中的 Neovim、btop 和深色波纹背景。](docs/images/overview.png)](docs/images/overview.png)

</details>

## 软件列表

| 用途 | 我的选择 |
| --- | --- |
| 窗口管理 | [niri](config/niri/config.kdl) |
| 状态栏与通知 | [Waybar](config/waybar/) · [Mako](config/mako/config) |
| 应用启动器 | [Rofi](config/rofi/launch.zsh) |
| 剪贴板历史 | [cliphist + wl-clipboard](home/desktop.nix) |
| 锁屏与空闲管理 | [swaylock](config/swaylock/config) · [swayidle](config/swayidle/config) |
| 终端与 Shell | [Foot](config/foot/foot.ini) · [Zsh](config/zsh/.zshrc) |
| 代码编辑器 | [RSCode](home/rscode.nix)（图形界面）· [Neovim](config/nvim/init.lua)（终端） |
| 编程助手 | Codex（`codex`）· Oh My Pi（`omp`），由 [llm-agents.nix](docs/customization.md#更新依赖) 管理 |
| 开发工具 | [nix-index 和 comma 查找命令、nix-direnv 加载项目环境](docs/customization.md#查找命令与加载项目环境) · [nvfetcher 更新源码](docs/customization.md#更新-dark-reader-和本地画板) |
| 中文输入 | [Fcitx 5 + Rime](nixos/input.nix) · [雾凇拼音](config/rime/) |
| 浏览器 | [Chromium](home/chromium.nix) + [Dark Reader](home/dark-reader.nix) |
| 画板 | [Excalidraw 官网与本地渲染](docs/whiteboard.md#官网绘图与本地渲染)（`excalidraw-web`、`excalidraw render`） |
| 与 Agent 共用画板 | [本地 Excalidraw](docs/whiteboard.md)（`board codex api` 打开画板和 Agent，`board link api` 绑定项目） |
| 文件管理 | [Nautilus](nixos/desktop.nix) |
| PDF 与电子书 | [Zathura](home/zathura.nix) |
| 看图与影音播放 | [imv · mpv](home/packages.nix) |
| 系统监控 | [btop](config/btop/btop.conf) |
| 游戏 | [Steam](nixos/desktop.nix) |

我还用 Python 和 GTK 写了两个面板，一个用于[快速设置](config/quick-settings/panel.py)，另一个用于[搜索快捷键](config/shortcuts/shortcuts.py)。

桌面配色选了 [Zenwritten Dark](config/base16.nix)，字体用 [Maple Mono NF CN](config/theme.nix)。[GTK 外观](home/appearance.nix)搭配 Graphite Dark 主题和 Tela Circle 灰色图标。

## 全新安装

我把系统和家目录装在同一块移动硬盘上。在笔记本上保存代码并关机，换到兼容的台式机从这块盘启动，就能接着写。你也可以装在内置空盘上。

用 **x86_64 NixOS Live ISO** 以 UEFI 模式启动，关闭 Secure Boot，连好网络。需要 Wi-Fi 时可运行 `nmtui`。默认使用开源显卡驱动。

> [!WARNING]
> 准备一块 **至少 80 GiB 的独立空盘**。确认写入后脚本会重新分区，无法保留原盘数据，也不支持与已有系统共用一块盘。系统预留 32 GiB 交换文件，未启用全盘加密。

```sh
git clone --depth 1 https://github.com/WallyHao/boring-nixos-config.git
cd boring-nixos-config
sudo bash install.sh
```

按提示选择整盘、填写用户名和主机名。**核对型号、容量和序列号**后确认写入。[脚本](install.sh)会自动分区、挂载、安装系统和引导程序。最后按提示设置密码，重启后在 UEFI 菜单中选择目标盘。

普通安装只复制公共配置，**不会把作者的加密数据、SSH 授权、Git 身份或代理订阅装到目标盘**。默认关闭 SSH 和自动登录。

想先检查一遍，可以把最后一条命令换成 `sudo bash install.sh --dry-run`，预演不会写入目标盘。具体提示和常见问题见[安装指南](docs/installation.md)。

## 重启后会留下什么

根目录 `/` 使用 tmpfs，每次启动都会重建。`/home`、`/nix` 和 `/persist` 保存在盘上。项目、浏览器配置、账户和 Wi-Fi 连接都会保留，手动放进 `/etc` 且未配置持久化的文件会消失。[查看磁盘布局和持久化规则](docs/architecture.md#哪些数据会保留)。

## 改成自己的配置

安装后的配置在 `/persist/boring`，由 NixOS Flakes 和 Home Manager 共同管理。可以从[快捷键](config/keys.nix)、[字体](config/theme.nix)或[常用软件](home/packages.nix)开始，修改后运行 `nixos apply`。

这份配置独立于 GitHub 仓库，`machine.nix` 保存本机的账户名、主机名和磁盘 UUID。[修改与回滚指南](docs/customization.md)用更换启动器快捷键演示如何先试用、再应用，也介绍了更新依赖和回到上一代系统的方法。

---

配色参考 [Zenwritten Dark](https://github.com/zenbones-theme/zenbones.nvim/blob/main/extras/foot/zenwritten_dark.ini) 和 [Koru 的 btop 主题](https://github.com/WallyHao/koru-nixos-dotfiles/blob/b276a4a61197b7831fbbe2e44af418a3b19ae768/home/btop.nix)，键位参考 [niri 默认配置](https://github.com/niri-wm/niri/blob/v26.04/resources/default-config.kdl)。作者的移动盘更新、个人服务和密钥管理见[维护笔记](BORING.md)。
