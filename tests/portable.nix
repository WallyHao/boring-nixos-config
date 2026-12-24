{ pkgs, system }:
pkgs.runCommand "boring-portable-check" { } ''
  cd ${system}
  grep -aq GenuineIntel initrd
  grep -aq AuthenticAMD initrd
  for driver in i915 amdgpu nvidia-drm mt7921e r8169; do
    grep -Eq "/$driver[.]ko([.]|:)" kernel-modules/lib/modules/*/modules.dep
  done
  grep -Fq 'DRIVERS=="i915", SYMLINK+="dri/boring-render"' etc/udev/rules.d/99-local.rules
  grep -Fq 'DRIVERS=="amdgpu", SYMLINK+="dri/boring-render"' etc/udev/rules.d/99-local.rules
  test "$(grep -Fc 'SYMLINK+="dri/boring-render"' etc/udev/rules.d/99-local.rules)" -eq 2
  grep -Fq 'render-drm-device "/dev/dri/boring-render"' etc/nixos/boring-nixos-config/config/niri/config.kdl
  grep -Fq '2915-8FAE /boot vfat' etc/fstab
  for volume in home persist nix swap; do
    grep -F "a6c8b3a7-e54e-4ed4-984b-167640eb6664 /$volume btrfs" etc/fstab | grep -Fq "subvol=@boring-$volume"
  done
  grep -Fq "/dev/mapper/swap-swapfile none swap" etc/fstab
  if grep -q "^/swap/swapfile " etc/fstab; then exit 1; fi
  grep -q "PasswordManagerEnabled.*false" etc/chromium/policies/managed/extra.json
  touch "$out"
''
