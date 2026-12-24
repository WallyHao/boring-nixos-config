# 恢复 Boring 的 age 私钥

`master.age` 是用口令加密的私钥，`recipient.txt` 是对应的公钥。它们与 [SOPS 密文](../secrets/)一起公开。任何人都能下载副本并离线尝试口令，请妥善保管口令。

## 在新账户上恢复

已有可信工作副本时跳过克隆步骤。

```sh
git clone https://github.com/WallyHao/boring-nixos-config.git ~/Workspace/boring-nixos-config
```

以 Boring 桌面用户身份执行以下命令。目标文件已经存在时，脚本会停止，避免覆盖本地密钥。

```sh
(
  set -eu
  cd "$HOME/Workspace/boring-nixos-config/identities"
  umask 077
  dir="$HOME/.config/sops/age"
  test ! -e "$dir/keys.txt.age" && test ! -L "$dir/keys.txt.age" || exit 1
  test ! -e "$dir/recipient.txt" && test ! -L "$dir/recipient.txt" || exit 1
  grep -Fxq "    age: $(cat recipient.txt)" ../.sops.yaml
  install -d -m 700 "$dir"
  install -m 600 recipient.txt "$dir/recipient.txt"
  install -m 600 master.age "$dir/keys.txt.age"
  systemctl --user start age-unlock.service
)
```

在本机弹窗输入口令。解锁后执行以下命令，退出状态为零表示解密成功，明文不会输出到屏幕。

```sh
cd ~/Workspace/boring-nixos-config
SOPS_AGE_KEY_FILE="$XDG_RUNTIME_DIR/age/keys.txt" sops decrypt secrets/services.yaml >/dev/null
```

## 维护备份

另存一份离线备份。不要提交明文私钥、口令或恢复码。更换本地口令后，需要单独更新仓库中的加密副本。旧提交仍可用旧口令解锁。若私钥泄露，请轮换私钥和受影响的凭据。

[返回使用指南](../README.md)
