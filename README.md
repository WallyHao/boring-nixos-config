# boring-nixos-config

仅面向 Huginn 和 Mjolnir 的便携 NixOS。两台机器共用致态 SPIRIT PREMIUM 1TB USB 硬盘上的一个系统、主机名 boring、用户目录和未加密的数据。
主机配置在 `hosts/boring/`，系统模块在 `nixos/`，Home Manager 在 `home/`，应用原生配置在 `config/`。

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

## 从内置盘首次安装

在 huginn 的普通终端中运行，使用 wallyhao 账户。保持外置盘连接，关闭正在修改外置盘文件的程序，保持外置 EFI 未挂载。切勿在内置盘系统上运行本项目的 switch。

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

根目录为 4 GiB tmpfs，家目录完整持久化。系统身份、账户状态、网络、蓝牙和日志保存在 /persist。优先使用 zram。32 GiB 磁盘交换文件每次启动使用新的随机密钥，禁用休眠到磁盘。没有另外加密磁盘。自动登录意味着重启即可进入桌面，锁屏无法保护关机后可读取的文件。

## Desktop shortcuts

| Action | Keys |
| --- | --- |
| Open a terminal | Super + Enter |
| Search commands | Super + D |
| Open Quick Settings | Super + T |
| Open GNOME Files or Chromium | Super + E or Super + B |
| Search shortcuts in a tiled GTK window | Super + Shift + / |
| Close the shortcut window | Esc |
| Show overview | Super + Tab |
| Move windows | Super + Shift + arrows or H J K L |
| Switch workspace or send a column | Super + 1–9 or Super + Shift + 1–9 |
| Switch workspaces or focus columns | Super + wheel or Super + Shift + wheel |
| Capture screen or select an area | Super + S or Super + Shift + S |
| Lock screen | Super + Alt + L |
| Switch input method | Ctrl + Space |
| Log out | Super + Shift + E |

Quick Settings runs only while open. Press Esc to leave clipboard history or close
the panel. Select History to search cliphist and copy an item. Run `nmtui`
in a terminal to manage network connections. DND toggles Mako's do-not-disturb mode.
Brightness stays visible and is disabled when no backlight is detected. Device batteries are listed
separately from system batteries. Storage reports free space on `/persist`.
Files opens the home directory and Monitor starts btop.

Swaylock uses the same background for manual locking, idle timeout and suspend.
The session locks after five minutes and turns off the displays after ten.
The lid triggers suspend. Applications can inhibit the idle timeout.

## MetaCubeXD

Unlock age as usual. Press Super + P or select `metacubexd` in the launcher to open
a dedicated Chromium window. The equivalent terminal command is
`systemctl --user start metacubexd.service`. Closing the window leaves
Mihomo running. Check it with `systemctl --user status mihomo.service`.

Mihomo serves the pinned dashboard at `http://127.0.0.1:9090/ui/`.
The dedicated browser profile and its extension live in the user runtime
directory. SOPS supplies the controller token to that profile only.
The token is absent from the URL, process arguments and public UI files.
A regular browser window requires separate authentication. Dashboard
preferences in the temporary profile disappear when the window closes.

Chromium uses Mihomo at `127.0.0.1:7890` for external web traffic. Unlock age
before browsing. If the proxy is offline, external sites fail without a direct
fallback. Loopback, private and link-local IP literals, single-label hosts,
`.localhost`, `.local` and `.home.arpa` names bypass the proxy. Other hostnames
are matched before DNS resolution, even if they resolve to a private address.
The dashboard uses its own Chromium profile. Other HTTP and SOCKS clients can
opt in at `127.0.0.1:7890`. No system proxy, DNS override or TUN is enabled.

The Subscription provider refreshes daily and supplies
nodes to the Proxy group. Use Proxies to select a node. The provider cache,
active configuration and node selection are temporary across service restarts.
To change the subscription, run `sops edit secrets/mihomo.yaml` followed by
`nixos apply`. Use a single HTTPS URL and percent-encode apostrophes as %27.
Keep the controller token in hexadecimal format.

## 终端解锁与凭据

At login, Foot opens the age prompt. Completed groups of four characters
are gray, the current group is orange and the cursor is teal. Visual gaps
do not insert spaces. Typed spaces are part of the passphrase. Backspace
deletes one character, Ctrl+W deletes the last group, Ctrl+U clears the
line and Ctrl+C skips unlocking. The masks reveal the input length.

Run `systemctl --user start age-unlock.service` to retry. Wired networking
and SSH do not depend on unlocking. The identity stays in the runtime
directory until shutdown. Locking and suspending do not clear it.
The regular age CLI remains unchanged.

### Restore the age identity

The [identity backup](identities/README.md) and SOPS ciphertext are public.
A single clone and the matching passphrase are sufficient to recover the
stored credentials. No separate identity repository is required. The runtime
unlock service still reads the local copy in `~/.config/sops/age/`.
Follow the recovery instructions before the first unlock on a fresh account.

- 私钥解密到 `/run/user/1000/age/keys.txt`，sops-nix 按 `home/secrets.nix` 的声明将凭据发布到 `$XDG_RUNTIME_DIR/secrets`。不要将解密结果写到项目里。自动登录和未加密系统不能防御离线篡改。
- 项目根目录执行 `sops edit secrets/network.yaml`，保留 wifi 值的 `802-11-wireless-security.psk:` 前缀。该值用于现有 NetworkManager 连接的 passwd-file。解锁后没有活动 Wi-Fi 才尝试此连接。手动重试用 `systemctl --user start wifi-after-unlock.service`。其他网络不会自动迁移。
- `secrets/services.yaml` 内的 verification 是验证解密的标记。添加开发凭据可执行 `sops edit secrets/development.yaml`，在 home/secrets.nix 声明需要导出的字段，确认只暂存密文。不要将令牌写到命令参数、环境配置或终端历史中。
- 文件改动要先重建系统。单独执行 `systemctl --user restart sops-nix.service` 只会重新读取当前部署代的密文。用 `systemctl --user status sops-nix.service` 查看状态。
- 不提供图形密钥环。Chromium 策略关闭内置密码保存，现有浏览器数据不清除。避免使用可能把令牌落盘的登录方式。剪贴板历史仍会记录复制的内容。

Chromium 使用标准浏览器窗口和随系统固定版本的 Dark Reader，扩展能够读写网页内容。首次使用核对扩展及配色。网页和自绘控件可能不遵循系统主题。

## 从 Huginn 远程维护

已安装 Boring 的移动盘连接在 Huginn 时，在笔记本的项目目录执行 `bash update-usb.sh`。脚本使用现有分区和系统代，自动卸载桌面挂载，写入新启动项并核对上一代。首次更新通过直连移动盘记录 SSH 主机公钥。不要再次执行迁移脚本。

从移动盘启动后，在可信局域网的 Huginn 上执行以下命令。若 mDNS 不可用，可在最后一个参数前加 `-o HostName=主机IP`。

```sh
ssh -F /persist/home/wallyhao/.ssh/boring.conf boring
```

SSH 在所有接口开放 TCP 22，仅允许 wallyhao 使用公钥登录。客户端私钥仅保存在 Huginn，移动盘的主机私钥保存在 `/persist/ssh`。撤销笔记本授权时移除 `nixos/ssh.nix` 中对应的 keyFiles 项并重新部署。

## Applying changes on Boring

Run `nixos apply` from any directory. The system-wide nixos-cli configuration
selects `/home/wallyhao/Workspace/boring-nixos-config#boring` and uses sudo for
activation. Add new source files to Git before applying. The read-only copy
under `/etc/nixos/boring-nixos-config` is a snapshot of the installed generation.

To check the target without activating it or changing the boot entry, run
`nixos apply --no-activate --no-boot --eval-only`.

## 构建与验证

```sh
nix build .#nixosConfigurations.boring.config.system.build.toplevel
nix flake check
```

便携配置测试检查微码、显卡与网卡驱动、渲染设备选择规则和移动盘挂载。账户测试验证改密和重启持久化。桌面测试通过虚拟机内的 Weston 提供嵌套显示，检查 greetd、niri、用户服务、foot、Rofi 和锁屏。Weston 只用于测试。虚拟机不覆盖物理显卡、固件引导、无线网络、真实密码库或合盖唤醒。

参考 [niri 26.04 默认按键](https://github.com/niri-wm/niri/blob/v26.04/resources/default-config.kdl)、[Zenwritten Dark](https://github.com/zenbones-theme/zenbones.nvim/blob/main/extras/foot/zenwritten_dark.ini) 与 [Koru 的 btop 配色方法](https://github.com/WallyHao/koru-nixos-dotfiles/blob/b276a4a61197b7831fbbe2e44af418a3b19ae768/home/btop.nix)。

## 桌面细节

Home Manager 在家目录下创建 Documents、Downloads、Pictures 和 Workspace。XDG 项目目录指向 `~/Workspace`，Niri 截图保存到 `~/Pictures/Screenshots`。系统重建不清理用户自行创建的目录。

- 顶栏左侧显示 ଘ(੭ˊ꒳ˋ)੭✧ 和工作区，暖橙色标记当前工作区。右侧日期与星期使用灰色，时钟使用柔和的青色。
- Super + D 打开底部命令栏。列表忽略隐藏文件和单独的 `[`，最近选择的 50 个程序优先。缓存位于 `~/.cache/rofi/commands`，只记录程序名。支持引号包围的参数，不执行管道或命令替换。
- Zsh 以灰色显示上级目录，暖橙色突出当前位置。eza 用灰蓝色显示目录名，灰色显示日期。路径最多占半行、上限 56 列，过长时从左侧省略。上一条命令失败后箭头变红。
