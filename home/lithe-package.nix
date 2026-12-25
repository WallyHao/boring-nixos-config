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
    # Viva checks XDG paths for Vulkan driver manifests before loading Vulkan.
    # On Huginn, Intel stalls on repeated editor/terminal focus changes.
    # Keep explicit driver choices and the AMD desktop's defaults intact.
    wrapProgram "$out/bin/lithe" \
      --suffix XDG_DATA_DIRS : /run/opengl-driver/share \
      --run '
        nvidia=/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json
        if [[ -d /sys/bus/pci/drivers/i915/0000:00:02.0 && -r $nvidia &&
              -w /dev/nvidia0 && -w /dev/nvidiactl &&
              ! -v VK_DRIVER_FILES && ! -v VK_ICD_FILENAMES && ! -v __NV_PRIME_RENDER_OFFLOAD ]]; then
          export VK_DRIVER_FILES="$nvidia" __NV_PRIME_RENDER_OFFLOAD=1 BORING_LITHE_OFFLOAD=1
        fi
      ' \
      --set-default VIVA_SCALE 1.5 --add-flags --cli
    runHook postInstall
  '';

  meta = {
    homepage = "https://lithe.top/";
    mainProgram = "lithe";
    platforms = [ "x86_64-linux" ];
  };
})
