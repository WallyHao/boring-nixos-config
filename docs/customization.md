# 修改、更新与回滚

[返回首页](../README.md) · [安装指南](installation.md) · [系统设计](architecture.md)

以下命令适用于通过 [install.sh](../install.sh) 安装的系统。配置保存在 `/persist/boring`，由 root 管理。[nixos-cli](../hosts/installed.nix) 已指向这个目录和安装时填写的主机名。

## 第一次修改

假设你想把启动器从 `Win + D` 改到 `Win + Space`。打开快捷键配置。

```sh
cd /persist/boring
sudoedit config/keys.nix
```

找到 `launcher`，把这一行改成下面这样。

```nix
launcher = "Mod+Space";
```

保存后分三步检查并应用。

| 命令 | 效果 |
| --- | --- |
| `nixos apply --eval-only` | 检查配置能否求值，不构建或激活 |
| `nixos apply --no-boot` | 构建并在当前系统试用，不新增启动项 |
| `nixos apply` | 应用配置，后续启动也使用这一代 |

试用时，按 `Win + Space` 看能否打开 Rofi。重新打开 `Win + Shift + /` 快捷键面板，搜索 `Launcher`，面板也应显示新键位。确认满意再执行最后一步。

两个地方都读取 [keys.nix](../config/keys.nix)。[渲染函数](../config/render.nix) 把同一个按键值分别写成 niri 能识别的绑定和面板上的文字。想进一步核对，可以在终端运行 `niri validate`。

## 找到要改的文件

下面的路径都相对于 `/persist/boring`。直接修改源文件，随后运行 `nixos apply`。Home Manager 生成的 `~/.config` 文件通常指向只读的 Nix Store。

| 想改什么 | 从哪里开始 |
| --- | --- |
| 基础配色 | [config/base16.nix](../config/base16.nix) 中的 16 个十六进制色值，省略 `#` |
| 字体、字号、光标和边框 | [config/theme.nix](../config/theme.nix) 中的 `font`、`cursor` 和 `borderWidth` |
| 窗口布局、手势和成组按键 | [config/niri/config.kdl](../config/niri/config.kdl)，成组按键的说明在 [shortcuts.py](../config/shortcuts/shortcuts.py) |
| 输入法和候选框 | [nixos/input.nix](../nixos/input.nix)、[config/rime/](../config/rime/) 和 [Fcitx5 主题](../config/fcitx5/themes/zenwritten/) |
| 终端和 Shell | [config/foot/foot.ini](../config/foot/foot.ini) 和 [config/zsh/.zshrc](../config/zsh/.zshrc) |
| 用户软件 | 在 [home/packages.nix](../home/packages.nix) 的 `home.packages` 列表中增删包名，例如新增一行 `tree` |
| 时区和语言 | [hosts/configuration.nix](../hosts/configuration.nix) 中的 `time.timeZone` 和 `i18n` |

部分程序需要重启才能读到新配置。[RSCode](../home/rscode.nix) 只在文件缺失时生成初始设置。已有用户可以直接在编辑器里修改偏好，或编辑 `~/.rscode/User/settings.json`。

## 更新依赖

`flake.lock` 固定 Nixpkgs、Home Manager 等依赖的版本。先将旧文件备份到配置目录之外，再更新并检查。

```sh
cd /persist/boring
cp flake.lock "$HOME/flake.lock.$(date +%Y%m%d-%H%M%S)"
sudo nix flake update
nixos apply --eval-only
```

检查通过后用 `nixos apply --no-boot` 试用，确认后运行 `nixos apply`。如果只想更新一个输入，例如 RSCode，可以把更新命令换成 `sudo nix flake update rscode`。

## 获取仓库的新改动

安装脚本只复制构建需要的文件。`/persist/boring` 没有 Git 历史，更新 Flake 依赖也不会带来仓库里的新主题或脚本。可以在家目录另存一份仓库，对比感兴趣的文件。

```sh
git clone --depth 1 https://github.com/WallyHao/boring-nixos-config.git ~/Workspace/boring-nixos-config
cd ~/Workspace/boring-nixos-config
diff -u /persist/boring/config/keys.nix config/keys.nix
```

已有工作副本时，在该副本中执行 `git pull --ff-only` 即可。把需要的修改合并到本机配置，保留 `/persist/boring/machine.nix`。整仓覆盖会带入个人文件，也可能丢失本机磁盘信息。只想查看变更时，可以直接浏览 GitHub 上的提交记录。

## 回到上一代

- **仅在试用**　如果只执行了 `nixos apply --no-boot`，重启后选择原来的启动项。
- **已经应用**　用 `nixos generation list` 查看系统代。先运行 `nixos generation rollback --dry` 确认目标，再运行 `nixos generation rollback`。
- **新系统无法启动**　在 systemd-boot 菜单里选择仍保留的旧系统代。

回滚系统代会切换系统软件和配置，`/home` 与 `/persist` 中的文件仍保留当前内容。下次重建前记得撤销有问题的源码修改，必要时恢复备份的 `flake.lock`。
