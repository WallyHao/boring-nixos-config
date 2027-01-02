{ pkgs, agents, qqMailMcp, ... }:
let
  codex = pkgs.callPackage ../pkgs/codex.nix { inherit (agents) codex; inherit qqMailMcp; };
  python = pkgs.python3.withPackages (p: [ p.websockets ]);
in
{
  home.packages = [
    codex
    (pkgs.writeShellScriptBin "codex-shared" ''
      export CODEX_HOME="$HOME/.codex"
      exec ${codex}/bin/codex --remote unix:// "$@"
    '')
    (pkgs.writeShellScriptBin "codex-dot" ''
      exec ${python}/bin/python3 -I ${./codex-dot.py}
    '')
  ];

  systemd.user.services.codex-shared = {
    Unit = {
      Description = "Codex shared local App Server";
      # Keep sessions alive when switching Home Manager generations.
      X-SwitchMethod = "keep-old";
    };
    Install.WantedBy = [ "default.target" ];
    Service = {
      Type = "exec";
      Environment = [ "CODEX_HOME=%h/.codex" ];
      WorkingDirectory = "%h";
      UMask = "0077";
      LimitCORE = 0;
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/.codex";
      ExecStart = "${codex}/bin/codex app-server --listen unix://";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
}
