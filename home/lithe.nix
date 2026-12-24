{ pkgs, lib, ... }:
let
  palette = builtins.mapAttrs (_: value: "#" + value) (import ../config/base16.nix);
  ansi = with palette; [
    base00 base08 base0B base09 base0D base0E base0C base05
    base03 base08 base0B base0A base0D base0E base0C base07
  ];
  theme = with palette; {
    version = 1;
    id = "boring";
    name = "Boring";
    type = "dark";
    extends = "default-dark";
    colors = {
      "ui.background" = base00;
      "ui.ground" = base00;
      "ui.chrome" = base00;
      "ui.panel" = base00;
      "ui.editor" = base00;
      "ui.popover" = base01;
      "ui.input" = base01;
      "ui.text" = base06;
      "ui.subtle" = base04;
      "ui.border" = base03;
      "ui.line" = base02;
      "ui.ring" = base06;
      "ui.primary" = base0A;
      "ui.primaryForeground" = base00;
      "ui.accent" = base0A;
      "ui.active" = base02;
      "ui.hover" = base01;
      "ui.selection" = base02;
      "ui.selectionIdle" = base01;
      "ui.tab" = base02;
      "ui.tabBorder" = base06;
      "ui.tabIdle" = base00;
      "ui.tabIdleBorder" = base02;
      "ui.danger" = base08;
      "ui.deleted" = base08;
      "ui.success" = base0B;
      "ui.warning" = base09;

      "editor.background" = base00;
      "editor.foreground" = base06;
      "editor.currentLine" = base01;
      "editor.cursor" = base0A;
      "editor.selection" = base02;
      "editor.scrollbar" = base03;
      "terminal.background" = base00;
      "terminal.foreground" = base05;
      "terminal.cursor" = base0A;
      "terminal.selection" = base02;
      "git.added" = base0B;
      "git.modified" = base0D;
      "git.fileDeleted" = base08;
      "git.untracked" = base0C;
      "gutter.added" = base0B;
      "gutter.deleted" = base08;
      "gutter.modified" = base0D;

      "settings.window" = base00;
      "settings.sidebar" = base00;
      "settings.titleBar" = base00;
      "settings.card" = base01;
      "settings.text" = base06;
      "settings.accent" = base0A;
      "settings.selection" = base02;
      "settings.hover" = base01;
      "settings.border" = base03;
      "settings.controls.accent" = base0A;
    } // builtins.listToAttrs (lib.imap0 (i: lib.nameValuePair "terminal.ansi${toString i}") ansi);
    syntax = {
      text = base06;
      variable = base06;
      parameter = base05;
      field = base05;
      property = base0C;
      keyword = base09;
      operator = base04;
      punctuation = base04;
      functionCall = base0D;
      functionDeclaration = base0D;
      type = base0C;
      typeParameter = base0C;
      string = base0B;
      comment = base03;
      documentationComment = base03;
      annotation = base0A;
      number = base0E;
      boolean = base0E;
      constant = base0E;
      null = base0E;
    };
  };
  themeFile = pkgs.writeText "boring.json" (builtins.toJSON theme);
  defaults = pkgs.writeText "lithe-settings.json" (builtins.toJSON {
    theme = "dark";
    themeConfig.darkTheme = "custom:boring";
    fonts = [ { family = "Maple Mono NF CN"; scopes = [ "editor" "terminal" "output" ]; } ];
  });
in
{
  home.packages = [ (pkgs.callPackage ./lithe-package.nix { }) ];

  # Lithe requires regular files. Seed preferences once and keep the palette in sync.
  home.activation.lithe = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    (
      dir="$HOME/.config/Lithe Desktop"
      run mkdir -p "$dir/themes"
      if ! cmp -s ${themeFile} "$dir/themes/boring.json"; then
        run install -m600 ${themeFile} "$dir/themes/boring.json"
      fi
      if [ ! -e "$dir/settings.json" ]; then
        run install -m600 ${defaults} "$dir/settings.json"
      fi
    )
  '';
}
