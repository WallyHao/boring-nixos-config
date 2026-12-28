{ pkgs, lib, ... }:
let
  render = import ../config/render.nix lib;
in
{
  home.packages = [ pkgs.zathura ];

  xdg.configFile."zathura/zathurarc".text = render ../config/zathura/zathurarc;

  xdg.mimeApps.defaultApplications = {
    "application/pdf" = "org.pwmt.zathura-pdf-mupdf.desktop";
    "application/epub+zip" = "org.pwmt.zathura-pdf-mupdf.desktop";
    "application/postscript" = "org.pwmt.zathura-ps.desktop";
    "image/vnd.djvu" = "org.pwmt.zathura-djvu.desktop";
  };
}
