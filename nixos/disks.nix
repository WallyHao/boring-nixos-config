let
  btrfsOptions = [
    "noatime"
    "compress=zstd:1"
    "nodiscard"
  ];
in
{
  disko.devices = {
    disk.esp = {
      type = "disk";
      destroy = false;
      content = {
        type = "filesystem";
        format = "vfat";
        mountpoint = "/boot";
        mountOptions = [
          "umask=0077"
          "noatime"
        ];
      };
    };

    disk.system = {
      type = "disk";
      destroy = false;
      content = {
        type = "btrfs";
        subvolumes = {
          "@boring-nix" = {
            mountpoint = "/nix";
            mountOptions = btrfsOptions;
          };
          "@boring-home" = {
            mountpoint = "/home";
            mountOptions = btrfsOptions;
          };
          "@boring-persist" = {
            mountpoint = "/persist";
            mountOptions = btrfsOptions;
          };
          "@boring-swap" = {
            mountpoint = "/swap";
            mountOptions = btrfsOptions;
          };
        };
      };
    };

    nodev."/" = {
      fsType = "tmpfs";
      mountOptions = [
        "size=4G"
        "mode=755"
      ];
    };
  };

  fileSystems."/nix".neededForBoot = true;
  fileSystems."/home".neededForBoot = true;
  fileSystems."/persist".neededForBoot = true;

  # The installer preallocates this Btrfs file. Only activate the dm-crypt mapping.
  boot.kernelModules = [ "loop" "dm-crypt" ];
  swapDevices = [
    {
      device = "/swap/swapfile";
      priority = 10;
      randomEncryption = {
        enable = true;
        keySize = 512;
      };
    }
  ];
  systemd.sleep.settings.Sleep = {
    AllowHibernation = false;
    AllowHybridSleep = false;
    AllowSuspendThenHibernate = false;
  };

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 25;
    priority = 100;
  };
}
