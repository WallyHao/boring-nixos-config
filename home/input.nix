{ pkgs, render, ... }:
{
  xdg = {
    configFile = {
      "autostart/org.fcitx.Fcitx5.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Fcitx 5
        Hidden=true
      '';
      # GPUI updates the XIM cursor position on preedit callbacks. RSCode's
      # Linux terminal only draws committed text, so keep pinyin in the popup.
      "fcitx5/conf/xim.conf".text = "UseOnTheSpot=True\n";
      "fcitx5/conf/rime.conf".text = "PreeditMode=Commit preview\n";
    };

    dataFile = {
      # Match the Rime schema indicator even before a session is active.
      "fcitx5/inputmethod/rime.conf".text = ''
        [InputMethod]
        Name=Rime
        Icon=fcitx-rime
        Label=中
        LangCode=zh
        Addon=rime
        Configurable=True
      '';
      "fcitx5/themes/zenwritten".source = pkgs.linkFarm "zenwritten-fcitx5" (
        map (name: {
          inherit name;
          path = pkgs.writeText name (render (../config/fcitx5/themes/zenwritten + "/${name}"));
        }) [ "theme.conf" "panel.svg" ]
      );
      "fcitx5/rime/default.custom.yaml".source = ../config/rime/default.custom.yaml;
      "fcitx5/rime/rime_ice.custom.yaml".source = ../config/rime/rime_ice.custom.yaml;
    };
  };
}
