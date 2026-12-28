let
  # Keep tool-specific highlights distinct from the sixteen Base16 slots.
  colors = import ./base16.nix // {
    selection = "393939";
    menuBorder = "aaaaaa";
    brightRed = "e8838f";
    brightGreen = "a2b891";
    brightBlue = "98b1c4";
    brightMagenta = "cca1bf";
    brightCyan = "96bfc0";
  };
  palette = builtins.mapAttrs (_: value: "#" + value) colors;
  font = {
    family = "Maple Mono NF CN";
    points = 16.5;
    pixels = 22;
  };
in
{
  inherit colors palette font;
  borderWidth = 2;
  cursor = {
    name = "Bibata-Modern-Ice";
    size = 32;
  };
  fontDescription = "${font.family} ${builtins.toJSON font.points}";
  # OMP and RSCode use the same ANSI ramp. Foot has separate bright colors.
  ansi = with palette; [
    base00 base08 base0B base09 base0D base0E base0C base05
    base03 base08 base0B base0A base0D base0E base0C base07
  ];
}
