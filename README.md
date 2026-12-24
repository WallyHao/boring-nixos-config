# Boring identity backup

This private repository stores the passphrase-encrypted age identity as
`master.age` and its public recipient as `recipient.txt`. The separate
`WallyHao/boring-nixos-config` repository contains the SOPS ciphertext.

## Restore to a fresh Boring account

Clone both repositories under `~/Workspace`. Compare the recipient with
the trusted public key in the configuration before installing. Run these
commands from this repository as the desktop user. Do not overwrite an
existing identity.

```sh
(
  set -eu
  umask 077
  dir="$HOME/.config/sops/age"
  test ! -e "$dir/keys.txt.age" && test ! -L "$dir/keys.txt.age" || exit 1
  test ! -e "$dir/recipient.txt" && test ! -L "$dir/recipient.txt" || exit 1
  grep -Fxq "    age: $(cat recipient.txt)" ../boring-nixos-config/.sops.yaml
  install -d -m 700 "$dir"
  install -m 600 recipient.txt "$dir/recipient.txt"
  install -m 600 master.age "$dir/keys.txt.age"
  systemctl --user start age-unlock.service
)
```

Enter the age passphrase in the local prompt. After unlocking, check the
configuration without printing secret values.

```sh
cd ~/Workspace/boring-nixos-config
SOPS_AGE_KEY_FILE="$XDG_RUNTIME_DIR/age/keys.txt" sops decrypt secrets/services.yaml >/dev/null
```

Keep an independent offline backup and a way to access GitHub without
this identity. Never commit a plaintext key, a passphrase or recovery codes.
The backup is a snapshot. After a passphrase change, update the encrypted
copy deliberately. Older commits can still be unlocked with older passphrases.
If the key is compromised, rotate the identity and affected credentials.
