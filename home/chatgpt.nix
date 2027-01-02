{ pkgs, lib, agents, personal, ... }:
let
  proxy = import ../config/proxy.nix;
  chatgpt = agents.chatgpt.override {
    commandLineArgs = lib.escapeShellArgs ([
      "--ozone-platform=wayland"
      "--enable-wayland-ime"
    ] ++ lib.optionals personal [
      "--proxy-server=${proxy.chromium.url}"
      "--proxy-bypass-list=${proxy.chromium.bypass}"
    ]);
  };
  # Electron uses Chromium flags, while the bundled CLI reads proxy variables.
  chatgptDesktop = if !personal then chatgpt else pkgs.symlinkJoin {
    name = "chatgpt-${chatgpt.version}";
    paths = [ chatgpt ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/chatgpt" \
        --set NODE_USE_ENV_PROXY 1 \
        ${proxy.wrapFlags lib proxy.codex}
    '';
  };
in
{
  home.packages = [ chatgptDesktop ];
}
