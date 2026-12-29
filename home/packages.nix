{ pkgs, lib, agents, personal, render, ... }:
let
  panel = pkgs.callPackage ./gtk-panel.nix { inherit render; };
in
{
  home.packages = with pkgs; [
    (panel { name = "boring-shortcuts"; source = ../config/shortcuts/shortcuts.py; })
    (panel { name = "boring-quick-settings"; source = ../config/quick-settings/panel.py; })
    (writeShellScriptBin "boring-clipboard" ''
      set -eu
      row=$(cliphist list | rofi -dmenu -i -no-custom -disable-history -display-columns 2 -p Clipboard) || exit 0
      test -n "$row" || exit 0
      # Decode fully before replacing the clipboard, including binary selections.
      tmp=$(mktemp "$XDG_RUNTIME_DIR/clipboard.XXXXXXXX")
      trap 'rm -f "$tmp"' EXIT
      printf '%s\n' "$row" | cliphist decode > "$tmp"
      test -s "$tmp" && wl-copy < "$tmp"
    '')
    imv
    excalidraw-cli
    mpv
    age
    sops
    wl-clipboard
    cliphist
    git
    gh
    nvfetcher
    agents.omp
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
  ] ++ lib.optional (!personal) agents.codex;
}
