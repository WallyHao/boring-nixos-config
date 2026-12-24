{ stdenvNoCC, python3, gtk3, gobject-introspection, wrapGAppsHook3 }:
let
  python = python3.withPackages (ps: [ ps.pygobject3 ]);
in
stdenvNoCC.mkDerivation {
  pname = "boring-quick-settings";
  version = "1";
  src = ../config/quick-settings;
  nativeBuildInputs = [ gobject-introspection wrapGAppsHook3 ];
  buildInputs = [ gtk3 ];
  installPhase = ''
    mkdir -p "$out/bin"
    echo '#!${python}/bin/python3' > "$out/bin/boring-quick-settings"
    cat panel.py >> "$out/bin/boring-quick-settings"
    chmod +x "$out/bin/boring-quick-settings"
  '';
}
