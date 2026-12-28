{ nixpkgs, preservation, disko }:
let
  # Use the real account and boot modules but keep the offline VM image small.
  target = nixpkgs.lib.nixosSystem {
    specialArgs.machine.username = "alice";
    modules = [
      preservation.nixosModules.default
      disko.nixosModules.disko
      ../nixos/boot.nix
      ../nixos/disks.nix
      ../nixos/persistence.nix
      ../nixos/users.nix
      {
        nixpkgs.hostPlatform = "x86_64-linux";
        system.stateVersion = "26.11";
        networking.hostName = "lab";
        disko.devices.disk.esp.device = "/dev/vda1";
        disko.devices.disk.system.device = "/dev/vda2";
      }
    ];
  };
in
{
  name = "boring-installer";
  nodes.machine = { pkgs, ... }: {
    networking.useDHCP = false;
    virtualisation = {
      diskImage = null;
      emptyDiskImages = [ 81920 512 ];
      memorySize = 3072;
      additionalPaths = [ target.config.system.build.toplevel ];
    };
    environment = {
      systemPackages = [ pkgs.btrfs-progs pkgs.dosfstools pkgs.expect pkgs.nixos-install pkgs.nixos-enter ];
      etc."installer.sh".source = ../install.sh;
      etc."install-test.sh".text = ''
        source /etc/installer.sh
        disk=/dev/vda
        diskseq=$(cat /sys/class/block/vda/diskseq)
        work=$(mktemp -d)
        chmod 755 "$work"
        root=$work/root
        trap cleanup EXIT
        personal=false
        read_settings <<<'alice
        lab'
        mkdir "$work/config"
        echo "$system_uuid" > "$work/config/test-uuid"
        partition_disk
        mount_target
        test "$(findmnt -nro UUID -M "$root/boot")" = "$esp_uuid"
        for volume in nix home persist swap; do
          test "$(findmnt -nro UUID -M "$root/$volume")" = "$system_uuid"
          test "$(findmnt -nro FSROOT -M "$root/$volume")" = "/@boring-$volume"
        done
        test "$(stat -c %s "$root/swap/swapfile")" -eq $((32 * 1024**3))
        # Install an already built system so the VM needs no network.
        nixos-install() {
          command nixos-install --root "$root" --no-root-passwd --no-channel-copy \
            --system ${target.config.system.build.toplevel}
        }
        install_system
        cmp "$work/config/test-uuid" "$root/persist/boring/test-uuid"
        test ! -e "$root/home/$username/.config/sops"
      '';
    };
  };
  testScript = ''
    from datetime import timedelta
    machine.wait_for_unit("multi-user.target")
    machine.fail("source /etc/installer.sh; disk=/dev/vdb; diskseq=$(cat /sys/class/block/vdb/diskseq); check_blank_disk")
    machine.succeed("mkfs.btrfs /dev/vda")
    probe = "source /etc/installer.sh; disk=/dev/vda; diskseq=$(cat /sys/class/block/vda/diskseq); check_blank_disk"
    machine.fail(probe)
    machine.succeed("wipefs -a /dev/vda")
    machine.succeed(probe)
    machine.fail("source /etc/installer.sh; disk=/dev/vda; diskseq=changed; check_blank_disk")
    machine.succeed("""expect <<'EOF'
    set timeout 360
    spawn bash /etc/install-test.sh
    expect {
        -re "(?i)password: " {send "VM-testonly-4567!\\r"; exp_continue}
        timeout {exit 1}
        eof {exit [lindex [wait] 3]}
    }
    EOF""", timeout=timedelta(seconds=400))
    machine.fail(probe)
    machine.succeed("mount --mkdir -o subvol=@boring-persist /dev/vda2 /mnt")
    machine.succeed("grep -q '^alice:[$]' /mnt/var/lib/nixos/shadow")
    machine.succeed("blkid -s UUID -o value /dev/vda2 | cmp - /mnt/boring/test-uuid")
  '';
}
