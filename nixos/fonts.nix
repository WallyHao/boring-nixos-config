{ pkgs, ... }:
{
  fonts.packages = with pkgs; [
    maple-mono.NF-CN
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
  ];
  fonts.fontconfig.defaultFonts = {
    sansSerif = [
      "Maple Mono NF CN"
      "Noto Sans CJK SC"
    ];
    monospace = [
      "Maple Mono NF CN"
      "Noto Sans CJK SC"
    ];
    emoji = [ "Noto Color Emoji" ];
  };
}
