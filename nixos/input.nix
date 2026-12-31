{ config, pkgs, ... }:
let
  inherit (import ../config/theme.nix) fontDescription;
in
{
  environment.sessionVariables.GLFW_IM_MODULE = "ibus";
  systemd.user.services.fcitx5 = {
    description = "Fcitx 5";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [
      "graphical-session-pre.target"
      "niri.service"
    ];
    # Chromium editors can retain the first preview when an empty field redraws.
    # This list replaces Fcitx's defaults, so keep its WPS Office entries.
    environment.FCITX_NO_PREEDIT_APPS = "wps.*,wpp.*,et.*,chromium-browser";
    serviceConfig = {
      ExecStart = "${config.i18n.inputMethod.package}/bin/fcitx5";
      Restart = "on-failure";
    };
  };

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = [
        (pkgs.fcitx5-rime.override { rimeDataPkgs = [ pkgs.rime-ice ]; })
      ];
      settings = {
        addons.classicui.globalSection = {
          Theme = "zenwritten";
          DarkTheme = "zenwritten";
          UseDarkTheme = false;
          UseAccentColor = false;
          Font = fontDescription;
          MenuFont = fontDescription;
          VerticalCandidateList = false;
        };
        inputMethod = {
          "Groups/0" = {
            Name = "Default";
            "Default Layout" = "us";
            DefaultIM = "rime";
          };
          "Groups/0/Items/0" = {
            Name = "keyboard-us";
            Layout = "";
          };
          "Groups/0/Items/1" = {
            Name = "rime";
            Layout = "";
          };
          GroupOrder."0" = "Default";
        };
        globalOptions = {
          "Hotkey/TriggerKeys"."0" = "Control+space";
          Behavior.ActiveByDefault = false;
        };
      };
    };
  };
}
