{ config, pkgs, lib, personal, ... }:
let
  session = {
    inherit (config.home.sessionVariables) GH_CONFIG_DIR SOPS_AGE_KEY_FILE SOPS_EDITOR;
  };
  render = import ../config/render.nix { inherit lib personal; };
in
{
  imports = [
    ./packages.nix
    ./omp.nix
    ./rscode.nix
    ./zathura.nix
    ./appearance.nix
    ./chromium.nix
    ./board.nix
    ./desktop.nix
  ] ++ lib.optionals personal [
    ./codex-shared.nix
    ./nix.nix
    ./mihomo.nix
    ./secrets.nix
    ./github.nix
  ];

  # All templates use the same installation profile, including package builds.
  _module.args.render = render;
  programs = {
    nix-index.enable = true;
    nix-index-database.comma.enable = true;
    direnv = {
      enable = true;
      nix-direnv.enable = true;
      # The hand-written .zshrc loads the hook.
      enableZshIntegration = false;
    };
  };

  # Foot, SSH shells and desktop services get paths only. No global GH_TOKEN.
  systemd.user.sessionVariables = lib.mkIf personal session;

  home = {
    stateVersion = "26.11";
    file.".zshenv" = lib.mkIf personal {
      text = lib.concatStringsSep "\n"
        (lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") session);
    };
    # Foot's server can outlive a system switch and pass stale colors to new shells.
    file.".zshrc".text = ''
      export NEWT_COLORS="${import ../config/newt.nix}"
    '' + render ../config/zsh/.zshrc;
  };

  xdg = {
    enable = true;
    configFile = {
      "autostart/org.fcitx.Fcitx5.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Fcitx 5
        Hidden=true
      '';
      "zsh/autosuggestions.zsh".source =
        "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh";
      "zsh/highlighting.zsh".source =
        "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh";
      # GPUI updates the XIM cursor position on preedit callbacks. RSCode's
      # Linux terminal only draws committed text, so keep pinyin in the popup.
      "fcitx5/conf/xim.conf".text = "UseOnTheSpot=True\n";
      "fcitx5/conf/rime.conf".text = "PreeditMode=Commit preview\n";

      "nvim/init.lua".text = render ../config/nvim/init.lua;
    };

    dataFile = {
      # Match the Rime schema indicator even before a session is active.
      "fcitx5/inputmethod/rime.conf".text = ''
        [InputMethod]
        Name=Rime
        Icon=fcitx-rime
        Label=中
        LangCode=zh
        Addon=rime
        Configurable=True
      '';
      "fcitx5/themes/zenwritten".source = pkgs.linkFarm "zenwritten-fcitx5" (
        map (name: {
          inherit name;
          path = pkgs.writeText name (render (../config/fcitx5/themes/zenwritten + "/${name}"));
        }) [ "theme.conf" "panel.svg" ]
      );
      "fcitx5/rime/default.custom.yaml".source = ../config/rime/default.custom.yaml;
      "fcitx5/rime/rime_ice.custom.yaml".source = ../config/rime/rime_ice.custom.yaml;
    };
  };
}
