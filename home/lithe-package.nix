{ stdenv, fetchurl, autoPatchelfHook, libxcb, xcb-util-cursor, libxcursor, cairo, fontconfig, pango, glib, harfbuzz, freetype, vulkan-loader }:
stdenv.mkDerivation (final: {
  pname = "lithe";
  version = "0.8.39";
  src = fetchurl {
    url = "https://github.com/1lck/Lithe-IDEA/releases/download/desktop-v${final.version}/lithe-${final.version}-linux-amd64.tar.gz";
    hash = "sha256-kBeU0hEcnhy51w6h6aXNvvaVLG414YycwW+RCwPIFmw=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # Viva loads the display, font and rendering libraries at runtime.
  runtimeDependencies = [ libxcb xcb-util-cursor libxcursor cairo fontconfig.lib pango.out glib.out harfbuzz freetype vulkan-loader ];
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    sh install.sh --prefix "$out"
    runHook postInstall
  '';

  meta = {
    homepage = "https://lithe.top/";
    mainProgram = "lithe";
    platforms = [ "x86_64-linux" ];
  };
})
