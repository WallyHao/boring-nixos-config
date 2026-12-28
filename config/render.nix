# Expand only explicit @{...} references at build time. Unknown names fail evaluation.
lib:
let
  inherit (import ./theme.nix) borderWidth colors cursor font fontDescription;
  rgb = hex: map (i: lib.fromHexString (builtins.substring i 2 hex)) [ 0 2 4 ];
  rgbCsv = builtins.mapAttrs (_: hex: lib.concatMapStringsSep "," toString (rgb hex)) colors;
  bind = import ./keys.nix;
  keyNames = {
    Mod = "Win";
    Return = "Enter";
    Slash = "/";
    Page_Up = "PgUp";
    Page_Down = "PgDn";
  };
  describe = separator: chord:
    lib.concatMapStringsSep separator (key: keyNames.${key} or key) (lib.splitString "+" chord);
  values = colors // {
    inherit bind;
    label = builtins.mapAttrs (_: describe " ") bind;
    unlockHint = describe " + " bind.unlock;
    inherit fontDescription;
    fontFamily = font.family;
    fontPixels = toString font.pixels;
    cursorName = cursor.name;
    cursorSize = toString cursor.size;
    borderWidth = toString borderWidth;
    upper = builtins.mapAttrs (_: lib.toUpper) colors;
    rgb = builtins.mapAttrs (_: hex: lib.concatMapStringsSep ";" toString (rgb hex)) colors;
    inherit rgbCsv;
  };
in
path:
let
  expand = part:
    if builtins.isString part then part
    else
      let name = builtins.head part;
      in lib.attrByPath (lib.splitString "." name) (throw "Unknown setting ${name} in ${toString path}") values;
in
lib.concatMapStrings expand (builtins.split "@[{]([a-zA-Z0-9.]+)[}]" (builtins.readFile path))
