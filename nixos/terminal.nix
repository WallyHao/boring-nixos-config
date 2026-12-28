{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.just ];

  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    promptInit = "";
  };
  users.users.wallyhao.shell = pkgs.zsh;
}
