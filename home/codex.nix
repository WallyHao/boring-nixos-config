{ pkgs, codex }:
let
  inherit ((import ../config/proxy.nix).codex) url bypass;
in
pkgs.symlinkJoin {
  name = "codex-${codex.version}";
  paths = [ codex ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/codex" \
      --add-flags "-c agents.max_concurrent_threads_per_session=5" \
      --prefix PATH : "${pkgs.bubblewrap}/bin" \
      --set HTTPS_PROXY "${url}" --set https_proxy "${url}" \
      --set HTTP_PROXY "${url}" --set http_proxy "${url}" \
      --set NO_PROXY "${bypass}" --set no_proxy "${bypass}"
  '';
}
