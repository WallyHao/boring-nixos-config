{ pkgs, ... }: {
  home.packages = with pkgs; [
    (pkgs.callPackage ./shortcuts.nix { })
    (pkgs.callPackage ./quick-settings.nix { })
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
