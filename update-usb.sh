#!/usr/bin/env bash
set -Eeuo pipefail
die() { echo "$*" >&2; exit 1; }
disk=/dev/disk/by-id/ata-ZHITAI_SPIRIT_PREMIUM_1TB_ZTE51T0AL262824228
esp=$disk-part1
data=$disk-part2
uuid=a6c8b3a7-e54e-4ed4-984b-167640eb6664
hostuuid=6e8fede4-ab2e-48de-bb48-3cd406627c72
check_disk() {
    [[ $(findmnt -nro UUID -T /persist) == "$hostuuid" ]] || die "Unexpected host"
    [[ -b $disk && -b $esp && -b $data ]] || die 'Expected ZHITAI USB disk missing'
    [[ $(lsblk -dnro TRAN "$disk") == usb ]] || die 'Not a USB disk'
    [[ $(lsblk -dnro UUID "$esp") == 2915-8FAE && $(lsblk -dnro FSTYPE "$esp") == vfat ]] || die 'ESP mismatch'
    [[ $(lsblk -dnro UUID "$data") == "$uuid" && $(lsblk -dnro FSTYPE "$data") == btrfs ]] || die 'Data partition mismatch'
    [[ -z $(lsblk -dnro MOUNTPOINTS "$esp") ]] || die 'Unmount external EFI first'
}
check_disk
if (( EUID != 0 )); then
    [[ $# == 0 && $(id -un) == wallyhao && -t 0 ]] || die 'Run interactively as wallyhao'
    cd "$(dirname "$(realpath "$0")")"
    export XDG_CACHE_HOME=$HOME/Documents/Codex/2026-12-23/wo/work/cache
    keydir=/persist/home/wallyhao/.ssh
    [[ -s $keydir/boring_ed25519 && -s $keydir/boring.conf ]]
    cmp nixos/huginn.pub "$keydir/boring_ed25519.pub"
    # Keep the system rooted until the privileged update finishes.
    build_dir=$(mktemp -d)
    trap 'rm -f -- "$build_dir/system"; rmdir -- "$build_dir"' EXIT
    nix build --offline --out-link "$build_dir/system" .#nixosConfigurations.boring.config.system.build.toplevel
    system=$(readlink -e "$build_dir/system")
    grep -Fxqf nixos/huginn.pub "$system/etc/ssh/authorized_keys.d/wallyhao"
    echo "Updating $disk to $system"
    if [[ $(lsblk -dnro MOUNTPOINTS "$data") == /run/media/wallyhao/BORING_SYSTEM ]]; then
        udisksctl unmount --block-device "$(readlink -e "$data")"
    fi
    [[ -z $(lsblk -dnro MOUNTPOINTS "$data") ]] || die 'Close external files and unmount BORING_SYSTEM first.'
    pub=$(sudo unshare --mount --propagation private -- bash "$PWD/update-usb.sh" "$system")
    [[ $pub =~ ^ssh-ed25519\ [A-Za-z0-9+/=]+\ boring$ ]] || die 'Unexpected host key output'
    known=$keydir/boring_known_hosts
    if [[ -e $known ]]; then
        grep -Fxq "boring $pub" "$known" || die 'Host identity changed. Check before connecting.'
    else
        (umask 077; set -C; printf 'boring %s\n' "$pub" > "$known")
    fi
    ssh-keygen -lf "$known"
    echo 'Boring updated. USB filesystems unmounted. Safe to disconnect.'
    exit 0
fi
exec 3>&1 1>&2
export PATH=/run/current-system/sw/bin
[[ ${SUDO_USER:-} == wallyhao && -t 0 && $# == 1 ]] || die 'Start without sudo'
[[ $(readlink /proc/self/ns/mnt) != "$(readlink /proc/1/ns/mnt)" ]] || die 'Private mount namespace required'
[[ -z $(lsblk -dnro MOUNTPOINTS "$data") ]] || die 'Target is in use'
exec 9>/run/lock/boring-install.lock
flock -n 9 || die 'Installation is already running'
system=$1
[[ $system =~ ^/nix/store/[a-z0-9]{32}-nixos-system-boring-[a-zA-Z0-9._-]+$ ]] || die 'Unexpected system'
grep -Fq "$uuid" "$system/etc/fstab"
grep -Fq '2915-8FAE' "$system/etc/fstab"
if grep -Fq "$hostuuid" "$system/etc/fstab"; then die 'Internal disk referenced'; fi
for part in nix home persist swap; do grep -Fq "@boring-$part" "$system/etc/fstab"; done
umask 022
base=$(mktemp -d /run/boring-update.XXXXXXXX)
chmod 755 "$base"
root=$base/root
mkdir "$root"
cleanup() {
    sync
    if mountpoint -q "$root"; then umount -R "$root"; fi
    rmdir "$root" "$base"
}
trap cleanup EXIT
mount -t tmpfs -o size=4G,mode=755 tmpfs "$root"
mkdir -p "$root"/{boot,nix,home,persist,swap,var/lib}
mount -o umask=0077 "$esp" "$root/boot"
for part in nix home persist swap; do
    mount -o "subvol=@boring-$part,noatime,compress=zstd:1" "$data" "$root/$part"
done
profiles=$root/nix/var/nix/profiles
old=$(readlink "$profiles/$(basename "$(readlink "$profiles/system")")")
[[ $old == /nix/store/*-nixos-system-boring-* && -s $root/boot/EFI/BOOT/BOOTX64.EFI ]]
for state in nixos userborn; do
    mkdir "$root/var/lib/$state"
    mount --bind "$root/persist/var/lib/$state" "$root/var/lib/$state"
done
key=$root/persist/ssh/ssh_host_ed25519_key
[[ ! -L $root/persist/ssh && ! -L $key && ! -L $key.pub ]]
install -d -m700 "$root/persist/ssh"
if [[ ! -e $key ]]; then
    ssh-keygen -q -t ed25519 -N '' -C boring -f "$key"
fi
pub=$(ssh-keygen -y -f "$key" | cut -d " " -f1,2)" boring"
# Use the NixOS system closure and bootloader steps on the existing Boring profile.
nixos-install --root "$root" --system "$system" --no-root-passwd --no-channel-copy
[[ $(readlink "$profiles/$(basename "$(readlink "$profiles/system")")") == "$system" ]]
grep -Fl "$system/init" "$root"/boot/loader/entries/*.conf
grep -Fl "$old/init" "$root"/boot/loader/entries/*.conf
[[ -s $root/boot/EFI/BOOT/BOOTX64.EFI ]]
printf '%s\n' "$pub" >&3
