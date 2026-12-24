{
  imports = [
    ./hardware.nix
    ../../nixos/disks.nix
    ../../nixos/persistence.nix
    ../../nixos/boot.nix
    ../../nixos/desktop.nix
    ../../nixos/networking.nix
    ../../nixos/ssh.nix
    ../../nixos/users.nix
    ../../nixos/input.nix
    ../../nixos/terminal.nix
    ../../nixos/fonts.nix
    ../../nixos/nix.nix
  ];

  disko.devices.disk = {
    esp.device = "/dev/disk/by-uuid/2915-8FAE";
    system.device = "/dev/disk/by-uuid/a6c8b3a7-e54e-4ed4-984b-167640eb6664";
  };

  # The USB system carries the exact configuration used for its generation.
  environment.etc."nixos/boring-nixos-config".source = ../..;
  time.timeZone = "Asia/Shanghai";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.supportedLocales = [
    "en_US.UTF-8/UTF-8"
    "zh_CN.UTF-8/UTF-8"
  ];
  home-manager.backupFileExtension = "pre-boring";
  home-manager.users.wallyhao = import ../../home/home.nix;

  networking.hostName = "boring";
  system.stateVersion = "26.11";
}
