# Boring identity backup

This directory contains the passphrase-encrypted age identity in
`master.age` and its public recipient in `recipient.txt`. The encrypted
credentials are in [secrets](../secrets/). Anyone can download these files
and try passphrases offline. Keep the passphrase private.

## Restore to a fresh Boring account

Use a trusted checkout. If needed, clone it first.

```sh
git clone https://github.com/WallyHao/boring-nixos-config.git ~/Workspace/boring-nixos-config
```

Run the following as the Boring desktop user. It stops if either local
file already exists.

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

Enter the age passphrase in the local prompt. After unlocking, check the
configuration without printing secret values.

```sh
cd ~/Workspace/boring-nixos-config
SOPS_AGE_KEY_FILE="$XDG_RUNTIME_DIR/age/keys.txt" sops decrypt secrets/services.yaml >/dev/null
```

Keep an independent offline backup. Never commit a plaintext key, a passphrase or recovery codes.
The backup is a snapshot. After a passphrase change, update the encrypted
copy deliberately. Older commits can still be unlocked with older passphrases.
If the key is compromised, rotate the identity and affected credentials.
