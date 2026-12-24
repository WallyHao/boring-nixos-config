{ stdenv, fetchurl, autoPatchelfHook, makeWrapper, libxcb, xcb-util-cursor, libxcursor, cairo, fontconfig, pango, glib, harfbuzz, freetype, vulkan-loader }:
stdenv.mkDerivation (final: {
  pname = "lithe";
  version = "0.8.39";
  src = fetchurl {
    url = "https://github.com/1lck/Lithe-IDEA/releases/download/desktop-v${final.version}/lithe-${final.version}-linux-amd64.tar.gz";
    hash = "sha256-kBeU0hEcnhy51w6h6aXNvvaVLG414YycwW+RCwPIFmw=";
  };

  nativeBuildInputs = [ autoPatchelfHook makeWrapper ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # Viva loads the display, font and rendering libraries at runtime.
  runtimeDependencies = [ libxcb xcb-util-cursor libxcursor cairo fontconfig.lib pango.out glib.out harfbuzz freetype vulkan-loader ];
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    sh install.sh --prefix "$out"
    # At 1.5x the 900x600 minimum fits the 980px work area with room to spare.
    # Upstream --cli detaches GUI launches and keeps theme/help commands synchronous.
    wrapProgram "$out/bin/lithe" --set-default VIVA_SCALE 1.5 --add-flags --cli
    runHook postInstall
  '';

  meta = {
    homepage = "https://lithe.top/";
    mainProgram = "lithe";
    platforms = [ "x86_64-linux" ];
  };
})
