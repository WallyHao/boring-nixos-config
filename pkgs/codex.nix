{ pkgs, lib, codex, qqMailMcp ? null }:
let
  proxy = import ../config/proxy.nix;
  mailFlags = lib.optionalString (qqMailMcp != null) (
    "-c " + lib.escapeShellArg ("mcp_servers.qq_mail.command=" + builtins.toJSON "${qqMailMcp}/bin/qq-mail-mcp")
    + " -c " + lib.escapeShellArg ("mcp_servers.qq_mail.enabled_tools=" + builtins.toJSON [ "mail_folders" "mail_list" "mail_search" "mail_get" ])
  );
in
pkgs.symlinkJoin {
  name = "codex-${codex.version}";
  paths = [ codex ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/codex" \
      --add-flags "-c agents.max_concurrent_threads_per_session=5" \
      --add-flags ${lib.escapeShellArg mailFlags} \
      --prefix PATH : "${pkgs.bubblewrap}/bin" \
      ${proxy.wrapFlags lib proxy.codex}
  '';
}
