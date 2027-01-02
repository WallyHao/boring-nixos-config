{ pkgs, lib, agents, personal, ... }:
{
  home.packages = with pkgs; [
    imv
    mpv
    age
    sops
    wl-clipboard
    cliphist
    git
    gh
    nvfetcher
    ripgrep
    fd
    fzf
    jq
    neovim
    zoxide
    bat
    eza
    rsync
    strace
    lsof
    btop
    pciutils
    usbutils
    man-pages
    foot
    waybar
    rofi
    mako
    swaylock
    swayidle
    brightnessctl
    playerctl
    xwayland-satellite
  ] ++ lib.optional (!personal) agents.codex;
}
