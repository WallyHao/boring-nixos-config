{ config, lib, pkgs, personal, ... }:
let
  proxy = import ../config/proxy.nix;
  inherit (import ../config/theme.nix) font;
  extension = pkgs.callPackage ./dark-reader.nix { };
  colors = import ../config/base16.nix;
  rgb = hex: map (i: lib.fromHexString (builtins.substring i 2 hex)) [ 0 2 4 ];
  themeDir = "chromium-theme";
  excalidrawWeb = pkgs.writeShellScriptBin "excalidraw-web" ''
    exec ${config.programs.chromium.finalPackage}/bin/chromium --app=https://excalidraw.com/ "$@"
  '';
in
{
  home.packages = [ excalidrawWeb ];
  xdg.desktopEntries.excalidraw-web = {
    name = "Excalidraw";
    exec = "${excalidrawWeb}/bin/excalidraw-web";
    icon = "applications-graphics";
    categories = [ "Graphics" ];
  };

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
    ] ++ lib.optionals personal [
      # Keep the dashboard and LAN reachable before age unlock. No DIRECT fallback.
      "--proxy-server=${proxy.chromium.url}"
      (lib.escapeShellArg "--proxy-bypass-list=${proxy.chromium.bypass}")
    ] ++ [
      "--ozone-platform=wayland"
      # Match a 16px web font to Foot's pixel size, including pages with explicit CSS sizes.
      "--force-device-scale-factor=${builtins.toJSON (font.pixels / 16.0)}"
      "--force-dark-mode"
      "--gtk-version=3"
    ];
  };
  xdg.mimeApps.defaultApplications = {
    "x-scheme-handler/http" = "chromium-browser.desktop";
    "x-scheme-handler/https" = "chromium-browser.desktop";
  };
}
