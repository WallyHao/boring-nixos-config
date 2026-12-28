{ config, lib, pkgs, ... }:
let
  login = "WallyHao";
  runtime = "/run/user/${toString config.home.uid}/gh";
  hasToken = builtins.pathExists ../secrets/development.yaml;
  token = config.sops.placeholder.github-token;
in
{
  home.sessionVariables.GH_CONFIG_DIR = runtime;

  xdg.configFile."git/config".text = ''
    [user]
        name = ${login}
        email = 308956855+${login}@users.noreply.github.com
    [credential "https://github.com"]
        helper =
        helper = !${pkgs.gh}/bin/gh auth git-credential
    [credential "https://gist.github.com"]
        helper =
        helper = !${pkgs.gh}/bin/gh auth git-credential
  '';

  sops = lib.mkIf hasToken {
    secrets.github-token = {
      sopsFile = ../secrets/development.yaml;
      key = "github/token";
      mode = "0400";
    };
    templates."gh-hosts.yml" = {
      path = "${runtime}/hosts.yml";
      mode = "0400";
      content = ''
        github.com:
            git_protocol: https
            user: ${login}
            oauth_token: "${token}"
            users:
                ${login}:
                    oauth_token: "${token}"
      '';
    };
  };
}
