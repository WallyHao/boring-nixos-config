# 一块盘上的系统与数据

[返回首页](../README.md) · [安装指南](installation.md) · [修改与回滚](customization.md)

Boring 把系统配置、已安装的软件和个人文件放在同一块盘上。移动硬盘换到另一台兼容的电脑后，从 UEFI 菜单选择这块盘，系统就能按文件系统 UUID 找到原来的数据。盘在一台机器上叫 `/dev/sdb`，换到另一台变成 `/dev/sda`，配置仍然有效。

## 哪些数据会保留

根目录 `/` 使用上限为 4 GiB 的 tmpfs。每次启动，NixOS 根据所选系统代重新建立系统环境。**家目录完整保留**，包括项目、浏览器配置和应用自己的设置。

| 路径 | 存储位置 | 重启后的内容 |
| --- | --- | --- |
| `/boot` | 1 GiB EFI 分区 | systemd-boot、内核和启动项 |
| `/nix` | Btrfs 子卷 `@boring-nix` | Nix Store、系统代和软件包 |
| `/home` | Btrfs 子卷 `@boring-home` | 所有用户的家目录 |
| `/persist` | Btrfs 子卷 `@boring-persist` | 本机配置、账户、机器身份、网络、蓝牙和系统日志 |
| `/swap` | Btrfs 子卷 `@boring-swap` | 保留 32 GiB 交换文件，每次启动重新生成加密密钥 |
| 仅写在临时根目录的文件 | tmpfs | 重启后消失 |

例如，放在 `~/Workspace` 的项目会保留。在 `/etc` 下手工创建、没有配置持久化的文件会消失。NetworkManager 保存的连接可以保留，因为 [persistence.nix](../nixos/persistence.nix) 明确列出了它的配置目录。新增数据库等有状态服务时，记得检查它把数据写在哪里。

[本地画板](whiteboard.md)把默认画布和快照写到 `~/.local/share/whiteboard/`，命名画板分别保存在 `boards/<名字>/` 子目录。各画板独立运行，重启后保留数据和端口。用 `board link` 绑定项目后，命令会根据所在目录选择画板。需要随项目保存的图，请用 `board-cli export` 导出。

系统优先使用 zram，禁用休眠到磁盘。挂起时仍然需要连接移动硬盘。**换机器前请完全关机。** 交换文件的加密不覆盖家目录和其他分区。持久化也不能替代独立备份。

## 安装脚本与 Flake 如何分工

1. [安装脚本](../install.sh) 收集用户名和主机名，为 EFI 和 Btrfs 生成 UUID，把这些值写进临时配置的 `machine.nix`，然后让 Nix 对配置求值。
2. 用户确认后，脚本用 `sfdisk` 创建 GPT 分区表，格式化分区、创建子卷并挂载。安装时使用的 UUID 与上一步生成的值一致。
3. 脚本把配置复制到目标盘的 `/persist/boring`，调用 `nixos-install` 安装系统和引导。账户由 userborn 初始化，登录密码的哈希值写入持久化目录。
4. 后续启动时，[公共主机配置](../hosts/configuration.nix) 提供 UUID，[磁盘模块](../nixos/disks.nix) 通过 disko 描述挂载布局。[引导模块](../nixos/boot.nix) 将引导程序放在目标盘的 EFI 分区，保留最多五代启动项。

## 普通安装和个人配置如何分开

`git clone` 获取的仓库中包含作者的密文。普通安装时，脚本只把清单中的公共文件复制到单独的目录，以这个目录作为安装用的 Flake。`secrets/`、`identities/`、笔记本 SSH 公钥和 Git 历史都在清单之外。

[flake.nix](../flake.nix) 根据根目录里是否有 `machine.nix` 选择入口。

- **安装后的目录**使用 [hosts/installed.nix](../hosts/installed.nix)，配置名取自安装时填写的主机名。普通模式下，即使用户名与作者相同，也不会启用个人模块。
- **原始仓库**里的 `#boring` 指向作者的移动盘，有固定的 UUID 和个人设置。请通过安装脚本生成自己的配置，避免直接在本机激活这个目标。

两种模式共用的桌面模板由 [Home Manager](../home/home.nix) 统一传入安装模式。[渲染器](../config/render.nix) 在普通模式下移除行末带 `// @personal` 或 `# @personal` 的配置，例如 Waybar 的解锁按钮。这些标记只控制生成的文件。模板源码会随普通安装一起复制，不能在里面存放私密数据。

## 测试覆盖

在完整仓库根目录运行以下命令。安装后的精简目录没有测试文件。

```sh
nix flake check
bash tests/install-profiles.sh
```

- [虚拟机安装测试](../tests/installer.nix) 用精简的预构建系统验证空盘检查、分区、文件系统 UUID、子卷、交换文件、引导和账户持久化。
- [桌面测试](../tests/desktop.py) 检查 niri、面板、剪贴板、锁屏、Zsh 的 direnv 钩子、命令索引和 Excalidraw 启动命令，还会验证项目绑定、多画板隔离和服务重启后的快照与端口。
- [账户测试](../tests/accounts.py) 验证 SSH 授权、改密和重启后的状态。
- [安装模式对照测试](../tests/install-profiles.sh) 分别为普通用户、与作者同名的普通用户和作者生成配置，检查文件清单、服务、Git 身份及 niri、Waybar、Rofi 的实际配置。

真实机器的固件、显卡、无线网卡和合盖唤醒仍需实机验证。
