{
  config,
  render,
  pkgs,
  lib,
  ...
}:
let
  files = [
    "foot/foot.ini"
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
  xdg = {
    configFile = lib.genAttrs files (name: {
      text = render (../config + "/${name}");
    }) // {
      "swaylock/config".text = render ../config/swaylock/config + "image=${lockImage}\n";
    };
    mimeApps.enable = true;
    mimeApps.defaultApplications."inode/directory" = "org.gnome.Nautilus.desktop";
    userDirs = {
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
