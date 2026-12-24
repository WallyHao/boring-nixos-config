{ pkgs }:
let
  proxy = "http://127.0.0.1:7890";
  bypass = "localhost,127.0.0.1,::1";
in
pkgs.symlinkJoin {
  name = "codex-${pkgs.codex.version}";
  paths = [ pkgs.codex ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/codex" \
      --set HTTPS_PROXY "${proxy}" --set https_proxy "${proxy}" \
      --set HTTP_PROXY "${proxy}" --set http_proxy "${proxy}" \
      --set NO_PROXY "${bypass}" --set no_proxy "${bypass}"
  '';
}
