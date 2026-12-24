{ pkgs, ... }:
let
  font = "Maple Mono NF CN";
  size = 16.5;
  graphite = pkgs.graphite-gtk-theme.override {
    themeVariants = [ "default" ];
    colorVariants = [ "dark" ];
    tweaks = [ "rimless" ];
  };
  # Nautilus uses distinct root classes for its browser and portal dialogs.
  filesCss = builtins.readFile ../config/gtk/files.css;
  chooserCss = builtins.replaceStrings [ ".nautilus-window" ] [ ".nautilus-file-chooser" ] filesCss;
  qtSettings = {
    Appearance = {
      style = "Fusion";
      icon_theme = "Adwaita";
      custom_palette = true;
      color_scheme_path = "${../config/qt/zenwritten.conf}";
    };
    Fonts = {
      general = ''"${font},${toString size}"'';
      fixed = ''"${font},${toString size}"'';
    };
  };
in
{
  home.pointerCursor = {
    enable = true;
    package = pkgs.bibata-cursors;
    name = "Bibata-Original-Ice";
    size = 36;
    gtk.enable = true;
    x11.enable = true;
  };

  gtk = {
    theme = {
      name = "Graphite-Dark";
      package = graphite;
    };
    enable = true;
    font = {
      name = font;
      inherit size;
    };
    iconTheme = {
      name = "Tela-circle-grey-dark";
      package = pkgs.tela-circle-icon-theme.override { colorVariants = [ "grey" ]; };
    };
    colorScheme = "dark";
    gtk3.extraConfig.gtk-application-prefer-dark-theme = true;
    gtk4.extraCss = ''
      @import url("file://${graphite}/share/themes/Graphite-Dark/gtk-4.0/gtk.css");
      ${filesCss}
      ${chooserCss}
    '';
  };

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    qt5ctSettings = qtSettings;
    qt6ctSettings = qtSettings;
  };
}
