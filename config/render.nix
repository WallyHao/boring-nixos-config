# Expand only explicit @{...} references at build time. Unknown names fail evaluation.
lib:
let
  inherit (import ./theme.nix) colors font fontDescription;
  rgb = hex: map (i: lib.fromHexString (builtins.substring i 2 hex)) [ 0 2 4 ];
  values = colors // {
    inherit fontDescription;
    fontFamily = font.family;
    fontPixels = toString font.pixels;
    upper = builtins.mapAttrs (_: lib.toUpper) colors;
    rgb = builtins.mapAttrs (_: hex: lib.concatMapStringsSep ";" toString (rgb hex)) colors;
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
