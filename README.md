<div align="center">

# ଘ(੭ˊ꒳ˋ)੭✧　Boring NixOS

**一块移动硬盘，两台电脑，同一个开发环境。**

NixOS Flakes　·　Home Manager　·　niri　·　Zenwritten

[日常使用](#日常使用) · [开发与游戏](#开发与游戏) · [网络代理](#网络代理) · [密钥管理](#密钥管理) · [公共配置](#公共配置) · [更新系统](#更新系统) · [恢复私钥](identities/README.md)

</div>

---

Boring 装在致态 SPIRIT PREMIUM 1 TB 移动硬盘上。笔记本 Huginn 和台式机 Mjolnir 共用主机名 `boring`、家目录和系统代。换机时先**彻底关机**，再把硬盘接到另一台电脑，从 UEFI 启动菜单选择移动盘。

> [!IMPORTANT]
> 这是针对两台指定设备的个人配置。系统自动登录，磁盘未加密。SOPS 保护仓库中的凭据，硬盘上的源码、浏览器会话和应用登录状态仍需妥善保管。

## 日常使用

进入桌面后，在 Foot 窗口输入 age 口令。误关窗口时按 **Win + U**，或点击顶栏的锁。解锁成功后锁会消失。首次恢复账号请先阅读[私钥恢复指南](identities/README.md)。

| 要做的事 | 快捷键 |
| :--- | :--- |
| 打开终端 / 搜索命令 | `Win + Enter` / `Win + D` |
| 打开文件管理器 / Chromium | `Win + E` / `Win + B` |
| 快速设置 / MetaCubeXD | `Win + T` / `Win + P` |
| 查看全部快捷键 / 关闭面板 | `Win + Shift + /` / `Esc` |
| 查看窗口概览 | `Win + Tab` |
| 移动窗口或列 | `Win + Shift` 加方向键或 `H J K L` |
| 切换工作区 / 将当前列送到工作区 | `Win + 1–9` / `Win + Shift + 1–9` |
| 上一个 / 下一个工作区 | `Win + PgUp` / `Win + PgDn` |
| 切换工作区 / 在当前工作区切换列 | `Win + 滚轮` / `Win + Shift + 滚轮` |
| 全屏截图 / 交互截图 | `Win + S` / `Win + Shift + S` |
| 切换输入法 | `Ctrl + Space` |
| 锁屏 / 关闭显示器 | `Win + Alt + L` / `Win + Shift + P` |
| 退出桌面会话 | `Win + Shift + E` |

快速设置只在打开时运行。可调音量和亮度、查看电池与 `/persist` 剩余空间、切换勿扰模式、搜索剪贴板历史或启动 btop。没有背光设备时，亮度项保留并置灰。网络连接单独用 `nmtui` 管理。

空闲 5 分钟锁屏，10 分钟关闭显示器，笔记本合盖挂起。应用可以阻止空闲计时。挂起时请保持硬盘连接。

## 开发与游戏

| 应用 | 启动方式 | 使用说明 |
| :--- | :--- | :--- |
| [Lithe](home/lithe.nix) | `lithe .` | 在当前项目打开编辑器。首次使用 Boring 深色主题和 Maple Mono NF CN，后续保留个人设置。 |
| [Oh My Pi](home/omp.nix) | `omp` | 在项目目录启动，或在启动器中选择 `omp`。首次运行时配置模型提供方。 |
| [Codex CLI](home/codex.nix) | `codex` | 先解锁并确认 Mihomo 正常，首次使用运行 `codex login`。 |
| [GitHub CLI](home/github.nix) | `gh api user --jq .login` | 解锁后检查当前 GitHub 账号，HTTPS Git 也使用此凭据。 |
| Steam | 启动器中选择 `steam` | 首次运行等待客户端更新并登录。默认游戏库随家目录持久化。 |

Lithe 使用原生布局和快捷键，界面缩放为 150%。Huginn 上优先用 RTX 4060 渲染。完全退出后运行 `__NV_PRIME_RENDER_OFFLOAD=0 lithe .` 可临时使用默认显卡。内置 Zsh 会清除本次自动设置的独显选项。Mjolnir 沿用原有显卡选择。

Lithe、Oh My Pi 和桌面共用[配色表](config/base16.nix)。Lithe 的主题文件由 Home Manager 同步，个人偏好只在首次初始化时写入。AI 工具的登录信息和会话保留在仓库外。

Home Manager 从源码构建并启用 [Lithe 的 Codex 插件](home/lithe-codex.nix)。用 `lithe .` 打开项目，点击右侧机器人图标 → **New Codex conversation**，即可使用本机 Codex CLI 的登录。更新插件后完全退出并重新打开 Lithe。

按 **Ctrl + ,** 打开 **Settings → Keymap**，搜索 `tool.agents`，点击 **Toggle Agents** 右侧的 **+**，按下想用的组合键（例如 **Alt + 8**），再点 **OK**。同样可以搜索 `tool.terminal` 修改终端快捷键。重建系统会保留这些个人设置。

桌面默认使用核显。需要独显的游戏可在 Steam 启动选项中填入以下内容。系统未额外开放远程畅玩和局域网传输端口。

```sh
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia %command%
```

## 网络代理

按 **Win + P** 打开 MetaCubeXD，在 **Proxies** 中为 **Proxy** 选择节点。关闭面板后 Mihomo 继续运行。订阅每天刷新，服务重启后节点选择和缓存可能重置。

| 流量 | 路由 |
| :--- | :--- |
| Chromium | 外网走 `127.0.0.1:7890`，代理不可用时外网访问失败。回环、私网和链路本地 IP、单段主机名及本地域名直连。 |
| Codex CLI | 启动时设置 HTTP 和 HTTPS 代理，排除本机回环地址。子进程可能继承这些变量。 |
| Steam、steam-run | 使用 Mihomo 访问社区和商店。支持 `no_proxy` 的客户端直连本机、`steamcontent.com` 和 `steamserver.net`。游戏可能继承这些变量。 |
| Oh My Pi、其他终端程序 | 默认不设置代理。没有全局代理、DNS 覆盖或 TUN。 |

Chromium 按地址栏中的主机名判断绕过规则，包含 `.localhost`、`.local` 和 `.home.arpa`。普通域名即使解析到内网地址，也可能先交给代理。

```sh
systemctl --user status mihomo.service
systemctl --user start metacubexd.service
```

面板使用专用 Chromium 临时配置访问 `http://127.0.0.1:9090/ui/`。SOPS 向专用配置提供控制器令牌，普通窗口需要单独认证。关闭窗口后面板偏好会丢失。普通 Chromium 使用固定版本的 Dark Reader，扩展可读写网页内容。

## 密钥管理

口令每四个字符分一组，灰色表示已完成，橙色表示正在输入。分组间距只用于显示，手动输入的空格会计入口令。掩码会显示口令长度。

| 操作 | 按键 |
| --- | --- |
| 删除一个字符 / 一组 | `Backspace` / `Ctrl + W` |
| 清空 / 暂时跳过 | `Ctrl + U` / `Ctrl + C` |
| 重新打开解锁窗口 | `Win + U` 或 `systemctl --user start age-unlock.service` |

[加密私钥](identities/)和 [SOPS 密文](secrets/)随仓库公开。恢复时需要匹配的口令。解锁服务读取 `~/.config/sops/age/keys.txt.age`，将私钥解密到 `$XDG_RUNTIME_DIR/age/keys.txt`。锁屏和挂起不会清除运行时凭据，同一用户的进程可以读取它们。有线网络和 SSH 不依赖解锁。

| 加密文件 | 内容与用途 |
| --- | --- |
| [network.yaml](secrets/network.yaml) | 已有 Wi-Fi 连接的密码。保留 `802-11-wireless-security.psk:` 前缀。无活动 Wi-Fi 时尝试连接，可运行 `systemctl --user start wifi-after-unlock.service` 重试。 |
| [services.yaml](secrets/services.yaml) | `verification` 用于确认解密成功。 |
| [mihomo.yaml](secrets/mihomo.yaml) | 单条 HTTPS 订阅地址和十六进制控制器令牌。地址中的单引号编码为 `%27`。 |
| [development.yaml](secrets/development.yaml) | `github/token` 保存细粒度令牌。解锁后生成 `$XDG_RUNTIME_DIR/gh/hosts.yml`，不向全局环境导出令牌。SSH 仓库继续使用 SSH 凭据。 |

更换 GitHub 令牌时，在项目根目录执行以下命令。保留 YAML 的层级结构，确认新令牌可用后再撤销旧令牌。

```sh
sops edit secrets/development.yaml
nixos apply
systemctl --user restart sops-nix.service
gh api user --jq .login
```

只重启服务会重新读取当前系统代的密文。修改文件后先应用配置。SOPS 编辑器禁用了交换文件、备份和持久化撤销。不要将明文凭据放进 Git、命令参数、剪贴板历史或截图。

## 公共配置

| 想调整的内容 | 修改位置 | 生效范围 |
| --- | --- | --- |
| 基础配色 | [base16.nix](config/base16.nix) | 16 个不带 `#` 的色值。桌面、终端、编辑器和浏览器共用。 |
| 字体与补充色 | [theme.nix](config/theme.nix) | `font.family`、`font.points`、`font.pixels` 分开设置。保留 Foot 的亮色和启动器、工作区的灰色选中背景。 |
| 代理 | [proxy.nix](config/proxy.nix) | Mihomo 监听端口、面板地址、Chromium、Codex 与 Steam 各自的绕过规则。 |
| 单项快捷键 | [keys.nix](config/keys.nix) | niri、快捷键面板和顶栏解锁提示共用。比如修改 `unlock` 会同时更新这三处。 |
| 快捷键动作与组合 | [config.kdl](config/niri/config.kdl) · [shortcuts.py](config/shortcuts/shortcuts.py) | 直接查看或修改原始命令。方向、数字、滚轮及硬件键以成组方式展示，改动时同步检查面板文字。 |

[渲染规则](config/render.nix)在 Nix 构建阶段替换模板中的标记。例如 `#@{base00}` 生成背景色，`@{bind.terminal}` 生成 niri 按键，`@{label.terminal}` 生成面板文字。应用读取生成后的原生文件，无需额外的运行时命令或 Shell 别名。修改后按下节应用配置，运行中的应用可能需要重启。

在 Boring 上可直接查看当前生效的配置：

```sh
cat ~/.config/niri/config.kdl
cat ~/.config/waybar/style.css
cat ~/.config/foot/foot.ini
```

## 更新系统

### 在 Boring 上更新

在 `~/Workspace/boring-nixos-config` 修改配置。先用 `git add` 纳入新增文件，再从任意目录运行以下命令。nixos-cli 默认使用该工作目录中的 `#boring`，通过 sudo 激活。系统中的 `/etc/nixos/boring-nixos-config` 是只读快照。

```sh
nixos apply --no-activate --no-boot --eval-only
nixos apply
```

### 在 Huginn 上更新移动盘

从笔记本内置系统启动，接入移动盘并关闭占用该盘的程序。先同步两个工作副本，避免下次在 Boring 上运行 `nixos apply` 时重新应用旧配置。

```sh
cd ~/Workspace/boring-nixos-config
bash update-usb.sh
```

脚本自动卸载桌面挂载，核对目标盘并更新外置引导，保留上一代。首次更新会记录 SSH 主机公钥。看到 `Safe to disconnect` 后再拔盘。请勿在内置系统上直接切换到 Boring 配置。

### 通过 SSH 维护

从移动盘启动后，在可信局域网的 Huginn 上执行以下命令。若 mDNS 不可用，可在最后一个参数前加 `-o HostName=主机IP`。

```sh
ssh -F /persist/home/wallyhao/.ssh/boring.conf boring
```

SSH 在所有接口开放 TCP 22，仅允许 wallyhao 使用公钥登录。客户端私钥仅保存在 Huginn，移动盘的主机私钥保存在 `/persist/ssh`。撤销笔记本授权时移除 `nixos/ssh.nix` 中对应的 `keyFiles` 项并重新部署。

## 两台机器之间切换

| 机器 | 处理器与显卡 | 桌面显示 |
| --- | --- | --- |
| Huginn · Legion Y7000 IRX9 | i7-13650HX，Intel 核显，RTX 4060 Laptop | 混合显卡模式下优先 i915，独显可供应用按需使用 |
| Mjolnir · MAG B650M MORTAR WIFI | Ryzen 7 9700X，AMD 核显，RTX 3090 | 显示器接主板，niri 使用 AMD 核显，RTX 3090 按需使用 |

关机并等待断电后再换机，不要在挂起时拔盘。两台机器都用 UEFI 启动菜单选择同一块 USB 盘，无需重建或选择硬件配置。系统未配置 Secure Boot 签名。数据和浏览器会话随盘移动，请保管好硬盘。

`hosts/boring/hardware.nix` 同时提供 Intel 和 AMD 微码。udev 只为 i915 或 amdgpu 提供渲染设备别名，两个平台的 NVIDIA 独显都不会抢占该别名。若设备缺失，greetd 最多等 10 秒，随后由 niri 自动探测。屏幕分辨率和缩放由 niri 自动选择。合盖策略只在有盖子开关的设备上生效。

首次在每台机器启动后，检查渲染设备和输出。第二条命令在笔记本上应显示 `i915`，台式机上应显示 `amdgpu`。

```sh
readlink -f /dev/dri/boring-render
basename "$(readlink -f /sys/class/drm/$(basename "$(readlink -f /dev/dri/boring-render)")/device/driver)"
niri msg outputs
nvidia-smi
```

两台机器均可为单个支持 NVIDIA PRIME 的程序指定 `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia`。系统不全局强制应用使用独显。

## 持久化与存储

根目录为 4 GiB tmpfs，家目录完整持久化。系统身份、账户状态、网络、蓝牙和日志保存在 `/persist`。优先使用 zram。32 GiB 磁盘交换文件每次启动使用新的随机密钥，禁用休眠到磁盘。没有另外加密磁盘。自动登录意味着重启即可进入桌面，锁屏无法保护关机后可读取的文件。

## 桌面细节

Home Manager 在家目录下创建 Documents、Downloads、Pictures 和 Workspace。XDG 项目目录指向 `~/Workspace`，Niri 截图保存到 `~/Pictures/Screenshots`。系统重建不清理用户自行创建的目录。

- 顶栏左侧显示 ଘ(੭ˊ꒳ˋ)੭✧ 和工作区，当前工作区使用灰底和暖橙色文字。右侧日期与星期使用灰色，时钟使用柔和的青色。
- `Win + D` 打开底部命令栏。列表忽略隐藏文件和单独的 `[`，最近选择的 50 个程序优先。缓存位于 `~/.cache/rofi/commands`，只记录程序名。支持引号包围的参数，不执行管道或命令替换。
- Zsh 以灰色显示上级目录，暖橙色突出当前位置。eza 用灰蓝色显示目录名，灰色显示日期。路径最多占半行、上限 56 列，过长时从左侧省略。上一条命令失败后箭头变红。

## 仓库导航

| 目录 | 内容 |
| --- | --- |
| [hosts/boring](hosts/boring/) | 主机入口、硬件和挂载配置 |
| [nixos](nixos/) | 系统服务、驱动、网络与桌面 |
| [home](home/) | Home Manager 模块和应用封装 |
| [config](config/) | 应用原生配置、配色与快捷键 |
| [tests](tests/) | 便携性检查和虚拟机测试 |

## 构建与验证

```sh
nix build --no-link --print-out-paths .#nixosConfigurations.boring.config.system.build.toplevel
nix flake check
```

日常构建直接打印 Nix Store 路径，避免在仓库根目录生成 `result`。需要保留构建结果时，可将 `--no-link` 换成 `--out-link "$HOME/.cache/boring-system"`。USB 安装和更新脚本会在临时目录创建链接，退出时自动清理。

便携配置测试检查微码、显卡与网卡驱动、渲染设备选择规则和移动盘挂载。账户测试验证改密和重启持久化。桌面测试通过虚拟机内的 Weston 提供嵌套显示，检查 greetd、niri、用户服务、foot、Rofi 和锁屏。Weston 只用于测试。虚拟机不覆盖物理显卡、固件引导、无线网络、真实密码库或合盖唤醒。

参考 [niri 26.04 默认按键](https://github.com/niri-wm/niri/blob/v26.04/resources/default-config.kdl)、[Zenwritten Dark](https://github.com/zenbones-theme/zenbones.nvim/blob/main/extras/foot/zenwritten_dark.ini) 与 [Koru 的 btop 配色方法](https://github.com/WallyHao/koru-nixos-dotfiles/blob/b276a4a61197b7831fbbe2e44af418a3b19ae768/home/btop.nix)。

## 历史迁移

> [!CAUTION]
> 以下步骤仅适用于最初的 Ember 迁移，会删除旧系统与原家目录。已安装 Boring 的移动盘请使用[日常更新流程](#更新系统)。

<details>
<summary>展开 Ember 一次性迁移记录</summary>

在 Huginn 的普通终端中运行，使用 wallyhao 账户。保持外置盘连接，关闭正在修改外置盘文件的程序，保持外置 EFI 未挂载。切勿将内置系统切换到 Boring 配置。

```sh
cd ~/Workspace/boring-nixos-config
bash install-usb.sh --remove-ember
```

**此操作会删除外置盘上 Ember 的旧系统和原家目录。** 脚本只用于本机这一次迁移。它会尝试卸载桌面自动挂载的 EMBER_SYSTEM，若目录正在使用则停止。它先构建系统，核对 USB 设备身份，再通过本机 sudo 请求授权。第二次密码提示来自目标系统的 passwd，请输入两次新密码。不要把密码写进命令、配置或聊天。

- 要求本机 `~/Documents/EMBER-backup-2026-12-23` 中存在成功校验标记，并重新用 rsync 比对文件内容和元数据。这一步可能耗时数分钟。
- 比对范围为外置盘 `@persist/home/wallyhao`。仅排除 `.cache/`、`Workspace/.uv-cache/`、`Workspace/xct-rl/.cache/uv/`。备份可能含凭据，目录权限为 0700，未另行加密。
- 不新增备份，不修改已有备份。旧 EFI 启动文件、Nix store、系统账户及网络等系统状态不在用户备份中。旧系统删除后不能靠这份备份完整恢复。
- 沿用分区表和文件系统，创建独立的 `@boring-nix`、`@boring-persist`、`@boring-home` 和 `@boring-swap`。安装检查通过后删除旧的 `@nix` 和 `@persist`，文件系统卷标改为 BORING_EFI 和 BORING_SYSTEM。GPT 分区名及 UUID 保持原状。新家目录不自动导入旧配置或凭据。
- 安装 systemd-boot 到外置 EFI，替换可移动介质启动入口，清理旧的 NixOS 启动项。不写内置 EFI 或固件启动顺序。
- 若中途失败，请保留终端报错，从内置系统排查。脚本遇到同名子卷会停止，不会删除或覆盖它们。不要用整盘格式化命令。

安装检查通过后重启，用固件启动菜单选择致态 USB 硬盘。不要在外置系统运行时拔盘。进入桌面后验证挂载、交换文件和登录权限。

```sh
findmnt /boot
findmnt /home
findmnt /persist
swapon --show
systemctl --failed
systemctl --user --failed
sudo -v
```

</details>
