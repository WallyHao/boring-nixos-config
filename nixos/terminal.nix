{ pkgs, machine, ... }:
{
  environment.systemPackages = with pkgs; [
    just
    nix-output-monitor
    nvd
  ];

  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    promptInit = "";
  };
  users.users.${machine.username}.shell = pkgs.zsh;
}
