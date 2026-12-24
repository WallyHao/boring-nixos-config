{ config, lib, pkgs, ... }:
let
  extension = pkgs.callPackage ./dark-reader.nix { };
  colors = import ../config/base16.nix;
  rgb = hex: map (i: lib.fromHexString (builtins.substring i 2 hex)) [ 0 2 4 ];
  themeDir = "chromium-theme";
in
{
  # Only the manifest is managed. Chromium writes Cached Theme.pak next to it.
  xdg.configFile."${themeDir}/manifest.json" = {
    text = builtins.toJSON {
      manifest_version = 3;
      name = "Boring Graphite";
      version = "1.0";
      theme.colors = builtins.mapAttrs (_: rgb) {
        frame = colors.base00;
        frame_inactive = colors.base00;
        toolbar = colors.base01;
        toolbar_text = colors.base05;
        toolbar_button_icon = colors.base05;
        tab_text = colors.base0A;
        tab_background_text = colors.base05;
        bookmark_text = colors.base05;
        omnibox_background = colors.base00;
        omnibox_text = colors.base05;
        ntp_background = colors.base00;
        ntp_text = colors.base05;
        ntp_link = colors.base0C;
      };
    };
    onChange = ''
      rm -f -- "${config.xdg.configHome}/${themeDir}/Cached Theme.pak"
    '';
  };
  programs.chromium = {
    enable = true;
    commandLineArgs = [
      "--load-extension=${extension},${config.xdg.configHome}/${themeDir}"
      # Keep the dashboard and LAN reachable before age unlock. No DIRECT fallback.
      "--proxy-server=http://127.0.0.1:7890"
      (lib.escapeShellArg "--proxy-bypass-list=<local>;localhost;*.localhost;*.local;*.home.arpa;127.0.0.0/8;10.0.0.0/8;172.16.0.0/12;192.168.0.0/16;169.254.0.0/16;[::1];fc00::/7;fe80::/10")
      "--ozone-platform=wayland"
      "--force-dark-mode"
      "--gtk-version=3"
    ];
  };
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/http" = "chromium-browser.desktop";
      "x-scheme-handler/https" = "chromium-browser.desktop";
    };
  };
}
