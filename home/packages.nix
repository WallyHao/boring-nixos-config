{ pkgs, ... }:
let
  panel = pkgs.callPackage ./gtk-panel.nix { };
in
{
  home.packages = with pkgs; [
    (panel { name = "boring-shortcuts"; source = ../config/shortcuts/shortcuts.py; })
    (panel { name = "boring-quick-settings"; source = ../config/quick-settings/panel.py; })
    imv
    mpv
    age
    sops
    wl-clipboard
    cliphist
    git
    gh
    omp
    (pkgs.callPackage ./codex.nix { })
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
    wireplumber
  ];
}
