{ pkgs, machine, ... }:
{
  environment.systemPackages = [ pkgs.just ];

  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    promptInit = "";
  };
  users.users.${machine.username}.shell = pkgs.zsh;
}
