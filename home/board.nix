{ config, pkgs, ... }:
let
  canvas = pkgs.callPackage ./board-package.nix { };
  host = "127.0.0.1";
  port = "13777";
  url = "http://${host}:${port}";
  systemctl = "${pkgs.systemd}/bin/systemctl --user";
  start = "${systemctl} start whiteboard.service";
  board = pkgs.writeShellScriptBin "board" ''
    set -e
    ${start}
    exec ${config.programs.chromium.finalPackage}/bin/chromium --app=${url}/ "$@"
  '';
  cli = pkgs.writeShellScriptBin "board-cli" ''
    set -e
    # Keep a single canvas process under systemd, even with several agents.
    export EXPRESS_SERVER_URL=${url} EXCALIDRAW_NO_AUTOSTART=1
    case "$1" in
      "") set -- help ;;
      help|--help|-h|version|--version|-v|status|render) ;;
      stop) exec ${systemctl} stop whiteboard.service ;;
      start) ${start}; set -- status ;;
      *) ${start} ;;
    esac
    exec ${canvas}/bin/excalidraw-canvas "$@"
  '';
in
{
  home.packages = [ board cli ];
  xdg.desktopEntries.board = {
    name = "Excalidraw · Local Board";
    exec = "${board}/bin/board";
    icon = "applications-graphics";
    categories = [ "Graphics" ];
  };

  # Started on demand by board and board-cli, never at login.
  systemd.user.services.whiteboard = {
    Unit.Description = "Local Excalidraw canvas for board and board-cli";
    Service = {
      Type = "exec";
      Environment = [
        "HOST=${host}"
        "PORT=${port}"
        "EXCALIDRAW_DATA_DIR=${config.xdg.dataHome}/whiteboard"
      ];
      UMask = "0077";
      NoNewPrivileges = true;
      ExecStart = "${pkgs.nodejs}/bin/node ${canvas}/lib/node_modules/mcp-excalidraw-server/dist/server.js";
      ExecStartPost = "${pkgs.curl}/bin/curl -q --noproxy '*' -fsS --retry 8 --retry-delay 1 --retry-connrefused --max-time 2 -o /dev/null ${url}/health";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
}
