{ pkgs, lib, ... }:
let
  render = import ../config/render.nix lib;
in
{
  imports = [
    ./packages.nix
    ./omp.nix
    ./pulsar.nix
    ./mihomo.nix
    ./appearance.nix
    ./chromium.nix
    ./secrets.nix
    ./github.nix
    ./desktop.nix
  ];

  home.stateVersion = "26.11";
  xdg.enable = true;
  xdg.configFile."autostart/org.fcitx.Fcitx5.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Fcitx 5
    Hidden=true
  '';
  # Foot's server can outlive a system switch and pass stale colors to new shells.
  home.file.".zshrc".text = ''
    export NEWT_COLORS="${import ../config/newt.nix}"
  '' + render ../config/zsh/.zshrc;
  xdg.configFile."zsh/autosuggestions.zsh".source =
    "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh";
  xdg.configFile."zsh/highlighting.zsh".source =
    "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh";
  # Match the Rime schema indicator even before a session is active.
  xdg.dataFile."fcitx5/inputmethod/rime.conf".text = ''
    [InputMethod]
    Name=Rime
    Icon=fcitx-rime
    Label=中
    LangCode=zh
    Addon=rime
    Configurable=True
  '';
  xdg.dataFile."fcitx5/themes/zenwritten".source = pkgs.linkFarm "zenwritten-fcitx5" (
    map (name: {
      inherit name;
      path = pkgs.writeText name (render (../config/fcitx5/themes/zenwritten + "/${name}"));
    }) [ "theme.conf" "panel.svg" ]
  );
  xdg.dataFile."fcitx5/rime/default.custom.yaml".source = ../config/rime/default.custom.yaml;
  xdg.dataFile."fcitx5/rime/rime_ice.custom.yaml".source = ../config/rime/rime_ice.custom.yaml;
  xdg.configFile."nvim/init.lua".text = render ../config/nvim/init.lua;
}
