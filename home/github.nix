{ config, lib, pkgs, ... }:
let
  login = "WallyHao";
  runtime = "/run/user/1000/gh";
  hasToken = builtins.pathExists ../secrets/development.yaml;
  token = config.sops.placeholder.github-token;
  session = {
    GH_CONFIG_DIR = runtime;
    SOPS_AGE_KEY_FILE = config.sops.age.keyFile;
    SOPS_EDITOR = "nvim -u NONE -i NONE -n -c 'set noswapfile noundofile nobackup nowritebackup'";
  };
in
{
  # Foot, SSH shells and desktop services get paths only. No global GH_TOKEN.
  home.sessionVariables = session;
  systemd.user.sessionVariables = session;
  home.file.".zshenv".text = lib.concatStringsSep "\n"
    (lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") session);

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
