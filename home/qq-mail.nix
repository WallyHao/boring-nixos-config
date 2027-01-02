{ config, lib, pkgs, ... }:
let
  hasMail = builtins.pathExists ../secrets/qq-mail.yaml;
  runtime = "/run/user/${toString config.home.uid}";
  server = pkgs.callPackage ../pkgs/qq-email-mcp-package.nix { };
  guard = ''
    set -eu
    umask 077
    ulimit -c 0
  '';
  mcp = pkgs.writeShellScriptBin "qq-mail-mcp" ''
    ${guard}
    if [ "$#" -eq 1 ] && [ "$1" = "--help" ]; then
      printf '%s\n' 'Usage: qq-mail-mcp (read-only MCP stdio; for Agent use)'
      exit 0
    fi
    if [ "$#" -ne 0 ]; then
      printf '%s\n' 'Usage: qq-mail-mcp' >&2
      exit 2
    fi
    if [ ! -s "${runtime}/secrets/qq-mail-auth-code" ] || [ ! -s "${runtime}/qq-mail/config.toml" ]; then
      printf '%s\n' 'QQ mail credentials are locked or not enrolled.' >&2
      exit 1
    fi
    export QQ_EMAIL_MCP_CONFIG="${runtime}/qq-mail/config.toml"
    export QQ_EMAIL_AUTH_CODE_FILE="${runtime}/secrets/qq-mail-auth-code"
    exec "${server}/bin/qq-email-mcp"
  '';
  send = pkgs.writeShellScriptBin "qq-mail-send" ''
    ${guard}
    export QQ_MAIL_RECIPIENT_FILE="${runtime}/secrets/qq-mail-recipient"
    exec "${pkgs.python3}/bin/python3" -IB "${./qq-mail-send.py}" \
      "${runtime}/secrets/qq-mail-address" "${runtime}/secrets/qq-mail-auth-code" "$@"
  '';
  poll = pkgs.writeShellScriptBin "qq-mail-poll" ''
    ${guard}
    export QQ_MAIL_ALIASES_FILE="${runtime}/secrets/qq-mail-sender-aliases"
    exec "${pkgs.nodejs}/bin/node" "${./qq-mail-poll.cjs}" \
      "${server}/lib/node_modules/qq-email-mcp/node_modules" \
      "${runtime}/secrets/qq-mail-address" "${runtime}/secrets/qq-mail-auth-code" "$@"
  '';
in
{
  home.packages = lib.optionals hasMail [ mcp send poll ];
  _module.args.qqMailMcp = if hasMail then mcp else null;

  sops = lib.mkIf hasMail {
    secrets.qq-mail-address = {
      sopsFile = ../secrets/qq-mail.yaml;
      key = "address";
      mode = "0400";
    };
    secrets.qq-mail-auth-code = {
      sopsFile = ../secrets/qq-mail.yaml;
      key = "auth_code";
      mode = "0400";
    };
    secrets.qq-mail-sender-aliases = {
      sopsFile = ../secrets/qq-mail.yaml;
      key = "sender_aliases";
      mode = "0400";
    };
    secrets.qq-mail-recipient = {
      sopsFile = ../secrets/qq-mail.yaml;
      key = "recipient";
      mode = "0400";
    };
    templates."qq-mail.toml" = {
      path = "${runtime}/qq-mail/config.toml";
      mode = "0400";
      content = ''
        [account]
        email = "${config.sops.placeholder.qq-mail-address}"
        [permissions]
        read = true
        draft = false
        update = false
        send = false
        [imap]
        host = "imap.qq.com"
        port = 993
        secure = true
        [security]
        attachment_dir = "${runtime}/qq-mail/attachments"
        allow_remote_images = false
        [send]
        save_sent = "never"
      '';
    };
  };
}
