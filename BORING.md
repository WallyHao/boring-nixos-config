<div align="center">

# Boring 移动盘维护笔记

NixOS Flakes　·　Home Manager　·　niri　·　Zenwritten

</div>

---

## 个人模式全新安装

从 NixOS Live ISO 启动，按[全新安装](README.md#全新安装)准备一块空盘。在仓库目录运行 `sudo bash install.sh --personal`。分区前需要输入 age 口令。脚本核对公钥后，安装 `wallyhao` 账户、加密身份、SOPS 密文、笔记本的 SSH 公钥授权、自动登录、代理和个人显卡配置。进入桌面后需再次解锁。新安装使用 `/persist/boring` 中的配置运行 `nixos apply`。

以下笔记针对原有的 Boring 移动盘。新安装的系统请参考[修改与回滚指南](docs/customization.md)。

## 日常使用

进入桌面后，在 Foot 窗口输入 age 口令。误关窗口时按 **Win + U**，或点击顶栏的锁。解锁成功后锁会消失。首次恢复账号请先阅读[私钥恢复指南](identities/README.md)。

| 要做的事 | 快捷键 |
| :--- | :--- |
| 打开终端 / 搜索命令 | `Win + Enter` / `Win + D` |
| 搜索剪贴板历史 | `Win + V` |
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

快速设置只在打开时运行。可调音量和亮度、查看电池与 `/persist` 剩余空间、切换勿扰模式、搜索剪贴板历史或启动 btop。没有背光设备时，亮度项保留并置灰。Network 旁的 Manage 会在 Foot 中打开 `nmtui`。Bluetooth 旁的 Manage 可以开关适配器、扫描设备（20 秒后结束）、配对及连接或断开设备。没有适配器时显示不可用。History 和 `Win + V` 共用同一个 Rofi 列表，按 Esc 取消会保留当前剪贴板。

空闲时不自动锁屏或熄屏。笔记本合盖仍会挂起，挂起前不自动锁屏。离开时可按 `Win + Alt + L` 手动锁屏。挂起时请保持硬盘连接。

## 开发与游戏

| 应用 | 启动方式 | 使用说明 |
| :--- | :--- | :--- |
| [RSCode](home/rscode.nix) | `rscode .` | 在当前项目打开编辑器，首次使用 Maple Mono NF CN 和桌面深色配色。 |
| [Zathura](home/zathura.nix) | `zathura 文件.pdf` | 默认 PDF 查看器。界面跟随 Boring 配色与 Maple Mono NF CN，文档保留原色。 |
| [Oh My Pi](home/omp.nix) | `omp` | 在项目目录启动，或在启动器中选择 `omp`。个人版每个会话最多同时运行 6 个子代理。首次运行时配置模型提供方。 |
| [ChatGPT 桌面版](home/packages.nix) | `chatgpt` | 先解锁并确认 Mihomo 正常，再从启动器或终端打开。 |
| [Codex CLI](pkgs/codex.nix) | `codex` | 先解锁并确认 Mihomo 正常，首次使用运行 `codex login`。 |
| [GitHub CLI](home/github.nix) | `gh api user --jq .login` | 解锁后检查当前 GitHub 账号，HTTPS Git 也使用此凭据。 |
| Steam | 启动器中选择 `steam` | 首次运行等待客户端更新并登录。默认游戏库随家目录持久化。 |

RSCode 使用[上游 Nix 包](https://github.com/rokartur/rscode)，由 flake.lock 固定版本。首次启动前，Home Manager 根据[桌面配色](config/base16.nix)生成 `~/.rscode/User/settings.json`。已有设置会保留，可在编辑器中继续修改。

RSCode 通过 XWayland 启动，与 Foot 共用 [主题字号](config/theme.nix) `font.pixels`（当前为 22px）。编辑器和内置终端的基础字号保持 13px。启动脚本将主题字号除以 13，再乘以 Niri 当前屏幕的缩放比例，侧栏和菜单同步缩放。切换到缩放比例不同的屏幕后，需完全退出并重新启动 RSCode。

当前 RSCode 1.151.0.5 的布局补丁仅适用于 x86_64 Linux，升级后自动停用。升级时检查窗口顶部是否重新出现空白。RSCode 由 Niri 管理标题栏，默认保留文件树、标签页和状态栏。`Ctrl+Shift+E` 开合文件树，`Ctrl+Shift+X` 开合插件面板。交替按这两个快捷键可直接切换面板。按 `Alt` 临时显示菜单。先按 `Ctrl+K`，松开后按 `Z` 可切换专注模式，隐藏侧栏、标签和状态栏，保留行号和 Niri 窗口布局。

`codex-shared` 连接用户服务提供的本地共享会话，普通 `codex` 独立运行。AI 工具的登录信息和会话保留在仓库外。

个人版 OMP 在模型支持时启用扩展上下文，普通摘要压缩保留近期原文的预算为 64,000 tokens，自动生成的交接文档会保存到磁盘。项目记忆保存在本地，后台提取记忆时可能把会话内容发送给配置的模型并消耗额度。用 `/extended-context status` 和 `/memory stats` 查看状态。

桌面默认使用核显。需要独显的游戏可在 Steam 启动选项中填入以下内容。系统未额外开放远程畅玩和局域网传输端口。

```sh
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia %command%
```

## 网络代理

按 **Win + P** 打开 MetaCubeXD，在 **Proxies** 中为 **Proxy** 选择节点。关闭面板后 Mihomo 继续运行。订阅每天刷新，每半小时检查订阅是否需要写入加密缓存，缺少订阅且下载失败时每两分钟重试。服务重启后节点选择可能重置。

Mihomo 在规则模式下直连南科大 `sustech.edu.cn` 及其所有子域名、[常用系统](https://www.sustech.edu.cn/zh/common-systems.html)中的雨课堂和化学品管理平台，以及[微信文件传输助手](https://filehelper.weixin.qq.com/)的网页、登录、文件传输和静态资源域名。具体规则见 [mihomo.nix](home/mihomo.nix)。

| 流量 | 路由 |
| :--- | :--- |
| Chromium、ChatGPT 桌面窗口 | 外网走 `127.0.0.1:7890`，代理不可用时外网访问失败。回环、私网和链路本地 IP、单段主机名及本地域名直连。 |
| ChatGPT 后台进程、Codex CLI、Oh My Pi | 启动时设置 HTTP 和 HTTPS 代理，排除本机回环地址。OMP 还会设置 `PI_PROXY`。子进程可能继承这些变量。 |
| Steam、steam-run | 使用 Mihomo 访问社区和商店。支持 `no_proxy` 的客户端直连本机、`steamcontent.com` 和 `steamserver.net`。游戏可能继承这些变量。 |
| Nix、nixos-cli | `nix` 与 `nixos` wrapper 设置 HTTP 和 HTTPS 代理，排除本机回环地址；`nixos apply` 提权时保留代理变量。 |
| 其他终端程序 | 默认不设置代理。没有全局代理、DNS 覆盖或 TUN。 |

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
| 基础配色 | [base16.nix](config/base16.nix) | 16 个不带 `#` 的色值。桌面、终端、编辑器、PDF 查看器和浏览器共用。 |
| 字体与补充色 | [theme.nix](config/theme.nix) | `font.family`、`font.points`、`font.pixels` 分开设置。保留 Foot 的亮色和启动器、工作区的灰色选中背景。 |
| 边框宽度 | [theme.nix](config/theme.nix) | `borderWidth` 同时控制 niri 窗口、Waybar 左右模块、Rofi 命令栏和 Fcitx 5 候选框，默认 2 像素。 |
| 代理 | [proxy.nix](config/proxy.nix) | Mihomo 监听端口、面板地址、Chromium、ChatGPT、Codex、OMP、Nix 与 Steam 各自的绕过规则。 |
| 单项快捷键 | [keys.nix](config/keys.nix) | niri、快捷键面板和顶栏解锁提示共用。比如修改 `unlock` 会同时更新这三处。 |
| 快捷键动作与组合 | [config.kdl](config/niri/config.kdl) · [shortcuts.py](config/shortcuts/shortcuts.py) | 直接查看或修改原始命令。方向、数字、滚轮及硬件键以成组方式展示，改动时同步检查面板文字。 |

[渲染规则](config/render.nix)在 Nix 构建阶段替换模板中的标记。例如 `#@{base00}` 生成背景色，`@{bind.terminal}` 生成 niri 按键，`@{label.terminal}` 生成面板文字。应用读取生成后的原生文件，无需额外的运行时命令或 Shell 别名。修改后按[更新系统](#更新系统)中的步骤应用配置，运行中的应用可能需要重启。

在 Boring 上可直接查看当前生效的配置：

```sh
cat ~/.config/niri/config.kdl
cat ~/.config/waybar/style.css
cat ~/.config/foot/foot.ini
```

## 更新系统

### 从移动盘启动后更新

先从目标盘启动，再修改相应目录中的配置。请勿在笔记本内置系统上激活移动盘配置。

- **原有移动盘**　修改 `~/Workspace/boring-nixos-config`，用 `git add` 纳入新增文件。nixos-cli 使用该仓库的 `#boring`。`/etc/nixos/boring-nixos-config` 是只读快照。
- **通过 `install.sh` 安装的系统**　修改 `/persist/boring`，保留本机的 `machine.nix`。nixos-cli 使用安装时填写的主机名。

两种安装都可以从任意目录检查并应用配置。

```sh
just check
nixos apply
```

`just check` 在配置根目录执行离线语法检查、差异检查和配置求值；完整仓库中还会执行三种安装模式测试。安装后的精简目录没有 Git 历史和测试文件。若本地缺少 Flake 输入，需要先补齐缓存。NixOS CLI 自带 `--use-nom`，可在安装 nom 后显示构建进度；`just diff` 在不激活、不写引导项的情况下构建候选系统并用 `nvd` 对比当前闭包，首次缺少 nvd 时临时使用当前固定 nixpkgs 中的 nvd。它可能需要较长构建时间，建议电脑空闲时运行。

### 移动盘完整性检查

- `just scrub-status`：读取 Btrfs 的上次检查状态，不启动扫描。
- `just scrub`：接电且没有训练、构建或备份任务时，手动输入 `scrub` 确认后使用 sudo 执行完整性扫描，限制每设备 32 MiB/s，不修复数据。不要在扫描期间休眠、关机或拔盘（尤其 6.19 之前的内核）。
- Boring 的 `/persist`、`/home`、`/nix` 属于同一 Btrfs 文件系统，仅检查一次 `/persist`。不启用自动扫盘、balance 或自动修复。发现错误先保护数据并另行排查；校验不能替代备份。

### 单独更新工具

在原有移动盘的仓库根目录按需运行下表中的命令。使用 `install.sh` 安装的系统请按[定制指南](docs/customization.md#更新依赖)操作。

| 更新对象 | 命令 |
| --- | --- |
| ChatGPT、Codex 和 OMP | `nix flake update llm-agents` |
| nix-locate 和 comma 的索引 | `nix flake update nix-index-database` |
| Dark Reader | `nvfetcher -f '^dark-reader$'` |

检查 `git diff -- flake.lock _sources`，按上面的步骤应用配置。[核对本地补丁](docs/customization.md#更新-dark-reader)。

个人版的 `codex-shared.service` 会在切换配置时保留旧进程。结束共享会话后，可以运行 `systemctl --user restart codex-shared.service` 切换到新版，或等下次重启。用 `codex --version` 和 `omp --version` 查看当前命令行版本。

### 通过 SSH 维护

从移动盘启动后，在同一可信局域网内的笔记本上执行以下命令。若 mDNS 不可用，可在最后一个参数前加 `-o HostName=主机IP`。

```sh
ssh -F /persist/home/wallyhao/.ssh/boring.conf boring
```

SSH 在所有接口开放 TCP 22，仅允许 wallyhao 使用公钥登录。客户端私钥仅保存在笔记本上，移动盘的主机私钥保存在 `/persist/ssh`。撤销笔记本授权时移除 `nixos/ssh.nix` 中对应的 `keyFiles` 项并重新部署。

## 两台机器之间切换

| 机器 | 处理器与显卡 | 桌面显示 |
| --- | --- | --- |
| 笔记本（`laptop`） · Legion Y7000 IRX9 | i7-13650HX，Intel 核显，RTX 4060 Laptop | 混合显卡模式下优先 i915，独显可供应用按需使用 |
| 台式机（`desktop`） · MAG B650M MORTAR WIFI | Ryzen 7 9700X，AMD 核显，RTX 3090 | 显示器接主板，niri 使用 AMD 核显，RTX 3090 按需使用 |

关机并等待断电后再换机，不要在挂起时拔盘。两台机器都用 UEFI 启动菜单选择同一块 USB 盘，无需重建或选择硬件配置。系统未配置 Secure Boot 签名。数据和浏览器会话随盘移动，请保管好硬盘。

`hosts/common.nix` 同时提供 Intel 和 AMD 微码。udev 只为 i915 或 amdgpu 提供渲染设备别名，两个平台的 NVIDIA 独显都不会抢占该别名。若设备缺失，greetd 最多等 10 秒，随后由 niri 自动探测。屏幕分辨率和缩放由 niri 自动选择。合盖策略只在有盖子开关的设备上生效。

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
- `Win + D` 打开底部命令栏。列表忽略隐藏文件和单独的 `[`，最近选择的 50 个程序优先。缓存位于 `~/.cache/rofi/commands`，只记录程序名。支持引号包围的参数，不执行管道或命令替换。选择 `nvim`、`btop`、`nmtui`、`omp`、`codex` 或 `codex-shared` 时自动打开 Foot。
- Zsh 以灰色显示上级目录，暖橙色突出当前位置。eza 用灰蓝色显示目录名，灰色显示日期。路径最多占半行、上限 56 列，过长时从左侧省略。上一条命令失败后箭头变红。

### 终端常用操作

| 命令或按键 | 用途 |
| --- | --- |
| `ls` | eza 一层详细树，目录优先。需要系统原生输出时用 `command ls`。 |
| `l`、`ll` | eza 简约树，默认一层。`ll 3 src` 展开 src 下三层。 |
| `lt`、`la` | `lt` 默认展开五层，可指定深度。`la` 显示一层，含隐藏文件和详细信息。 |
| `Ctrl + T` | 在当前目录搜索文件，用 bat 预览前 150 行，选中后插入命令行。 |
| `fo` | 搜索当前目录下的文件，用默认应用打开。 |

## 仓库导航

| 路径 | 内容 |
| --- | --- |
| [hosts/boring](hosts/boring/) | 主机入口、硬件和挂载配置 |
| [nixos](nixos/) | 系统服务、驱动、网络与桌面 |
| [home](home/) | Home Manager 模块 |
| [pkgs](pkgs/) | 本地打包配方与应用包装 |
| [config](config/) | 应用原生配置、配色与快捷键 |
| [nvfetcher.toml](nvfetcher.toml) · [_sources](_sources/) | Dark Reader 的来源、固定版本与哈希 |
| [justfile](justfile) | 显式配置检查、差异比较和移动盘校验 |
| [tests](tests/) | 便携性检查和虚拟机测试 |

## 构建与验证

```sh
just check                  # 快速离线检查
just test                   # 选做，包含 VM 测试
just diff                   # 选做，构建候选并比较闭包（不激活）
```

日常构建直接打印 Nix Store 路径，避免在仓库根目录生成 `result`。需要保留构建结果时，可将 `--no-link` 换成 `--out-link "$HOME/.cache/boring-system"`。

便携配置测试检查微码、显卡与网卡驱动、渲染设备选择规则和移动盘挂载。账户测试验证改密和重启持久化。桌面测试通过虚拟机内的 Weston 提供嵌套显示，检查 greetd、niri、用户服务、Zsh 树状命令、direnv、命令索引、Foot、快速设置、Rofi、剪贴板和锁屏。Weston 只用于测试。虚拟机不覆盖物理显卡、固件引导、无线网络、真实密码库或合盖唤醒。

参考 [niri 26.04 默认按键](https://github.com/niri-wm/niri/blob/v26.04/resources/default-config.kdl)、[Zenwritten Dark](https://github.com/zenbones-theme/zenbones.nvim/blob/main/extras/foot/zenwritten_dark.ini) 与 [Koru 的 btop 配色方法](https://github.com/WallyHao/koru-nixos-dotfiles/blob/b276a4a61197b7831fbbe2e44af418a3b19ae768/home/btop.nix)。
