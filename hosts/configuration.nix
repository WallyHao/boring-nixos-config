{ lib, machine, ... }:
{
  imports = [
    ../nixos/disks.nix
    ../nixos/persistence.nix
    ../nixos/boot.nix
    ../nixos/desktop.nix
    ../nixos/networking.nix
    ../nixos/users.nix
    ../nixos/input.nix
    ../nixos/terminal.nix
    ../nixos/fonts.nix
    ../nixos/nix.nix
  ] ++ lib.optional machine.personal ../nixos/ssh.nix;

  disko.devices.disk = {
    esp.device = "/dev/disk/by-uuid/${machine.esp}";
    system.device = "/dev/disk/by-uuid/${machine.system}";
  };

  nixpkgs.hostPlatform = "x86_64-linux";
  hardware = {
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
    cpu.amd.updateMicrocode = true;
    graphics.enable = true;
    bluetooth = {
      enable = true;
      powerOnBoot = false;
    };
  };
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  time.timeZone = "Asia/Shanghai";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.supportedLocales = [
    "en_US.UTF-8/UTF-8"
    "zh_CN.UTF-8/UTF-8"
  ];
  home-manager.backupFileExtension = "pre-boring";
  home-manager.users.${machine.username} = import ../home/home.nix;
  networking.hostName = machine.hostname;
  system.stateVersion = "26.11";
}
