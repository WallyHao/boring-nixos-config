{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (import ../config/theme.nix) colors;
  render = import ../config/render.nix lib;
  files = [
    "niri/config.kdl"
    "waybar/config.jsonc"
    "waybar/style.css"
    "rofi/config.rasi"
    "rofi/launch.zsh"
    "rofi/zenwritten.rasi"
    "mako/config"
    "swayidle/config"
    "btop/btop.conf"
    "btop/themes/zenwritten.theme"
  ];
  lockImage = pkgs.runCommand "boring-lock.png" { } ''
    ${pkgs.librsvg}/bin/rsvg-convert ${pkgs.writeText "lock.svg" (render ../config/swaylock/lock.svg)} -o "$out"
  '';
  waves = opacity: builtins.replaceStrings [ "WAVE_OPACITY" ] [ opacity ] (render ../config/niri/waves.svg);
  overviewTile = pkgs.runCommand "overview-waves.png" { } ''
    ${pkgs.librsvg}/bin/rsvg-convert ${pkgs.writeText "waves.svg" (waves "0.14")} -o "$out"
  '';
  desktopSvg = builtins.replaceStrings [ "<!-- waves -->" ] [ (waves "0.28") ] (render ../config/niri/desktop.svg);
  desktopImage = pkgs.runCommand "desktop-waves.png" { } ''
    ${pkgs.librsvg}/bin/rsvg-convert ${pkgs.writeText "desktop.svg" desktopSvg} -o "$out"
  '';
  # Niri routes swaybg's default "wallpaper" namespace to the overview.
  desktopBg = pkgs.swaybg.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace main.c --replace-fail '"wallpaper"' '"desktop-waves"'
    '';
  });
  session = command: {
    Unit = {
      Description = command;
      PartOf = [ "graphical-session.target" ];
      After = [
        "graphical-session-pre.target"
        "niri.service"
      ];
    };
    Service = {
      ExecStart = command;
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
in
{
  xdg.configFile = lib.genAttrs files (name: {
    text = render (../config + "/${name}");
  }) // {
    "foot/foot.ini".text = render ../config/foot/foot.ini + ''
      [colors-dark]
      background=${colors.base00}
      foreground=${colors.base05}
      regular0=${colors.base00}
      regular1=${colors.base08}
      regular2=${colors.base0B}
      regular3=${colors.base09}
      regular4=${colors.base0D}
      regular5=${colors.base0E}
      regular6=${colors.base0C}
      regular7=${colors.base05}
      bright0=${colors.base02}
      bright1=${colors.brightRed}
      bright2=${colors.brightGreen}
      bright3=${colors.base0A}
      bright4=${colors.brightBlue}
      bright5=${colors.brightMagenta}
      bright6=${colors.brightCyan}
      bright7=${colors.base07}
      selection-background=${colors.base02}
      selection-foreground=${colors.base07}
    '';
    "swaylock/config".text = render ../config/swaylock/config + "image=${lockImage}\n";
  };
  xdg.mimeApps.defaultApplications."inode/directory" = "org.gnome.Nautilus.desktop";
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    desktop = null;
    music = null;
    publicShare = null;
    templates = null;
    videos = null;
    projects = "${config.home.homeDirectory}/Workspace";
    extraConfig.SCREENSHOTS = "${config.xdg.userDirs.pictures}/Screenshots";
  };
  systemd.user.services = {
    overview-wallpaper = session "${pkgs.swaybg}/bin/swaybg -m tile -i ${overviewTile}";
    desktop-wallpaper = session "${desktopBg}/bin/swaybg -m stretch -i ${desktopImage}";
    foot = session "${pkgs.foot}/bin/foot --server";
    waybar = session "${pkgs.waybar}/bin/waybar";
    mako = session "${pkgs.mako}/bin/mako";
    swayidle = session "${pkgs.swayidle}/bin/swayidle -w";
    cliphist-text = session "${pkgs.wl-clipboard}/bin/wl-paste --type text --watch ${pkgs.cliphist}/bin/cliphist store";
    cliphist-image = session "${pkgs.wl-clipboard}/bin/wl-paste --type image --watch ${pkgs.cliphist}/bin/cliphist store";
  };
}
