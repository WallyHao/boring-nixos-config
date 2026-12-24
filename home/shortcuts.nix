{ stdenvNoCC, python3, gtk3, gobject-introspection, wrapGAppsHook3 }:
let
  python = python3.withPackages (ps: [ ps.pygobject3 ]);
in
stdenvNoCC.mkDerivation {
  pname = "boring-shortcuts";
  version = "1";
  src = ../config/shortcuts;
  nativeBuildInputs = [ gobject-introspection wrapGAppsHook3 ];
  buildInputs = [ gtk3 ];
  installPhase = ''
    mkdir -p "$out/bin"
    echo '#!${python}/bin/python3' > "$out/bin/boring-shortcuts"
    cat shortcuts.py >> "$out/bin/boring-shortcuts"
    chmod +x "$out/bin/boring-shortcuts"
  '';
}
