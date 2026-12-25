{ lib, pkgs, ... }:
let
  inherit (import ../config/theme.nix) font;
  render = import ../config/render.nix lib;
  # Electron loads libGL dynamically. Keep the search path local to Pulsar.
  pulsar = pkgs.pulsar.overrideAttrs (old: {
    postFixup = old.postFixup + ''
      for binary in "$out"/opt/Pulsar/{pulsar,libEGL.so,libGLESv2.so}; do
        patchelf --add-rpath "${lib.makeLibraryPath [ pkgs.libglvnd ]}" "$binary"
      done
    '';
  });
  source = pkgs.fetchzip {
    url = "https://api.pulsar-edit.dev/api/packages/pdf-viewer/versions/2.3.3/tarball";
    extension = "tar.gz";
    hash = "sha256-14ikUHq9l6kdEVGRFKKWjizmGz6ShflOWUqWtE9wbYI=";
  };
  pdfCss = pkgs.writeText "viewer.css" (render ../config/pulsar/pdf.css);
  viewer = pkgs.runCommand "pulsar-pdf-viewer-2.3.3" { } ''
    cp -R ${source} "$out"
    chmod -R u+w "$out"
    # The upstream plugin writes viewer.css into its package at startup.
    # Supply it at build time so the plugin can live in the read-only store.
    substituteInPlace "$out/lib/main.js" --replace-fail 'this.prepareCSS();' ""
    cp ${pdfCss} "$out/vendors/custom/viewer.css"
  '';
  defaults = pkgs.writeText "pulsar-config.cson" ''
    "*":
      core:
        telemetryConsent: "no"
      editor:
        fontFamily: "${font.family}"
        fontSize: ${toString (font.pixels - 1)}
        lineHeight: 1.35
      welcome:
        showOnStartup: false
  '';
in
{
  # This release ships Electron 32. Review this exception on upgrades.
  nixpkgs.config.permittedInsecurePackages = [ "pulsar-1.133.1" ];
  home.packages = [ pulsar ];
  home.file.".pulsar/packages/pdf-viewer".source = viewer;
  home.file.".pulsar/styles.less".text = render ../config/pulsar/styles.less;

  # Keep settings writable so zoom, keymaps and package preferences stay local.
  home.activation.pulsar = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    (
      file="$HOME/.pulsar/config.cson"
      if [ ! -e "$file" ] && [ ! -L "$file" ]; then
        run install -Dm600 ${defaults} "$file"
      fi
    )
  '';
}
