# 从空盘安装 Boring

[返回首页](../README.md) · [磁盘布局](architecture.md#哪些数据会保留) · [安装后修改配置](customization.md)

[install.sh](../install.sh) 把一块空盘装成可独立启动的 NixOS 系统。你负责选盘、填写账户信息、确认写入和设置密码。脚本负责分区、挂载、构建系统和写入 EFI 引导。

## 安装前

- 使用 x86_64 电脑，以 UEFI 模式启动 NixOS Live ISO。当前引导程序未配置 Secure Boot 签名。
- 准备一块至少 **80 GiB** 的独立空盘。内置盘和移动硬盘都可以，安装介质与目标盘要分开。系统会分配 32 GiB 给交换文件。
- 默认安装使用开源显卡驱动。依赖 NVIDIA 专有驱动的设备需要额外配置。
- 普通安装创建一个有 sudo 权限的本地账户，登录时需要密码。系统默认直连网络，关闭 SSH，不需要作者的密钥。

> [!WARNING]
> 脚本使用整块磁盘，不支持在现有分区旁安装或保留原盘数据。磁盘未启用全盘加密。如果打算随身携带移动硬盘，请先考虑盘上文件的保密需求。

## 1. 连接网络并获取配置

在 Live ISO 的终端里操作。需要连接 Wi-Fi 时先运行 `nmtui`。安装期间需要访问 GitHub 和 Nix 软件缓存。缓存未命中时，构建本地画板还可能需要访问 npm 仓库，Codex 和 OMP 也可能需要本机编译。请为首次构建预留时间和磁盘空间。

```sh
git clone --depth 1 https://github.com/WallyHao/boring-nixos-config.git
cd boring-nixos-config
```

## 2. 预演并核对目标盘

```sh
sudo bash install.sh --dry-run
```

| 提示 | 如何填写 |
| --- | --- |
| `Blank target disk` | 对照容量、型号和序列号，输入整盘路径，如 `/dev/nvme0n1`。带分区号的 `/dev/nvme0n1p1` 不适用。 |
| `New login name` | 用小写字母开头，可含数字、下划线和短横线，最多 31 个字符。避开 Live ISO 已有的账户名。 |
| `Hostname` | 直接回车使用 `boring`，也可以填入自己的主机名。 |

预演会检查磁盘并对配置求值，可能下载 Flake 输入。看到 `Dry run complete` 后脚本退出，目标盘保持不变。预演不构建完整系统，也无法验证显卡和固件能否正常启动。

## 3. 安装

```sh
sudo bash install.sh
```

正式安装会重新询问上面的信息。也可以用 `--disk` 传入已核对的整盘路径，脚本仍会要求确认。

**在输入 `INSTALL` 和设备路径之前，再核对一次型号、序列号和容量。** 脚本会拒绝只读、已挂载、已有分区或带有可识别签名的磁盘。未识别出签名也可能存在原始数据。

确认后，脚本创建 GPT 分区表、EFI 分区和 Btrfs 子卷，向目标盘安装系统。最后按提示输入两次新账户密码。脚本会检查密码记录、EFI 文件和启动项，再卸载目标盘。

## 4. 第一次启动

看到 `Installed` 成功提示后重启，在 UEFI 启动菜单中选择目标盘。用新账户登录。桌面打开后，按 `Win + Enter` 启动终端，按 `Win + Shift + /` 搜索快捷键。

如需检查实际挂载和服务状态，在新系统中运行以下命令。

```sh
findmnt /home
findmnt /persist
swapon --show
systemctl --failed
systemctl --user --failed
```

[修改配置](customization.md) 请从新系统的 `/persist/boring` 开始。

## 遇到问题

- **脚本拒绝目标盘**　运行 `lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,MOUNTPOINTS` 了解现有布局。无法确认盘上数据用途时就停在这里。
- **分区后安装失败**　保留终端中第一条错误信息和磁盘布局。脚本没有断点续装功能，再次运行会拒绝这块已有分区的盘。
- **启动菜单里找不到新系统**　确认以 UEFI 模式启动，检查 Secure Boot 设置，再从固件菜单手动选择目标盘。脚本不会修改固件的默认启动顺序。
