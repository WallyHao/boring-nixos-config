{ config, pkgs, lib, ... }:
let
  session = {
    inherit (config.home.sessionVariables) GH_CONFIG_DIR SOPS_AGE_KEY_FILE SOPS_EDITOR;
  };
  render = import ../config/render.nix lib;
in
{
  imports = [
    ./packages.nix
    ./codex-shared.nix
    ./omp.nix
    ./rscode.nix
    ./nix.nix
    ./zathura.nix
    ./mihomo.nix
    ./appearance.nix
    ./chromium.nix
    ./secrets.nix
    ./github.nix
    ./desktop.nix
  ];

  home.stateVersion = "26.11";
  # Foot, SSH shells and desktop services get paths only. No global GH_TOKEN.
  systemd.user.sessionVariables = session;
  home.file.".zshenv".text = lib.concatStringsSep "\n"
    (lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") session);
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
  # GPUI updates the XIM cursor position on preedit callbacks. RSCode's
  # Linux terminal only draws committed text, so keep pinyin in the popup.
  xdg.configFile."fcitx5/conf/xim.conf".text = "UseOnTheSpot=True\n";
  xdg.configFile."fcitx5/conf/rime.conf".text = "PreeditMode=Commit preview\n";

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
