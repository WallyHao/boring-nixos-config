{ config, lib, machine, ... }:
let
  inherit (import ../../config/theme.nix) ansi;
  inherit (config.users.users.${machine.username}) home;
in
{
  imports = [
    ./hardware.nix
    # ./kanata.nix  # Optional keyboard trial. Start manually with systemctl start kanata-default.
  ];

  # Share Zenwritten with the desktop, including the early kernel console.
  console.colors = map (lib.removePrefix "#") ansi;
  boot.consoleLogLevel = 3;
  boot.kernelParams = [ "systemd.show_status=auto" ];
  services.bootvine = {
    enable = true;
    # Bootvine 0.2 uses named ANSI colors per section.
    settings = {
      colors = {
        header.origin = "light-blue";
        stages.current = "light-yellow";
        tree = {
          target = "blue";
          current-stage = "light-yellow";
          running-marker = "light-yellow";
        };
        timeline.running = "light-yellow";
        footer.running = "light-yellow";
      };
      timing.keep-final-frame-for = "500ms";
    };
  };

  # The original USB system carries the exact configuration used for its generation.
  environment.etc."nixos/boring-nixos-config".source = ../..;
  programs.nixos-cli.settings.config_location = "${home}/Workspace/boring-nixos-config#${machine.hostname}";
}
