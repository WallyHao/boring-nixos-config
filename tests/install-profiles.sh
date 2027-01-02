#!/usr/bin/env bash
# Exercise the exact files passed to Nix without touching a disk.
set -euo pipefail
# Preserve the existing online behaviour; the maintenance check uses a cached/offline flake.
offline=()
if [[ "${1:-}" == "--offline" ]]; then offline=(--offline); shift; fi
[[ $# == 0 ]] || { printf 'Usage: %s [--offline]\n' "$0" >&2; exit 2; }
source_dir=$(realpath "$(dirname "$0")/..")
# shellcheck source=install.sh
source "$source_dir/install.sh"
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
host=lab
esp_uuid=1234-ABCD
system_uuid=11111111-2222-4333-8444-555555555555

personal=false
username=alice
stage_config "$work/public"
test -s "$work/public/justfile"
for file in secrets identities .sops.yaml .git hosts/boring nixos/{laptop.pub,ssh.nix} home/{secrets,github,mihomo,codex-shared,qq-mail}.nix home/{qq-mail-poll.cjs,qq-mail-send.py} pkgs/{age-prompt,codex,qq-email-mcp-package}.nix pkgs/qq-email-mcp-bounds.patch; do
    [[ ! -e $work/public/$file && ! -L $work/public/$file ]] || die "Unexpected public file: $file"
done
# A symlinked directory must not redirect an allowlisted file outside the source.
mkdir "$work/linked"
cp "$work/public"/{flake.nix,flake.lock,justfile} "$work/linked/"
ln -s "$work/public/hosts" "$work/linked/hosts"
if (source_dir="$work/linked"; stage_config "$work/rejected") 2>"$work/error"; then
    die 'Accepted a symlinked source directory'
fi
grep -Fxq 'Error: Invalid source: hosts/common.nix' "$work/error"

# Even the owner's login name cannot enable personal mode.
username=wallyhao
stage_config "$work/namesake"
test -s "$work/namesake/justfile"
personal=true
stage_config "$work/owner"
test -s "$work/owner/justfile"
for file in secrets/{services,qq-mail}.yaml identities/master.age nixos/laptop.pub home/{qq-mail.nix,qq-mail-poll.cjs,qq-mail-send.py} pkgs/qq-email-mcp-package.nix pkgs/qq-email-mcp-bounds.patch; do
    test -s "$work/owner/$file"
done

for mode in public namesake owner; do
    echo "Checking $mode installation"
    # shellcheck disable=SC2016 # Interpolation inside --apply belongs to Nix.
    nix --extra-experimental-features 'nix-command flakes' eval "${offline[@]}" --no-write-lock-file --json \
        "path:$work/$mode#nixosConfigurations.lab.config" --apply '
        c: let
          h = builtins.head (builtins.attrValues c.home-manager.users);
          files = h.xdg.configFile;
          bar = builtins.fromJSON files."waybar/config.jsonc".text;
          has = path: needle: builtins.length (builtins.split needle files.${path}.text) > 1;
        in {
          users = builtins.attrNames c.home-manager.users;
          location = c.programs.nixos-cli.settings.config_location;
          ssh = c.services.openssh.enable;
          autologin = c.services.greetd.settings ? initial_session;
          sshKey = c.users.users.${h.home.username}.openssh.authorizedKeys.keyFiles != [];
          proxy = builtins.any (s: builtins.match "--proxy-server=.*" s != null) h.programs.chromium.commandLineArgs;
          unlock = h.systemd.user.services ? age-unlock;
          github = h.home.sessionVariables ? GH_CONFIG_DIR;
          qqMail = (h.sops.secrets or {}) ? qq-mail-sender-aliases && (h.sops.secrets or {}) ? qq-mail-recipient;
          gitIdentity = files ? "git/config";
          barLock = builtins.elem "custom/locked" bar.modules-right;
          niriUnlock = has "niri/config.kdl" "age-unlock";
          niriGpu = has "niri/config.kdl" "boring-render";
          dashboard = has "rofi/launch.zsh" "metacubexd";
          system = c.system.build.toplevel.drvPath;
        }' | jq -e --arg mode "$mode" '
          (.system | endswith(".drv")) and
          (.users == (if $mode == "public" then ["alice"] else ["wallyhao"] end)) and
          (.location == "/persist/boring#lab") and
          (del(.system, .users, .location) | all(.[]; . == ($mode == "owner")))'
done
