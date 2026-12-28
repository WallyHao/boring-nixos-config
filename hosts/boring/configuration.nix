{ config, machine, ... }:
let
  inherit (config.users.users.${machine.username}) home;
in
{
  imports = [ ./hardware.nix ];
  # The original USB system carries the exact configuration used for its generation.
  environment.etc."nixos/boring-nixos-config".source = ../..;
  programs.nixos-cli.settings.config_location = "${home}/Workspace/boring-nixos-config#${machine.hostname}";
}
