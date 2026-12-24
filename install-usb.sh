#!/usr/bin/env bash
# One-time installation from huginn. Retire Ember only after installing and checking Boring.
set -Eeuo pipefail
umask 077
trap 'echo "Installation stopped at line $LINENO. Do not boot or unplug the target until checked." >&2' ERR
die() { echo "$*" >&2; exit 1; }
disk=/dev/disk/by-id/ata-ZHITAI_SPIRIT_PREMIUM_1TB_ZTE51T0AL262824228
esp=$disk-part1
data=$disk-part2
uuid=a6c8b3a7-e54e-4ed4-984b-167640eb6664
hostuuid=6e8fede4-ab2e-48de-bb48-3cd406627c72
backup=/home/wallyhao/Documents/EMBER-backup-2026-12-23
check_disk() {
    [[ -b $disk && -b $esp && -b $data ]] || die 'Expected ZHITAI USB disk missing'
    [[ $(lsblk -dnro TRAN "$disk") == usb ]] || die 'Not a USB disk'
    [[ $(lsblk -dnro UUID "$esp") == 2915-8FAE && $(lsblk -dnro FSTYPE "$esp") == vfat ]] || die 'ESP mismatch'
    [[ $(lsblk -dnro UUID "$data") == "$uuid" && $(lsblk -dnro FSTYPE "$data") == btrfs ]] || die 'Data partition mismatch'
    [[ $(findmnt -nro UUID -T /persist) == "$hostuuid" && $(findmnt -nro UUID -T "$backup") == "$hostuuid" ]] || die 'Unexpected host or backup mount'
    [[ -z $(lsblk -dnro MOUNTPOINTS "$esp") ]] || die 'Unmount external EFI first'
    [[ -f $backup/verify.log && -f $backup/errors.log && -s $backup/verified && -d $backup/home/Workspace && ! -s $backup/errors.log && ! -s $backup/verify.log ]] || die 'Verified backup required'
}
check_disk
if (( EUID != 0 )); then
    [[ $# == 1 && $1 == --remove-ember ]] || die 'Use bash install-usb.sh --remove-ember to install Boring and remove Ember.'
    [[ $(id -un) == wallyhao && -t 0 ]] || die 'Run interactively as wallyhao'
    cd "$(dirname "$(realpath "$0")")"
    export XDG_CACHE_HOME=$HOME/Documents/Codex/2026-12-23/wo/work/cache
    export TMPDIR=$XDG_CACHE_HOME/tmp
    mkdir -p "$XDG_CACHE_HOME" "$TMPDIR"
    # Keep the system rooted until the privileged install finishes.
    build_dir=$(mktemp -d)
    trap 'rm -f -- "$build_dir/system"; rmdir -- "$build_dir"' EXIT
    nix build --out-link "$build_dir/system" .#nixosConfigurations.boring.config.system.build.toplevel
    system=$(readlink -e "$build_dir/system")
    echo "Target: $disk  |  System: $system"
    echo "No additional backup will be created. Only the previous home backup is retained."
    echo "After verification, this replaces external boot files and deletes Ember @nix and @persist, including the old home."
    if [[ $(lsblk -dnro MOUNTPOINTS "$data") == /run/media/wallyhao/EMBER_SYSTEM ]]; then
        udisksctl unmount --block-device "$(readlink -e "$data")"
    fi
    [[ -z $(lsblk -dnro MOUNTPOINTS "$data") ]] || die 'Close external files and unmount EMBER_SYSTEM first.'
    sudo unshare --mount --propagation private -- bash "$PWD/install-usb.sh" "$system"
    exit 0
fi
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
base=$(mktemp -d /run/boring-install.XXXXXXXX)
top=$base/volume
root=$base/root
mkdir "$top" "$root"
trap 'sync; if mountpoint -q "$root"; then umount -R "$root"; fi; if mountpoint -q "$top"; then umount "$top"; fi; rmdir "$root" "$top" "$base" 2>/dev/null || true' EXIT
mount -t btrfs -o subvolid=5,noatime "$data" "$top"
[[ $(findmnt -nro UUID -T "$top") == "$uuid" ]]
for part in nix home persist swap; do
    [[ ! -e $top/@boring-$part && ! -L $top/@boring-$part ]] || die "Existing @boring-$part. Inspect before retrying."
done
(( $(df -B1 --output=avail "$top" | tail -1) > 80*1024**3 )) || die 'Insufficient target space'
verify_ember() {
    [[ $(findmnt -nro UUID -T "$top") == "$uuid" && $(btrfs inspect-internal rootid "$top") == 5 ]]
    for old in nix persist; do
        path=$top/@$old
        [[ -d $path && ! -L $path && $(stat -c %i "$path") == 256 ]]
        nested=$(btrfs subvolume list -o "$path")
        [[ -z $nested ]] || die "Nested subvolumes under @$old. Inspect before proceeding."
    done
    [[ $(btrfs inspect-internal rootid "$top/@nix") == 256 ]]
    [[ $(btrfs inspect-internal rootid "$top/@persist") == 257 ]]
    [[ -d $top/@persist/home/wallyhao/Workspace && ! -L $top/@persist/home && ! -L $top/@persist/home/wallyhao ]]
    [[ -d $top/@nix/store && -L $top/@nix/var/nix/profiles/system ]]
}
verify_ember
echo 'Rechecking backup contents. This may take several minutes.'
# Compare as the original user without following symlinks or modifying either tree.
chmod 711 "$base"
diffs=$(runuser -u wallyhao -- rsync -aHAXnci --delete --exclude=/.cache/ --exclude=/Workspace/.uv-cache/ --exclude=/Workspace/xct-rl/.cache/uv/ "$top/@persist/home/wallyhao/" "$backup/home/")
[[ -z $diffs ]] || die 'Backup no longer matches external home. Stop and refresh it.'
chmod 755 "$base"
umask 022
check_disk
mount -t tmpfs -o size=4G,mode=755 tmpfs "$root"
mkdir -p "$root"/{boot,nix,home,persist,swap,var/lib}
mount -o umask=0077 "$esp" "$root/boot"
[[ $(findmnt -nro UUID -T "$root/boot") == 2915-8FAE ]]
(( $(df -B1 --output=avail "$root/boot" | tail -1) > 320*1024**2 )) || die 'Insufficient external EFI space'
for part in nix home persist swap; do
    btrfs subvolume create "$top/@boring-$part"
    mount -o "subvol=@boring-$part,noatime,compress=zstd:1" "$data" "$root/$part"
    chmod 755 "$root/$part"
done
btrfs filesystem mkswapfile --size 32G "$root/swap/swapfile"
for state in nixos userborn; do
    mkdir -p "$root"/{persist/,}var/lib/"$state"
    mount --bind "$root/persist/var/lib/$state" "$root/var/lib/$state"
done
# systemd-boot replaces stale NixOS generations on this dedicated ESP.
# Retain unrelated EFI directories and loader entries.
nixos-install --root "$root" --system "$system" --no-root-passwd --no-channel-copy
# userborn normally runs as a boot service, which is absent in an install chroot.
read -r binary config location extra < <(sed -n 's/^ExecStart=//p' "$system/etc/systemd/system/userborn.service")
[[ $binary == /nix/store/*/bin/userborn && $config == /nix/store/*-userborn.json && $location == /var/lib/nixos && -z $extra ]]
nixos-enter --root "$root" -c "$binary $config $location"
echo 'Choose the new system password for wallyhao (input hidden).'
nixos-enter --root "$root" -c '/run/current-system/sw/bin/passwd wallyhao'
awk -F: '$1=="wallyhao" && $2 ~ /^\$/ {ok=1} END {exit !ok}' "$root/persist/var/lib/nixos/shadow"
[[ -s $root/boot/EFI/BOOT/BOOTX64.EFI && -s $root/boot/loader/loader.conf ]]
grep -Fl "$system/init" "$root"/boot/loader/entries/*.conf
[[ $(readlink "$root/nix/var/nix/profiles/system-1-link") == "$system" ]]
sync
echo "Installation checks passed. No additional backups created."
verify_ember
[[ $(findmnt -nro UUID -T "$root/boot") == 2915-8FAE ]]
[[ $(findmnt -nro FSROOT -T "$root/nix") == /@boring-nix ]]
[[ $(findmnt -nro FSROOT -T "$root/persist") == /@boring-persist ]]
[[ -s $backup/verified && -d $backup/home/Workspace && ! -s $backup/verify.log && ! -s $backup/errors.log ]]
if grep -Eq 'nixos-system-(forge|mjolnir|ember)-' "$root"/boot/loader/entries/*.conf; then
    die 'Old boot entry remains. Ember subvolumes were preserved.'
fi
umount "$root/boot"
[[ $(blkid -s UUID -o value "$esp") == 2915-8FAE ]]
fatlabel "$esp" BORING_EFI
btrfs filesystem label "$top" BORING_SYSTEM
# Exact non-recursive paths only. Reclaim blocks asynchronously.
btrfs subvolume delete --commit-after "$top/@nix" "$top/@persist"
[[ ! -e $top/@nix && ! -e $top/@persist ]]
sync
echo 'Removed Ember @nix and @persist. Boring is installed.'
echo 'Reboot and choose the ZHITAI USB drive from the firmware menu.'
