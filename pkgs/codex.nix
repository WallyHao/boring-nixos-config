{ pkgs, lib, codex }:
let
  proxy = import ../config/proxy.nix;
in
pkgs.symlinkJoin {
  name = "codex-${codex.version}";
  paths = [ codex ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/codex" \
      --add-flags "-c agents.max_concurrent_threads_per_session=5" \
      --prefix PATH : "${pkgs.bubblewrap}/bin" \
      ${proxy.wrapFlags lib proxy.codex}
  '';
}
