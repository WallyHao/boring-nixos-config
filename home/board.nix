{ config, pkgs, ... }:
let
  canvas = pkgs.callPackage ./board-package.nix { };
  dataHome = config.xdg.dataHome;
  directory = "${dataHome}/whiteboard/boards/%i";
  script = pkgs.replaceVars ./board.py {
    inherit dataHome;
    chromium = "${config.programs.chromium.finalPackage}/bin/chromium";
    systemctl = "${pkgs.systemd}/bin/systemctl";
    canvasCli = "${canvas}/bin/excalidraw-canvas";
  };
  command = name: pkgs.writeShellScriptBin name ''
    exec ${pkgs.python3}/bin/python3 -I ${script} ${name} "$@"
  '';
  board = command "board";
  service = {
    Type = "exec";
    UMask = "0077";
    NoNewPrivileges = true;
    ExecStart = "${pkgs.nodejs}/bin/node ${canvas}/lib/node_modules/mcp-excalidraw-server/dist/server.js";
    ExecStartPost = "${pkgs.curl}/bin/curl -q --noproxy '*' -fsS --retry 8 --retry-delay 1 --retry-connrefused --max-time 2 -o /dev/null http://127.0.0.1:\${PORT}/health";
    Restart = "on-failure";
    RestartSec = 3;
  };
in
{
  home.packages = [ board (command "board-cli") ];
  xdg.desktopEntries.board = {
    name = "Excalidraw · Local Board";
    exec = "${board}/bin/board";
    icon = "applications-graphics";
    categories = [ "Graphics" ];
  };

  # Keep the original service, URL and storage for existing canvases.
  systemd.user.services.whiteboard = {
    Unit = {
      Description = "Local Excalidraw canvas for board and board-cli";
      X-SwitchMethod = "keep-old";
    };
    Service = service // {
      Environment = [ "HOST=127.0.0.1" "PORT=13777" "EXCALIDRAW_DATA_DIR=${dataHome}/whiteboard" ];
    };
  };
  systemd.user.services."whiteboard@" = {
    Unit.Description = "Local Excalidraw canvas %i";
    Service = service // {
      Environment = [ "HOST=127.0.0.1" "EXCALIDRAW_DATA_DIR=${directory}" ];
      EnvironmentFile = "${directory}/port.env";
    };
  };
}
