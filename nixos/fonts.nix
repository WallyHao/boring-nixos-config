{ pkgs, ... }:
{
  fonts.packages = with pkgs; [
    maple-mono.NF-CN
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
  ];
  fonts.fontconfig.defaultFonts = let
    family = (import ../config/theme.nix).font.family;
  in {
    sansSerif = [
      family
      "Noto Sans CJK SC"
    ];
    monospace = [
      family
      "Noto Sans CJK SC"
    ];
    emoji = [ "Noto Color Emoji" ];
  };
}
