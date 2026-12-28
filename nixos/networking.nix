{ machine, ... }:
{
  networking.networkmanager.enable = true;
  environment.variables.NEWT_COLORS = import ../config/newt.nix;
  networking.firewall.enable = true;
  users.users.${machine.username}.extraGroups = [ "networkmanager" ];
  systemd.services.NetworkManager-wait-online.enable = false;
}
