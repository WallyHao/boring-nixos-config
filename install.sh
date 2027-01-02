#!/usr/bin/env bash
# Fresh installs only. Never reuse an existing partition table.
set -Eeuo pipefail
export LC_ALL=C
umask 022

usage() {
    cat <<'HELP'
Usage: sudo bash install.sh [--dry-run] [--personal] [--disk /dev/...]

Run from a networked x86_64 NixOS Live ISO booted in UEFI mode.
Select a blank disk (at least 80 GiB). The default install has no owner
credentials, SSH access, proxy requirements or automatic login.

  --dry-run   Check the disk and evaluate the flake without writing to the disk
  --personal  Verify the age passphrase. Include encrypted secrets, authorize
              the laptop SSH key, and enable auto-login and the local proxy
  --disk      Specify the whole target disk, e.g. /dev/disk/by-id/...
HELP
}

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Copy an explicit set of files BEFORE Nix sees the flake. Never copy the
# checkout, its Git history, or an entire secrets directory to the target.
stage_config() {
    local dest=$1 file src
    local files=(
        flake.nix flake.lock justfile hosts/{common,installed}.nix
        nvfetcher.toml _sources/generated.{nix,json}
        nixos/{boot,desktop,disks,fonts,input,networking,nix,persistence,terminal,users}.nix
        nixos/pam-unix-password-symlink.patch
        home/{appearance,chatgpt,chromium,desktop,home,input,omp,packages,rscode,terminal,zathura}.nix
        pkgs/{dark-reader,gtk-panel}.nix
        config/{base16,keys,newt,proxy,render,theme}.nix
        config/btop/{btop.conf,themes/zenwritten.theme} config/foot/foot.ini
        config/fcitx5/themes/zenwritten/{panel.svg,theme.conf} config/gtk/files.css
        config/mako/config config/niri/{config.kdl,desktop.svg,waves.svg} config/nvim/init.lua
        config/qt/zenwritten.conf config/quick-settings/panel.py config/rime/{default,rime_ice}.custom.yaml
        config/rofi/{config.rasi,launch.zsh,zenwritten.rasi} config/shortcuts/shortcuts.py
        config/swayidle/config config/swaylock/{config,lock.svg} config/waybar/{config.jsonc,style.css}
        config/zathura/zathurarc config/zsh/.zshrc
    )
    if [[ $personal == true ]]; then
        files+=(
            hosts/boring/hardware.nix nixos/{ssh.nix,laptop.pub}
            home/{codex-shared,github,metacubexd,mihomo,nix,qq-mail,secrets}.nix
            pkgs/{age-prompt,codex,qq-email-mcp-package}.nix pkgs/qq-email-mcp-bounds.patch
            home/{codex-dot.py,qq-mail-poll.cjs,qq-mail-send.py} config/age/{main,main_test}.go
            .sops.yaml identities/{master.age,recipient.txt}
            secrets/{development,mihomo,network,qq-mail,services}.yaml
        )
    fi
    mkdir "$dest"
    for file in "${files[@]}"; do
        # Reject symlinks in parent directories as well as the file itself.
        src=$source_dir/$file
        [[ -f $src && $(realpath -e -- "$src") == "$src" ]] || die "Invalid source: $file"
        install -Dm644 "$src" "$dest/$file"
    done
    cat > "$dest/machine.nix" <<MACHINE
{
  personal = $personal;
  username = "$username";
  hostname = "$host";
  esp = "$esp_uuid";
  system = "$system_uuid";
}
MACHINE
}

verify_owner() {
    local age_package
    age_package=$(nix --extra-experimental-features 'nix-command flakes' build \
        --no-link --print-out-paths --inputs-from "path:$work/config" nixpkgs#age)
    echo 'Unlock the encrypted age identity to confirm personal installation.'
    # Only the derived recipient reaches cmp. Never write the private key to disk.
    ulimit -c 0
    "$age_package/bin/age" -d "$work/config/identities/master.age" |
        "$age_package/bin/age-keygen" -y |
        cmp -s - "$work/config/identities/recipient.txt" || die 'Owner verification failed. Disk unchanged.'
}

read_settings() {
    if [[ $personal == true ]]; then
        username=wallyhao
        echo 'PERSONAL: enables auto-login, SSH access from the laptop, encrypted secrets and proxy settings.'
    else
        read -rp 'New login name: ' username
        [[ $username =~ ^[a-z][a-z0-9_-]{0,30}$ ]] || die 'Use a lowercase login name (1-31 characters).'
        if getent passwd "$username" >/dev/null; then
            die "Account already reserved on the Live ISO: $username"
        fi
    fi
    read -rp 'Hostname [boring]: ' host
    host=${host:-boring}
    [[ $host =~ ^[a-z]([a-z0-9-]{0,61}[a-z0-9])?$ ]] || die 'Invalid hostname.'
    local serial
    serial=$(uuidgen -r)
    serial=${serial^^}
    esp_uuid="${serial:0:4}-${serial:4:4}"
    system_uuid=$(uuidgen -r)
}

check_unused() {
    local mounts signatures
    mounts=$(lsblk -dnro MOUNTPOINTS "$1") || die "Cannot inspect $1."
    [[ -z $mounts ]] || die "$1 is mounted or in use."
    signatures=$(wipefs --no-act --noheadings --output TYPE "$1") || die "Cannot probe $1."
    [[ -z $signatures ]] || die "Found signatures on $1: $signatures"
}

check_blank_disk() {
    local size
    [[ -b $disk && $(lsblk -dnro TYPE "$disk") == disk ]] || die 'Select a whole disk.'
    [[ $(lsblk -dnro RO "$disk") == 0 ]] || die 'Read-only disk.'
    [[ $(lsblk -nrpo NAME "$disk") == "$disk" ]] || die 'Disk has partitions or dependent devices.'
    check_unused "$disk"
    size=$(blockdev --getsize64 "$disk") || die 'Cannot read disk size.'
    (( size >= 80 * 1024**3 )) || die 'At least 80 GiB required, including 32 GiB swap.'
    [[ $(cat "/sys/class/block/${disk##*/}/diskseq") == "$diskseq" ]] || die 'Disk changed.'
}

partition_disk() {
    check_blank_disk
    sfdisk --lock=nonblock --wipe never --wipe-partitions never "$disk" <<'GPT'
label: gpt
size=1GiB, type=uefi
type=linux
GPT
    udevadm settle
    local prefix=$disk part
    if [[ $disk == *[0-9] ]]; then prefix+=p; fi
    esp=${prefix}1
    data=${prefix}2
    for part in "$esp" "$data"; do
        [[ -b $part && $(lsblk -dnro PKNAME "$part") == "${disk##*/}" ]] || die "Unexpected partition $part"
        [[ $(lsblk -nrpo NAME "$part") == "$part" ]] || die "$part in use"
        check_unused "$part"
    done
    [[ $(cat "/sys/class/block/${disk##*/}/diskseq") == "$diskseq" ]] || die 'Disk changed.'
    mkfs.fat -F 32 -i "${esp_uuid/-/}" "$esp"
    mkfs.btrfs -U "$system_uuid" "$data"
    udevadm settle
    [[ $(blkid -s UUID -o value "$esp") == "$esp_uuid" &&
       $(blkid -s UUID -o value "$data") == "$system_uuid" ]] || die 'Filesystem UUID mismatch.'
}

mount_target() {
    local volume state
    mkdir "$root" "$work/top"
    mount -t tmpfs -o size=4G,mode=755 tmpfs "$root"
    mkdir -p "$root"/{boot,nix,home,persist,swap,var/lib}
    mount -o umask=0077 "$esp" "$root/boot"
    mount -o subvolid=5 "$data" "$work/top"
    for volume in nix home persist swap; do
        btrfs subvolume create "$work/top/@boring-$volume"
        mount -o "subvol=@boring-$volume,noatime,compress=zstd:1,nodiscard" "$data" "$root/$volume"
    done
    umount "$work/top"
    btrfs filesystem mkswapfile --size 32G "$root/swap/swapfile"
    for state in nixos userborn; do
        mkdir -p "$root"/{persist/,}var/lib/"$state"
        mount --bind "$root/persist/var/lib/$state" "$root/var/lib/$state"
    done
}

install_system() {
    cp -R "$work/config" "$root/persist/boring"
    # Build in the target store, not the Live ISO's RAM-backed store.
    mkdir "$root/nix/tmp"
    TMPDIR="$root/nix/tmp" nixos-install --root "$root" --no-root-passwd --no-channel-copy \
        --flake "path:$root/persist/boring#$host"

    # userborn normally runs on first boot. Initialize it in the chroot so
    # passwd writes the account to persistent storage before the first login.
    # shellcheck disable=SC2016 # Expand only inside the target chroot.
    nixos-enter --root "$root" -c '
        set -eu
        read -r binary config location extra < <(sed -n "s/^ExecStart=//p" /run/current-system/etc/systemd/system/userborn.service)
        [[ $binary == /nix/store/*/bin/userborn && $config == /nix/store/*-userborn.json && $location == /var/lib/nixos && -z $extra ]]
        "$binary" "$config" "$location"
    '
    # Read numeric IDs from the installed account, never the Live ISO.
    local uid gid home
    read -r uid gid home < <(awk -F: -v user="$username" '$1 == user {print $3, $4, $6}' "$root/persist/var/lib/nixos/passwd")
    [[ $uid =~ ^[1-9][0-9]*$ && $gid =~ ^[1-9][0-9]*$ && $home == "/home/$username" ]] ||
        die "Unexpected account for $username."
    if [[ $personal == true ]]; then
        local dir="$root$home/.config/sops/age"
        install -d -m700 -o "$uid" -g "$gid" "$root$home" "$root$home"/.config{,/sops,/sops/age}
        install -m600 -o "$uid" -g "$gid" "$work/config/identities/master.age" "$dir/keys.txt.age"
        install -m600 -o "$uid" -g "$gid" "$work/config/identities/recipient.txt" "$dir/recipient.txt"
    fi
    echo "Set the new login password for $username."
    nixos-enter --root "$root" -- /run/current-system/sw/bin/passwd "$username"
    awk -F: -v user="$username" '$1 == user && $2 ~ /^\$/ {ok=1} END {exit !ok}' "$root/persist/var/lib/nixos/shadow"
    [[ -s $root/boot/EFI/BOOT/BOOTX64.EFI && -s $root/boot/loader/loader.conf ]] || die 'Missing EFI boot files.'
    grep -qF 'nixos-system-' "$root"/boot/loader/entries/*.conf || die 'Missing NixOS boot entry.'
    sync
}

cleanup() {
    if mountpoint -q "$root"; then umount -R "$root" || return 1; fi
    if mountpoint -q "$work/top"; then umount "$work/top" || return 1; fi
    # Only remove our staging copy. Never recursively delete a mount point.
    if [[ -d $work/config ]]; then rm -r -- "$work/config"; fi
    rmdir --ignore-fail-on-non-empty "$work"/{root,top} 2>/dev/null || true
    rmdir "$work"
}

main() {
    personal=false
    local dry_run=false target="" confirmation tool
    while (( $# )); do
        case $1 in
            --help|-h) usage; return ;;
            --personal) personal=true ;;
            --dry-run) dry_run=true ;;
            --disk) (( $# >= 2 )) || die 'Missing disk path'; target=$2; shift ;;
            *) die "Unknown argument: $1" ;;
        esac
        shift
    done
    [[ $EUID == 0 && -t 0 ]] || die 'Run interactively with sudo.'
    [[ $(uname -m) == x86_64 && -d /sys/firmware/efi ]] || die 'Boot the x86_64 Live ISO in UEFI mode.'
    grep -Eq '^VARIANT_ID="?installer"?$' /etc/os-release || die 'Use the NixOS Live ISO.'
    for tool in nix nixos-install nixos-enter uuidgen sfdisk wipefs blockdev lsblk blkid udevadm mkfs.fat mkfs.btrfs btrfs; do
        command -v "$tool" >/dev/null || die "Missing Live ISO tool: $tool"
    done
    source_dir=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
    lsblk -dp -o NAME,SIZE,MODEL,SERIAL,TRAN,RO
    if [[ -z $target ]]; then read -rp 'Blank target disk (full /dev/... path): ' target; fi
    [[ $target == /dev/* ]] || die 'Use an absolute /dev/ path.'
    disk=$(realpath -e -- "$target")
    diskseq=$(cat "/sys/class/block/${disk##*/}/diskseq") || die 'Select a whole disk.'
    check_blank_disk
    read_settings
    work=$(mktemp -d /tmp/boring-install.XXXXXXXX)
    root=$work/root
    trap cleanup EXIT
    trap 'echo "Installation stopped at line $LINENO. Check the error above before retrying." >&2' ERR
    stage_config "$work/config"
    if [[ $personal == true ]]; then verify_owner; fi
    echo 'Checking the selected NixOS configuration before writing anything to the disk...'
    nix --extra-experimental-features 'nix-command flakes' eval --no-write-lock-file --raw \
        "path:$work/config#nixosConfigurations.$host.config.system.build.toplevel.drvPath" >/dev/null
    printf '\nLogin: %s@%s   Personal: %s\n' "$username" "$host" "$personal"
    lsblk -dp -o NAME,SIZE,MODEL,SERIAL,TRAN "$disk"
    echo 'Plan: GPT, 1 GiB EFI, Btrfs with persistent home and 32 GiB swap. No full-disk encryption.'
    if [[ $dry_run == true ]]; then echo 'Dry run complete. Target disk unchanged.'; return; fi
    echo 'WARNING: partitioning will destroy any undetected data on this disk.'
    read -rp "Type INSTALL $disk to confirm: " confirmation
    [[ $confirmation == "INSTALL $disk" ]] || die 'Cancelled. Disk unchanged.'
    chmod 755 "$work"
    partition_disk
    mount_target
    install_system
    cleanup
    trap - EXIT ERR
    echo "Installed $host. Reboot and select the target disk in the UEFI boot menu."
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
