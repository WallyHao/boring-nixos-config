{ stdenvNoCC, python3, gtk3, gobject-introspection, wrapGAppsHook3, writeText, lib }:
{ name, source }:
let
  python = python3.withPackages (ps: [ ps.pygobject3 ]);
  script = writeText "${name}.py" (import ../config/render.nix lib source);
in
stdenvNoCC.mkDerivation {
  pname = name;
  version = "1";
  dontUnpack = true;
  nativeBuildInputs = [ gobject-introspection wrapGAppsHook3 ];
  buildInputs = [ gtk3 ];
  installPhase = ''
    mkdir -p "$out/bin"
    echo '#!${python}/bin/python3' > "$out/bin/${name}"
    cat ${script} >> "$out/bin/${name}"
    chmod +x "$out/bin/${name}"
  '';
}
